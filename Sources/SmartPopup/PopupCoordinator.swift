import AppKit
import Combine
import SwiftUI

@MainActor
final class ResultPanelState: ObservableObject {
    @Published var source = ""
    @Published var result = ""
    @Published var error = ""
    @Published var question = ""
    @Published var isLoading = false
    @Published var fontSize = 15.0
    @Published var targetLanguage = "简体中文"
    @Published var action = SmartAction.builtIns[0]

    var actionDetail: String {
        switch action.kind {
        case .translate:
            return "译为 \(targetLanguage)"
        case .explain:
            return "快速理解选中内容"
        case .ask:
            return "基于选中内容回答"
        case .custom:
            return "自定义功能"
        }
    }
}

final class InteractivePanel: NSPanel {
    var onEscape: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }
}

@MainActor
final class PopupCoordinator: NSObject {
    private let state = ResultPanelState()
    private var actionPanel: InteractivePanel?
    private var questionPanel: InteractivePanel?
    private var compactPanel: InteractivePanel?
    private var resultPanel: InteractivePanel?
    private var actionDismissTask: Task<Void, Never>?
    private var lastAnchor: NSPoint?
    private var lastAction = SmartAction.builtIns[0]
    private var lastQuestion: String?

    var isActionVisible: Bool {
        actionPanel?.isVisible == true
    }

    func showAction(for text: String, at point: NSPoint) {
        hideAction()
        let actions = AppModel.shared.enabledActions
        guard !actions.isEmpty else { return }
        let size = actionPanelSize(for: actions)
        let panel = InteractivePanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        configureTransientPanel(panel, level: .popUpMenu)
        panel.contentView = NSHostingView(rootView: SelectionActionView(actions: actions) { [weak self] action in
            self?.hideAction()
            AppModel.shared.perform(action: action, text: text, anchor: point)
        })
        panel.setFrameOrigin(clampedOrigin(for: size, near: point, gap: 8))
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
        actionPanel = panel
        actionDismissTask = Task { @MainActor [weak self, weak panel] in
            try? await Task.sleep(nanoseconds: 5_000_000_000)
            guard !Task.isCancelled, let self, self.actionPanel === panel else { return }
            self.hideAction()
        }
    }

    func showQuestion(source: String, action: SmartAction, anchor: NSPoint?) {
        hideAction()
        hideQuestion()
        let point = anchor ?? NSEvent.mouseLocation
        lastAnchor = point
        lastAction = action
        lastQuestion = nil
        let size = NSSize(width: 380, height: 146)
        let panel = InteractivePanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        configureTransientPanel(panel, level: .popUpMenu)
        panel.onEscape = { [weak self] in self?.hideQuestion() }
        panel.contentView = NSHostingView(rootView: QuestionComposerView(
            action: action,
            cancel: { [weak self] in self?.hideQuestion() },
            submit: { [weak self] question in
                self?.hideQuestion()
                AppModel.shared.perform(
                    action: action,
                    text: source,
                    anchor: point,
                    question: question
                )
            }
        ))
        panel.setFrameOrigin(clampedOrigin(for: size, near: point, gap: 10))
        questionPanel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func hideAction() {
        actionDismissTask?.cancel()
        actionDismissTask = nil
        actionPanel?.orderOut(nil)
        actionPanel = nil
    }

    func hideTransientPanels() {
        hideAction()
        hideQuestion()
        hideCompact()
    }

    func dismissTransientPanels(at point: NSPoint) {
        if let actionPanel, actionPanel.isVisible, !actionPanel.frame.contains(point) {
            hideAction()
        }
        if let questionPanel, questionPanel.isVisible, !questionPanel.frame.contains(point) {
            hideQuestion()
        }
        if let compactPanel, compactPanel.isVisible, !compactPanel.frame.contains(point) {
            hideCompact()
        }
    }

    func showLoading(
        source: String,
        action: SmartAction,
        question: String?,
        anchor: NSPoint?
    ) {
        hideAction()
        hideQuestion()
        state.source = source
        state.result = ""
        state.error = ""
        state.question = question ?? ""
        state.isLoading = true
        state.fontSize = AppModel.shared.fontSize
        state.targetLanguage = AppModel.shared.targetLanguage
        state.action = action
        lastAction = action
        lastQuestion = question
        lastAnchor = anchor ?? NSEvent.mouseLocation
        if resultPanel?.isVisible != true {
            showCompactPanel(anchor: lastAnchor)
        }
    }

    func showResult(source: String, result: String, action: SmartAction) {
        state.source = source
        state.result = result
        state.error = ""
        state.isLoading = false
        state.action = action
        if resultPanel?.isVisible != true {
            showCompactPanel(anchor: lastAnchor)
        }
        resizeCompactPanel()
    }

    func showError(
        source: String,
        action: SmartAction,
        question: String? = nil,
        message: String,
        anchor: NSPoint?
    ) {
        state.source = source
        state.result = ""
        state.error = message
        state.question = question ?? ""
        state.isLoading = false
        state.fontSize = AppModel.shared.fontSize
        state.targetLanguage = AppModel.shared.targetLanguage
        state.action = action
        lastAction = action
        lastQuestion = question
        lastAnchor = anchor ?? NSEvent.mouseLocation
        if resultPanel?.isVisible != true {
            showCompactPanel(anchor: lastAnchor)
        }
        resizeCompactPanel()
    }

    private func showCompactPanel(anchor: NSPoint?) {
        lastAnchor = anchor ?? lastAnchor ?? NSEvent.mouseLocation
        if compactPanel == nil {
            let panel = InteractivePanel(
                contentRect: NSRect(origin: .zero, size: compactPanelSize),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            configureTransientPanel(panel, level: .popUpMenu)
            panel.becomesKeyOnlyIfNeeded = true
            panel.onEscape = { [weak self] in self?.hideCompact() }
            panel.contentView = NSHostingView(rootView: CompactResultView(
                state: state,
                close: { [weak self] in self?.hideCompact() },
                retry: { [weak self] in self?.retryLastAction() },
                expand: { [weak self] in self?.expandResult() }
            ))
            compactPanel = panel
        }

        resizeCompactPanel()
        guard let panel = compactPanel else { return }
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    private func hideQuestion() {
        questionPanel?.orderOut(nil)
        questionPanel = nil
    }

    private func hideCompact() {
        compactPanel?.orderOut(nil)
    }

    private func resizeCompactPanel() {
        guard let panel = compactPanel else { return }
        let size = compactPanelSize
        let origin = clampedOrigin(for: size, near: lastAnchor ?? NSEvent.mouseLocation, gap: 10)
        panel.setFrame(NSRect(origin: origin, size: size), display: true, animate: panel.isVisible)
    }

    private var compactPanelSize: NSSize {
        if state.isLoading {
            return NSSize(width: 360, height: 132)
        }
        if !state.error.isEmpty {
            return NSSize(width: 360, height: 190)
        }
        if state.result.count <= 90 {
            return NSSize(width: 360, height: 164)
        }
        if state.result.count <= 260 {
            return NSSize(width: 360, height: 202)
        }
        return NSSize(width: 360, height: 238)
    }

    private func retryLastAction() {
        AppModel.shared.perform(
            action: lastAction,
            text: state.source,
            anchor: lastAnchor,
            question: lastQuestion
        )
    }

    private func expandResult() {
        hideCompact()
        showResultPanel()
    }

    private func showResultPanel() {
        if resultPanel == nil {
            let panel = InteractivePanel(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 310),
                styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            panel.title = "smart-popup"
            panel.titleVisibility = .hidden
            panel.titlebarAppearsTransparent = true
            panel.level = .floating
            panel.isReleasedWhenClosed = false
            panel.minSize = NSSize(width: 380, height: 240)
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.onEscape = { panel.orderOut(nil) }
            panel.contentView = NSHostingView(rootView: SmartResultView(state: state) {
                panel.orderOut(nil)
            } retry: { [weak self] in
                self?.retryLastAction()
            })
            resultPanel = panel
        }

        guard let panel = resultPanel else { return }
        if !panel.isVisible {
            panel.setFrameOrigin(clampedOrigin(for: panel.frame.size, near: lastAnchor ?? NSEvent.mouseLocation, gap: 14))
        }
        panel.alphaValue = 0
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    private func actionPanelSize(for actions: [SmartAction]) -> NSSize {
        let buttonWidths = actions.reduce(CGFloat.zero) { partial, action in
            partial + max(70, CGFloat(action.title.count * 13 + 38))
        }
        let dividers = CGFloat(max(0, actions.count - 1))
        return NSSize(width: min(620, buttonWidths + dividers + 8), height: 44)
    }

    private func configureTransientPanel(_ panel: InteractivePanel, level: NSWindow.Level) {
        panel.level = level
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    }

    private func clampedOrigin(for size: NSSize, near point: NSPoint, gap: CGFloat) -> NSPoint {
        let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main
        let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        var x = point.x + gap
        var y = point.y - size.height - gap
        if y < visible.minY + 8 {
            y = point.y + gap
        }
        x = min(max(x, visible.minX + 8), visible.maxX - size.width - 8)
        y = min(max(y, visible.minY + 8), visible.maxY - size.height - 8)
        return NSPoint(x: x, y: y)
    }
}

struct SelectionActionView: View {
    let actions: [SmartAction]
    let action: (SmartAction) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                ForEach(Array(actions.enumerated()), id: \.element.id) { index, item in
                    SelectionActionButton(item: item) {
                        action(item)
                    }
                    if index < actions.count - 1 {
                        Divider()
                            .frame(height: 19)
                            .padding(.horizontal, 1)
                    }
                }
            }
            .padding(4)
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Color.primary.opacity(0.16), lineWidth: 0.7)
        }
        .shadow(color: .black.opacity(0.18), radius: 7, y: 2)
    }
}

private struct SelectionActionButton: View {
    let item: SmartAction
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: item.icon)
                    .font(.system(size: 12, weight: .medium))
                Text(item.title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(Color.primary.opacity(0.9))
            .padding(.horizontal, 10)
            .frame(minWidth: 62)
            .frame(height: 36)
            .background(
                isHovered ? Color.primary.opacity(0.09) : Color.clear,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(item.title)
    }
}

private struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.easeOut(duration: 0.09), value: configuration.isPressed)
    }
}

private struct QuestionComposerView: View {
    let action: SmartAction
    let cancel: () -> Void
    let submit: (String) -> Void
    @State private var question = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack(spacing: 8) {
                Image(systemName: action.icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(BrandStyle.accent)
                    .frame(width: 26, height: 26)
                    .background(BrandStyle.softAccent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text("围绕选中内容提问")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button(action: cancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("取消问答")
            }

            HStack(spacing: 8) {
                TextField("输入你想问的问题", text: $question)
                    .textFieldStyle(.plain)
                    .focused($isFocused)
                    .onSubmit(send)
                    .padding(.horizontal, 10)
                    .frame(height: 34)
                    .background(
                        Color(nsColor: .textBackgroundColor).opacity(0.9),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                Button("发送", action: send)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .disabled(question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(13)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.14), lineWidth: 0.7)
        }
        .shadow(color: .black.opacity(0.2), radius: 10, y: 3)
        .onAppear {
            DispatchQueue.main.async {
                isFocused = true
            }
        }
    }

    private func send() {
        let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        submit(trimmed)
    }
}

struct CompactResultView: View {
    @ObservedObject var state: ResultPanelState
    let close: () -> Void
    let retry: () -> Void
    let expand: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: state.action.icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(BrandStyle.accent)
                    .frame(width: 26, height: 26)
                    .background(BrandStyle.softAccent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                VStack(alignment: .leading, spacing: 1) {
                    Text(state.isLoading ? "正在执行\(state.action.title)" : state.action.title)
                        .font(.system(size: 12, weight: .semibold))
                    Text(state.actionDetail)
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 26, height: 26)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭结果")
            }
            .padding(.horizontal, 13)
            .padding(.top, 11)
            .padding(.bottom, 9)

            if state.isLoading {
                HStack(spacing: 9) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在处理选中的文字")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.top, 8)
            } else if !state.error.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Label("执行失败", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.orange)
                    Text(state.error)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                    Button("重试", action: retry)
                        .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.top, 5)
            } else {
                Text(state.result)
                    .font(.system(size: state.fontSize))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .lineLimit(7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.top, 4)

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(state.result, forType: .string)
                    } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)

                    Button(action: retry) {
                        Image(systemName: "arrow.clockwise")
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("重新执行")

                    Spacer()

                    Button(action: expand) {
                        Label("展开", systemImage: "arrow.up.left.and.arrow.down.right")
                    }
                    .buttonStyle(.bordered)
                }
                .font(.system(size: 11, weight: .medium))
                .controlSize(.small)
                .padding(.horizontal, 12)
                .padding(.bottom, 11)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        }
    }
}

struct SmartResultView: View {
    @ObservedObject var state: ResultPanelState
    let close: () -> Void
    let retry: () -> Void
    @State private var showsSource = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "wand.and.stars")
                    .foregroundStyle(BrandStyle.accent)
                Text("smart-popup")
                    .font(.system(size: 13, weight: .semibold))
                Text("· \(state.action.title)")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭")
            }
            .padding(.horizontal, 16)
            .padding(.top, 13)
            .padding(.bottom, 10)

            Divider()

            Group {
                if state.isLoading {
                    VStack(spacing: 12) {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在执行\(state.action.title)")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !state.error.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("执行失败", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.orange)
                        Text(state.error)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                        Button("重试", action: retry)
                            .controlSize(.large)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(18)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(state.result)
                                .font(.system(size: state.fontSize))
                                .lineSpacing(4)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            DisclosureGroup("查看上下文", isExpanded: $showsSource) {
                                VStack(alignment: .leading, spacing: 8) {
                                    if !state.question.isEmpty {
                                        Text(state.question)
                                            .font(.system(size: 12, weight: .medium))
                                    }
                                    Text(state.source)
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                        .textSelection(.enabled)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 6)
                            }
                            .font(.system(size: 11, weight: .medium))
                        }
                        .padding(18)
                    }
                }
            }

            if !state.isLoading && state.error.isEmpty && !state.result.isEmpty {
                Divider()
                HStack {
                    Text("结果由你配置的模型生成")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("重新执行", action: retry)
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(state.result, forType: .string)
                    } label: {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.regular)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }
}
