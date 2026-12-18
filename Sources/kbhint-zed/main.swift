import Foundation
import KBHintCore

let arguments = Array(CommandLine.arguments.dropFirst())

if arguments.contains("--help") || arguments.contains("-h") {
    print("""
    kbhint-zed — mode-aware keyboard hints for Zed

    Usage:
      kbhint-zed                 show the floating keyboard HUD
      kbhint-zed --dump          print parsed keymap statistics and exit
      kbhint-zed --dump --verbose
      kbhint-zed --version
    """)
    exit(0)
}

if arguments.contains("--version") {
    print("kbhint-zed 0.1.0")
    exit(0)
}

if arguments.contains("--selftest") {
    exit(MainActor.assumeIsolated { SelfTest.run() })
}

if arguments.contains("--dump") {
    do {
        guard let loader = KeymapLoader() else { throw KeymapLoaderError.missingData }
        let bundle = try loader.load()
        let layoutURL = (bundle.dataDirectory ?? URL(fileURLWithPath: "data"))
            .appendingPathComponent("layouts/ansi60.json")
        let layout = try KeyboardLayout.load(url: layoutURL)
        let index = HintIndex(bindings: bundle.bindings, layoutCodes: layout.codes)

        print("data: \(bundle.dataDirectory?.path ?? "?")")
        print("user keymap: \(bundle.userKeymapPath?.path ?? "-")")
        print("bindings: default=\(bundle.stats.zedDefault) vim=\(bundle.stats.zedVim) user=\(bundle.stats.user) hints=\(bundle.stats.hints)")
        print("layout: \(layout.id) rows=\(layout.rows.count) caps=\(layout.rows.reduce(0) { $0 + $1.count })")


        for mode in [VimMode.off, .normal, .insert, .visual, .replace, .operatorPending] {
            let result = index.build(mode: mode, modifiers: [], prefix: [], operatorKey: nil)
            let labels = result.caps.values
                .compactMap { cap -> String? in
                    guard let label = cap.label else { return nil }
                    return "\(cap.code)=\(label)"
                }
                .sorted()
                .prefix(6)
                .joined(separator: " ")
            print("\(mode.title): caps=\(result.caps.count) bindings=\(result.total) hidden=\(result.hidden) \(labels)")
        }

        if arguments.contains("--verbose") {
            for mode in [VimMode.normal, .insert, .visual] {
                let result = index.build(mode: mode, modifiers: [], prefix: [], operatorKey: nil)
                print("\n[\(mode.title)]")
                for (code, cap) in result.caps.sorted(by: { $0.key < $1.key }) {
                    guard let label = cap.label else { continue }
                    print("  \(code.padding(toLength: 12, withPad: " ", startingAt: 0)) \(label)")
                }
            }
        }
        exit(0)
    } catch {
        FileHandle.standardError.write(Data("kbhint-zed: \(error)\n".utf8))
        exit(1)
    }
}

MainActor.assumeIsolated {
    AppMain.run()
}
