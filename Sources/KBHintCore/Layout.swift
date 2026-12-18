import Foundation

public struct LayoutKey: Sendable, Hashable {
    public var code: String
    public var width: Double
    public var legend: String
    public var sublegend: String?

    public init(code: String, width: Double = 1, legend: String, sublegend: String? = nil) {
        self.code = code
        self.width = width
        self.legend = legend
        self.sublegend = sublegend
    }
}

public struct KeyboardLayout: Sendable {
    public var id: String
    public var name: String
    public var rows: [[LayoutKey]]

    public var codes: Set<String> { Set(rows.flatMap { $0.map(\.code) }) }

    public static func load(url: URL) throws -> KeyboardLayout {
        let data = try Data(contentsOf: url)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let id = json["id"] as? String ?? "ansi60"
        let name = json["name"] as? String ?? "ANSI 60%"
        let rawRows = json["rows"] as? [[String: Any]] ?? []
        var rows: [[LayoutKey]] = []
        for rawRow in rawRows {
            let keys = rawRow["keys"] as? [[String: Any]] ?? []
            var row: [LayoutKey] = []
            for rawKey in keys {
                guard let code = rawKey["code"] as? String else { continue }
                let width = (rawKey["width"] as? Double) ?? (rawKey["width"] as? Int).map(Double.init) ?? 1
                row.append(LayoutKey(
                    code: code,
                    width: width,
                    legend: Legend.text(for: code),
                    sublegend: Legend.shifted(for: code)
                ))
            }
            rows.append(row)
        }
        return KeyboardLayout(id: id, name: name, rows: rows)
    }
}

public enum Legend {
    public static func text(for code: String) -> String {
        if code.count == 4, code.hasPrefix("Key") {
            return String(code.suffix(1))
        }
        if code.count == 6, code.hasPrefix("Digit") {
            return String(code.suffix(1))
        }
        switch code {
        case "Backquote": return "`"
        case "Minus": return "-"
        case "Equal": return "="
        case "BracketLeft": return "["
        case "BracketRight": return "]"
        case "Backslash": return "\\"
        case "Semicolon": return ";"
        case "Quote": return "'"
        case "Comma": return ","
        case "Period": return "."
        case "Slash": return "/"
        case "Space": return ""
        case "Tab": return "⇥"
        case "Enter": return "⏎"
        case "Escape": return "esc"
        case "Backspace": return "⌫"
        case "Delete": return "⌦"
        case "ShiftLeft", "ShiftRight": return "⇧"
        case "ControlLeft", "ControlRight": return "⌃"
        case "AltLeft", "AltRight": return "⌥"
        case "MetaLeft", "MetaRight": return "⌘"
        case "CapsLock": return "caps"
        case "ContextMenu": return "☰"
        case "ArrowLeft": return "←"
        case "ArrowRight": return "→"
        case "ArrowUp": return "↑"
        case "ArrowDown": return "↓"
        default: return code
        }
    }

    public static func shifted(for code: String) -> String? {
        let pairs: [String: String] = [
            "Digit1": "!", "Digit2": "@", "Digit3": "#", "Digit4": "$", "Digit5": "%",
            "Digit6": "^", "Digit7": "&", "Digit8": "*", "Digit9": "(", "Digit0": ")",
            "Backquote": "~", "Minus": "_", "Equal": "+", "BracketLeft": "{",
            "BracketRight": "}", "Backslash": "|", "Semicolon": ":", "Quote": "\"",
            "Comma": "<", "Period": ">", "Slash": "?",
        ]
        return pairs[code]
    }
}
