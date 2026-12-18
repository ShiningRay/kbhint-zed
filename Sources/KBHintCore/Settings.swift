import Foundation

public struct Settings: Codable, Sendable {
    public var autoMode: Bool
    public var showOnlyMapped: Bool
    public var opacity: Double
    public var windowX: Double?
    public var windowY: Double?
    public var vimEnabled: Bool
    public var hideWhenZedInactive: Bool

    public init(
        autoMode: Bool = true,
        showOnlyMapped: Bool = false,
        opacity: Double = 0.97,
        windowX: Double? = nil,
        windowY: Double? = nil,
        vimEnabled: Bool = true,
        hideWhenZedInactive: Bool = false
    ) {
        self.autoMode = autoMode
        self.showOnlyMapped = showOnlyMapped
        self.opacity = opacity
        self.windowX = windowX
        self.windowY = windowY
        self.vimEnabled = vimEnabled
        self.hideWhenZedInactive = hideWhenZedInactive
    }

    public static func load() -> Settings {
        var settings = Settings(vimEnabled: zedVimEnabled())
        let url = DataFiles.userConfigURL()
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(Settings.self, from: data) else {
            return settings
        }
        settings = decoded
        return settings
    }

    public func save() {
        let url = DataFiles.userConfigURL()
        do {
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(self)
            try data.write(to: url, options: .atomic)
        } catch {
            // Config persistence is best effort; the HUD still works.
        }
    }

    /// Read `vim_mode` from Zed's settings so the HUD starts in the right layer.
    public static func zedVimEnabled() -> Bool {
        let url = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/zed/settings.json")
        guard let text = try? String(contentsOf: url, encoding: .utf8),
              let object = try? JSONC.parse(text) as? [String: Any] else {
            return true
        }
        return object["vim_mode"] as? Bool ?? false
    }
}
