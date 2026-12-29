import SwiftUI

struct FocusWellnessView: View {
    @Bindable var todoStore: TodoStore
    @Bindable var wellnessStore: WellnessStore
    let palette: AppPalette

    private var phaseAccent: Color {
        switch wellnessStore.pomodoroPhase {
        case .focus: return palette.accentFill
        case .shortBreak: return palette.success
        }
    }

    private var waterAccent: Color {
        Color(red: 0.14, green: 0.68, blue: 0.94)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                pomodoroCard
                waterReminderCard
                standUpReminderCard
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Pomodoro Card

    private var pomodoroCard: some View {
        VStack(spacing: 12) {
            // When idle: show Fokus / Istirahat tabs.
            // When running or paused mid-session: hide phase switcher to prevent accidental reset.
            if wellnessStore.isPomodoroActive {
                HStack(spacing: 7) {
                    Circle()
                        .fill(phaseAccent)
                        .frame(width: 7, height: 7)
                        .opacity(wellnessStore.pomodoroIsRunning ? 1.0 : 0.45)

                    Image(systemName: wellnessStore.pomodoroPhase.iconName)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(phaseAccent)

                    Text(
                        wellnessStore.pomodoroIsRunning
                            ? (wellnessStore.pomodoroPhase == .focus ? "Sesi Fokus sedang berjalan" : "Waktu Istirahat berlangsung")
                            : "Dijeda · \(wellnessStore.pomodoroPhase.title)"
                    )
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)

                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(phaseAccent.opacity(0.12), in: Capsule())
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            } else {
                HStack(spacing: 4) {
                    ForEach(PomodoroPhase.allCases, id: \.self) { phase in
                        let selected = wellnessStore.pomodoroPhase == phase
                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                wellnessStore.selectPomodoroPhase(phase)
                            }
                        } label: {
                            Text(phase.title)
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? .white : palette.textSecondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 5.5)
                                .background(
                                    selected ? phaseAccent : palette.subtleFill,
                                    in: Capsule()
                                )
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.97)))
            }

            // Circular ring + countdown
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(palette.subtleFill, lineWidth: 6.5)

                    Circle()
                        .trim(from: 0, to: wellnessStore.pomodoroProgress)
                        .stroke(
                            phaseAccent,
                            style: StrokeStyle(lineWidth: 6.5, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.4), value: wellnessStore.pomodoroProgress)

                    VStack(spacing: 1) {
                        Text(wellnessStore.pomodoroTimeFormatted)
                            .font(.system(size: 23, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(palette.textPrimary)
                            .contentTransition(.numericText())

                        Text(wellnessStore.pomodoroPhase.title)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(palette.textMuted)
                    }
                }
                .frame(width: 108, height: 108)

                VStack(alignment: .leading, spacing: 8) {
                    // Primary controls
                    HStack(spacing: 7) {
                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                                wellnessStore.togglePomodoro()
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: wellnessStore.pomodoroIsRunning ? "pause.fill" : "play.fill")
                                    .font(.system(size: 11))
                                Text(
                                    wellnessStore.pomodoroIsRunning
                                        ? "Jeda"
                                        : (wellnessStore.isPomodoroActive ? "Lanjut" : "Mulai")
                                )
                                .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7.5)
                            .background(phaseAccent, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)

                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                wellnessStore.resetPomodoro()
                            }
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(palette.textSecondary)
                                .frame(width: 30, height: 30)
                                .background(palette.subtleFill, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Reset timer")

                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                wellnessStore.skipPomodoroPhase()
                            }
                        } label: {
                            Image(systemName: "forward.end.fill")
                                .font(.system(size: 10.5))
                                .foregroundStyle(palette.textSecondary)
                                .frame(width: 30, height: 30)
                                .background(palette.subtleFill, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Lewati sesi")
                    }

                    // Quick duration presets (only shown when idle so running session isn't disturbed)
                    if !wellnessStore.isPomodoroActive {
                        HStack(spacing: 5) {
                            presetChip("25/5", focus: 25, short: 5)
                            presetChip("50/10", focus: 50, short: 10)
                            presetChip("15/3", focus: 15, short: 3)
                        }
                        .transition(.opacity)
                    }

                    // Session counter
                    HStack(spacing: 6) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(palette.star)
                        Text("\(wellnessStore.dailyLog.completedPomodoros) sesi hari ini")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Optional linked task selector
            let incompleteTasks = todoStore.tasks.filter { !$0.isCompleted }
            if !incompleteTasks.isEmpty {
                Divider().overlay(palette.divider)

                Menu {
                    Button("Tidak ditautkan") {
                        wellnessStore.linkedTaskId = nil
                    }
                    Divider()
                    ForEach(incompleteTasks.prefix(12)) { task in
                        Button {
                            wellnessStore.linkedTaskId = task.id
                        } label: {
                            HStack {
                                Text(task.title)
                                if wellnessStore.linkedTaskId == task.id {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "target")
                            .font(.system(size: 11))
                            .foregroundStyle(phaseAccent)
                        Text(linkedTaskTitle(from: incompleteTasks))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(wellnessStore.linkedTaskId == nil ? palette.textMuted : palette.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9.5))
                            .foregroundStyle(palette.textMuted)
                    }
                    .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
            }
        }
        .padding(12)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }

    private func presetChip(_ label: String, focus: Int, short: Int) -> some View {
        let isActive = wellnessStore.preferences.pomodoroFocusMinutes == focus
            && wellnessStore.preferences.pomodoroShortBreakMinutes == short
        return Button {
            withAnimation(.easeOut(duration: 0.16)) {
                wellnessStore.applyPomodoroPreset(focus: focus, shortBreak: short)
            }
        } label: {
            Text(label)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(isActive ? phaseAccent : palette.textMuted)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    isActive ? phaseAccent.opacity(0.15) : palette.subtleFill,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private func linkedTaskTitle(from tasks: [TodoItem]) -> String {
        if let id = wellnessStore.linkedTaskId,
           let task = tasks.first(where: { $0.id == id }) {
            return task.title
        }
        return "Tautkan ke tugas (opsional)..."
    }

    // MARK: - Water Reminder Card

    private var waterReminderCard: some View {
        let drunk = wellnessStore.dailyLog.waterGlassesDrunk
        let goal = max(1, wellnessStore.preferences.waterDailyGoalGlasses)
        let progress = min(Double(drunk) / Double(goal), 1.0)

        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(waterAccent.opacity(0.16))
                        .frame(width: 32, height: 32)
                    Image(systemName: "drop.fill")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(waterAccent)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Minum Air")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    if wellnessStore.preferences.waterReminderEnabled {
                        Text("Pengingat dalam \(WellnessStore.shortCountdownText(seconds: wellnessStore.secondsUntilWater)) · tiap \(wellnessStore.preferences.waterIntervalMinutes)m")
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.textMuted)
                    } else {
                        Text("Pengingat nonaktif")
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.textMuted)
                    }
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { wellnessStore.preferences.waterReminderEnabled },
                    set: { enabled in
                        wellnessStore.updatePreferences { $0.waterReminderEnabled = enabled }
                        if enabled { wellnessStore.resetWaterTimer() }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(waterAccent)
            }

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(palette.subtleFill)
                    Capsule()
                        .fill(waterAccent)
                        .frame(width: max(0, geo.size.width * progress))
                        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: progress)
                }
            }
            .frame(height: 6)

            HStack(spacing: 8) {
                Text("\(drunk) / \(goal) gelas hari ini")
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundStyle(palette.textSecondary)

                Spacer()

                if drunk > 0 {
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            wellnessStore.decrementWaterGlass()
                        }
                    } label: {
                        Image(systemName: "minus")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 24, height: 24)
                            .background(palette.subtleFill, in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        wellnessStore.logWaterGlass()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold))
                        Text("1 Gelas")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(waterAccent, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }

    // MARK: - Stand-up Reminder Card

    private var standUpReminderCard: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(palette.success.opacity(0.16))
                        .frame(width: 32, height: 32)
                    Image(systemName: "figure.stand")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.success)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Pengingat Berdiri")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                    if wellnessStore.preferences.standReminderEnabled {
                        Text("Berdiri dalam \(WellnessStore.shortCountdownText(seconds: wellnessStore.secondsUntilStand)) · tiap \(wellnessStore.preferences.standIntervalMinutes)m")
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.textMuted)
                    } else {
                        Text("Pengingat nonaktif")
                            .font(.system(size: 10.5))
                            .foregroundStyle(palette.textMuted)
                    }
                }

                Spacer()

                Toggle("", isOn: Binding(
                    get: { wellnessStore.preferences.standReminderEnabled },
                    set: { enabled in
                        wellnessStore.updatePreferences { $0.standReminderEnabled = enabled }
                        if enabled { wellnessStore.resetStandTimer() }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(palette.success)
            }

            HStack {
                Text("\(wellnessStore.dailyLog.standBreaksTaken)× peregangan hari ini")
                    .font(.system(size: 11.5, weight: .medium, design: .rounded))
                    .foregroundStyle(palette.textSecondary)

                Spacer()

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        wellnessStore.logStandUp()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                        Text("Sudah Berdiri")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(palette.success, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }
}
