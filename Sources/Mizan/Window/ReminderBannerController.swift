import AppKit
import SwiftUI
import UserNotifications

@MainActor
final class ReminderBannerController {
    private let todoStore: TodoStore
    private let wellnessStore: WellnessStore

    private var panel: NSPanel?
    private var autoDismissTask: Task<Void, Never>?
    private var notificationPermissionRequested = false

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
        NSSound(named: soundName)?.play()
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

    private func showFloatingToast(_ banner: ActiveReminderBanner) {
        dismiss()

        let screen = NSScreen.main ?? NSScreen.screens.first
        let screenFrame = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let width: CGFloat = 344
        let height: CGFloat = 104
        let originX = round(screenFrame.maxX - width - 16)
        let originY = round(screenFrame.maxY - height - 14)

        let toastPanel = NSPanel(
            contentRect: CGRect(x: originX, y: originY, width: width, height: height),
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

        let view = ReminderToastView(
            banner: banner,
            colorScheme: todoStore.resolvedColorScheme,
            onPrimaryAction: { [weak self] in
                self?.wellnessStore.handleReminderPrimaryAction(banner.kind)
                self?.dismiss()
            },
            onDismiss: { [weak self] in
                self?.dismiss()
            }
        )

        let hosting = FirstMouseHostingView(rootView: view)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        toastPanel.contentView = hosting
        toastPanel.alphaValue = 0
        toastPanel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            toastPanel.animator().alphaValue = 1
        }

        self.panel = toastPanel

        autoDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(12))
            self?.dismiss()
        }
    }

    func dismiss() {
        autoDismissTask?.cancel()
        autoDismissTask = nil
        guard let existing = panel else { return }
        panel = nil
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            existing.animator().alphaValue = 0
        }, completionHandler: {
            Task { @MainActor in
                existing.orderOut(nil)
            }
        })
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
