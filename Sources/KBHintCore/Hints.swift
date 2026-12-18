import Foundation

public struct HintEntry: Sendable, Hashable {
    public var label: String
    public var icon: String?
    public var detail: String?
}

/// Curated sequence labels shipped with kbhint (Chinese labels + icon names).
public struct HintCatalog: Sendable {
    /// sequence id -> hint, per mode.
    public var byMode: [VimMode: [String: HintEntry]]

    public init(byMode: [VimMode: [String: HintEntry]] = [:]) {
        self.byMode = byMode
    }

    public func hint(for sequence: [KeyToken], modes: Set<VimMode>) -> HintEntry? {
        let id = sequence.map(\.id).joined(separator: " ")
        for mode in [VimMode.normal, .insert, .replace, .visual, .operatorPending] where modes.contains(mode) {
            if let entry = byMode[mode]?[id] { return entry }
        }
        return nil
    }

    public static func load(dataDirectory: URL) throws -> HintCatalog {
        let groups: [(VimMode, String)] = [
            (.normal, "vim-normal.json"),
            (.insert, "vim-insert.json"),
            (.visual, "vim-visual.json"),
        ]
        var byMode: [VimMode: [String: HintEntry]] = [:]
        for (mode, file) in groups {
            let url = dataDirectory.appendingPathComponent("hints").appendingPathComponent(file)
            guard let data = try? Data(contentsOf: url) else { continue }
            guard let rows = try JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { continue }
            var table: [String: HintEntry] = [:]
            for row in rows {
                guard let keys = row["keys"] as? [String], let label = row["label"] as? String else { continue }
                let tokens = keys.compactMap { KeySyntax.parseVimNotation($0) }
                guard tokens.count == keys.count, !tokens.isEmpty else { continue }
                let id = tokens.map(\.id).joined(separator: " ")
                table[id] = HintEntry(
                    label: label,
                    icon: row["icon"] as? String,
                    detail: row["description"] as? String
                )
            }
            byMode[mode] = table
            if mode == .insert {
                byMode[.replace] = table
            }
            if mode == .visual {
                byMode[.operatorPending] = table
            }
        }
        return HintCatalog(byMode: byMode)
    }
}
