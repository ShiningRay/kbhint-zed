import Foundation
import KBHintCore

/// Headless check of the HUD's input pipeline: mode inference, prefix
/// tracking, modifier layers, operator layers and click-to-execute decisions.
/// It never posts key events to other apps.
@MainActor
enum SelfTest {
    private static var failures = 0

    static func run() -> Int32 {
        let store = HUDStore()
        store.setZedActive(true)
        var sent: [[KeyToken]] = []
        store.sender = { sent.append($0) }

        let down: (UInt16, Set<Modifier>) -> Void = { code, modifiers in
            store.handleKeyDown(virtualCode: code, modifiers: modifiers, isRepeat: false)
        }

        expect("starts in normal mode", store.layer.mode == .normal)

        down(0x22, [])                                   // i
        expect("i enters insert", store.layer.mode == .insert)

        down(0x35, [])                                   // escape
        expect("escape returns to normal", store.layer.mode == .normal)

        down(0x02, [])                                   // d
        expect("d is operator pending", store.layer.mode == .operatorPending)
        expect("operator layer lists w motion", store.cap(for: "KeyW") != nil)
        expect("operator layer lists dd", store.cap(for: "KeyD") != nil)
        expect("operator layer keeps prefix empty", store.layer.prefix.isEmpty)

        down(0x0D, [])                                   // w
        expect("motion completes the operator", store.layer.mode == .normal)
        expect("prefix cleared after operator", store.layer.prefix.isEmpty)

        down(0x05, [])                                   // g
        expect("g starts a prefix", store.layer.prefix.map(\.key) == ["g"])
        expect("g layer shows gg", store.cap(for: "KeyG") != nil)

        down(0x05, [])                                   // g
        expect("gg returns to base layer", store.layer.prefix.isEmpty)

        store.updateHeldModifiers([.ctrl])
        expect("ctrl layer shows <C-d>", store.cap(for: "KeyD")?.label == "半屏下")
        store.updateHeldModifiers([])
        expect("releasing ctrl restores base layer", store.cap(for: "KeyD")?.label == "删除")

        down(0x04, [])                                   // h
        if let cap = store.cap(for: "KeyH") {
            store.activate(cap)
            let ok = sent == [[KeyToken(key: "h")]]
            expect("clicking h sends one chord", ok)
            if !ok {
                print("  sent=\(sent.map { $0.map(\.id) })")
                print("  cap bindings=\(cap.bindings.map { "\($0.action) \($0.sequence.map(\.id)) src=\($0.source.rawValue)" }) hasMore=\(cap.hasMore) zed=\(store.layer.zedActive)")
            }
        } else {
            expect("h cap exists", false)
        }

        store.togglePinned(.alt)
        expect("pinned modifier shows its layer", store.layer.modifiers.contains(.alt))
        store.clearPinned()
        expect("unpinning restores base layer", !store.layer.modifiers.contains(.alt))

        store.setMode(.off)
        expect("off mode shows default keymap", store.layer.mode == .off && !store.layer.caps.isEmpty)
        store.setMode(.normal)

        if failures == 0 {
            print("selftest: all checks passed")
            return 0
        }
        print("selftest: \(failures) check(s) failed")
        return 1
    }

    private static func expect(_ name: String, _ condition: Bool) {
        if condition {
            print("ok   \(name)")
        } else {
            failures += 1
            print("FAIL \(name)")
        }
    }
}
