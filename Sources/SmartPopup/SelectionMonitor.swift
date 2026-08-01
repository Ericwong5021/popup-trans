import AppKit
import ApplicationServices

@MainActor
final class SelectionMonitor {
    private let model: AppModel
    private let presenter: PopupCoordinator
    private var mouseUpMonitor: Any?
    private var mouseDownMonitor: Any?
    private var keyMonitor: Any?
    private var modifierMonitor: Any?
    private var captureTask: Task<Void, Never>?
    private var lastSelection: (text: String, point: NSPoint, capturedAt: TimeInterval)?
    private var lastCopyTime = 0.0
    private var optionIsDown = false

    init(model: AppModel, presenter: PopupCoordinator) {
        self.model = model
        self.presenter = presenter
    }

    func start() {
        stop()
        mouseUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] _ in
            Task { @MainActor in
                self?.scheduleSelectionCapture()
            }
        }
        mouseDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.presenter.dismissTransientPanels(at: NSEvent.mouseLocation)
            }
        }
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            Task { @MainActor in
                self?.handleKeyEvent(event)
            }
        }
        modifierMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
            Task { @MainActor in
                self?.handleModifierEvent(event)
            }
        }
    }

    func stop() {
        if let mouseUpMonitor {
            NSEvent.removeMonitor(mouseUpMonitor)
        }
        if let mouseDownMonitor {
            NSEvent.removeMonitor(mouseDownMonitor)
        }
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        if let modifierMonitor {
            NSEvent.removeMonitor(modifierMonitor)
        }
        mouseUpMonitor = nil
        mouseDownMonitor = nil
        keyMonitor = nil
        modifierMonitor = nil
        captureTask?.cancel()
        captureTask = nil
        lastSelection = nil
        optionIsDown = false
    }

    func translateCurrentSelection() {
        performCurrentSelection(action: model.action(for: .translate))
    }

    func performCurrentSelection(action: SmartAction) {
        presenter.hideTransientPanels()
        if let text = selectedText(), !text.isEmpty {
            model.perform(action: action, text: text, anchor: NSEvent.mouseLocation)
            return
        }
        copySelectionAndPerform(action: action)
    }

    private func scheduleSelectionCapture() {
        guard model.selectionPopupEnabled, AXIsProcessTrusted() else { return }
        guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
        captureTask?.cancel()
        let point = NSEvent.mouseLocation
        let delay = UInt64(model.popupDelay * 1_000_000_000)
        captureTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self else { return }
            if let text = self.selectedText(), !text.isEmpty {
                self.lastSelection = (text, point, Date.timeIntervalSinceReferenceDate)
                self.presenter.showAction(for: text, at: point)
            } else {
                self.lastSelection = nil
                self.presenter.hideAction()
            }
        }
    }

    private func handleKeyEvent(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let character = event.charactersIgnoringModifiers?.lowercased()

        if event.keyCode == 53 {
            presenter.hideTransientPanels()
            return
        }

        if flags.contains(.command), flags.contains(.option), character == "t" {
            translateCurrentSelection()
            return
        }

        guard model.doubleCopyEnabled,
              flags.contains(.command),
              !flags.contains(.option),
              character == "c" else { return }

        let now = Date.timeIntervalSinceReferenceDate
        if now - lastCopyTime < 0.5 {
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 140_000_000)
                guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else { return }
                guard let self else { return }
                self.model.perform(
                    action: self.model.action(for: .translate),
                    text: text,
                    anchor: NSEvent.mouseLocation
                )
            }
            lastCopyTime = 0
        } else {
            lastCopyTime = now
        }
    }

    private func handleModifierEvent(_ event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let optionDown = flags.contains(.option)
        defer { optionIsDown = optionDown }

        guard optionDown,
              !optionIsDown,
              !flags.contains(.command),
              !flags.contains(.control),
              !flags.contains(.shift),
              presenter.isActionVisible,
              let selection = lastSelection,
              Date.timeIntervalSinceReferenceDate - selection.capturedAt < 5 else { return }

        presenter.hideAction()
        model.perform(
            action: model.action(for: .translate),
            text: selection.text,
            anchor: selection.point
        )
    }

    private func selectedText() -> String? {
        let system = AXUIElementCreateSystemWide()
        var focusedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedValue) == .success,
              let focusedValue,
              CFGetTypeID(focusedValue) == AXUIElementGetTypeID() else {
            return nil
        }

        let focused = unsafeDowncast(focusedValue, to: AXUIElement.self)
        var selectedValue: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focused, kAXSelectedTextAttribute as CFString, &selectedValue) == .success else {
            return nil
        }
        return selectedValue as? String
    }

    private func copySelectionAndPerform(action: SmartAction) {
        guard AXIsProcessTrusted() else {
            presenter.showError(
                source: "",
                action: action,
                message: "请先在设置中开启辅助功能权限",
                anchor: NSEvent.mouseLocation
            )
            return
        }
        let source = CGEventSource(stateID: .combinedSessionState)
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 8, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 160_000_000)
            guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else { return }
            self?.model.perform(action: action, text: text, anchor: NSEvent.mouseLocation)
        }
    }
}
