import AppKit
import SwiftUI

/// Custom NSHostingView that:
/// 1. Accepts first mouse click even when the panel is non-key (instant checkbox/button response after hover).
/// 2. Restricts hit-testing strictly to the visible notch rect so the panel can stay at a constant
///    centered frame (eliminating all top-left AppKit frame-resize glitches) while passing clicks
///    in transparent areas straight through to apps underneath.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    var activeHitSizeProvider: (() -> CGSize)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if let sizeProvider = activeHitSizeProvider {
            let localPoint = convert(point, from: superview)
            let activeSize = sizeProvider()
            // NSHostingView uses flipped coordinates (y = 0 at top)
            let topY: CGFloat = isFlipped ? 0.0 : (bounds.height - activeSize.height)
            let activeRect = CGRect(
                x: (bounds.width - activeSize.width) / 2.0,
                y: topY,
                width: activeSize.width,
                height: activeSize.height
            )
            guard activeRect.contains(localPoint) else {
                return nil
            }
        }
        return super.hitTest(point)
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

    private var hasUserClickedInside: Bool = false
    private var panel: NotchPanel?
    private var hoverOpenTask: Task<Void, Never>?
    private var hoverCloseTask: Task<Void, Never>?
    private var hideAfterCollapseTask: Task<Void, Never>?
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

    /// Current visible notch silhouette bounds used for transparent click pass-through.
    var activeVisibleSize: CGSize {
        if isExpanded {
            return CGSize(
                width: metrics.expandedWidth + 32,
                height: metrics.expandedHeight + 4
            )
        } else {
            return CGSize(
                width: metrics.collapsedWidth + 24,
                height: metrics.collapsedHeight + 4
            )
        }
    }

    func setupPanel() {
        // Always keep the panel at the constant centered expanded frame so expand/collapse
        // animations morph 100% symmetrically from top-center with zero AppKit resize jitter.
        let fixedFrame = metrics.panelFrame(expanded: true)
        let panel = NotchPanel(contentRect: fixedFrame)

        let rootView = NotchContainerView(store: store, wellnessStore: wellnessStore, controller: self)
        let hostingView = FirstMouseHostingView(rootView: rootView)
        hostingView.activeHitSizeProvider = { [weak self] in
            MainActor.assumeIsolated {
                self?.activeVisibleSize ?? .zero
            }
        }
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        panel.contentView = hostingView

        self.panel = panel
        applyVisibilityPreference()
        installMonitors()
    }

    func applyVisibilityPreference() {
        guard let panel else { return }
        panel.appearance = NSAppearance(named: store.resolvedColorScheme == .dark ? .darkAqua : .aqua)
        if store.preferences.isNotchEnabled {
            panel.orderFrontRegardless()
        } else {
            if isExpanded {
                collapse(force: true)
            } else {
                panel.orderOut(nil)
            }
        }
    }

    func refreshScreenMetrics() {
        let updated = NotchMetrics.detect()
        self.metrics = updated
        panel?.setFrame(updated.panelFrame(expanded: true), display: true)
    }

    // MARK: - Open / Close (Symmetrical Fluid Springs)

    func expand(
        interactive: Bool,
        focusQuickAdd: Bool = false,
        openSettings: Bool = false,
        section: PanelSection? = nil
    ) {
        hoverOpenTask?.cancel()
        hoverCloseTask?.cancel()
        hideAfterCollapseTask?.cancel()

        if interactive {
            hasUserClickedInside = true
        }

        if let section {
            requestedSection = section
            requestedSectionToken += 1
        }

        // Only update screen frame if screen actually changed (never shifts mid-animation)
        let detected = NotchMetrics.detect()
        if detected != metrics {
            metrics = detected
            panel?.setFrame(detected.panelFrame(expanded: true), display: false)
        }

        if let panel {
            panel.orderFrontRegardless()
            if interactive {
                NSApp.activate(ignoringOtherApps: true)
                panel.makeKeyAndOrderFront(nil)
            }
        }

        withAnimation(.spring(duration: 0.46, bounce: 0.16)) {
            isExpanded = true
        }

        if focusQuickAdd {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(160))
                self.focusQuickAddToken += 1
            }
        }

        if openSettings {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(80))
                self.openSettingsToken += 1
            }
        }
    }

    func collapse(force: Bool = false) {
        if isPinned && !force { return }

        hoverOpenTask?.cancel()
        hoverCloseTask?.cancel()
        hideAfterCollapseTask?.cancel()
        hasUserClickedInside = false

        withAnimation(.spring(duration: 0.34, bounce: 0.05)) {
            isExpanded = false
        }

        if !store.preferences.isNotchEnabled {
            hideAfterCollapseTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(380))
                guard let self, !self.isExpanded, !self.store.preferences.isNotchEnabled else { return }
                self.panel?.orderOut(nil)
            }
        }
    }

    func toggle(focusQuickAdd: Bool = false) {
        if isExpanded {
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
            if !isExpanded && store.preferences.hoverToOpen && store.preferences.isNotchEnabled {
                hoverOpenTask?.cancel()
                hoverOpenTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(160))
                    guard let self, self.isHovering, !self.isExpanded else { return }
                    self.expand(interactive: false)
                }
            }
        } else {
            hoverOpenTask?.cancel()
            if isExpanded && !isPinned && !hasUserClickedInside {
                hoverCloseTask?.cancel()
                hoverCloseTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(420))
                    guard let self, !self.isHovering, self.isExpanded, !self.isPinned, !self.hasUserClickedInside else { return }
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
                let clickedOwnWindow = NSApp.windows.contains { window in
                    guard window.isVisible else { return false }
                    if window === self.panel {
                        let vis = self.activeVisibleSize
                        let visibleRect = CGRect(
                            x: window.frame.midX - vis.width / 2.0,
                            y: window.frame.maxY - vis.height,
                            width: vis.width,
                            height: vis.height
                        )
                        return visibleRect.contains(mouseLoc)
                    }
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
