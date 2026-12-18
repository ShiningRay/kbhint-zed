import Foundation

/// Parsing and canonicalization for Zed key strings (`ctrl-alt-k`, `g shift-o`,
/// `escape`) and Vim-style hint strings (`<C-d>`, `<Esc>`).
public enum KeySyntax {
    public static let namedKeys: Set<String> = [
        "space", "tab", "enter", "return", "escape", "esc", "backspace", "delete",
        "insert", "home", "end", "pageup", "pagedown", "left", "right", "up", "down",
        "capslock", "caps", "help", "fn",
    ]

    public static let shiftedDigit: [Character: Character] = [
        "1": "!", "2": "@", "3": "#", "4": "$", "5": "%",
        "6": "^", "7": "&", "8": "*", "9": "(", "0": ")",
    ]

    public static let shiftedPunctuation: [Character: Character] = [
        "`": "~", "-": "_", "=": "+", "[": "{", "]": "}", "\\": "|",
        ";": ":", "'": "\"", ",": "<", ".": ">", "/": "?",
    ]

    /// Parse a whole sequence, e.g. `"g shift-o"` -> [g, O].
    public static func parseSequence(_ raw: String, vimStyle: Bool) -> [KeyToken] {
        raw.split(separator: " ", omittingEmptySubsequences: true)
            .compactMap { parseChord(String($0), vimStyle: vimStyle) }
    }

    /// Parse one chord. Returns nil for unknown modifier-only tokens.
    public static func parseChord(_ raw: String, vimStyle: Bool) -> KeyToken? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }

        var modifiers: Set<Modifier> = []
        var rest = trimmed

        // Peel modifiers off the front. A trailing empty component means the
        // key itself is "-" (`ctrl--`).
        while true {
            guard let dash = rest.firstIndex(of: "-") else { break }
            let head = String(rest[rest.startIndex..<dash])
            if let modifier = Modifier.fromZed(head) {
                modifiers.insert(modifier)
                rest = String(rest[rest.index(after: dash)...])
                continue
            }
            break
        }

        if rest.isEmpty { rest = "-" }
        guard let token = canonicalize(key: rest, modifiers: modifiers, vimStyle: vimStyle) else {
            return nil
        }
        return token
    }

    /// Normalize key names and, in Vim style, fold shift into the character
    /// (`shift-o` -> `O`, `shift-4` -> `$`).
    public static func canonicalize(
        key raw: String,
        modifiers inputModifiers: Set<Modifier>,
        vimStyle: Bool
    ) -> KeyToken? {
        var modifiers = inputModifiers
        var key = raw.lowercased()

        switch key {
        case "return": key = "enter"
        case "esc": key = "escape"
        case "caps": key = "capslock"
        default: break
        }

        if vimStyle, modifiers.contains(.shift), raw.count == 1 {
            let char = Character(raw)
            if char.isLetter {
                modifiers.remove(.shift)
                return KeyToken(key: String(char).uppercased(), modifiers: modifiers)
            }
            if let shifted = shiftedDigit[char] {
                modifiers.remove(.shift)
                return KeyToken(key: String(shifted), modifiers: modifiers)
            }
            if let shifted = shiftedPunctuation[char] {
                modifiers.remove(.shift)
                return KeyToken(key: String(shifted), modifiers: modifiers)
            }
        }

        if raw.count == 1, raw.first!.isLetter {
            // Preserve explicit uppercase for Vim-style uppercase motions.
            key = vimStyle ? raw : raw.lowercased()
        }

        return KeyToken(key: key, modifiers: modifiers)
    }

    /// Parse Vim notation used by the builtin hint data (`<C-d>`, `<Esc>`).
    public static func parseVimNotation(_ raw: String) -> KeyToken? {
        let names: [String: String] = [
            "bs": "backspace", "cr": "enter", "del": "delete", "esc": "escape",
            "space": "space", "tab": "tab", "lt": "<", "gt": ">", "bar": "|",
            "left": "left", "right": "right", "up": "up", "down": "down",
            "home": "home", "end": "end", "pageup": "pageup", "pagedown": "pagedown",
        ]
        if raw.hasPrefix("<"), raw.hasSuffix(">"), raw.count > 2 {
            let inner = String(raw.dropFirst().dropLast())
            var modifiers: Set<Modifier> = []
            var parts = inner.split(separator: "-").map(String.init)
            while parts.count > 1 {
                let head = parts[0]
                let modifier: Modifier?
                switch head.lowercased() {
                case "c", "ctrl", "control": modifier = .ctrl
                case "s", "shift": modifier = .shift
                case "a", "alt", "m", "meta": modifier = .alt
                case "d", "cmd", "command": modifier = .meta
                default: modifier = nil
                }
                guard let modifier else { break }
                modifiers.insert(modifier)
                parts.removeFirst()
            }
            let rest = parts.joined(separator: "-")
            if rest.lowercased() == "leader" { return nil }
            let key = names[rest.lowercased()] ?? rest
            return canonicalize(key: key, modifiers: modifiers, vimStyle: true)
        }
        return canonicalize(key: raw, modifiers: [], vimStyle: true)
    }

    /// Physical cap id for a canonical key.
    public static func physicalCode(for key: String) -> String? {
        if key.count == 1 {
            let char = key.first!
            if char.isLetter { return "Key" + String(char).uppercased() }
            if char.isNumber { return "Digit" + String(char) }
            if let digit = shiftedDigit.first(where: { $0.value == char })?.key {
                return "Digit" + String(digit)
            }
            if let punct = shiftedPunctuation.first(where: { $0.value == char })?.key {
                return punctuationCode(for: punct)
            }
            return punctuationCode(for: char)
        }
        switch key {
        case "space": return "Space"
        case "tab": return "Tab"
        case "enter": return "Enter"
        case "escape": return "Escape"
        case "backspace": return "Backspace"
        case "delete": return "Delete"
        case "insert": return "Insert"
        case "home": return "Home"
        case "end": return "End"
        case "pageup": return "PageUp"
        case "pagedown": return "PageDown"
        case "left": return "ArrowLeft"
        case "right": return "ArrowRight"
        case "up": return "ArrowUp"
        case "down": return "ArrowDown"
        case "capslock": return "CapsLock"
        case "fn": return "Fn"
        default:
            if key.hasPrefix("f"), Int(key.dropFirst()) != nil { return key.uppercased() }
            return nil
        }
    }

    public static func punctuationCode(for char: Character) -> String? {
        switch char {
        case "`": return "Backquote"
        case "-": return "Minus"
        case "=": return "Equal"
        case "[": return "BracketLeft"
        case "]": return "BracketRight"
        case "\\": return "Backslash"
        case ";": return "Semicolon"
        case "'": return "Quote"
        case ",": return "Comma"
        case ".": return "Period"
        case "/": return "Slash"
        default: return nil
        }
    }
}
