import SwiftUI

struct ActionSettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var editor: ActionEditorContext?
    @State private var pendingDelete: SmartAction?

    var body: some View {
        SettingsPage(
            title: "功能",
            subtitle: "控制浮窗里的动作，内置翻译、解释、问答，也能添加自己的提示词"
        ) {
            SettingsSection(title: "浮窗动作") {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.popupActions.enumerated()), id: \.element.id) { index, action in
                            ActionSettingsRow(
                                action: action,
                                isFirst: index == 0,
                                isLast: index == model.popupActions.count - 1,
                                isEnabled: Binding(
                                    get: { action.isEnabled },
                                    set: { model.setActionEnabled(action.id, enabled: $0) }
                                ),
                                moveUp: { model.moveAction(action.id, offset: -1) },
                                moveDown: { model.moveAction(action.id, offset: 1) },
                                edit: { editor = ActionEditorContext(action: action) },
                                delete: { pendingDelete = action }
                            )
                            if index < model.popupActions.count - 1 {
                                Divider()
                                    .padding(.leading, 42)
                            }
                        }
                    }
                }
                .frame(height: 205)

                Divider()

                HStack {
                    Text(model.actionConfigurationMessage.isEmpty ? "功能会按这里的顺序显示在浮窗中" : model.actionConfigurationMessage)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        editor = ActionEditorContext(action: nil)
                    } label: {
                        Label("添加自定义功能", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .disabled(model.popupActions.filter { $0.kind == .custom }.count >= 8)
                }
            }
        }
        .sheet(item: $editor) { context in
            CustomActionEditor(action: context.action) { title, icon, prompt in
                model.saveCustomAction(
                    id: context.action?.id,
                    title: title,
                    icon: icon,
                    prompt: prompt
                )
            }
        }
        .alert(item: $pendingDelete) { action in
            Alert(
                title: Text("删除「\(action.title)」？"),
                message: Text("这个自定义功能及其提示词会被移除。"),
                primaryButton: .destructive(Text("删除")) {
                    model.removeCustomAction(action.id)
                },
                secondaryButton: .cancel()
            )
        }
    }
}

private struct ActionEditorContext: Identifiable {
    let id = UUID()
    let action: SmartAction?
}

private struct ActionSettingsRow: View {
    let action: SmartAction
    let isFirst: Bool
    let isLast: Bool
    @Binding var isEnabled: Bool
    let moveUp: () -> Void
    let moveDown: () -> Void
    let edit: () -> Void
    let delete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: action.icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(action.isEnabled ? BrandStyle.accent : Color.secondary)
                .frame(width: 30, height: 30)
                .background(
                    action.isEnabled ? BrandStyle.softAccent : Color.primary.opacity(0.05),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(action.title)
                        .font(.system(size: 12, weight: .semibold))
                    if action.isBuiltIn {
                        Text("内置")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .frame(height: 17)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                }
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            HStack(spacing: 2) {
                Button(action: moveUp) {
                    Image(systemName: "chevron.up")
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .disabled(isFirst)
                .accessibilityLabel("上移\(action.title)")

                Button(action: moveDown) {
                    Image(systemName: "chevron.down")
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .disabled(isLast)
                .accessibilityLabel("下移\(action.title)")

                if !action.isBuiltIn {
                    Button(action: edit) {
                        Image(systemName: "pencil")
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("编辑\(action.title)")

                    Button(action: delete) {
                        Image(systemName: "trash")
                            .foregroundStyle(.red)
                            .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("删除\(action.title)")
                }
            }
            .foregroundStyle(.secondary)

            Toggle("", isOn: $isEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .accessibilityLabel(action.isEnabled ? "隐藏\(action.title)" : "显示\(action.title)")
        }
        .frame(height: 48)
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        switch action.kind {
        case .translate:
            return "自动识别语言并翻译"
        case .explain:
            return "解释概念、语义和上下文"
        case .ask:
            return "输入问题并结合选中内容回答"
        case .custom:
            return action.prompt
        }
    }
}

private struct CustomActionEditor: View {
    @Environment(\.dismiss) private var dismiss
    let action: SmartAction?
    let onSave: (String, String, String) -> Bool
    @State private var title: String
    @State private var icon: String
    @State private var prompt: String

    private let icons = [
        "sparkles",
        "pencil",
        "text.quote",
        "list.bullet",
        "checkmark.circle",
        "lightbulb",
        "doc.text",
        "wand.and.stars"
    ]

    init(action: SmartAction?, onSave: @escaping (String, String, String) -> Bool) {
        self.action = action
        self.onSave = onSave
        _title = State(initialValue: action?.title ?? "")
        _icon = State(initialValue: action?.icon ?? "sparkles")
        _prompt = State(initialValue: action?.prompt ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(action == nil ? "添加自定义功能" : "编辑自定义功能")
                        .font(.system(size: 18, weight: .semibold))
                    Text("选中文字会自动作为内容发送给模型")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(BrandStyle.accent)
                    .frame(width: 42, height: 42)
                    .background(BrandStyle.softAccent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            HStack(spacing: 12) {
                Text("名称")
                    .frame(width: 44, alignment: .trailing)
                    .foregroundStyle(.secondary)
                TextField("例如：润色", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: title) { _, value in
                        if value.count > 12 {
                            title = String(value.prefix(12))
                        }
                    }
                Picker("图标", selection: $icon) {
                    ForEach(icons, id: \.self) { name in
                        Label(iconTitle(name), systemImage: name)
                            .tag(name)
                    }
                }
                .frame(width: 132)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("提示词")
                    .font(.system(size: 12, weight: .semibold))
                TextEditor(text: $prompt)
                    .font(.system(size: 12))
                    .scrollContentBackground(.hidden)
                    .padding(7)
                    .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.primary.opacity(0.12), lineWidth: 1)
                    }
                    .frame(height: 105)
                    .onChange(of: prompt) { _, value in
                        if value.count > 4_000 {
                            prompt = String(value.prefix(4_000))
                        }
                    }
                Text("描述模型要对选中文字做什么，例如“将内容改写得更专业，保留原意”。")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }

            HStack {
                Text("\(prompt.count) / 4000")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("取消") {
                    dismiss()
                }
                Button("保存") {
                    if onSave(title, icon, prompt) {
                        dismiss()
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                )
            }
        }
        .padding(20)
        .frame(width: 500, height: 350)
    }

    private func iconTitle(_ name: String) -> String {
        switch name {
        case "sparkles": "智能"
        case "pencil": "改写"
        case "text.quote": "文本"
        case "list.bullet": "列表"
        case "checkmark.circle": "检查"
        case "lightbulb": "灵感"
        case "doc.text": "文档"
        default: "魔棒"
        }
    }
}
