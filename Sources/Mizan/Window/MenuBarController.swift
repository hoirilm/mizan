import AppKit
import SwiftUI

@MainActor
final class MenuBarController: NSObject, NSPopoverDelegate {
    private let store: TodoStore
    private let wellnessStore: WellnessStore
    private let notchController: NotchController
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var popoverOpenSettingsToken: Int = 0
    private var lastAnchoredButtonMidX: CGFloat?
    private var lastButtonTitle: String?
    private var lastButtonFilled: Bool?
    private var lastButtonToolTip: String?
    private lazy var filledStatusIcon: NSImage = makeStatusBarIcon(filled: true)
    private lazy var emptyStatusIcon: NSImage = makeStatusBarIcon(filled: false)

    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var resignActiveObserver: NSObjectProtocol?
    private var activeSpaceObserver: NSObjectProtocol?

    init(store: TodoStore, wellnessStore: WellnessStore, notchController: NotchController) {
        self.store = store
        self.wellnessStore = wellnessStore
        self.notchController = notchController
        super.init()
        setupPopover()
        setupStatusItem()
        notchController.isPointInStatusItem = { [weak self] point in
            self?.isPointInStatusButton(point) ?? false
        }
        applyDockPolicy()
        applyPopoverAppearance()
        observeBadgeUpdates()
        observePreferenceUpdates()
        observeAppDeactivation()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        guard let button = item.button else { return }

        button.target = self
        button.action = #selector(handleStatusBarClick(_:))
        button.sendAction(on: [.leftMouseDown, .rightMouseDown])
        updateButtonAppearance()
    }

    private func isPointInStatusButton(_ screenPoint: NSPoint) -> Bool {
        guard let button = statusItem?.button, let buttonWindow = button.window else { return false }
        let rectInWindow = button.convert(button.bounds, to: nil)
        let rectOnScreen = buttonWindow.convertToScreen(rectInWindow).insetBy(dx: -2, dy: -2)
        return rectOnScreen.contains(screenPoint)
    }

    private func setupPopover() {
        let pop = NSPopover()
        pop.delegate = self
        pop.contentSize = NSSize(width: 392, height: 510)
        pop.behavior = .applicationDefined
        pop.animates = true
        popover = pop
        refreshPopoverContent(openSettings: false)
    }

    private func refreshPopoverContent(openSettings: Bool) {
        let view = TodoPanelContentView(
            store: store,
            wellnessStore: wellnessStore,
            isPinned: .constant(false),
            focusQuickAddToken: 0,
            openSettingsToken: openSettings ? popoverOpenSettingsToken : 0,
            showsNotchChrome: false,
            onClose: { [weak self] in
                self?.closePopover()
            }
        )
        popover?.contentViewController = NSHostingController(rootView: view)
        applyPopoverAppearance()
    }

    private func applyPopoverAppearance() {
        let desiredAppAppearance = store.preferences.theme.nsAppearance
        if NSApp.appearance?.name != desiredAppAppearance?.name {
            NSApp.appearance = desiredAppAppearance
        }

        let desiredPopoverName: NSAppearance.Name = store.resolvedColorScheme == .dark ? .darkAqua : .aqua
        if popover?.appearance?.name != desiredPopoverName {
            let resolvedAppearance = NSAppearance(named: desiredPopoverName)
            popover?.appearance = resolvedAppearance
            popover?.contentViewController?.view.window?.appearance = resolvedAppearance
        } else if let popWindow = popover?.contentViewController?.view.window,
                  popWindow.appearance?.name != desiredPopoverName {
            popWindow.appearance = NSAppearance(named: desiredPopoverName)
        }
    }

    /// Lightweight observer strictly for Menu Bar icon/text updates (task count & Pomodoro countdown).
    /// NEVER mutates NSApp.appearance, Dock policy, or Notch panel visibility on 1-second timer ticks!
    private func observeBadgeUpdates() {
        withObservationTracking {
            _ = store.totalIncompleteCount
            _ = store.preferences.showBadgeCountInMenuBar
            _ = wellnessStore.pomodoroIsRunning
            _ = wellnessStore.pomodoroRemainingSeconds
            _ = wellnessStore.pomodoroPhase
            _ = wellnessStore.preferences.showPomodoroInMenuBar
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.updateButtonAppearance()
                self.observeBadgeUpdates()
            }
        }
    }

    /// Separate observer for infrequent preference/theme changes.
    private func observePreferenceUpdates() {
        withObservationTracking {
            _ = store.preferences.displayMode
            _ = store.preferences.showNotchPill
            _ = store.preferences.showInDock
            _ = store.preferences.theme
            _ = store.systemIsDark
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.notchController.applyVisibilityPreference()
                self.applyDockPolicy()
                self.applyPopoverAppearance()
                self.observePreferenceUpdates()
            }
        }
    }

    private func observeAppDeactivation() {
        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.popover?.isShown == true, NSApp.modalWindow == nil else { return }
                if self.isPointInStatusButton(NSEvent.mouseLocation) { return }
                self.closePopover()
            }
        }

        activeSpaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.popover?.isShown == true else { return }
                self.closePopover()
            }
        }
    }

    private func startPopoverDismissMonitors() {
        stopPopoverDismissMonitors()

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.popover?.isShown == true, NSApp.modalWindow == nil else { return }
                let mouseLoc = NSEvent.mouseLocation
                if self.isPointInStatusButton(mouseLoc) { return }
                // Do not dismiss if clicking inside any of our own visible child popovers/menus
                let clickedOwnWindow = NSApp.windows.contains { window in
                    window.isVisible && window.frame.contains(mouseLoc)
                }
                if !clickedOwnWindow {
                    self.closePopover()
                }
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            let isEscape = event.keyCode == 53
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.popover?.isShown == true, NSApp.modalWindow == nil, isEscape else { return false }
                self.closePopover()
                return true
            }
            return handled ? nil : event
        }
    }

    private func stopPopoverDismissMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }

    func closePopover() {
        if popover?.isShown == true {
            popover?.performClose(nil)
        }
        lastAnchoredButtonMidX = nil
        stopPopoverDismissMonitors()
    }

    // MARK: - NSPopoverDelegate

    nonisolated func popoverDidShow(_ notification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.startPopoverDismissMonitors()
            self.realignPopoverToStatusButton()
        }
    }

    nonisolated func popoverDidClose(_ notification: Notification) {
        Task { @MainActor [weak self] in
            self?.lastAnchoredButtonMidX = nil
            self?.stopPopoverDismissMonitors()
        }
    }

    func applyDockPolicy() {
        let desired: NSApplication.ActivationPolicy = store.preferences.showInDock ? .regular : .accessory
        if NSApp.activationPolicy() != desired {
            NSApp.setActivationPolicy(desired)
        }
    }

    /// Renders a crisp 18x18 monochrome template icon matching Mizan's Monogram M + balance dot.
    private func makeStatusBarIcon(filled: Bool) -> NSImage {
        let canvasSize = NSSize(width: 18, height: 18)
        let image = NSImage(size: canvasSize, flipped: false) { rect in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            cg.setShouldAntialias(true)
            cg.setAllowsAntialiasing(true)

            let cx = rect.midX

            // Symmetrical rounded "M" with generous padding inside 18x18 canvas (zero clipping)
            let mPath = NSBezierPath()
            mPath.lineWidth = 1.75
            mPath.lineCapStyle = .round
            mPath.lineJoinStyle = .round
            mPath.move(to: CGPoint(x: cx - 5.2, y: 4.1))
            mPath.line(to: CGPoint(x: cx - 5.2, y: 12.1))
            mPath.line(to: CGPoint(x: cx, y: 6.9))
            mPath.line(to: CGPoint(x: cx + 5.2, y: 12.1))
            mPath.line(to: CGPoint(x: cx + 5.2, y: 4.1))
            NSColor.black.setStroke()
            mPath.stroke()

            // Balance dot floating cleanly in the upper valley of the M
            let dotRadius: CGFloat = filled ? 1.55 : 1.35
            let dotCenter = CGPoint(x: cx, y: 12.6)
            let dotRect = CGRect(
                x: dotCenter.x - dotRadius,
                y: dotCenter.y - dotRadius,
                width: dotRadius * 2,
                height: dotRadius * 2
            )
            let dotPath = NSBezierPath(ovalIn: dotRect)
            if filled {
                NSColor.black.setFill()
                dotPath.fill()
            } else {
                dotPath.lineWidth = 1.1
                NSColor.black.setStroke()
                dotPath.stroke()
            }

            return true
        }
        image.isTemplate = true
        return image
    }

    func updateButtonAppearance() {
        guard let button = statusItem?.button else { return }
        let count = store.totalIncompleteCount
        let filled = count > 0

        if lastButtonFilled != filled {
            button.image = filled ? filledStatusIcon : emptyStatusIcon
            button.imageScaling = .scaleNone
            button.imagePosition = .imageLeading
            lastButtonFilled = filled
        }

        var parts: [String] = []
        if store.preferences.showBadgeCountInMenuBar {
            parts.append("\(count)")
        }
        if wellnessStore.shouldShowPomodoroInMenuBar {
            parts.append(wellnessStore.pomodoroTimeFormatted)
        }

        let newTitle = parts.isEmpty ? "" : (" " + parts.joined(separator: " · "))
        let titleLengthChanged = (lastButtonTitle?.count != newTitle.count)
        if lastButtonTitle != newTitle {
            button.title = newTitle
            if !newTitle.isEmpty {
                button.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            }
            lastButtonTitle = newTitle
        }

        let nextPrayer = wellnessStore.nextPrayerInfo.entry
        let prayerStr = "\(nextPrayer.kind.name) \(PrayerTimeFormatter.hhmm(nextPrayer.time, city: wellnessStore.currentCity))"
        let newToolTip = count == 0
            ? "Mizan — Semua tugas selesai · Sholat berikutnya: \(prayerStr)"
            : "Mizan — \(count) tugas tersisa · Sholat berikutnya: \(prayerStr)"
        if lastButtonToolTip != newToolTip {
            button.toolTip = newToolTip
            lastButtonToolTip = newToolTip
        }

        if popover?.isShown == true && titleLengthChanged {
            realignPopoverToStatusButton()
        }
    }

    private func currentStatusButtonScreenMidX() -> CGFloat? {
        guard let button = statusItem?.button, let buttonWindow = button.window else { return nil }
        let rectInWindow = button.convert(button.bounds, to: nil)
        let rectOnScreen = buttonWindow.convertToScreen(rectInWindow)
        return rectOnScreen.midX
    }

    /// Directly centers the open NSPopover window under the status bar button's current screen
    /// midpoint whenever the task badge text appears, changes width, or disappears.
    private func realignPopoverToStatusButton() {
        Task { @MainActor [weak self] in
            for delayMs in [30, 120, 250] {
                try? await Task.sleep(for: .milliseconds(delayMs))
                guard let self,
                      let popover = self.popover,
                      popover.isShown,
                      let button = self.statusItem?.button,
                      let popoverWindow = popover.contentViewController?.view.window,
                      let newMidX = self.currentStatusButtonScreenMidX() else { return }

                popover.positioningRect = button.bounds

                let desiredOriginX = round(newMidX - popoverWindow.frame.width / 2.0)
                var clampedX = desiredOriginX
                if let screen = popoverWindow.screen ?? NSScreen.main {
                    let minX = screen.visibleFrame.minX + 8
                    let maxX = screen.visibleFrame.maxX - popoverWindow.frame.width - 8
                    clampedX = min(max(desiredOriginX, minX), maxX)
                }

                if abs(popoverWindow.frame.origin.x - clampedX) > 0.5 {
                    let nextOrigin = NSPoint(x: clampedX, y: popoverWindow.frame.origin.y)
                    popoverWindow.setFrameOrigin(nextOrigin)
                }
                self.lastAnchoredButtonMidX = newMidX
            }
        }
    }

    func openPrimaryInterface() {
        if store.preferences.isNotchEnabled {
            closePopover()
            notchController.expand(interactive: true)
        } else {
            if popover?.isShown != true {
                togglePopover()
            }
        }
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePrimaryInterface()
            return
        }

        if event.type == .rightMouseDown || event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            closePopover()
            showContextMenu()
        } else {
            togglePrimaryInterface()
        }
    }

    private func togglePrimaryInterface() {
        if store.preferences.isNotchEnabled {
            closePopover()
            notchController.toggle()
        } else {
            togglePopover()
        }
    }

    private func togglePopover(openSettings: Bool = false) {
        guard let button = statusItem?.button, let popover else { return }
        if popover.isShown && !openSettings {
            closePopover()
        } else {
            if openSettings {
                popoverOpenSettingsToken += 1
                refreshPopoverContent(openSettings: true)
            }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            lastAnchoredButtonMidX = currentStatusButtonScreenMidX()
            NSApp.activate(ignoringOtherApps: true)
            popover.contentViewController?.view.window?.makeKey()
            startPopoverDismissMonitors()
        }
    }

    private func showContextMenu() {
        guard let statusItem else { return }
        let menu = NSMenu()

        if store.preferences.isNotchEnabled {
            let toggleTitle = notchController.isExpanded ? "Tutup Notch Tasks" : "Buka Notch Tasks"
            let toggleItem = NSMenuItem(title: toggleTitle, action: #selector(menuToggleNotch), keyEquivalent: "")
            toggleItem.target = self
            menu.addItem(toggleItem)
        } else {
            let popTitle = popover?.isShown == true ? "Tutup Mizan" : "Buka Mizan"
            let popItem = NSMenuItem(title: popTitle, action: #selector(menuOpenPopover), keyEquivalent: "")
            popItem.target = self
            menu.addItem(popItem)
        }

        let quickAddItem = NSMenuItem(title: "Tambah Tugas Cepat", action: #selector(menuQuickAdd), keyEquivalent: "n")
        quickAddItem.target = self
        menu.addItem(quickAddItem)

        let pomoTitle = wellnessStore.pomodoroIsRunning
            ? "Jeda Pomodoro (\(wellnessStore.pomodoroTimeFormatted))"
            : "Mulai Pomodoro (\(wellnessStore.pomodoroTimeFormatted))"
        let pomoItem = NSMenuItem(title: pomoTitle, action: #selector(menuTogglePomodoro), keyEquivalent: "")
        pomoItem.target = self
        menu.addItem(pomoItem)

        let waterItem = NSMenuItem(title: "Catat +1 Gelas Air (\(wellnessStore.dailyLog.waterGlassesDrunk)/\(wellnessStore.preferences.waterDailyGoalGlasses))", action: #selector(menuLogWater), keyEquivalent: "")
        waterItem.target = self
        menu.addItem(waterItem)

        let standItem = NSMenuItem(title: "Catat Sudah Berdiri (\(wellnessStore.dailyLog.standBreaksTaken)×)", action: #selector(menuLogStand), keyEquivalent: "")
        standItem.target = self
        menu.addItem(standItem)

        let settingsItem = NSMenuItem(title: "Pengaturan...", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let modeNotchItem = NSMenuItem(title: "Mode: Notch + Menu Bar", action: #selector(menuSelectNotchMode), keyEquivalent: "")
        modeNotchItem.target = self
        modeNotchItem.state = store.preferences.displayMode == .notchAndMenuBar ? .on : .off
        menu.addItem(modeNotchItem)

        let modeMenuBarItem = NSMenuItem(title: "Mode: Menu Bar / Taskbar Saja", action: #selector(menuSelectMenuBarOnlyMode), keyEquivalent: "")
        modeMenuBarItem.target = self
        modeMenuBarItem.state = store.preferences.displayMode == .menuBarOnly ? .on : .off
        menu.addItem(modeMenuBarItem)

        let themeSubmenu = NSMenu()
        for theme in AppTheme.allCases {
            let item = NSMenuItem(title: theme.title, action: #selector(menuSelectTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = theme.rawValue
            item.state = store.preferences.theme == theme ? .on : .off
            themeSubmenu.addItem(item)
        }
        let themeRoot = NSMenuItem(title: "Tema", action: nil, keyEquivalent: "")
        themeRoot.submenu = themeSubmenu
        menu.addItem(themeRoot)

        menu.addItem(.separator())

        let wipeDataItem = NSMenuItem(title: "Hapus Semua Data Lokal...", action: #selector(menuWipeData), keyEquivalent: "")
        wipeDataItem.target = self
        menu.addItem(wipeDataItem)

        let uninstallItem = NSMenuItem(title: "Uninstall Mizan...", action: #selector(menuUninstall), keyEquivalent: "")
        uninstallItem.target = self
        menu.addItem(uninstallItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Keluar Mizan", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuToggleNotch() {
        notchController.toggle()
    }

    @objc private func menuQuickAdd() {
        if store.preferences.isNotchEnabled {
            notchController.expand(interactive: true, focusQuickAdd: true)
        } else {
            togglePopover()
        }
    }

    @objc private func menuOpenPopover() {
        if notchController.isExpanded { notchController.collapse(force: true) }
        togglePopover()
    }

    @objc private func menuOpenSettings() {
        if store.preferences.isNotchEnabled {
            notchController.expand(interactive: true, openSettings: true)
        } else {
            togglePopover(openSettings: true)
        }
    }

    @objc private func menuSelectNotchMode() {
        store.setDisplayMode(.notchAndMenuBar)
        notchController.applyVisibilityPreference()
    }

    @objc private func menuSelectMenuBarOnlyMode() {
        store.setDisplayMode(.menuBarOnly)
        notchController.applyVisibilityPreference()
    }

    @objc private func menuSelectTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let theme = AppTheme(rawValue: raw) else { return }
        store.setTheme(theme)
    }

    @objc private func menuTogglePomodoro() {
        wellnessStore.togglePomodoro()
    }

    @objc private func menuLogWater() {
        wellnessStore.logWaterGlass()
    }

    @objc private func menuLogStand() {
        wellnessStore.logStandUp()
    }

    @objc private func menuWipeData() {
        AppUninstaller.confirmAndWipeDataOnly(store: store, wellnessStore: wellnessStore)
    }

    @objc private func menuUninstall() {
        AppUninstaller.confirmAndUninstallApp(store: store, wellnessStore: wellnessStore)
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }
}
