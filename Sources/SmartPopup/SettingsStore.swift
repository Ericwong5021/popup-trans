import Foundation

enum SettingsStore {
    private struct Settings: Codable {
        let apiKey: String
    }

    private static let directoryURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".cliky", isDirectory: true)
    private static let fileURL = directoryURL.appendingPathComponent("setting.json")
    private static let legacyFileURLs = [".clyko", ".smart-popup"].map {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent($0, isDirectory: true)
            .appendingPathComponent("setting.json")
    }

    static func readAPIKey() -> String {
        for candidate in [fileURL] + legacyFileURLs {
            if let data = try? Data(contentsOf: candidate),
               let settings = try? JSONDecoder().decode(Settings.self, from: data) {
                return settings.apiKey
            }
        }
        return ""
    }

    static func saveAPIKey(_ apiKey: String) throws {
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let data = try JSONEncoder().encode(Settings(apiKey: apiKey))
        try data.write(to: fileURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
    }
}
