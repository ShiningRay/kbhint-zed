import Foundation

/// Best-effort Vim mode tracking from observed keystrokes.
///
/// Zed exposes no API for the current Vim mode, so the HUD reconstructs it
/// from the key stream while Zed is frontmost. This is deliberately
/// conservative and labelled "beta" in the UI.
public struct ModeInference: Sendable {
    public private(set) var mode: VimMode
    public private(set) var operatorKey: KeyToken?

    public init(mode: VimMode = .normal) {
        self.mode = mode
        self.operatorKey = nil
    }

    public mutating func set(mode: VimMode) {
        self.mode = mode
        self.operatorKey = nil
    }

    /// Feed one key event. `key` is lowercase for letters; `shift` is still in
    /// `modifiers` so uppercase motions can be recognised.
    @discardableResult
    public mutating func handle(key: String, modifiers: Set<Modifier>) -> VimMode {
        if modifiers.contains(.meta) { return mode }

        let plain = key.lowercased()
        let isEscape = plain == "escape" || (plain == "[" && modifiers.contains(.ctrl))
        if isEscape {
            mode = .normal
            operatorKey = nil
            return mode
        }
        if plain == "c", modifiers.contains(.ctrl) {
            mode = (mode == .insert || mode == .replace) ? .normal : mode
            operatorKey = nil
            return mode
        }

        switch mode {
        case .off:
            return mode
        case .insert, .replace:
            return mode
        case .visual:
            return mode
        case .operatorPending:
            if plain == "i" || plain == "a" {
                return mode
            }
            mode = .normal
            operatorKey = nil
            return mode
        case .normal:
            if plain == "i" || plain == "a" || plain == "o" || plain == "s" {
                mode = .insert
            } else if plain == "r" {
                mode = .replace
            } else if plain == "v" {
                mode = .visual
            } else if plain == "d" || plain == "c" || plain == "y" || plain == ">" || plain == "<"
                || plain == "=" {
                mode = .operatorPending
                operatorKey = KeyToken(key: plain, modifiers: modifiers)
            }
            return mode
        }
    }
}
