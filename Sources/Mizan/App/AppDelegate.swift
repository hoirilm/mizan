import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: TodoStore!
    private var wellnessStore: WellnessStore!
    private var reminderBannerController: ReminderBannerController!
    private var notchController: NotchController!
    private var menuBarController: MenuBarController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        store = TodoStore()
        wellnessStore = WellnessStore()
        reminderBannerController = ReminderBannerController(todoStore: store, wellnessStore: wellnessStore)
        wellnessStore.onTriggerReminder = { [weak self] banner in
            self?.reminderBannerController.trigger(banner)
        }

        NSApp.setActivationPolicy(store.preferences.showInDock ? .regular : .accessory)
        setupMainMenu()

        notchController = NotchController(store: store, wellnessStore: wellnessStore)
        notchController.setupPanel()
        menuBarController = MenuBarController(store: store, wellnessStore: wellnessStore, notchController: notchController)

        // When launched explicitly in Menu Bar Only mode, open the popover once so
        // the user immediately sees Todo has launched.
        if !store.preferences.isNotchEnabled {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(150))
                self?.menuBarController.openPrimaryInterface()
            }
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    /// Installs a standard macOS main menu with an Edit menu so native text shortcuts
    /// (Cmd+A, Cmd+C, Cmd+V, Cmd+X, Cmd+Z, Shift+Cmd+Z) work in every TextField.
    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu(title: "Mizan")
        appMenu.addItem(
            withTitle: "Keluar Mizan",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit Menu — powers standard macOS text editing shortcuts
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")

        let undoItem = NSMenuItem(title: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(undoItem)

        let redoItem = NSMenuItem(title: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        redoItem.keyEquivalentModifierMask = [.command, .shift]
        editMenu.addItem(redoItem)

        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Delete", action: #selector(NSText.delete(_:)), keyEquivalent: "")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        menuBarController.openPrimaryInterface()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        store.save()
        wellnessStore.save()
        wellnessStore.teardown()
        reminderBannerController.dismiss()
        notchController.teardown()
    }

    @objc private func screenParametersDidChange() {
        notchController.refreshScreenMetrics()
    }
}
