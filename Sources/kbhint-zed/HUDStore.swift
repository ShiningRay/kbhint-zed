import AppKit
import Combine
import KBHintCore

@MainActor
final class HUDStore: ObservableObject {
    @Published private(set) var layer: KeyboardLayer
    @Published private(set) var message: String?
    @Published private(set) var permissionRefreshTick = 0
    @Published private(set) var zedActive = false
    @Published private(set) var autoMode: Bool
    @Published private(set) var vimEnabled: Bool
    @Published var visible = true
    var onZedActiveChanged: ((Bool) -> Void)?
    /// Injection point for click-to-execute; the self-test records instead of
    /// posting real key events.
    var sender: ([KeyToken]) -> Void = KeySender.send

    private(set) var settings: Settings
    private(set) var layout: KeyboardLayout?
    private var index: HintIndex?
    private var bundle: KeymapBundle?
    private var inference = ModeInference()
    private var mode: VimMode = .normal
    private var heldModifiers: Set<Modifier> = []
    private var pinnedModifiers: Set<Modifier> = []
    private var prefix: [KeyToken] = []
    private var prefixDeadline: Date?
    private var pressedCode: String?
    private var pressedDeadline: Date?
    private var permissions = PermissionState.unknown
    private var messageDeadline: Date?
    private var pollTimer: Timer?
    private var tickTimer: Timer?

    private let zedBundleID = "dev.zed.Zed"

    init() {
        settings = Settings.load()
        autoMode = settings.autoMode
        vimEnabled = settings.vimEnabled
        mode = settings.vimEnabled ? .normal : .off
        layer = KeyboardLayer(
            mode: mode,
            modifiers: [],
            autoMode: settings.autoMode,
            vimEnabled: settings.vimEnabled
        )
        loadKeymap()
        refreshPermissions()
        startTimers()
        observeWorkspace()
        refreshZedActive()
    }

    // MARK: - Loading

    func loadKeymap() {
        guard let loader = KeymapLoader() else {
            message = "找不到 keymap 数据目录"
            return
        }
        do {
            let bundle = try loader.load()
            let layoutURL = (bundle.dataDirectory ?? URL(fileURLWithPath: "data"))
                .appendingPathComponent("layouts/ansi60.json")
            let layout = try KeyboardLayout.load(url: layoutURL)
            self.bundle = bundle
            self.layout = layout
            self.index = HintIndex(bindings: bundle.bindings, layoutCodes: layout.codes)
            rebuild()
        } catch {
            message = "载入 keymap 失败: \(error)"
        }
    }

    // MARK: - State

    func cap(for code: String) -> KeyCap? {
        layer.caps[code]
    }

    var showOnlyMapped: Bool { settings.showOnlyMapped }

    func isModifierActive(_ modifier: Modifier) -> Bool {
        heldModifiers.contains(modifier) || pinnedModifiers.contains(modifier)
    }

    func isPressed(_ code: String) -> Bool {
        layer.pressedCode == code
    }

    func setMode(_ newMode: VimMode) {
        if newMode == .off {
            vimEnabled = false
            settings.vimEnabled = false
        } else {
            vimEnabled = true
            settings.vimEnabled = true
            mode = newMode
            inference.set(mode: newMode)
        }
        autoMode = false
        settings.autoMode = false
        prefix = []
        rebuild()
    }

    func toggleAutoMode() {
        autoMode.toggle()
        settings.autoMode = autoMode
        if autoMode {
            if vimEnabled {
                inference.set(mode: mode == .off ? .normal : mode)
            }
        }
        rebuild()
    }

    func toggleVim() {
        vimEnabled.toggle()
        settings.vimEnabled = vimEnabled
        mode = vimEnabled ? .normal : .off
        inference.set(mode: mode)
        prefix = []
        rebuild()
    }

    func togglePinned(_ modifier: Modifier) {
        if pinnedModifiers.contains(modifier) {
            pinnedModifiers.remove(modifier)
        } else {
            pinnedModifiers.insert(modifier)
        }
        rebuild()
    }

    func clearPinned() {
        pinnedModifiers = []
        rebuild()
    }

    func setWindowOrigin(_ origin: NSPoint) {
        settings.windowX = Double(origin.x)
        settings.windowY = Double(origin.y)
        settings.save()
    }

    func setZedActive(_ active: Bool) {
        guard active != zedActive else { return }
        zedActive = active
        if !active {
            prefix = []
        } else {
            refreshPermissions()
        }
        rebuild()
        onZedActiveChanged?(active)
    }

    func updateHeldModifiers(_ modifiers: Set<Modifier>) {
        guard modifiers != heldModifiers else { return }
        heldModifiers = modifiers
        rebuild()
    }

    func setPinnedFromSettings() {}

    // MARK: - Key events

    func handleKeyDown(virtualCode: UInt16, modifiers: Set<Modifier>, isRepeat: Bool) {
        guard zedActive, !isRepeat else { return }
        guard let (code, baseKey) = KeyCodeMap.capAndKey(for: virtualCode) else { return }
        pressedCode = code
        pressedDeadline = Date().addingTimeInterval(0.16)

        guard vimEnabled else {
            rebuild()
            return
        }

        var key = baseKey
        if modifiers.contains(.shift), baseKey.count == 1, baseKey.first?.isLetter == true {
            key = baseKey.uppercased()
        }
        let tokenModifiers = modifiers.subtracting([.shift])
        let token = KeyToken(key: key, modifiers: tokenModifiers)

        if key == "escape" || (key == "[" && tokenModifiers.contains(.ctrl)) {
            prefix = []
            prefixDeadline = nil
        }

        let before = mode
        if autoMode {
            inference.handle(key: key, modifiers: modifiers)
            mode = inference.mode
        }

        if mode == before, mode == .normal || mode == .visual {
            updatePrefix(with: token)
        } else {
            prefix = []
            prefixDeadline = nil
        }
        rebuild()
    }

    func handleKeyUp(virtualCode: UInt16) {
        guard zedActive, let (code, _) = KeyCodeMap.capAndKey(for: virtualCode) else { return }
        if pressedCode == code {
            pressedDeadline = Date().addingTimeInterval(0.09)
        }
    }

    private func updatePrefix(with token: KeyToken) {
        guard let index, mode != .off, mode != .insert, mode != .replace else {
            prefix = []
            return
        }
        if prefix.isEmpty {
            guard token.modifiers.isEmpty,
                  !index.sequencesStarting(with: token, mode: mode).isEmpty else { return }
            prefix = [token]
            prefixDeadline = Date().addingTimeInterval(1.2)
            return
        }

        let next = prefix + [token]
        if index.matchesPrefix(next, mode: mode) {
            prefix = next
            prefixDeadline = Date().addingTimeInterval(1.2)
            if !index.hasExtension(next, mode: mode) {
                prefix = []
                prefixDeadline = nil
            }
        } else {
            prefix = []
            prefixDeadline = nil
        }
    }

    // MARK: - Activation (click a cap)

    func activate(_ cap: KeyCap) {
        if let modifier = Self.modifier(for: cap.code) {
            if modifier != .shift || !vimEnabled {
                togglePinned(modifier)
            }
            return
        }
        guard let binding = cap.bindings.first else { return }

        let tokens: [KeyToken]
        if cap.hasMore {
            tokens = [binding.sequence[0]]
        } else {
            tokens = binding.sequence
        }

        guard zedActive else {
            show("Zed 不在前台")
            return
        }
        guard AXIsProcessTrusted() else {
            show("需要辅助功能权限")
            openAccessibilitySettings()
            return
        }
        sender(tokens)

        if cap.hasMore {
            prefix = tokens
            prefixDeadline = Date().addingTimeInterval(1.2)
        } else {
            prefix = []
        }
        if autoMode, let last = tokens.last {
            inference.handle(key: last.key, modifiers: modifiersFromToken(last))
            mode = inference.mode
        }
        rebuild()
    }

    private func modifiersFromToken(_ token: KeyToken) -> Set<Modifier> {
        var set = token.modifiers
        if token.key.count == 1, token.key.first?.isUppercase == true {
            set.insert(.shift)
        }
        return set
    }

    static func modifier(for code: String) -> Modifier? {
        switch code {
        case "ControlLeft", "ControlRight": return .ctrl
        case "AltLeft", "AltRight": return .alt
        case "ShiftLeft", "ShiftRight": return .shift
        case "MetaLeft", "MetaRight": return .meta
        default: return nil
        }
    }

    // MARK: - Rebuild

    private func rebuild() {
        guard let index, let layout else {
            layer = KeyboardLayer(
                mode: mode,
                modifiers: heldModifiers,
                pinnedModifiers: pinnedModifiers,
                autoMode: autoMode,
                zedActive: zedActive,
                vimEnabled: vimEnabled,
                permissions: permissions
            )
            return
        }

        let effectiveMode: VimMode = vimEnabled ? mode : .off
        let activeModifiers = heldModifiers.union(pinnedModifiers)
        let operatorKey = effectiveMode == .operatorPending ? inference.operatorKey : nil
        let result = index.build(
            mode: effectiveMode,
            modifiers: activeModifiers,
            prefix: prefix,
            operatorKey: operatorKey
        )

        layer = KeyboardLayer(
            mode: effectiveMode,
            modifiers: activeModifiers,
            pinnedModifiers: pinnedModifiers,
            prefix: prefix,
            caps: result.caps,
            pressedCode: pressedCode,
            hidden: result.hidden,
            total: result.total,
            autoMode: autoMode,
            zedActive: zedActive,
            vimEnabled: vimEnabled,
            permissions: permissions
        )
    }

    // MARK: - Permissions

    func refreshPermissions() {
        permissions = PermissionState(
            haptics: true,
            accessibility: AXIsProcessTrusted(),
            inputMonitoring: CGPreflightListenEventAccess()
        )
        permissionRefreshTick += 1
        rebuild()
    }

    func openAccessibilitySettings() {
        _ = AXIsProcessTrustedWithOptions(
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        )
        openPane("Privacy_Accessibility")
    }

    func openInputMonitoringSettings() {
        _ = CGRequestListenEventAccess()
        openPane("Privacy_ListenEvent")
    }

    private func openPane(_ name: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(name)") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Messages

    func show(_ text: String) {
        message = text
        messageDeadline = Date().addingTimeInterval(2.5)
    }

    // MARK: - Timers

    private func startTimers() {
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.poll()
            }
        }
        RunLoop.main.add(pollTimer!, forMode: .common)
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        RunLoop.main.add(tickTimer!, forMode: .common)
    }

    private func poll() {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        var modifiers: Set<Modifier> = []
        if flags.contains(.maskControl) { modifiers.insert(.ctrl) }
        if flags.contains(.maskAlternate) { modifiers.insert(.alt) }
        if flags.contains(.maskShift) { modifiers.insert(.shift) }
        if flags.contains(.maskCommand) { modifiers.insert(.meta) }
        updateHeldModifiers(modifiers)
    }

    private func tick() {
        var changed = false
        let now = Date()
        if let deadline = pressedDeadline, now >= deadline {
            pressedCode = nil
            pressedDeadline = nil
            changed = true
        }
        if let deadline = prefixDeadline, now >= deadline {
            prefix = []
            prefixDeadline = nil
            changed = true
        }
        if let deadline = messageDeadline, now >= deadline {
            message = nil
            messageDeadline = nil
        }
        if changed { rebuild() }
    }

    // MARK: - Workspace

    private func observeWorkspace() {
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshZedActive()
            }
        }
    }

    private func refreshZedActive() {
        let active = NSWorkspace.shared.frontmostApplication?.bundleIdentifier == zedBundleID
        setZedActive(active)
    }

    var statsLine: String {
        let stats = bundle?.stats
        let user = stats?.user ?? 0
        let vim = stats?.zedVim ?? 0
        let def = stats?.zedDefault ?? 0
        let total = layer.total
        return "\(total) 映射 · Vim \(vim) · 默认 \(def) · 用户 \(user)"
    }
}
