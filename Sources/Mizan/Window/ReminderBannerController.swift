import AppKit
import QuartzCore
import SwiftUI
import UserNotifications

@MainActor
final class ReminderBannerController {
    private struct ActiveToast {
        let id: UUID
        let panel: NSPanel
        var dismissTask: Task<Void, Never>?
    }

    private let todoStore: TodoStore
    private let wellnessStore: WellnessStore

    private var activeToasts: [ActiveToast] = []
    private var lastSoundScheduledAt: Date = .distantPast
    private var notificationPermissionRequested = false

    private let maxVisibleToasts = 4
    private let toastWidth: CGFloat = 344
    private let toastHeight: CGFloat = 104
    private let toastSpacing: CGFloat = 8

    init(todoStore: TodoStore, wellnessStore: WellnessStore) {
        self.todoStore = todoStore
        self.wellnessStore = wellnessStore
        requestSystemNotificationPermissionIfBundled()
    }

    func trigger(_ banner: ActiveReminderBanner) {
        if wellnessStore.preferences.soundEnabled {
            playGentleSound(for: banner.kind)
        }

        sendMacOSNotificationIfBundled(banner)

        if wellnessStore.preferences.floatingBannerEnabled {
            showFloatingToast(banner)
        }
    }

    private func playGentleSound(for kind: ReminderKind) {
        let soundName: NSSound.Name
        switch kind {
        case .pomodoroFinished: soundName = NSSound.Name("Glass")
        case .drinkWater: soundName = NSSound.Name("Pop")
        case .standUp: soundName = NSSound.Name("Purr")
        case .prayerTime: soundName = NSSound.Name("Hero")
        }

        // Stagger simultaneous chimes slightly so stacked reminders remain pleasant and distinct
        let now = Date()
        let minGap: TimeInterval = 0.42
        let scheduledDate = max(now, lastSoundScheduledAt.addingTimeInterval(minGap))
        lastSoundScheduledAt = scheduledDate
        let delay = scheduledDate.timeIntervalSince(now)

        if delay <= 0.01 {
            NSSound(named: soundName)?.play()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                NSSound(named: soundName)?.play()
            }
        }
    }

    private var isBundledApp: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundleURL.pathExtension.lowercased() == "app"
    }

    private func requestSystemNotificationPermissionIfBundled() {
        guard isBundledApp, !notificationPermissionRequested else { return }
        notificationPermissionRequested = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    private func sendMacOSNotificationIfBundled(_ banner: ActiveReminderBanner) {
        guard isBundledApp else { return }
        let content = UNMutableNotificationContent()
        content.title = banner.title
        content.body = banner.message
        // Sound already played gently via NSSound if enabled, so avoid double sound
        let request = UNNotificationRequest(
            identifier: "mizan-reminder-\(banner.id.uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    private func toastFrame(forStackIndex index: Int) -> CGRect {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let screenFrame = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let originX = round(screenFrame.maxX - toastWidth - 16)
        let originY = round(screenFrame.maxY - toastHeight - 14 - CGFloat(index) * (toastHeight + toastSpacing))
        return CGRect(x: originX, y: originY, width: toastWidth, height: toastHeight)
    }

    private func showFloatingToast(_ banner: ActiveReminderBanner) {
        // Keep stack bounded so it never overflows the screen
        if activeToasts.count >= maxVisibleToasts, let oldest = activeToasts.first {
            dismiss(id: oldest.id)
        }

        let targetFrame = toastFrame(forStackIndex: activeToasts.count)
        let initialFrame = CGRect(
            x: targetFrame.origin.x + 18,
            y: targetFrame.origin.y,
            width: targetFrame.width,
            height: targetFrame.height
        )

        let toastPanel = NSPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        toastPanel.isFloatingPanel = true
        toastPanel.level = .floating
        toastPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        toastPanel.isOpaque = false
        toastPanel.backgroundColor = .clear
        toastPanel.hasShadow = false
        toastPanel.hidesOnDeactivate = false
        toastPanel.appearance = NSAppearance(named: todoStore.resolvedColorScheme == .dark ? .darkAqua : .aqua)

        let toastID = banner.id
        let view = ReminderToastView(
            banner: banner,
            colorScheme: todoStore.resolvedColorScheme,
            onPrimaryAction: { [weak self] in
                self?.wellnessStore.handleReminderPrimaryAction(banner)
                self?.dismiss(id: toastID)
            },
            onDismiss: { [weak self] in
                self?.dismiss(id: toastID)
            }
        )

        let hosting = FirstMouseHostingView(rootView: view)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        toastPanel.contentView = hosting
        toastPanel.alphaValue = 0
        toastPanel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.28
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            toastPanel.animator().alphaValue = 1
            toastPanel.animator().setFrame(targetFrame, display: true)
        }

        let durationSeconds = wellnessStore.preferences.floatingBannerDurationSeconds
        let dismissTask: Task<Void, Never>?
        if durationSeconds > 0 {
            dismissTask = Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(for: .seconds(durationSeconds))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                self?.dismiss(id: toastID)
            }
        } else {
            // Permanent mode: stays visible until user explicitly dismisses or clicks an action
            dismissTask = nil
        }

        activeToasts.append(ActiveToast(id: toastID, panel: toastPanel, dismissTask: dismissTask))
    }

    func dismiss(id: UUID) {
        guard let idx = activeToasts.firstIndex(where: { $0.id == id }) else { return }
        let removed = activeToasts.remove(at: idx)
        removed.dismissTask?.cancel()

        let existing = removed.panel
        let exitFrame = CGRect(
            x: existing.frame.origin.x + 14,
            y: existing.frame.origin.y,
            width: existing.frame.width,
            height: existing.frame.height
        )
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            existing.animator().alphaValue = 0
            existing.animator().setFrame(exitFrame, display: true)
        }, completionHandler: {
            Task { @MainActor in
                existing.orderOut(nil)
            }
        })

        relayoutToasts(animated: true)
    }

    func dismiss() {
        let allIDs = activeToasts.map(\.id)
        for id in allIDs {
            dismiss(id: id)
        }
    }

    private func relayoutToasts(animated: Bool) {
        for (index, toast) in activeToasts.enumerated() {
            let target = toastFrame(forStackIndex: index)
            if animated {
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.24
                    ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                    toast.panel.animator().setFrame(target, display: true)
                }
            } else {
                toast.panel.setFrame(target, display: true)
            }
        }
    }
}

private struct ReminderToastView: View {
    let banner: ActiveReminderBanner
    let colorScheme: ColorScheme
    let onPrimaryAction: () -> Void
    let onDismiss: () -> Void

    private var palette: AppPalette { AppPalette(colorScheme: colorScheme) }

    private var accentColor: Color {
        switch banner.kind {
        case .pomodoroFinished(_, let next):
            return next == .focus ? palette.accentFill : palette.success
        case .drinkWater:
            return Color(red: 0.14, green: 0.68, blue: 0.94)
        case .standUp:
            return palette.success
        case .prayerTime:
            return palette.star
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(accentColor.opacity(0.18))
                    .frame(width: 38, height: 38)
                Image(systemName: banner.iconName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(banner.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                            .frame(width: 18, height: 18)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }

                Text(banner.message)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)

                if let actionTitle = banner.primaryActionTitle {
                    HStack(spacing: 8) {
                        Button(action: onPrimaryAction) {
                            Text(actionTitle)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3.5)
                                .background(accentColor, in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Button("Nanti", action: onDismiss)
                            .buttonStyle(.plain)
                            .font(.system(size: 11))
                            .foregroundStyle(palette.textMuted)
                    }
                    .padding(.top, 2)
                }
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(palette.isDark ? 0.45 : 0.18), radius: 14, x: 0, y: 6)
        .padding(6)
        .preferredColorScheme(colorScheme)
    }
}
