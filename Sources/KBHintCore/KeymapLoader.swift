import Foundation

public struct KeymapStats: Sendable {
    public var zedDefault: Int = 0
    public var zedVim: Int = 0
    public var user: Int = 0
    public var hints: Int = 0
}

public struct KeymapBundle: Sendable {
    public var bindings: [Binding]
    public var stats: KeymapStats
    public var dataDirectory: URL?
    public var userKeymapPath: URL?

    public init(bindings: [Binding], stats: KeymapStats, dataDirectory: URL?, userKeymapPath: URL?) {
        self.bindings = bindings
        self.stats = stats
        self.dataDirectory = dataDirectory
        self.userKeymapPath = userKeymapPath
    }
}

public enum KeymapLoaderError: Error, CustomStringConvertible {
    case missingData
    case parse(String)

    public var description: String {
        switch self {
        case .missingData: return "kbhint data directory not found (run from the repo or the installed app)"
        case .parse(let message): return message
        }
    }
}

public final class KeymapLoader {
    private let dataDirectory: URL

    public init?() {
        guard let directory = DataFiles.locate() else { return nil }
        self.dataDirectory = directory
    }

    public init(dataDirectory: URL) {
        self.dataDirectory = dataDirectory
    }

    public func load(userKeymap: URL? = DataFiles.userKeymapURL()) throws -> KeymapBundle {
        let hints = try HintCatalog.load(dataDirectory: dataDirectory)
        var stats = KeymapStats()
        stats.hints = hints.byMode.values.reduce(0) { $0 + $1.count }

        var bindings: [Binding] = []

        let vimURL = dataDirectory.appendingPathComponent("keymaps/zed-vim.json")
        if let parsed = try? parseKeymapFile(vimURL, source: .zedVim, hints: hints) {
            stats.zedVim = parsed.count
            bindings.append(contentsOf: parsed)
        }

        let defaultURL = dataDirectory.appendingPathComponent("keymaps/zed-default-macos.json")
        if let parsed = try? parseKeymapFile(defaultURL, source: .zedDefault, hints: hints) {
            stats.zedDefault = parsed.count
            bindings.append(contentsOf: parsed)
        }

        if let userKeymap, FileManager.default.fileExists(atPath: userKeymap.path) {
            if let parsed = try? parseKeymapFile(userKeymap, source: .user, hints: hints) {
                stats.user = parsed.count
                bindings.append(contentsOf: parsed)
            }
        }

        return KeymapBundle(
            bindings: bindings,
            stats: stats,
            dataDirectory: dataDirectory,
            userKeymapPath: userKeymap
        )
    }

    public func parseKeymapFile(
        _ url: URL,
        source: BindingSource,
        hints: HintCatalog
    ) throws -> [Binding] {
        let text = try String(contentsOf: url, encoding: .utf8)
        let object = try JSONC.parse(text)
        guard let sections = object as? [[String: Any]] else {
            throw KeymapLoaderError.parse("\(url.lastPathComponent): expected an array of keymap sections")
        }

        var result: [Binding] = []
        for (sectionIndex, section) in sections.enumerated() {
            let context = section["context"] as? String
            let info = ContextParser.parse(context)
            guard !info.modes.isEmpty else { continue }
            if source == .zedVim, !info.isVim { continue }
            if source == .zedDefault, info.isVim { continue }

            let rawBindings = section["bindings"] as? [String: Any] ?? [:]
            for (keyString, rawAction) in rawBindings {
                guard let action = Self.actionName(rawAction) else { continue }
                let vimStyle = info.isVim
                var sequence = KeySyntax.parseSequence(keyString, vimStyle: vimStyle)
                guard !sequence.isEmpty else { continue }

                var modes = info.modes
                var operatorPrefix: KeyToken?
                if let opKey = info.operatorKey {
                    operatorPrefix = opKey
                    sequence = [opKey] + sequence
                    modes = [.operatorPending]
                }

                let hintModes: Set<VimMode> = operatorPrefix != nil ? [.normal] : modes
                let entry = hints.hint(for: sequence, modes: hintModes)
                let leadingLabel = sequence.count > 1
                    ? hints.hint(for: [sequence[0]], modes: hintModes)?.label
                    : nil
                let binding = Binding(
                    id: "\(source.rawValue)#\(sectionIndex)#\(keyString)#\(action)",
                    modes: modes,
                    context: context ?? "",
                    sequence: sequence,
                    action: action,
                    source: source,
                    label: entry?.label,
                    leadingLabel: leadingLabel,
                    icon: entry?.icon,
                    detail: entry?.detail ?? nil,
                    operatorPrefix: operatorPrefix
                )
                result.append(binding)
            }
        }
        return result
    }

    private static func actionName(_ raw: Any) -> String? {
        if let string = raw as? String { return string }
        if let array = raw as? [Any], let first = array.first as? String { return first }
        return nil
    }
}
