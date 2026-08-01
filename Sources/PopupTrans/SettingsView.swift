import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case api
    case popup
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "通用"
        case .api: "API"
        case .popup: "弹出菜单"
        case .about: "关于"
        }
    }

    var icon: String {
        switch self {
        case .general: "gearshape"
        case .api: "key.horizontal"
        case .popup: "text.cursor"
        case .about: "info.circle"
        }
    }
}

enum BrandStyle {
    static let accent = Color(red: 0.08, green: 0.57, blue: 0.51)
    static let softAccent = Color(red: 0.90, green: 0.97, blue: 0.95)
    static let panel = Color(nsColor: .controlBackgroundColor)
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            Group {
                switch selectedTab {
                case .general:
                    GeneralSettingsView()
                case .api:
                    APISettingsView()
                case .popup:
                    PopupSettingsView()
                case .about:
                    AboutView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 720, height: 520)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(BrandStyle.accent)
        .onAppear {
            model.refreshSystemState()
        }
    }

    private var header: some View {
        HStack(spacing: 18) {
            HStack(spacing: 10) {
                Image(systemName: "character.book.closed.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(BrandStyle.accent)
                    .frame(width: 36, height: 36)
                    .background(BrandStyle.softAccent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text("popup-trans")
                        .font(.system(size: 15, weight: .semibold))
                    Text("选中即译")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 6) {
                ForEach(SettingsTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 16, weight: .medium))
                            Text(tab.title)
                                .font(.system(size: 11, weight: .medium))
                        }
                        .foregroundStyle(selectedTab == tab ? BrandStyle.accent : Color.secondary)
                        .frame(width: 68, height: 46)
                        .background(
                            selectedTab == tab ? BrandStyle.softAccent : Color.clear,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tab.title)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

struct GeneralSettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        SettingsPage(title: "通用", subtitle: "让 popup-trans 常驻菜单栏，随时处理选中文字") {
            SettingsSection(title: "系统权限") {
                HStack(spacing: 14) {
                    Image(systemName: model.accessibilityGranted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(model.accessibilityGranted ? BrandStyle.accent : Color.orange)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("辅助功能")
                            .font(.system(size: 13, weight: .semibold))
                        Text(model.accessibilityGranted ? "已允许读取当前选中的文字" : "需要授权后才能跨应用识别选中文字")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if model.accessibilityGranted {
                        StatusPill(text: "已授权", color: BrandStyle.accent)
                    } else {
                        Button("申请权限") {
                            model.requestAccessibilityAccess()
                        }
                        .controlSize(.large)
                        Button("打开系统设置") {
                            model.openAccessibilitySettings()
                        }
                        .controlSize(.large)
                    }
                }
            }

            SettingsSection(title: "启动") {
                Toggle("登录时启动 popup-trans", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                .toggleStyle(.checkbox)

                if !model.configurationMessage.isEmpty {
                    Text(model.configurationMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            SettingsSection(title: "翻译结果") {
                HStack {
                    Text("字体大小")
                    Slider(value: $model.fontSize, in: 12...20, step: 1)
                        .frame(width: 240)
                    Text("\(Int(model.fontSize))")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, alignment: .trailing)
                }
            }
        }
    }
}

struct APISettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showsKey = false

    private let languages = ["简体中文", "繁體中文", "英语", "日语", "韩语", "法语", "德语", "西班牙语"]

    var body: some View {
        SettingsPage(title: "大模型", subtitle: "使用你自己的兼容 OpenAI API，配置保存在 ~/.popup-trans/setting.json") {
            SettingsSection(title: "连接") {
                SettingsField(label: "协议类型") {
                    HStack {
                        Text("OpenAI 兼容")
                        Spacer()
                        Image(systemName: "checkmark")
                            .foregroundStyle(BrandStyle.accent)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }

                SettingsField(label: "模型 ID") {
                    TextField("gpt-4o-mini", text: $model.model)
                        .textFieldStyle(.roundedBorder)
                }

                SettingsField(label: "API 地址") {
                    TextField("https://api.openai.com", text: $model.baseURL)
                        .textFieldStyle(.roundedBorder)
                }

                SettingsField(label: "API Key") {
                    HStack(spacing: 8) {
                        Group {
                            if showsKey {
                                TextField("sk-…", text: $model.apiKey)
                            } else {
                                SecureField("sk-…", text: $model.apiKey)
                            }
                        }
                        .textFieldStyle(.roundedBorder)
                        Button {
                            showsKey.toggle()
                        } label: {
                            Image(systemName: showsKey ? "eye.slash" : "eye")
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(showsKey ? "隐藏 API Key" : "显示 API Key")
                    }
                }
            }

            SettingsSection(title: "语言") {
                HStack(spacing: 14) {
                    Picker("默认翻译为", selection: $model.targetLanguage) {
                        ForEach(languages, id: \.self) { Text($0) }
                    }
                    Picker("原文已是目标语言时", selection: $model.alternateLanguage) {
                        ForEach(languages, id: \.self) { Text($0) }
                    }
                }
            }

            HStack(spacing: 12) {
                ConnectionStatusView(state: model.connectionState)
                Spacer()
                Button("测试连接") {
                    model.testConnection()
                }
                .controlSize(.large)
                .disabled(model.connectionState == .testing)
                Button("保存配置") {
                    model.saveAPIConfiguration()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            if !model.configurationMessage.isEmpty {
                Text(model.configurationMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct PopupSettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        SettingsPage(title: "弹出菜单", subtitle: "保持低打扰，同时保留键盘与右键菜单入口") {
            SettingsSection(title: "触发方式") {
                Toggle("选中文字后显示「译」按钮", isOn: $model.selectionPopupEnabled)
                    .toggleStyle(.checkbox)
                Text("按钮出现后，按一下 Option 可直接翻译，无需移动鼠标。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Toggle("双击 ⌘C 后直接翻译", isOn: $model.doubleCopyEnabled)
                    .toggleStyle(.checkbox)

                HStack {
                    Text("弹出延迟")
                    Slider(value: $model.popupDelay, in: 0.15...1, step: 0.05)
                        .frame(width: 240)
                    Text(String(format: "%.2f 秒", model.popupDelay))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 58, alignment: .trailing)
                }
            }

            SettingsSection(title: "右键菜单") {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "cursorarrow.click.2")
                        .font(.system(size: 20))
                        .foregroundStyle(BrandStyle.accent)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("使用 popup-trans 翻译")
                            .font(.system(size: 13, weight: .semibold))
                        Text("在支持 macOS 服务的应用中，选中文字后右键，选择“服务”中的翻译命令。")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            SettingsSection(title: "预览") {
                HStack(spacing: 10) {
                    Text("Select any sentence to translate")
                        .font(.system(size: 13))
                        .textSelection(.enabled)
                    Spacer()
                    Text("译")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 32)
                        .background(BrandStyle.accent, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }
}

struct AboutView: View {
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "character.book.closed.fill")
                .font(.system(size: 42, weight: .semibold))
                .foregroundStyle(BrandStyle.accent)
                .frame(width: 84, height: 84)
                .background(BrandStyle.softAccent, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            Text("popup-trans")
                .font(.system(size: 24, weight: .semibold))
            Text("版本 0.1.0")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Text("开源、BYOK、原生 macOS 选中翻译")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            Text("API Key 保存在 ~/.popup-trans/setting.json，翻译请求只发送到你配置的服务。")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }
}

struct SettingsPage<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 20, weight: .semibold))
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                content
            }
            .padding(24)
        }
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 12) {
                content
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandStyle.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 3, y: 1)
        }
    }
}

struct SettingsField<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            content
        }
    }
}

struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(color.opacity(0.12), in: Capsule())
    }
}

struct ConnectionStatusView: View {
    let state: ConnectionState

    var body: some View {
        switch state {
        case .idle:
            EmptyView()
        case .testing:
            HStack(spacing: 6) {
                ProgressView()
                    .controlSize(.small)
                Text("正在测试")
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
        case .success(let preview):
            Label("连接成功：\(preview)", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11))
                .foregroundStyle(BrandStyle.accent)
                .lineLimit(1)
        case .failure(let message):
            Label(message, systemImage: "xmark.circle.fill")
                .font(.system(size: 11))
                .foregroundStyle(.red)
                .lineLimit(2)
        }
    }
}
