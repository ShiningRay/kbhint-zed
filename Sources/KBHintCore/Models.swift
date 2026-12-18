import Foundation

/// A physical modifier, normalized across left/right keys.
public enum Modifier: String, CaseIterable, Codable, Sendable, Hashable {
    case ctrl
    case alt
    case shift
    case meta

    public var sortOrder: Int {
        switch self {
        case .ctrl: return 0
        case .alt: return 1
        case .shift: return 2
        case .meta: return 3
        }
    }

    public var title: String {
        switch self {
        case .ctrl: return "Ctrl"
        case .alt: return "Alt"
        case .shift: return "Shift"
        case .meta: return "Cmd"
        }
    }

    public var symbol: String {
        switch self {
        case .ctrl: return "⌃"
        case .alt: return "⌥"
        case .shift: return "⇧"
        case .meta: return "⌘"
        }
    }

    /// Modifier names as written in Zed keymaps.
    public static func fromZed(_ raw: String) -> Modifier? {
        switch raw.lowercased() {
        case "ctrl", "control": return .ctrl
        case "alt", "opt", "option": return .alt
        case "shift": return .shift
        case "cmd", "command", "meta", "super", "win": return .meta
        default: return nil
        }
    }

    /// Zid modifier token used in state badges, e.g. `ctrl`.
    public var zedName: String { rawValue }
}

/// Editing mode surfaced by the HUD. `off` means Vim mode is disabled and the
/// HUD shows the default (non-modal) Zed keymap.
public enum VimMode: String, CaseIterable, Codable, Sendable, Hashable {
    case off
    case normal
    case insert
    case visual
    case replace
    case operatorPending

    public var title: String {
        switch self {
        case .off: return "OFF"
        case .normal: return "NORMAL"
        case .insert: return "INSERT"
        case .visual: return "VISUAL"
        case .replace: return "REPLACE"
        case .operatorPending: return "OPERATOR"
        }
    }

    public var shortTitle: String {
        switch self {
        case .off: return "Off"
        case .normal: return "N"
        case .insert: return "I"
        case .visual: return "V"
        case .replace: return "R"
        case .operatorPending: return "O"
        }
    }
}

/// One chord of a key sequence.
public struct KeyToken: Codable, Sendable, Hashable {
    /// Canonical key: a single character (`a`, `G`, `$`) or a named key
    /// (`escape`, `space`, `left`, `f4`). Letters keep case to preserve
    /// Vim's implicit shift (`G` vs `g`).
    public var key: String
    public var modifiers: Set<Modifier>

    public init(key: String, modifiers: Set<Modifier> = []) {
        self.key = key
        self.modifiers = modifiers
    }

    /// Stable identity for prefix matching.
    public var id: String {
        let prefix = Modifier.allCases
            .filter { modifiers.contains($0) }
            .map(\.zedName)
            .joined(separator: "+")
        return prefix.isEmpty ? key : "\(prefix)+\(key)"
    }

    /// Human readable form, e.g. `Ctrl+D`, `G`, `Space`.
    public var display: String {
        let mods = Modifier.allCases
            .filter { modifiers.contains($0) }
            .map(\.symbol)
            .joined()
        return mods + Self.displayName(for: key)
    }

    public static func displayName(for key: String) -> String {
        switch key {
        case "space": return "Space"
        case "enter": return "Enter"
        case "escape": return "Esc"
        case "tab": return "Tab"
        case "backspace": return "Backspace"
        case "delete": return "Del"
        case "left": return "←"
        case "right": return "→"
        case "up": return "↑"
        case "down": return "↓"
        case "pageup": return "PgUp"
        case "pagedown": return "PgDn"
        case "home": return "Home"
        case "end": return "End"
        case "capslock": return "Caps"
        default: return key.count == 1 ? key.uppercased() : key
        }
    }
}

/// Where a binding came from. Higher rank wins conflicts on one key cap.
public enum BindingSource: String, Codable, Sendable, Comparable {
    case user
    case zedVim
    case zedDefault
    case builtin

    public var rank: Int {
        switch self {
        case .user: return 4
        case .zedVim: return 3
        case .zedDefault: return 2
        case .builtin: return 1
        }
    }

    public var title: String {
        switch self {
        case .user: return "user keymap"
        case .zedVim: return "Zed vim keymap"
        case .zedDefault: return "Zed default keymap"
        case .builtin: return "kbhint builtin"
        }
    }

    public static func < (lhs: BindingSource, rhs: BindingSource) -> Bool {
        lhs.rank < rhs.rank
    }
}

/// A single keymap entry flattened for the HUD.
public struct Binding: Identifiable, Sendable, Hashable {
    public var id: String
    public var modes: Set<VimMode>
    public var context: String
    public var sequence: [KeyToken]
    public var action: String
    public var source: BindingSource
    public var label: String?
    /// Label for the first chord when the binding is a sequence (e.g. the `g`
    /// in `g g`), so branch caps can show something meaningful.
    public var leadingLabel: String?
    public var icon: String?
    public var detail: String?
    /// Operator prefix synthesized from `vim_operator == x` contexts.
    public var operatorPrefix: KeyToken?

    public init(
        id: String,
        modes: Set<VimMode>,
        context: String,
        sequence: [KeyToken],
        action: String,
        source: BindingSource,
        label: String? = nil,
        leadingLabel: String? = nil,
        icon: String? = nil,
        detail: String? = nil,
        operatorPrefix: KeyToken? = nil
    ) {
        self.id = id
        self.modes = modes
        self.context = context
        self.sequence = sequence
        self.action = action
        self.source = source
        self.label = label
        self.leadingLabel = leadingLabel
        self.icon = icon
        self.detail = detail
        self.operatorPrefix = operatorPrefix
    }

    /// Text shown in a cap: explicit label, prettified action, or the key itself.
    public var displayLabel: String {
        label ?? Labeler.shortLabel(for: action)
    }

    public var tooltip: String {
        var lines: [String] = []
        lines.append("\(displayLabel)  ·  \(sequence.map(\.display).joined(separator: " → "))")
        if let detail, !detail.isEmpty, detail != displayLabel {
            lines.append(detail)
        }
        lines.append(action)
        lines.append("\(source.title) · \(context.isEmpty ? "always" : context)")
        return lines.joined(separator: "\n")
    }
}

/// One rendered key cap.
public struct KeyCap: Sendable, Hashable {
    public var code: String
    public var label: String?
    public var icon: String?
    public var tooltip: String?
    public var hasMore: Bool
    public var count: Int
    public var sequence: [KeyToken]
    public var bindings: [Binding]

    public init(
        code: String,
        label: String? = nil,
        icon: String? = nil,
        tooltip: String? = nil,
        hasMore: Bool = false,
        count: Int = 0,
        sequence: [KeyToken] = [],
        bindings: [Binding] = []
    ) {
        self.code = code
        self.label = label
        self.icon = icon
        self.tooltip = tooltip
        self.hasMore = hasMore
        self.count = count
        self.sequence = sequence
        self.bindings = bindings
    }
}

/// The complete keyboard state for one render.
public struct KeyboardLayer: Sendable {
    public var mode: VimMode
    public var modifiers: Set<Modifier>
    public var pinnedModifiers: Set<Modifier>
    public var prefix: [KeyToken]
    public var caps: [String: KeyCap]
    public var pressedCode: String?
    public var hidden: Int
    public var total: Int
    public var autoMode: Bool
    public var zedActive: Bool
    public var vimEnabled: Bool
    public var permissions: PermissionState

    public init(
        mode: VimMode,
        modifiers: Set<Modifier>,
        pinnedModifiers: Set<Modifier> = [],
        prefix: [KeyToken] = [],
        caps: [String: KeyCap] = [:],
        pressedCode: String? = nil,
        hidden: Int = 0,
        total: Int = 0,
        autoMode: Bool = true,
        zedActive: Bool = false,
        vimEnabled: Bool = true,
        permissions: PermissionState = .unknown
    ) {
        self.mode = mode
        self.modifiers = modifiers
        self.pinnedModifiers = pinnedModifiers
        self.prefix = prefix
        self.caps = caps
        self.pressedCode = pressedCode
        self.hidden = hidden
        self.total = total
        self.autoMode = autoMode
        self.zedActive = zedActive
        self.vimEnabled = vimEnabled
        self.permissions = permissions
    }
}

public struct PermissionState: Sendable, Hashable {
    public var haptics: Bool
    public var accessibility: Bool
    public var inputMonitoring: Bool

    public static let unknown = PermissionState(haptics: false, accessibility: false, inputMonitoring: false)

    public init(haptics: Bool, accessibility: Bool, inputMonitoring: Bool) {
        self.haptics = haptics
        self.accessibility = accessibility
        self.inputMonitoring = inputMonitoring
    }
}
