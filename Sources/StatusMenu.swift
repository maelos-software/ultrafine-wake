import AppKit
import ServiceManagement

/// The menu bar item with the state of the monitor and the preferences.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate, NSApplicationDelegate {
    private static let isHiddenKey = "hidesMenuBarIcon"

    private let restorer: Restorer
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let menu = NSMenu()

    init(_ restorer: Restorer) {
        self.restorer = restorer
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        item.menu = menu
        restorer.onChange = { [weak self] in self?.show() }
        show()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        show()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        show()
    }

    /// Opening the app is how the user gets a hidden icon back, also when it wasn't running. Only a start
    /// at login keeps the icon hidden.
    func applicationDidFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let reason = event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue
        if reason != keyAELaunchedAsLogInItem { setHidden(false) }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        setHidden(false)
        return false
    }

    private func show() {
        let overview = restorer.overview
        item.button?.image = MenuBarIcon.image(
            needsAttention: overview.needsAttention, description: "UltraFine Wake, \(overview.headline)"
        )
        item.isVisible = overview.showsIcon(isHidden: UserDefaults.standard.bool(forKey: Self.isHiddenKey))
        item.button?.appearsDisabled = overview.isSupported && overview.monitors == 0

        menu.removeAllItems()
        addText(overview.headline, weight: .semibold)
        if let attempt = overview.attemptText(now: Date()) { addText(attempt, color: .secondaryLabelColor) }
        menu.addItem(.separator())
        add("Fix Brightness Now", #selector(resend), isEnabled: overview.canResend)
        menu.addItem(.separator())
        add("Open at Login", #selector(toggleLoginItem), isChecked: SMAppService.mainApp.status == .enabled)
        menu.addItem(.separator())
        add("Show Log", #selector(showLog))
        // While something is wrong the icon stays, so hiding it would seem to do nothing.
        add("Hide Menu Bar Icon…", #selector(hideIcon), isEnabled: !overview.needsAttention)
        add("Quit", #selector(quit))
    }

    private func add(_ title: String, _ action: Selector, isChecked: Bool = false, isEnabled: Bool = true) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = isChecked ? .on : .off
        item.isEnabled = isEnabled
        menu.addItem(item)
    }

    /// Adds a line that can't be clicked. It is a view because macOS dims the text of a disabled item until
    /// it is hard to read.
    private func addText(_ text: String, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: NSFont.systemFontSize, weight: weight)
        label.textColor = color

        let line = NSStackView()
        line.addView(label, in: .leading)
        // Where macOS puts the titles of the other items.
        line.edgeInsets = NSEdgeInsets(top: 0, left: 28, bottom: 0, right: 16)
        line.frame.size = NSSize(width: line.fittingSize.width, height: 24)
        line.autoresizingMask = .width

        let item = NSMenuItem(title: text, action: nil, keyEquivalent: "")
        item.view = line
        menu.addItem(item)
    }

    @objc private func resend() {
        restorer.resend(because: "asked in the menu")
    }

    @objc private func toggleLoginItem() {
        Self.setLoginItem(SMAppService.mainApp.status != .enabled)
    }

    static func setLoginItem(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            log("could not turn Open at Login \(isOn ? "on" : "off"): \(error.localizedDescription)")
        }
        // The user turned the item off in System Settings, and only they can allow it again there.
        if isOn, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    @objc private func hideIcon() {
        let alert = NSAlert()
        alert.messageText = "Hide the menu bar icon?"
        alert.informativeText = "UltraFine Wake keeps running. To bring the icon back, open UltraFine Wake from "
            + "your Applications folder. It also comes back when the brightness can’t be set."
        alert.addButton(withTitle: "Hide Icon")
        alert.addButton(withTitle: "Cancel")
        NSApplication.shared.activate()
        if alert.runModal() == .alertFirstButtonReturn { setHidden(true) }
    }

    private func setHidden(_ isHidden: Bool) {
        UserDefaults.standard.set(isHidden, forKey: Self.isHiddenKey)
        show()
    }

    @objc private func showLog() {
        NSWorkspace.shared.open(logFile)
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }
}
