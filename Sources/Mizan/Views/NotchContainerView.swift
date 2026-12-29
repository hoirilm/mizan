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
            ? .spring(response: 0.44, dampingFraction: 0.78)
            : .spring(response: 0.34, dampingFraction: 0.86)
    }

    private var earRadius: CGFloat {
        controller.isExpanded ? 14 : 10
    }

    private var bottomRadius: CGFloat {
        controller.isExpanded ? 24 : 15
    }

    private var hoverNudge: CGFloat {
        (!controller.isExpanded && controller.isHovering) ? 8 : 0
    }

    private var currentWidth: CGFloat {
        let body = controller.isExpanded
            ? controller.metrics.expandedWidth
            : (controller.metrics.collapsedWidth + hoverNudge)
        return body + earRadius * 2
    }

    private var currentHeight: CGFloat {
        controller.isExpanded
            ? controller.metrics.expandedHeight
            : (controller.metrics.collapsedHeight + (controller.isHovering && !controller.isExpanded ? 2 : 0))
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
                                insertion: .opacity.combined(with: .scale(scale: 0.94, anchor: .top)),
                                removal: .opacity.combined(with: .scale(scale: 0.96, anchor: .top))
                            )
                        )
                    } else {
                        collapsedPillContent
                            .padding(.horizontal, earRadius)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .transition(.opacity)
                    }
                }
                .clipShape(shape)
            }
            .frame(width: currentWidth, height: currentHeight, alignment: .top)
            .contentShape(shape)
            .animation(morphAnimation, value: controller.isExpanded)
            .animation(.spring(response: 0.30, dampingFraction: 0.75), value: controller.isHovering)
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
            // Dynamic Island interactive pill for non-notch displays
            ZStack(alignment: .bottom) {
                HStack(spacing: 8) {
                    // Left live ticker (priority: Pomodoro > Imminent Prayer > Rotating Mizan features)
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
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    // Right interactive quick-jump cluster for all 3 tabs
                    HStack(spacing: 4) {
                        // Tasks badge (jumps straight to Tugas)
                        Button {
                            controller.expand(interactive: true, section: .tasks)
                        } label: {
                            HStack(spacing: 3) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text("\(remaining)")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .contentTransition(.numericText())
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(
                                (remaining == 0 ? Color.googleGreen : Color.googleBlue).opacity(0.9),
                                in: Capsule()
                            )
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .help("Buka Tugas")

                        // Quick Focus / Pomodoro icon (toggles pause if running, or opens Fokus)
                        Button {
                            if wellnessStore.pomodoroIsRunning {
                                wellnessStore.pausePomodoro()
                            } else {
                                controller.expand(interactive: true, section: .focus)
                            }
                        } label: {
                            Image(systemName: wellnessStore.pomodoroIsRunning ? "pause.fill" : "timer")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(wellnessStore.pomodoroIsRunning ? .white : .white.opacity(0.75))
                                .frame(width: 22, height: 22)
                                .background(
                                    wellnessStore.pomodoroIsRunning ? pomoColor.opacity(0.9) : Color.white.opacity(0.11),
                                    in: Circle()
                                )
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help(wellnessStore.pomodoroIsRunning ? "Jeda Pomodoro" : "Buka Fokus & Pengingat")

                        // Quick Prayer icon (jumps straight to Sholat)
                        Button {
                            controller.expand(interactive: true, section: .prayer)
                        } label: {
                            Image(systemName: "moon.stars.fill")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(isPrayerImminent ? Color.googleStar : .white.opacity(0.75))
                                .frame(width: 22, height: 22)
                                .background(
                                    isPrayerImminent ? Color.googleStar.opacity(0.22) : Color.white.opacity(0.11),
                                    in: Circle()
                                )
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Buka Jadwal Sholat")
                    }
                }
                .padding(.horizontal, 11)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Subtle bottom progress bar when Pomodoro is active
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
                    .frame(height: 2.2)
                    .padding(.horizontal, 18)
                }
            }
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
