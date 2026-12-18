import CoreGraphics
import Foundation
import KBHintCore

/// Posts synthetic key presses to the frontmost app (Zed). Requires
/// Accessibility permission.
enum KeySender {
    static func send(_ tokens: [KeyToken]) {
        let source = CGEventSource(stateID: .hidSystemState)
        for token in tokens {
            guard let physical = KeySyntax.physicalCode(for: token.key),
                  let virtual = KeyCodeMap.virtualCodeByCap[physical] else {
                continue
            }
            let flags = flags(for: token)
            let down = CGEvent(keyboardEventSource: source, virtualKey: virtual, keyDown: true)
            down?.flags = flags
            down?.post(tap: .cghidEventTap)
            usleep(6_000)
            let up = CGEvent(keyboardEventSource: source, virtualKey: virtual, keyDown: false)
            up?.flags = flags
            up?.post(tap: .cghidEventTap)
            usleep(14_000)
        }
    }

    private static func flags(for token: KeyToken) -> CGEventFlags {
        var flags: CGEventFlags = []
        if token.modifiers.contains(.ctrl) { flags.insert(.maskControl) }
        if token.modifiers.contains(.alt) { flags.insert(.maskAlternate) }
        if token.modifiers.contains(.meta) { flags.insert(.maskCommand) }
        if token.modifiers.contains(.shift) { flags.insert(.maskShift) }
        if needsShift(token.key) { flags.insert(.maskShift) }
        return flags
    }

    private static func needsShift(_ key: String) -> Bool {
        if key.count == 1, let first = key.first {
            if first.isUppercase { return true }
            if KeySyntax.shiftedDigit.values.contains(first) { return true }
            if KeySyntax.shiftedPunctuation.values.contains(first) { return true }
        }
        return false
    }
}
