import Foundation

/// macOS ANSI virtual key codes ↔ physical cap ids and canonical keys.
public enum KeyCodeMap {
    /// virtual keyCode -> (cap code, canonical key)
    public static let byVirtualCode: [UInt16: (code: String, key: String)] = {
        var table: [UInt16: (String, String)] = [:]
        let letters: [(UInt16, String)] = [
            (0x00, "A"), (0x0B, "B"), (0x08, "C"), (0x02, "D"), (0x0E, "E"),
            (0x03, "F"), (0x05, "G"), (0x04, "H"), (0x22, "I"), (0x26, "J"),
            (0x28, "K"), (0x25, "L"), (0x2E, "M"), (0x2D, "N"), (0x1F, "O"),
            (0x23, "P"), (0x0C, "Q"), (0x0F, "R"), (0x01, "S"), (0x11, "T"),
            (0x20, "U"), (0x09, "V"), (0x0D, "W"), (0x07, "X"), (0x10, "Y"),
            (0x06, "Z"),
        ]
        for (code, letter) in letters {
            table[code] = ("Key\(letter)", letter.lowercased())
        }

        let digits: [(UInt16, String)] = [
            (0x1D, "0"), (0x12, "1"), (0x13, "2"), (0x14, "3"), (0x15, "4"),
            (0x17, "5"), (0x16, "6"), (0x1A, "7"), (0x1C, "8"), (0x19, "9"),
        ]
        for (code, digit) in digits {
            table[code] = ("Digit\(digit)", digit)
        }

        let others: [(UInt16, String, String)] = [
            (0x18, "Equal", "="),
            (0x1B, "Minus", "-"),
            (0x1E, "BracketRight", "]"),
            (0x21, "BracketLeft", "["),
            (0x27, "Quote", "'"),
            (0x28, "Semicolon", ";"),
            (0x29, "Backslash", "\\"),
            (0x2B, "Comma", ","),
            (0x2F, "Slash", "/"),
            (0x2C, "Period", "."),
            (0x32, "Backquote", "`"),
            (0x24, "Enter", "enter"),
            (0x30, "Tab", "tab"),
            (0x31, "Space", "space"),
            (0x33, "Backspace", "backspace"),
            (0x35, "Escape", "escape"),
            (0x75, "Delete", "delete"),
            (0x39, "CapsLock", "capslock"),
            (0x7B, "ArrowLeft", "left"),
            (0x7C, "ArrowRight", "right"),
            (0x7D, "ArrowDown", "down"),
            (0x7E, "ArrowUp", "up"),
            (0x73, "Home", "home"),
            (0x77, "End", "end"),
            (0x74, "PageUp", "pageup"),
            (0x79, "PageDown", "pagedown"),
            (0x60, "F5", "f5"), (0x61, "F6", "f6"), (0x62, "F7", "f7"),
            (0x63, "F3", "f3"), (0x64, "F8", "f8"), (0x65, "F9", "f9"),
            (0x67, "F11", "f11"), (0x6D, "F10", "f10"), (0x6F, "F12", "f12"),
            (0x6B, "F14", "f14"), (0x71, "F15", "f15"), (0x6A, "F16", "f16"),
            (0x40, "F17", "f17"), (0x4F, "F18", "f18"), (0x50, "F19", "f19"),
            (0x5A, "F20", "f20"), (0x76, "F4", "f4"), (0x78, "F2", "f2"),
            (0x7A, "F1", "f1"),
        ]
        for (code, cap, key) in others {
            table[code] = (cap, key)
        }
        return table
    }()

    /// cap code -> virtual keyCode (for synthesizing clicks).
    public static let virtualCodeByCap: [String: UInt16] = {
        var table: [String: UInt16] = [:]
        for (code, entry) in byVirtualCode {
            if table[entry.code] == nil {
                table[entry.code] = code
            }
        }
        return table
    }()

    public static func capAndKey(for virtualCode: UInt16) -> (code: String, key: String)? {
        byVirtualCode[virtualCode]
    }
}
