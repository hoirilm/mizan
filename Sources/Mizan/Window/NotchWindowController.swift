import AppKit
import QuartzCore
import SwiftUI

/// Custom NSHostingView that accepts first mouse click even when the panel is non-key,
/// ensuring checkboxes and buttons respond immediately on the very first click after hover.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }
}

@MainActor
@Observable
final class NotchController {
    let store: TodoStore
    let wellnessStore: WellnessStore

    var metrics: NotchMetrics
    var isExpanded: Bool = false
    var isPinned: Bool = false
    var isHovering: Bool = false
    var focusQuickAddToken: Int = 0
    var openSettingsToken: Int = 0
    var requestedSection: PanelSection? = nil
    var requestedSectionToken: Int = 0
    /// Closure wired by MenuBarController so clicks on the Menu Bar status icon are handled
    /// exclusively as a clean 1-click open / 1-click close toggle without resignActive/globalClick interference.
    var isPointInStatusItem: ((NSPoint) -> Bool)?

    private var hasUserClickedInside: Bool = false
    private var suppressHoverUntil: Date = .distantPast
    private var isPanelAtExpandedFrame: Bool = false
    private var isPendingExpand: Bool = false
    private var expandGeneration: Int = 0

    private var panel: NotchPanel?
    private var hostingView: FirstMouseHostingView<NotchContainerView>?
    private var hoverOpenTask: Task<Void, Never>?
    private var hoverCloseTask: Task<Void, Never>?
    private var shrinkFrameWorkItem: DispatchWorkItem?
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var localMouseMonitor: Any?
    private var resignActiveObserver: NSObjectProtocol?
    private var activeSpaceObserver: NSObjectProtocol?

    init(store: TodoStore, wellnessStore: WellnessStore) {
        self.store = store
        self.wellnessStore = wellnessStore
        self.metrics = NotchMetrics.detect()
    }

    func setupPanel() {
        let collapsedFrame = metrics.panelFrame(expanded: false)
        let panel = NotchPanel(contentRect: collapsedFrame)
        isPanelAtExpandedFrame = false

        let rootView = NotchContainerView(store: store, wellnessStore: wellnessStore, controller: self)
        let hosting = FirstMouseHostingView(rootView: rootView)
        hosting.sizingOptions = []
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hosting

        self.hostingView = hosting
        self.panel = panel
        applyAppearance()
        applyVisibilityPreference()
        installMonitors()
    }

    func applyAppearance() {
        guard let panel else { return }
        let desiredName: NSAppearance.Name = store.resolvedColorScheme == .dark ? .darkAqua : .aqua
        if panel.appearance?.name != desiredName {
            panel.appearance = NSAppearance(named: desiredName)
        }
    }

    func applyVisibilityPreference() {
        guard let panel else { return }
        applyAppearance()
        if store.preferences.isNotchEnabled {
            if !panel.isVisible {
                panel.orderFrontRegardless()
            }
        } else {
            if isExpanded {
                collapse(force: true)
            } else if panel.isVisible {
                panel.orderOut(nil)
            }
        }
    }

    func refreshScreenMetrics() {
        let updated = NotchMetrics.detect()
        self.metrics = updated
        panel?.setFrame(updated.panelFrame(expanded: isPanelAtExpandedFrame), display: true)
    }

    // MARK: - Open / Close (Zero-Jump Symmetrical Top-Center Spring)

    func expand(
        interactive: Bool,
        focusQuickAdd: Bool = false,
        openSettings: Bool = false,
        section: PanelSection? = nil
    ) {
        hoverOpenTask?.cancel()
        hoverCloseTask?.cancel()
        shrinkFrameWorkItem?.cancel()
        shrinkFrameWorkItem = nil

        if interactive {
            hasUserClickedInside = true
        }

        if let section {
            requestedSection = section
            requestedSectionToken += 1
        }

        // If already expanded, just ensure key focus / requested tokens without re-animating
        if isExpanded {
            if interactive, let panel {
                panel.orderFrontRegardless()
                NSApp.activate(ignoringOtherApps: true)
                panel.makeKeyAndOrderFront(nil)
            }
            if focusQuickAdd { focusQuickAddToken += 1 }
            if openSettings { openSettingsToken += 1 }
            return
        }

        expandGeneration += 1
        let currentGen = expandGeneration
        isPendingExpand = true

        let detected = NotchMetrics.detect()
        if detected != metrics {
            metrics = detected
        }

        if let panel {
            if !isPanelAtExpandedFrame {
                // Phase 1: Silently resize the transparent panel to the centered expanded frame
                // WITHOUT implicit CoreAnimation while the pill is still collapsed at top-center.
                // Because both frames share the exact same midX & maxY, the pill stays at the
                // exact same screen pixel with zero jump!
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                panel.setFrame(metrics.panelFrame(expanded: true), display: true)
                hostingView?.layoutSubtreeIfNeeded()
                CATransaction.commit()
                isPanelAtExpandedFrame = true
            }

            panel.orderFrontRegardless()
            if interactive {
                NSApp.activate(ignoringOtherApps: true)
                panel.makeKeyAndOrderFront(nil)
            }
        }

        // Phase 2: On the next runloop tick (after AppKit commits the centered expanded frame),
        // run the pure symmetrical top-center SwiftUI spring!
        DispatchQueue.main.async { [weak self] in
            guard let self, self.expandGeneration == currentGen else { return }
            self.isPendingExpand = false
            withAnimation(.spring(duration: 0.42, bounce: 0.14)) {
                self.isExpanded = true
            }
            if focusQuickAdd {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
                    guard let self, self.expandGeneration == currentGen, self.isExpanded else { return }
                    self.focusQuickAddToken += 1
                }
            }
            if openSettings {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                    guard let self, self.expandGeneration == currentGen, self.isExpanded else { return }
                    self.openSettingsToken += 1
                }
            }
        }
    }

    func collapse(force: Bool = false) {
        if isPinned && !force { return }

        hoverOpenTask?.cancel()
        hoverCloseTask?.cancel()
        shrinkFrameWorkItem?.cancel()
        shrinkFrameWorkItem = nil
        hasUserClickedInside = false
        isPendingExpand = false
        expandGeneration += 1
        let collapseGen = expandGeneration

        if force {
            // Brief hover cooldown so closing via chevron/menu bar doesn't immediately re-open
            suppressHoverUntil = Date().addingTimeInterval(0.55)
        }

        if let panel {
            panel.makeFirstResponder(nil)
            if panel.isKeyWindow {
                panel.resignKey()
            }
        }

        if isExpanded {
            withAnimation(.spring(duration: 0.30, bounce: 0.04)) {
                isExpanded = false
            }
        }

        // After the collapse spring settles, shrink the panel back to the compact pill rect
        // so it NEVER overlaps the macOS Menu Bar or apps beneath it.
        let work = DispatchWorkItem { [weak self] in
            guard let self,
                  self.expandGeneration == collapseGen,
                  !self.isExpanded,
                  !self.isPendingExpand else { return }
            if let panel = self.panel, self.isPanelAtExpandedFrame {
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                panel.setFrame(self.metrics.panelFrame(expanded: false), display: true)
                self.hostingView?.layoutSubtreeIfNeeded()
                CATransaction.commit()
                self.isPanelAtExpandedFrame = false
            }
            if !self.store.preferences.isNotchEnabled {
                self.panel?.orderOut(nil)
            }
        }
        shrinkFrameWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34, execute: work)
    }

    func toggle(focusQuickAdd: Bool = false) {
        if isExpanded || isPendingExpand {
            collapse(force: true)
        } else {
            expand(interactive: true, focusQuickAdd: focusQuickAdd)
        }
    }

    func markUserInteracted() {
        hasUserClickedInside = true
        if let panel, !panel.isKeyWindow {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        }
    }

    // MARK: - Hover Handling

    func handleHoverChanged(_ hovering: Bool) {
        isHovering = hovering

        if hovering {
            hoverCloseTask?.cancel()
            guard Date() >= suppressHoverUntil else { return }
            if !isExpanded && !isPendingExpand && store.preferences.hoverToOpen && store.preferences.isNotchEnabled {
                hoverOpenTask?.cancel()
                hoverOpenTask = Task { @MainActor [weak self] in
                    do {
                        try await Task.sleep(for: .milliseconds(180))
                    } catch {
                        return
                    }
                    guard let self,
                          !Task.isCancelled,
                          self.isHovering,
                          !self.isExpanded,
                          !self.isPendingExpand,
                          Date() >= self.suppressHoverUntil else { return }
                    self.expand(interactive: false)
                }
            }
        } else {
            hoverOpenTask?.cancel()
            if isExpanded && !isPinned && !hasUserClickedInside {
                hoverCloseTask?.cancel()
                hoverCloseTask = Task { @MainActor [weak self] in
                    do {
                        try await Task.sleep(for: .milliseconds(420))
                    } catch {
                        return
                    }
                    guard let self,
                          !Task.isCancelled,
                          !self.isHovering,
                          self.isExpanded,
                          !self.isPinned,
                          !self.hasUserClickedInside else { return }
                    self.collapse()
                }
            }
        }
    }

    // MARK: - Event Monitors

    private func installMonitors() {
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isExpanded, !self.isPinned, NSApp.modalWindow == nil else { return }
                let mouseLoc = NSEvent.mouseLocation
                if self.isPointInStatusItem?(mouseLoc) == true {
                    return
                }
                let clickedOwnWindow = NSApp.windows.contains { window in
                    guard window.isVisible else { return false }
                    return window.frame.contains(mouseLoc)
                }
                if !clickedOwnWindow {
                    self.collapse()
                }
            }
        }

        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isExpanded, !self.isPinned, NSApp.modalWindow == nil else { return }
                if self.isPointInStatusItem?(NSEvent.mouseLocation) == true {
                    return
                }
                self.collapse()
            }
        }

        activeSpaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isExpanded, !self.isPinned else { return }
                self.collapse()
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            let _ = MainActor.assumeIsolated { () -> Bool in
                guard let self, let panel = self.panel else { return false }
                if event.window === panel && self.isExpanded {
                    self.markUserInteracted()
                    return true
                }
                return false
            }
            return event
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            let keyCode = event.keyCode
            let isCmdN = event.modifierFlags.contains(.command)
                && event.charactersIgnoringModifiers?.lowercased() == "n"
            let handled = MainActor.assumeIsolated { () -> Bool in
                guard let self, self.isExpanded else { return false }
                if keyCode == 53 { // Escape
                    self.collapse(force: true)
                    return true
                }
                if isCmdN {
                    self.focusQuickAddToken += 1
                    return true
                }
                return false
            }
            return handled ? nil : event
        }
    }

    func teardown() {
        hoverOpenTask?.cancel()
        hoverCloseTask?.cancel()
        shrinkFrameWorkItem?.cancel()
        shrinkFrameWorkItem = nil
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
        }
        if let resignActiveObserver {
            NotificationCenter.default.removeObserver(resignActiveObserver)
        }
        if let activeSpaceObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(activeSpaceObserver)
        }
    }
}

final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.isFloatingPanel = true
        self.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 3)
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = false
        self.hidesOnDeactivate = false
        self.isMovable = false
        self.isMovableByWindowBackground = false
        self.acceptsMouseMovedEvents = true
        self.titleVisibility = .hidden
        self.titlebarAppearsTransparent = true
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command),
           let mainMenu = NSApp.mainMenu,
           mainMenu.performKeyEquivalent(with: event) {
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}
