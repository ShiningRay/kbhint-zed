import XCTest
@testable import KBHintCore

final class JSONCTests: XCTestCase {
    func testStripsCommentsAndTrailingCommas() throws {
        let input = """
        // leading comment
        [
          {
            "context": "Editor", // inline
            "bindings": {
              "ctrl-k": "workspace::Open", /* block */
            },
          },
        ]
        """
        let value = try JSONC.parse(input) as? [[String: Any]]
        XCTAssertEqual(value?.count, 1)
        let bindings = value?.first?["bindings"] as? [String: Any]
        XCTAssertEqual(bindings?["ctrl-k"] as? String, "workspace::Open")
    }

    func testKeepsSlashesInsideStrings() throws {
        let value = try JSONC.parse(#"{"url": "https://zed.dev/docs"}"#) as? [String: Any]
        XCTAssertEqual(value?["url"] as? String, "https://zed.dev/docs")
    }
}

final class KeySyntaxTests: XCTestCase {
    func testModifiers() {
        let token = KeySyntax.parseChord("ctrl-alt-k", vimStyle: false)
        XCTAssertEqual(token?.key, "k")
        XCTAssertEqual(token?.modifiers, [.ctrl, .alt])
    }

    func testVimShiftFolding() {
        let token = KeySyntax.parseChord("shift-o", vimStyle: true)
        XCTAssertEqual(token?.key, "O")
        XCTAssertEqual(token?.modifiers, [])
    }

    func testShiftedPunctuation() {
        let token = KeySyntax.parseChord("shift-4", vimStyle: true)
        XCTAssertEqual(token?.key, "$")
        XCTAssertEqual(KeySyntax.physicalCode(for: "$"), "Digit4")
    }

    func testSequenceParsing() {
        let tokens = KeySyntax.parseSequence("g shift-o", vimStyle: true)
        XCTAssertEqual(tokens.map(\.key), ["g", "O"])
    }

    func testVimNotation() {
        XCTAssertEqual(KeySyntax.parseVimNotation("<C-d>")?.modifiers, [.ctrl])
        XCTAssertEqual(KeySyntax.parseVimNotation("<C-d>")?.key, "d")
        XCTAssertEqual(KeySyntax.parseVimNotation("<Esc>")?.key, "escape")
        XCTAssertEqual(KeySyntax.parseVimNotation("<BS>")?.key, "backspace")
        XCTAssertEqual(KeySyntax.parseVimNotation("<CR>")?.key, "enter")
    }

    func testPhysicalCodes() {
        XCTAssertEqual(KeySyntax.physicalCode(for: "g"), "KeyG")
        XCTAssertEqual(KeySyntax.physicalCode(for: "escape"), "Escape")
        XCTAssertEqual(KeySyntax.physicalCode(for: ";"), "Semicolon")
    }
}

final class ContextParserTests: XCTestCase {
    func testInsert() {
        let info = ContextParser.parse("Editor && vim_mode == insert")
        XCTAssertEqual(info.modes, [.insert])
        XCTAssertTrue(info.isVim)
    }

    func testVimControl() {
        let info = ContextParser.parse("VimControl && !menu")
        XCTAssertEqual(info.modes, [.normal, .visual, .operatorPending])
    }

    func testOperator() {
        let info = ContextParser.parse("vim_operator == d")
        XCTAssertEqual(info.modes, [.operatorPending])
        XCTAssertEqual(info.operatorKey?.key, "d")
    }

    func testHelixSkipped() {
        XCTAssertTrue(ContextParser.parse("vim_mode == helix_normal").modes.isEmpty)
    }

    func testDefault() {
        XCTAssertEqual(ContextParser.parse(nil).modes, [.off])
        XCTAssertEqual(ContextParser.parse("Workspace").modes, [.off])
    }
}

final class LayoutTests: XCTestCase {
    func testAnsi60() throws {
        guard let data = DataFiles.locate() else {
            throw XCTSkip("vendored data not found")
        }
        let layout = try KeyboardLayout.load(url: data.appendingPathComponent("layouts/ansi60.json"))
        XCTAssertEqual(layout.rows.count, 5)
        XCTAssertEqual(layout.rows[0].count, 14)
        XCTAssertEqual(layout.rows[0].last?.code, "Backspace")
        XCTAssertEqual(layout.rows[0].last?.width, 2)
        XCTAssertTrue(layout.codes.contains("KeyG"))
        XCTAssertTrue(layout.codes.contains("Space"))
        XCTAssertEqual(Legend.text(for: "Semicolon"), ";")
    }
}

final class KeymapLoaderTests: XCTestCase {
    func testLoadsVendoredKeymaps() throws {
        guard let loader = KeymapLoader() else {
            throw XCTSkip("vendored data not found")
        }
        let bundle = try loader.load(userKeymap: nil)
        XCTAssertGreaterThan(bundle.stats.zedVim, 400)
        XCTAssertGreaterThan(bundle.stats.zedDefault, 300)
        XCTAssertGreaterThan(bundle.stats.hints, 100)

        let normal = bundle.bindings.filter { $0.modes.contains(.normal) && $0.source == .zedVim }
        XCTAssertGreaterThan(normal.count, 200)

        let h = normal.first { $0.sequence.map(\.id).joined(separator: " ") == "h" }
        XCTAssertEqual(h?.action, "vim::Left")
        XCTAssertEqual(h?.label, "左移")

        let operatorBinding = bundle.bindings.first {
            $0.context == "vim_operator == d" && $0.sequence.map(\.id).joined(separator: " ") == "d d"
        }
        XCTAssertEqual(operatorBinding?.action, "vim::CurrentLine")
    }

    func testUserKeymapParsing() throws {
        guard let loader = KeymapLoader() else {
            throw XCTSkip("vendored data not found")
        }
        let temp = FileManager.default.temporaryDirectory
            .appendingPathComponent("kbhint-user-keymap-\(UUID().uuidString).json")
        let content = """
        [
          {
            "context": "Workspace",
            "bindings": { "alt-k": "workspace::ToggleLeftDock" }
          },
          {
            "context": "Editor && vim_mode == normal",
            "bindings": { "space": "file_finder::Toggle" }
          }
        ]
        """
        try content.write(to: temp, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: temp) }

        let bundle = try loader.load(userKeymap: temp)
        let user = bundle.bindings.filter { $0.source == .user }
        XCTAssertEqual(user.count, 2)
        let global = user.first { $0.action == "workspace::ToggleLeftDock" }
        XCTAssertEqual(global?.modes, [.off])
        XCTAssertEqual(global?.sequence.first?.modifiers, [.alt])
    }
}

final class HintIndexTests: XCTestCase {
    private func makeIndex() -> HintIndex {
        let bindings = [
            Binding(
                id: "1", modes: [.normal], context: "VimControl",
                sequence: [KeyToken(key: "h")], action: "vim::Left",
                source: .zedVim, label: "左移"
            ),
            Binding(
                id: "2", modes: [.normal], context: "VimControl",
                sequence: [KeyToken(key: "g"), KeyToken(key: "g")], action: "vim::StartOfDocument",
                source: .zedVim, label: "文件头"
            ),
            Binding(
                id: "3", modes: [.normal], context: "VimControl",
                sequence: [KeyToken(key: "d", modifiers: [.ctrl])], action: "vim::PageDown",
                source: .zedVim, label: "半屏下"
            ),
        ]
        return HintIndex(bindings: bindings, layoutCodes: ["KeyH", "KeyG", "KeyD"])
    }

    func testPlainLayer() {
        let result = makeIndex().build(mode: .normal, modifiers: [], prefix: [], operatorKey: nil)
        XCTAssertEqual(result.caps["KeyH"]?.label, "左移")
        XCTAssertEqual(result.caps["KeyG"]?.hasMore, true)
        XCTAssertNil(result.caps["KeyD"])
    }

    func testModifierLayer() {
        let result = makeIndex().build(mode: .normal, modifiers: [.ctrl], prefix: [], operatorKey: nil)
        XCTAssertEqual(result.caps["KeyD"]?.label, "半屏下")
        XCTAssertNil(result.caps["KeyH"])
    }

    func testPrefixLayer() {
        let result = makeIndex().build(
            mode: .normal, modifiers: [], prefix: [KeyToken(key: "g")], operatorKey: nil
        )
        XCTAssertEqual(result.caps["KeyG"]?.label, "文件头")
        XCTAssertEqual(result.caps["KeyG"]?.hasMore, false)
    }

    func testPriorityPrefersUserBinding() {
        let bindings = [
            Binding(id: "a", modes: [.normal], context: "x", sequence: [KeyToken(key: "h")],
                    action: "vim::Left", source: .zedVim, label: "左移"),
            Binding(id: "b", modes: [.normal], context: "y", sequence: [KeyToken(key: "h")],
                    action: "editor::Something", source: .user, label: "用户"),
        ]
        let result = HintIndex(bindings: bindings, layoutCodes: ["KeyH"])
            .build(mode: .normal, modifiers: [], prefix: [], operatorKey: nil)
        XCTAssertEqual(result.caps["KeyH"]?.label, "用户")
        XCTAssertEqual(result.caps["KeyH"]?.count, 2)
    }
}

final class ModeInferenceTests: XCTestCase {
    func testInsertAndEscape() {
        var inference = ModeInference()
        XCTAssertEqual(inference.mode, .normal)
        inference.handle(key: "i", modifiers: [])
        XCTAssertEqual(inference.mode, .insert)
        inference.handle(key: "escape", modifiers: [])
        XCTAssertEqual(inference.mode, .normal)
    }

    func testOperatorRoundTrip() {
        var inference = ModeInference()
        inference.handle(key: "d", modifiers: [])
        XCTAssertEqual(inference.mode, .operatorPending)
        XCTAssertEqual(inference.operatorKey?.key, "d")
        inference.handle(key: "w", modifiers: [])
        XCTAssertEqual(inference.mode, .normal)
    }

    func testMetaKeysIgnored() {
        var inference = ModeInference()
        inference.handle(key: "s", modifiers: [.meta])
        XCTAssertEqual(inference.mode, .normal)
    }
}
