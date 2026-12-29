import SwiftUI

private enum NotchTickerPage: Int, CaseIterable {
    case tasks = 0
    case prayer = 1
    case water = 2
    case stand = 3

    var targetSection: PanelSection {
        switch self {
        case .tasks: return .tasks
        case .prayer: return .prayer
        case .water, .stand: return .focus
        }
    }
}

struct NotchContainerView: View {
    @Bindable var store: TodoStore
    @Bindable var wellnessStore: WellnessStore
    @Bindable var controller: NotchController

    private var effectiveColorScheme: ColorScheme {
        store.resolvedColorScheme
    }

    private var palette: AppPalette {
        AppPalette(colorScheme: effectiveColorScheme)
    }

    private var morphAnimation: Animation {
        controller.isExpanded
            ? .spring(duration: 0.46, bounce: 0.16)
            : .spring(duration: 0.34, bounce: 0.05)
    }

    private var earRadius: CGFloat {
        controller.isExpanded ? 16 : 10
    }

    private var bottomRadius: CGFloat {
        controller.isExpanded ? 26 : 14
    }

    private var currentWidth: CGFloat {
        let body = controller.isExpanded
            ? controller.metrics.expandedWidth
            : controller.metrics.collapsedWidth
        return body + earRadius * 2
    }

    private var currentHeight: CGFloat {
        controller.isExpanded
            ? controller.metrics.expandedHeight
            : controller.metrics.collapsedHeight
    }

    /// Rotates every 6 seconds using WellnessStore's existing 1s heartbeat (zero extra timers!).
    private var activeTickerPage: NotchTickerPage {
        let seconds = Int(wellnessStore.now.timeIntervalSince1970)
        let idx = (seconds / 6) % NotchTickerPage.allCases.count
        return NotchTickerPage(rawValue: idx) ?? .tasks
    }

    /// Highlights prayer automatically when next prayer is within 15 minutes.
    private var isPrayerImminent: Bool {
        guard wellnessStore.preferences.prayerReminderEnabled else { return false }
        let secs = wellnessStore.nextPrayerInfo.entry.time.timeIntervalSince(wellnessStore.now)
        return secs > 0 && secs <= 15 * 60
    }

    private var pomoColor: Color {
        wellnessStore.pomodoroPhase == .focus ? Color.googleBlueLight : Color.googleGreen
    }

    var body: some View {
        let shape = NotchSilhouetteShape(topEarRadius: earRadius, bottomCornerRadius: bottomRadius)

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                // Collapsed pill stays pitch-black to blend into the top bezel/camera notch;
                // expanded surface adapts cleanly to Dark or Light theme.
                shape
                    .fill(
                        LinearGradient(
                            colors: controller.isExpanded
                                ? [palette.notchExpandedTop, palette.surface]
                                : [Color.black, Color.black],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        shape.stroke(
                            controller.isExpanded
                                ? palette.border
                                : collapsedBorderColor,
                            lineWidth: 1
                        )
                    )
                    .shadow(
                        color: Color.black.opacity(controller.isExpanded ? (palette.isDark ? 0.58 : 0.24) : 0.28),
                        radius: controller.isExpanded ? 20 : 7,
                        x: 0,
                        y: controller.isExpanded ? 11 : 2
                    )

                ZStack(alignment: .top) {
                    // Expanded content unfolds symmetrically from top-center with smooth opacity + soft scale
                    if controller.isExpanded {
                        TodoPanelContentView(
                            store: store,
                            wellnessStore: wellnessStore,
                            isPinned: $controller.isPinned,
                            focusQuickAddToken: controller.focusQuickAddToken,
                            openSettingsToken: controller.openSettingsToken,
                            requestedSection: controller.requestedSection,
                            requestedSectionToken: controller.requestedSectionToken,
                            showsNotchChrome: true,
                            onClose: { controller.collapse(force: true) }
                        )
                        .padding(.horizontal, earRadius)
                        .frame(
                            width: controller.metrics.expandedWidth + earRadius * 2,
                            height: controller.metrics.expandedHeight,
                            alignment: .top
                        )
                        .transition(
                            .asymmetric(
                                insertion: .opacity
                                    .combined(with: .scale(scale: 0.90, anchor: .top))
                                    .combined(with: .offset(y: -10)),
                                removal: .opacity
                                    .combined(with: .scale(scale: 0.92, anchor: .top))
                            )
                        )
                    }

                    // Collapsed live ticker glides out/in smoothly from top-center
                    if !controller.isExpanded {
                        collapsedPillContent
                            .padding(.horizontal, earRadius)
                            .frame(
                                width: controller.metrics.collapsedWidth + earRadius * 2,
                                height: controller.metrics.collapsedHeight,
                                alignment: .center
                            )
                            .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .top)))
                    }
                }
                .frame(width: currentWidth, height: currentHeight, alignment: .top)
                .clipShape(shape)
            }
            .frame(width: currentWidth, height: currentHeight, alignment: .top)
            .contentShape(shape)
            .animation(morphAnimation, value: controller.isExpanded)
            .animation(.easeInOut(duration: 0.22), value: store.preferences.theme)
            .onHover { hovering in
                controller.handleHoverChanged(hovering)
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color.clear)
        .preferredColorScheme(effectiveColorScheme)
    }

    private var collapsedBorderColor: Color {
        if wellnessStore.pomodoroIsRunning {
            return pomoColor.opacity(0.42)
        }
        if isPrayerImminent {
            return Color.googleStar.opacity(0.45)
        }
        return controller.isHovering ? Color.googleBlueLight.opacity(0.34) : Color.white.opacity(0.09)
    }

    // MARK: - Collapsed Interactive Notch Pill

    @ViewBuilder
    private var collapsedPillContent: some View {
        let remaining = store.totalIncompleteCount

        if controller.metrics.hasPhysicalNotch {
            // Hugs the physical MacBook camera notch with interactive left/right wings
            HStack(spacing: 0) {
                Button {
                    let target: PanelSection = wellnessStore.pomodoroIsRunning
                        ? .focus
                        : (isPrayerImminent ? .prayer : .tasks)
                    controller.expand(interactive: true, section: target)
                } label: {
                    HStack(spacing: 4) {
                        if wellnessStore.pomodoroIsRunning {
                            Image(systemName: wellnessStore.pomodoroPhase.iconName)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(pomoColor)
                        } else if isPrayerImminent {
                            Image(systemName: wellnessStore.nextPrayerInfo.entry.kind.iconName)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Color.googleStar)
                        } else {
                            Image(systemName: remaining == 0 ? "checkmark.circle.fill" : "checklist")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(remaining == 0 ? Color.googleGreen : Color.googleBlueLight)
                        }
                    }
                    .frame(width: 52, height: controller.metrics.collapsedHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()
                    .frame(width: controller.metrics.physicalNotchWidth)

                Button {
                    let target: PanelSection = wellnessStore.pomodoroIsRunning
                        ? .focus
                        : (isPrayerImminent ? .prayer : .tasks)
                    controller.expand(interactive: true, section: target)
                } label: {
                    HStack(spacing: 3) {
                        if wellnessStore.pomodoroIsRunning {
                            Text(wellnessStore.pomodoroTimeFormatted)
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(pomoColor.opacity(0.9), in: Capsule())
                                .contentTransition(.numericText())
                        } else if isPrayerImminent {
                            Text(PrayerTimeFormatter.hhmm(wellnessStore.nextPrayerInfo.entry.time, city: wellnessStore.currentCity))
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(Color.googleStar)
                        } else {
                            Text("\(remaining)")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(
                                    (remaining == 0 ? Color.googleGreen : Color.googleBlue).opacity(0.9),
                                    in: Capsule()
                                )
                                .contentTransition(.numericText())
                        }
                    }
                    .frame(width: 52, height: controller.metrics.collapsedHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            // Minimal, fixed-size Dynamic Island pill with live multi-feature ticker
            ZStack(alignment: .bottom) {
                Button {
                    let target: PanelSection
                    if wellnessStore.pomodoroIsRunning {
                        target = .focus
                    } else if isPrayerImminent {
                        target = .prayer
                    } else {
                        target = activeTickerPage.targetSection
                    }
                    controller.expand(interactive: true, section: target)
                } label: {
                    liveTickerContent
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                // Subtle bottom progress bar embedded inside the fixed 32pt height
                if wellnessStore.isPomodoroActive {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Rectangle().fill(Color.white.opacity(0.08))
                            Rectangle()
                                .fill(pomoColor)
                                .frame(width: max(0, geo.size.width * wellnessStore.pomodoroProgress))
                                .animation(.linear(duration: 0.4), value: wellnessStore.pomodoroProgress)
                        }
                    }
                    .frame(height: 2)
                    .padding(.horizontal, 18)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var liveTickerContent: some View {
        let remaining = store.totalIncompleteCount

        Group {
            if wellnessStore.pomodoroIsRunning {
                HStack(spacing: 6) {
                    Image(systemName: wellnessStore.pomodoroPhase.iconName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(pomoColor)
                    Text("\(wellnessStore.pomodoroPhase.title) · \(wellnessStore.pomodoroTimeFormatted)")
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.95))
                        .contentTransition(.numericText())
                        .lineLimit(1)
                }
                .id("ticker-pomo")
            } else if isPrayerImminent {
                let entry = wellnessStore.nextPrayerInfo.entry
                HStack(spacing: 6) {
                    Image(systemName: entry.kind.iconName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color.googleStar)
                    Text("\(entry.kind.name) \(PrayerTimeFormatter.hhmm(entry.time, city: wellnessStore.currentCity))")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                }
                .id("ticker-prayer-imminent")
            } else {
                switch activeTickerPage {
                case .tasks:
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(remaining == 0 ? Color.googleGreen : Color.googleBlueLight)
                        Text(store.nextDueTask?.title ?? "Semua selesai")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(remaining == 0 ? 0.78 : 0.94))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .id("ticker-tasks")

                case .prayer:
                    let entry = wellnessStore.nextPrayerInfo.entry
                    HStack(spacing: 6) {
                        Image(systemName: entry.kind.iconName)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Color.googleStar)
                        Text("\(entry.kind.name) \(PrayerTimeFormatter.hhmm(entry.time, city: wellnessStore.currentCity))")
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                    }
                    .id("ticker-prayer")

                case .water:
                    HStack(spacing: 6) {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Color(red: 0.22, green: 0.74, blue: 0.97))
                        Text("Air \(wellnessStore.dailyLog.waterGlassesDrunk)/\(wellnessStore.preferences.waterDailyGoalGlasses) gelas")
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.92))
                            .lineLimit(1)
                    }
                    .id("ticker-water")

                case .stand:
                    HStack(spacing: 6) {
                        Image(systemName: "figure.stand")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color.googleGreen)
                        if wellnessStore.preferences.standReminderEnabled {
                            Text("Berdiri dlm \(WellnessStore.shortCountdownText(seconds: wellnessStore.secondsUntilStand))")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                        } else {
                            Text("Berdiri \(wellnessStore.dailyLog.standBreaksTaken)× hari ini")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.82))
                                .lineLimit(1)
                        }
                    }
                    .id("ticker-stand")
                }
            }
        }
        .transition(
            .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity)
            )
        )
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: activeTickerPage)
        .animation(.easeInOut(duration: 0.25), value: wellnessStore.pomodoroIsRunning)
        .clipped()
    }
}
