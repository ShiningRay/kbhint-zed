import Foundation

/// Locates the vendored keymap/hint/layout data both under `swift run` and
/// inside a packaged `.app`.
public enum DataFiles {
    public static func locate() -> URL? {
        var candidates: [URL] = []
        if let env = ProcessInfo.processInfo.environment["KBHINT_DATA"], !env.isEmpty {
            candidates.append(URL(fileURLWithPath: env))
        }
        if let resource = Bundle.main.resourceURL {
            candidates.append(resource.appendingPathComponent("data"))
        }
        let executable = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
        let execDir = executable.deletingLastPathComponent()
        candidates.append(execDir.deletingLastPathComponent().appendingPathComponent("Resources/data"))
        candidates.append(execDir.appendingPathComponent("data"))
        candidates.append(execDir.appendingPathComponent("../../../data").standardizedFileURL)
        candidates.append(execDir.appendingPathComponent("../../../../data").standardizedFileURL)
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("data"))
        candidates.append(
            FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/KBHintZed/data")
        )

        for candidate in candidates {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: candidate.path, isDirectory: &isDir), isDir.boolValue {
                return candidate.standardizedFileURL
            }
        }
        return nil
    }

    public static func userKeymapURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/zed/keymap.json")
    }

    public static func userConfigURL() -> URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/kbhint-zed/config.json")
    }
}
