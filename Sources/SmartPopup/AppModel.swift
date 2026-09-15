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
    @Published var popupActions: [SmartAction] {
        didSet {
            if let data = try? JSONEncoder().encode(popupActions) {
                defaults.set(data, forKey: Keys.popupActions)
            }
        }
    }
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
    @Published private(set) var actionConfigurationMessage = ""

    weak var presenter: PopupCoordinator?

    var enabledActions: [SmartAction] {
        popupActions.filter(\.isEnabled)
    }

    private let defaults = UserDefaults.standard
    private let client = AIClient()
    private let environmentAPIKey: String

    private init() {
        Self.migrateLegacyDefaults(into: defaults)
        let environment = ProcessInfo.processInfo.environment
        environmentAPIKey = (environment[AppBrand.apiKeyEnvironmentName]
            ?? environment[AppBrand.legacyClykoAPIKeyEnvironmentName]
            ?? environment[AppBrand.legacySmartPopupAPIKeyEnvironmentName]
            ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        baseURL = defaults.string(forKey: Keys.baseURL) ?? "https://api.openai.com"
        apiKey = environmentAPIKey.isEmpty ? SettingsStore.readAPIKey() : environmentAPIKey
        model = defaults.string(forKey: Keys.model) ?? "gpt-4o-mini"
        targetLanguage = defaults.string(forKey: Keys.targetLanguage) ?? "简体中文"
        alternateLanguage = defaults.string(forKey: Keys.alternateLanguage) ?? "英语"
        popupActions = SmartAction.restored(from: defaults.data(forKey: Keys.popupActions))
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
            configurationMessage = environmentAPIKey.isEmpty ? "配置已保存到 \(AppBrand.configurationPath)" : "配置已保存，本次 API Key 来自进程环境"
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
        let action = action(for: .translate)
        connectionState = .testing
        Task {
            do {
                let result = try await client.run(
                    "Open source tools respect user choice.",
                    action: action,
                    configuration: configuration
                )
                connectionState = .success(result)
            } catch {
                connectionState = .failure(error.localizedDescription)
            }
        }
    }

    func action(for kind: SmartActionKind) -> SmartAction {
        popupActions.first(where: { $0.kind == kind })
            ?? SmartAction.builtIns.first(where: { $0.kind == kind })
            ?? SmartAction.builtIns[0]
    }

    func translate(text: String, anchor: NSPoint? = nil) {
        perform(action: action(for: .translate), text: text, anchor: anchor)
    }

    func perform(
        action: SmartAction,
        text: String,
        anchor: NSPoint? = nil,
        question: String? = nil
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let cleanedQuestion = question?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            presenter?.showError(
                source: trimmed,
                action: action,
                question: cleanedQuestion,
                message: "请先在 API 设置中填写并保存 API Key",
                anchor: anchor
            )
            return
        }

        if action.kind == .ask, cleanedQuestion?.isEmpty != false {
            presenter?.showQuestion(source: trimmed, action: action, anchor: anchor)
            return
        }

        let limited = String(trimmed.prefix(20_000))
        let configuration = currentConfiguration()
        presenter?.showLoading(source: limited, action: action, question: cleanedQuestion, anchor: anchor)
        Task {
            do {
                let result = try await client.run(
                    limited,
                    action: action,
                    question: cleanedQuestion,
                    configuration: configuration
                )
                presenter?.showResult(source: limited, result: result, action: action)
            } catch {
                presenter?.showError(
                    source: limited,
                    action: action,
                    question: cleanedQuestion,
                    message: error.localizedDescription,
                    anchor: anchor
                )
            }
        }
    }

    @discardableResult
    func saveCustomAction(
        id: String?,
        title: String,
        icon: String,
        prompt: String
    ) -> Bool {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedPrompt = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty else {
            actionConfigurationMessage = "请输入功能名称"
            return false
        }
        guard !cleanedPrompt.isEmpty else {
            actionConfigurationMessage = "请输入提示词"
            return false
        }

        if let id,
           let index = popupActions.firstIndex(where: { $0.id == id && $0.kind == .custom }) {
            popupActions[index].title = String(cleanedTitle.prefix(12))
            popupActions[index].icon = icon
            popupActions[index].prompt = String(cleanedPrompt.prefix(4_000))
            actionConfigurationMessage = "自定义功能已更新"
            return true
        }

        guard popupActions.filter({ $0.kind == .custom }).count < 8 else {
            actionConfigurationMessage = "最多添加 8 个自定义功能"
            return false
        }
        popupActions.append(SmartAction(
            id: "custom.\(UUID().uuidString.lowercased())",
            title: String(cleanedTitle.prefix(12)),
            icon: icon,
            prompt: String(cleanedPrompt.prefix(4_000)),
            isEnabled: true,
            kind: .custom
        ))
        actionConfigurationMessage = "自定义功能已添加"
        return true
    }

    func setActionEnabled(_ id: String, enabled: Bool) {
        guard let index = popupActions.firstIndex(where: { $0.id == id }) else { return }
        if !enabled, popupActions.filter(\.isEnabled).count == 1 {
            actionConfigurationMessage = "浮窗中至少保留一个功能"
            return
        }
        popupActions[index].isEnabled = enabled
        actionConfigurationMessage = enabled ? "功能已显示在浮窗" : "功能已从浮窗隐藏"
    }

    func moveAction(_ id: String, offset: Int) {
        guard let index = popupActions.firstIndex(where: { $0.id == id }) else { return }
        let target = index + offset
        guard popupActions.indices.contains(target) else { return }
        let action = popupActions.remove(at: index)
        popupActions.insert(action, at: target)
        actionConfigurationMessage = "功能顺序已更新"
    }

    func removeCustomAction(_ id: String) {
        guard let action = popupActions.first(where: { $0.id == id && $0.kind == .custom }) else { return }
        if action.isEnabled, popupActions.filter(\.isEnabled).count == 1 {
            actionConfigurationMessage = "浮窗中至少保留一个功能"
            return
        }
        popupActions.removeAll(where: { $0.id == id })
        actionConfigurationMessage = "自定义功能已删除"
    }

    private func currentConfiguration() -> AIConfiguration {
        AIConfiguration(
            baseURL: baseURL,
            apiKey: apiKey,
            model: model,
            targetLanguage: targetLanguage,
            alternateLanguage: alternateLanguage
        )
    }

    private static func migrateLegacyDefaults(into defaults: UserDefaults) {
        guard !defaults.bool(forKey: Keys.legacyMigrationCompleted) else { return }
        for suiteName in ["app.clyko.Clyko", "app.smartpopup.SmartPopup"] {
            guard let legacy = UserDefaults(suiteName: suiteName) else { continue }
            for key in Keys.migratedKeys where defaults.object(forKey: key) == nil {
                if let value = legacy.object(forKey: key) {
                    defaults.set(value, forKey: key)
                }
            }
        }
        defaults.set(true, forKey: Keys.legacyMigrationCompleted)
    }
}

private enum Keys {
    static let baseURL = "api.baseURL"
    static let model = "api.model"
    static let targetLanguage = "translation.targetLanguage"
    static let alternateLanguage = "translation.alternateLanguage"
    static let popupActions = "actions.items.v1"
    static let selectionPopupEnabled = "behavior.selectionPopupEnabled"
    static let doubleCopyEnabled = "behavior.doubleCopyEnabled"
    static let popupDelay = "behavior.popupDelay"
    static let fontSize = "appearance.fontSize"
    static let legacyMigrationCompleted = "migration.clykoAndSmartPopupDefaults.v2"
    static let migratedKeys = [
        baseURL,
        model,
        targetLanguage,
        alternateLanguage,
        popupActions,
        selectionPopupEnabled,
        doubleCopyEnabled,
        popupDelay,
        fontSize
    ]
}
