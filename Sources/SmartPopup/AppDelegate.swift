import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController {
    init(model: AppModel) {
        let content = SettingsView().environmentObject(model)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 820, height: 420),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "smart-popup 设置"
        window.contentView = NSHostingView(rootView: content)
        window.contentMinSize = NSSize(width: 820, height: 420)
        window.contentMaxSize = NSSize(width: 820, height: 420)
        window.isReleasedWhenClosed = false
        window.center()
        window.standardWindowButton(.zoomButton)?.isHidden = true
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        nil
    }

    func present() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = AppModel.shared
    private let popupCoordinator = PopupCoordinator()
    private var settingsController: SettingsWindowController?
    private var selectionMonitor: SelectionMonitor?
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        model.presenter = popupCoordinator
        settingsController = SettingsWindowController(model: model)
        selectionMonitor = SelectionMonitor(model: model, presenter: popupCoordinator)
        selectionMonitor?.start()
        NSApp.servicesProvider = self
        NSUpdateDynamicServices()
        configureStatusItem()
        settingsController?.present()
        if !model.accessibilityGranted {
            model.requestAccessibilityAccess()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        let wasGranted = model.accessibilityGranted
        model.refreshSystemState()
        if !wasGranted, model.accessibilityGranted {
            selectionMonitor?.start()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func menuWillOpen(_ menu: NSMenu) {
        model.refreshSystemState()
        if let permissionItem = menu.item(withTag: 101) {
            permissionItem.title = model.accessibilityGranted ? "辅助功能已授权" : "辅助功能未授权"
            permissionItem.state = model.accessibilityGranted ? .on : .off
        }
    }

    @objc func showSettings() {
        model.refreshSystemState()
        settingsController?.present()
    }

    @objc func translateCurrentSelection() {
        selectionMonitor?.translateCurrentSelection()
    }

    @objc func explainCurrentSelection() {
        selectionMonitor?.performCurrentSelection(action: model.action(for: .explain))
    }

    @objc func askCurrentSelection() {
        selectionMonitor?.performCurrentSelection(action: model.action(for: .ask))
    }

    @objc func openAccessibilitySettings() {
        model.openAccessibilitySettings()
    }

    @objc func quitApplication() {
        NSApp.terminate(nil)
    }

    @objc func translateSelection(
        _ pasteboard: NSPasteboard,
        userData: String,
        error: AutoreleasingUnsafeMutablePointer<NSString?>
    ) {
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
            error.pointee = "没有可处理的文字" as NSString
            return
        }
        model.translate(text: text, anchor: NSEvent.mouseLocation)
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "wand.and.stars", accessibilityDescription: "smart-popup")
            button.image?.isTemplate = true
            button.toolTip = "smart-popup"
        }

        let menu = NSMenu()
        menu.delegate = self

        let translateItem = NSMenuItem(title: "翻译当前选中内容", action: #selector(translateCurrentSelection), keyEquivalent: "t")
        translateItem.keyEquivalentModifierMask = [.command, .option]
        translateItem.target = self
        menu.addItem(translateItem)

        let explainItem = NSMenuItem(title: "解释当前选中内容", action: #selector(explainCurrentSelection), keyEquivalent: "")
        explainItem.target = self
        menu.addItem(explainItem)

        let askItem = NSMenuItem(title: "就当前选中内容提问…", action: #selector(askCurrentSelection), keyEquivalent: "")
        askItem.target = self
        menu.addItem(askItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "设置…", action: #selector(showSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let permissionItem = NSMenuItem(title: "辅助功能未授权", action: #selector(openAccessibilitySettings), keyEquivalent: "")
        permissionItem.target = self
        permissionItem.tag = 101
        menu.addItem(permissionItem)

        menu.addItem(.separator())
        let quitItem = NSMenuItem(title: "退出 smart-popup", action: #selector(quitApplication), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
    }
}
