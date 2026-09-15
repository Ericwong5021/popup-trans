import AppKit
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case api
    case actions
    case popup
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "通用"
        case .api: "API"
        case .actions: "功能"
        case .popup: "浮窗"
        case .about: "关于"
        }
    }

    var icon: String {
        switch self {
        case .general: "gearshape"
        case .api: "key.horizontal"
        case .actions: "square.grid.2x2"
        case .popup: "text.cursor"
        case .about: "info.circle"
        }
    }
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
                case .actions:
                    ActionSettingsView()
                case .popup:
                    PopupSettingsView()
                case .about:
                    AboutView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 820, height: 420)
        .background(Color(nsColor: .windowBackgroundColor))
        .tint(BrandStyle.accent)
        .onAppear {
            model.refreshSystemState()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.refreshSystemState()
        }
    }

    private var header: some View {
        HStack(spacing: 16) {
            HStack(spacing: 9) {
                ClikyMarkView(size: 32)
                VStack(alignment: .leading, spacing: 1) {
                    Text(AppBrand.name)
                        .font(.system(size: 14, weight: .semibold))
                    Text(AppBrand.tagline)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            AdaptiveGlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(SettingsTab.allCases) { tab in
                        Button {
                            selectedTab = tab
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 14, weight: .medium))
                                Text(tab.title)
                                    .font(.system(size: 11, weight: .medium))
                            }
                            .settingsTabForeground(isSelected: selectedTab == tab)
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .settingsTabBackground(isSelected: selectedTab == tab)
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .focusEffectDisabled()
                        .accessibilityLabel(tab.title)
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
}

private extension View {
    @ViewBuilder
    func settingsTabBackground(isSelected: Bool) -> some View {
        if #available(macOS 26.0, *) {
            if isSelected {
                glassEffect(
                    .regular.tint(BrandStyle.accent.opacity(0.18)).interactive(),
                    in: .rect(cornerRadius: 10)
                )
            } else {
                glassEffect(.clear.interactive(), in: .rect(cornerRadius: 10))
            }
        } else {
            background(
                isSelected ? BrandStyle.softAccent : Color.clear,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
        }
    }

    @ViewBuilder
    func settingsTabForeground(isSelected: Bool) -> some View {
        if #available(macOS 26.0, *) {
            foregroundStyle(isSelected ? Color.primary : Color.secondary)
        } else {
            foregroundStyle(isSelected ? BrandStyle.accent : Color.secondary)
        }
    }
}

struct GeneralSettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        SettingsPage(title: "通用", subtitle: "让 \(AppBrand.name) 常驻菜单栏，随时处理选中文字") {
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
                Toggle("登录时启动 \(AppBrand.name)", isOn: Binding(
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

            SettingsSection(title: "结果展示") {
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
        SettingsPage(title: "大模型", subtitle: "使用你自己的兼容 OpenAI API，配置保存在 \(AppBrand.configurationPath)") {
            SettingsSection(title: "连接") {
                SettingsField(label: "协议类型") {
                    HStack {
                        Text("OpenAI 兼容")
                        Spacer()
                        Image(systemName: "checkmark")
                            .foregroundStyle(BrandStyle.accent)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 28)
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
                    HStack(spacing: 6) {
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
                                .frame(width: 28, height: 28)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(showsKey ? "隐藏 API Key" : "显示 API Key")
                    }
                }
            }

            SettingsSection(title: "输出语言") {
                HStack(spacing: 12) {
                    Picker("默认翻译为", selection: $model.targetLanguage) {
                        ForEach(languages, id: \.self) { Text($0) }
                    }
                    Picker("原文已是目标语言时", selection: $model.alternateLanguage) {
                        ForEach(languages, id: \.self) { Text($0) }
                    }
                    Spacer(minLength: 8)

                    Group {
                        if model.connectionState == .idle {
                            if !model.configurationMessage.isEmpty {
                                Label(
                                    model.configurationMessage.hasPrefix("配置已保存") ? "配置已保存" : model.configurationMessage,
                                    systemImage: "checkmark.circle.fill"
                                )
                                .foregroundStyle(BrandStyle.accent)
                            }
                        } else {
                            ConnectionStatusView(state: model.connectionState)
                        }
                    }
                    .font(.system(size: 11))
                    .lineLimit(1)

                    Button("测试连接") {
                        model.testConnection()
                    }
                    .controlSize(.regular)
                    .fixedSize()
                    .disabled(model.connectionState == .testing)
                    Button("保存配置") {
                        model.saveAPIConfiguration()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .fixedSize()
                }
            }
        }
    }
}

struct PopupSettingsView: View {
    @EnvironmentObject private var model: AppModel
    private let previewText = "Select any sentence to translate"

    private var previewActionWidth: CGFloat {
        let widths = model.enabledActions.reduce(CGFloat.zero) { partial, action in
            partial + max(70, CGFloat(action.title.count * 13 + 38))
        }
        return min(620, widths + CGFloat(max(0, model.enabledActions.count - 1)) + 8)
    }

    var body: some View {
        SettingsPage(title: "浮窗", subtitle: "保持低打扰，同时保留键盘与右键菜单入口") {
            SettingsSection(title: "触发方式") {
                Toggle("选中文字后显示功能栏", isOn: $model.selectionPopupEnabled)
                    .toggleStyle(.checkbox)
                Text("功能栏出现后可选择翻译、解释、问答或自定义功能；按一下 Option 可直接翻译。")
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
                        Text("使用 \(AppBrand.name) 翻译")
                            .font(.system(size: 13, weight: .semibold))
                        Text("在外部应用中，选中文字后右键，选择“服务”中的翻译命令；本页预览可直接右键。")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            SettingsSection(title: "预览") {
                VStack(alignment: .leading, spacing: 9) {
                    PreviewSelectableText(text: previewText) { text in
                        model.translate(text: text, anchor: NSEvent.mouseLocation)
                    }
                    .frame(width: 220, height: 20, alignment: .leading)

                    SelectionActionView(actions: model.enabledActions) { action in
                        model.perform(
                            action: action,
                            text: previewText,
                            anchor: NSEvent.mouseLocation
                        )
                    }
                    .frame(width: previewActionWidth, height: 44, alignment: .leading)
                }
            }
        }
    }
}

private struct PreviewSelectableText: NSViewRepresentable {
    let text: String
    let onTranslate: (String) -> Void

    func makeNSView(context: Context) -> PreviewTextView {
        let view = PreviewTextView()
        view.isEditable = false
        view.isSelectable = true
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.font = .systemFont(ofSize: 13)
        view.string = text
        view.translateAction = onTranslate
        return view
    }

    func updateNSView(_ view: PreviewTextView, context: Context) {
        view.string = text
        view.translateAction = onTranslate
    }
}

private final class PreviewTextView: NSTextView {
    var translateAction: ((String) -> Void)?

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        let item = NSMenuItem(
            title: "使用 \(AppBrand.name) 翻译",
            action: #selector(translateSelectedText),
            keyEquivalent: ""
        )
        item.image = AppBrand.statusBarImage()
        item.target = self
        menu.insertItem(item, at: 0)
        menu.insertItem(.separator(), at: 1)
        return menu
    }

    @objc private func translateSelectedText() {
        let range = selectedRange()
        let selected: String
        if range.length > 0, let swiftRange = Range(range, in: string) {
            selected = String(string[swiftRange])
        } else {
            selected = string
        }
        translateAction?(selected)
    }
}

struct AboutView: View {
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 88, height: 88)
            Text(AppBrand.name)
                .font(.system(size: 24, weight: .semibold))
            Text("版本 0.1.0")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Text("开源、BYOK、原生 macOS 智能浮窗")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            Text("API Key 保存在 \(AppBrand.configurationPath)，请求只发送到你配置的服务。")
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .font(.system(size: 18, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            content
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 8) {
                content
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(BrandStyle.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .shadow(color: .black.opacity(0.07), radius: 3, y: 1)
        }
    }
}

struct SettingsField<Content: View>: View {
    let label: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(width: 62, alignment: .trailing)
            content
        }
        .frame(height: 28)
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
