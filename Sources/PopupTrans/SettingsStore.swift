import Foundation

enum SettingsStore {
    private struct Settings: Codable {
        let apiKey: String
    }

    private static let directoryURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".popup-trans", isDirectory: true)
    private static let fileURL = directoryURL.appendingPathComponent("setting.json")

    static func readAPIKey() -> String {
        guard let data = try? Data(contentsOf: fileURL),
              let settings = try? JSONDecoder().decode(Settings.self, from: data) else {
            return ""
        }
        return settings.apiKey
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
