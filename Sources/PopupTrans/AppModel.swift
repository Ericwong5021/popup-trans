import AppKit
import ApplicationServices
import Combine
import ServiceManagement

enum ConnectionState: Equatable {
    case idle
    case testing
    case success(String)
    case failure(String)
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var baseURL: String
    @Published var apiKey: String
    @Published var model: String
    @Published var targetLanguage: String
    @Published var alternateLanguage: String
    @Published var selectionPopupEnabled: Bool {
        didSet { defaults.set(selectionPopupEnabled, forKey: Keys.selectionPopupEnabled) }
    }
    @Published var doubleCopyEnabled: Bool {
        didSet { defaults.set(doubleCopyEnabled, forKey: Keys.doubleCopyEnabled) }
    }
    @Published var popupDelay: Double {
        didSet { defaults.set(popupDelay, forKey: Keys.popupDelay) }
    }
    @Published var fontSize: Double {
        didSet { defaults.set(fontSize, forKey: Keys.fontSize) }
    }
    @Published private(set) var accessibilityGranted = false
    @Published private(set) var launchAtLogin = false
    @Published private(set) var connectionState: ConnectionState = .idle
    @Published private(set) var configurationMessage = ""

    weak var presenter: PopupCoordinator?

    private let defaults = UserDefaults.standard
    private let client = TranslationClient()
    private let environmentAPIKey: String

    private init() {
        environmentAPIKey = ProcessInfo.processInfo.environment["POPUPTRANS_API_KEY"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        baseURL = defaults.string(forKey: Keys.baseURL) ?? "https://api.openai.com"
        apiKey = environmentAPIKey.isEmpty ? SettingsStore.readAPIKey() : environmentAPIKey
        model = defaults.string(forKey: Keys.model) ?? "gpt-4o-mini"
        targetLanguage = defaults.string(forKey: Keys.targetLanguage) ?? "简体中文"
        alternateLanguage = defaults.string(forKey: Keys.alternateLanguage) ?? "英语"
        selectionPopupEnabled = defaults.object(forKey: Keys.selectionPopupEnabled) as? Bool ?? true
        doubleCopyEnabled = defaults.object(forKey: Keys.doubleCopyEnabled) as? Bool ?? true
        popupDelay = defaults.object(forKey: Keys.popupDelay) as? Double ?? 0.3
        fontSize = defaults.object(forKey: Keys.fontSize) as? Double ?? 15
        refreshSystemState()
    }

    func refreshSystemState() {
        accessibilityGranted = AXIsProcessTrusted()
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func requestAccessibilityAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        accessibilityGranted = AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            launchAtLogin = SMAppService.mainApp.status == .enabled
            configurationMessage = enabled ? "已设为登录时启动" : "已关闭登录时启动"
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            configurationMessage = error.localizedDescription
        }
    }

    @discardableResult
    func saveAPIConfiguration() -> Bool {
        let trimmedURL = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        guard let components = URLComponents(string: trimmedURL),
              components.host != nil,
              components.scheme == "https" || components.scheme == "http" else {
            configurationMessage = "请输入有效的 HTTP 或 HTTPS API 地址"
            return false
        }
        guard !trimmedModel.isEmpty else {
            configurationMessage = "请输入模型 ID"
            return false
        }
        guard !trimmedKey.isEmpty else {
            configurationMessage = "请输入 API Key"
            return false
        }

        do {
            if trimmedKey != environmentAPIKey {
                try SettingsStore.saveAPIKey(trimmedKey)
            }
            baseURL = trimmedURL
            model = trimmedModel
            apiKey = trimmedKey
            defaults.set(baseURL, forKey: Keys.baseURL)
            defaults.set(model, forKey: Keys.model)
            defaults.set(targetLanguage, forKey: Keys.targetLanguage)
            defaults.set(alternateLanguage, forKey: Keys.alternateLanguage)
            configurationMessage = environmentAPIKey.isEmpty ? "配置已保存到 ~/.popup-trans/setting.json" : "配置已保存，本次 API Key 来自进程环境"
            connectionState = .idle
            return true
        } catch {
            configurationMessage = error.localizedDescription
            return false
        }
    }

    func testConnection() {
        guard saveAPIConfiguration() else { return }
        let configuration = currentConfiguration()
        connectionState = .testing
        Task {
            do {
                let result = try await client.translate("Open source tools respect user choice.", configuration: configuration)
                connectionState = .success(result)
            } catch {
                connectionState = .failure(error.localizedDescription)
            }
        }
    }

    func translate(text: String, anchor: NSPoint? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            presenter?.showError(source: trimmed, message: "请先在 API 设置中填写并保存 API Key", anchor: anchor)
            return
        }

        let limited = String(trimmed.prefix(20_000))
        let configuration = currentConfiguration()
        presenter?.showLoading(source: limited, anchor: anchor)
        Task {
            do {
                let result = try await client.translate(limited, configuration: configuration)
                presenter?.showResult(source: limited, result: result)
            } catch {
                presenter?.showError(source: limited, message: error.localizedDescription, anchor: anchor)
            }
        }
    }

    private func currentConfiguration() -> TranslationConfiguration {
        TranslationConfiguration(
            baseURL: baseURL,
            apiKey: apiKey,
            model: model,
            targetLanguage: targetLanguage,
            alternateLanguage: alternateLanguage
        )
    }
}

private enum Keys {
    static let baseURL = "api.baseURL"
    static let model = "api.model"
    static let targetLanguage = "translation.targetLanguage"
    static let alternateLanguage = "translation.alternateLanguage"
    static let selectionPopupEnabled = "behavior.selectionPopupEnabled"
    static let doubleCopyEnabled = "behavior.doubleCopyEnabled"
    static let popupDelay = "behavior.popupDelay"
    static let fontSize = "appearance.fontSize"
}
