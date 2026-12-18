import AppKit
import SwiftUI
import KBHintCore

enum AppMain {
    @MainActor
    static func run() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        delegateHolder = delegate
        app.run()
    }

    private static var delegateHolder: AppDelegate?
}

final class HUDPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var store: HUDStore!
    private var panel: HUDPanel!
    private var statusItem: NSStatusItem!
    private var hotKey: HotKey?
    private let monitor = KeyMonitor()
    private var retryTimer: Timer?
    private var didPositionPanel = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        store = HUDStore()
        store.onZedActiveChanged = { [weak self] active in
            guard let self, self.store.settings.hideWhenZedInactive else { return }
            if active {
                self.showHUD()
            } else {
                self.panel.orderOut(nil)
            }
        }

        monitor.onKeyDown = { [weak self] code, modifiers, isRepeat in
            Task { @MainActor in
                self?.store.handleKeyDown(virtualCode: code, modifiers: modifiers, isRepeat: isRepeat)
            }
        }
        monitor.onKeyUp = { [weak self] code in
            Task { @MainActor in
                self?.store.handleKeyUp(virtualCode: code)
            }
        }
        _ = monitor.startIfPermitted()
        store.refreshPermissions()

        buildPanel()
        buildStatusItem()
        hotKey = HotKey(keyCode: HotKey.keyK, modifiers: HotKey.optionCommandK) { [weak self] in
            Task { @MainActor in
                self?.toggleHUD()
            }
        }
        scheduleMonitorRetry()
        showHUD()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(panelMoved),
            name: NSWindow.didMoveNotification,
            object: panel
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: - Panel

    private func buildPanel() {
        let hosting = NSHostingView(rootView: HUDView(store: store))
        hosting.frame = NSRect(x: 0, y: 0, width: 880, height: 352)
        hosting.autoresizingMask = [.width, .height]

        panel = HUDPanel(
            contentRect: NSRect(x: 0, y: 0, width: 880, height: 352),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.alphaValue = store.settings.opacity
        panel.contentView = hosting
    }

    private func showHUD() {
        if !didPositionPanel {
            positionPanel()
            didPositionPanel = true
        }
        panel.orderFrontRegardless()
        store.visible = true
    }

    private func positionPanel() {
        let size = panel.frame.size
        if let x = store.settings.windowX, let y = store.settings.windowY {
            panel.setFrameOrigin(NSPoint(x: x, y: y))
            return
        }
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(
            x: visible.maxX - size.width - 24,
            y: visible.minY + 24
        ))
    }

    private func toggleHUD() {
        if panel.isVisible {
            panel.orderOut(nil)
            store.visible = false
        } else {
            showHUD()
        }
    }

    @objc private func panelMoved() {
        guard panel.isVisible else { return }
        let origin = panel.frame.origin
        store.setWindowOrigin(origin)
    }

    // MARK: - Status item / menu

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "keyboard",
                accessibilityDescription: "kbhint"
            )
            button.image?.isTemplate = true
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.addItem(makeItem("显示 / 隐藏 HUD", #selector(toggleHUDAction), "⌥⌘K"))
        menu.addItem(.separator())
        menu.addItem(makeItem("自动模式（beta）", #selector(toggleAutoAction), ""))
        menu.addItem(makeItem("Vim 模式", #selector(toggleVimAction), ""))
        menu.addItem(makeItem("重新载入 keymap", #selector(reloadAction), ""))
        menu.addItem(.separator())
        menu.addItem(makeItem("辅助功能权限…", #selector(accessibilityAction), ""))
        menu.addItem(makeItem("输入监听权限…", #selector(inputMonitoringAction), ""))
        menu.addItem(.separator())
        menu.addItem(makeItem("退出 kbhint-zed", #selector(quitAction), "q"))
        statusItem.menu = menu
    }

    private func makeItem(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.item(at: 0)?.title = panel.isVisible ? "隐藏 HUD" : "显示 HUD"
        menu.item(at: 2)?.state = store.layer.autoMode ? .on : .off
        menu.item(at: 3)?.state = store.layer.vimEnabled ? .on : .off
        menu.item(at: 6)?.title = store.layer.permissions.accessibility
            ? "辅助功能权限：已授权"
            : "辅助功能权限：未授权…"
        menu.item(at: 7)?.title = store.layer.permissions.inputMonitoring
            ? "输入监听权限：已授权"
            : "输入监听权限：未授权…"
    }

    @objc private func toggleHUDAction() { toggleHUD() }

    @objc private func toggleAutoAction() {
        store.toggleAutoMode()
    }

    @objc private func toggleVimAction() {
        store.toggleVim()
    }

    @objc private func reloadAction() {
        store.loadKeymap()
    }

    @objc private func accessibilityAction() {
        store.openAccessibilitySettings()
    }

    @objc private func inputMonitoringAction() {
        store.openInputMonitoringSettings()
    }

    @objc private func quitAction() {
        NSApp.terminate(nil)
    }

    // MARK: - Monitor retry

    private func scheduleMonitorRetry() {
        retryTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            guard !self.monitor.running else {
                timer.invalidate()
                return
            }
            if self.monitor.startIfPermitted() {
                self.store.refreshPermissions()
                timer.invalidate()
            }
        }
    }
}
