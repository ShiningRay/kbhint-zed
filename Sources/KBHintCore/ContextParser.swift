import Foundation

/// Coarse interpretation of a Zed keymap `context` expression.
///
/// Zed evaluates the full boolean expression at runtime. The HUD only needs to
/// know which Vim mode layer a binding belongs to, so this parser is a
/// deliberately small subset: it recognises the documented `vim_mode` /
/// `vim_operator` predicates and ignores everything else.
public struct ContextInfo: Sendable, Hashable {
    public var modes: Set<VimMode>
    public var isVim: Bool
    public var operatorKey: KeyToken?

    public init(modes: Set<VimMode>, isVim: Bool, operatorKey: KeyToken? = nil) {
        self.modes = modes
        self.isVim = isVim
        self.operatorKey = operatorKey
    }
}

public enum ContextParser {
    public static func parse(_ raw: String?) -> ContextInfo {
        guard let raw, !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ContextInfo(modes: [.off], isVim: false)
        }

        let lower = raw.lowercased()
        if lower.contains("helix") {
            return ContextInfo(modes: [], isVim: true)
        }
        if lower == "menu" || lower.contains("&& menu") {
            return ContextInfo(modes: [], isVim: false)
        }

        var modes: Set<VimMode> = []
        if lower.contains("vim_mode == insert") { modes.insert(.insert) }
        if lower.contains("vim_mode == replace") { modes.insert(.replace) }
        if lower.contains("vim_mode == visual") { modes.insert(.visual) }
        if lower.contains("vim_mode == normal") { modes.insert(.normal) }
        if lower.contains("vim_mode == operator") { modes.insert(.operatorPending) }
        if lower.contains("vimcontrol") {
            modes.formUnion([.normal, .visual, .operatorPending])
        }

        // Operator-pending sections: `vim_operator == d`. Multi-operator
        // expressions (text objects) are skipped rather than mislabelled.
        var operatorKey: KeyToken?
        if let range = lower.range(of: "vim_operator ==") {
            let tail = lower[range.upperBound...]
            if !tail.contains("||") {
                let token = tail.drop(while: { $0 == " " })
                    .prefix(while: { !$0.isWhitespace && $0 != ")" && $0 != "&" && $0 != "|" })
                if !token.isEmpty, token != "none" {
                    operatorKey = KeySyntax.parseChord(String(token), vimStyle: true)
                    modes = [.operatorPending]
                }
            }
        }

        let isVim = !modes.isEmpty || lower.contains("vim_mode") || lower.contains("vim_operator")
        if isVim, modes.isEmpty {
            return ContextInfo(modes: [], isVim: true)
        }
        if !isVim {
            // Only global editor/workspace contexts belong on the HUD; panel-
            // specific sections (ProjectPanel, GitPanel, …) would pollute the
            // keyboard with bindings that only work in that panel.
            let scope = lower.trimmingCharacters(in: .whitespaces)
            let allowed = scope.isEmpty
                || scope == "workspace"
                || scope.hasPrefix("editor")
            return ContextInfo(modes: allowed ? [.off] : [], isVim: false)
        }
        return ContextInfo(modes: modes, isVim: true, operatorKey: operatorKey)
    }
}
