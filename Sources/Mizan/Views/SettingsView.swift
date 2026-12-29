import AppKit
import SwiftUI

private enum SettingsCategory: String, CaseIterable, Identifiable {
    case appearance
    case reminders
    case data

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appearance: return "Tampilan"
        case .reminders: return "Pengingat"
        case .data: return "Data"
        }
    }

    var iconName: String {
        switch self {
        case .appearance: return "paintbrush"
        case .reminders: return "bell"
        case .data: return "internaldrive"
        }
    }
}

struct SettingsView: View {
    @Bindable var store: TodoStore
    @Bindable var wellnessStore: WellnessStore
    let palette: AppPalette
    var onBack: () -> Void

    @Namespace private var categoryNamespace
    @State private var category: SettingsCategory = .appearance
    @State private var lastAutoBannerSeconds: Int = 12

    var body: some View {
        VStack(spacing: 0) {
            // Compact header
            HStack(spacing: 8) {
                Button(action: onBack) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .bold))
                        Text("Kembali")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(palette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.accentFill.opacity(0.14), in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                Spacer()

                Text("Pengaturan")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)

                Spacer()

                Color.clear.frame(width: 68, height: 1)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            // 3 compact category pills so Settings never feels cluttered or endlessly scrolled
            HStack(spacing: 4) {
                ForEach(SettingsCategory.allCases) { item in
                    let selected = category == item
                    Button {
                        withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                            category = item
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: item.iconName)
                                .font(.system(size: 10.5, weight: .semibold))
                            Text(item.title)
                                .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                        }
                        .foregroundStyle(selected ? .white : palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            if selected {
                                Capsule()
                                    .fill(palette.accentFill)
                                    .matchedGeometryEffect(id: "settingsCategoryPill", in: categoryNamespace)
                            }
                        }
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(palette.subtleFill, in: Capsule())
            .padding(.horizontal, 14)
            .padding(.bottom, 10)

            Divider().overlay(palette.divider)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch category {
                    case .appearance:
                        appearanceContent
                    case .reminders:
                        remindersContent
                    case .data:
                        dataContent
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
        }
    }

    // MARK: - Tab 1: Tampilan

    private var appearanceContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            settingsSection(title: "Tema") {
                HStack(spacing: 6) {
                    ForEach(AppTheme.allCases) { theme in
                        let selected = store.preferences.theme == theme
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                store.setTheme(theme)
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: theme.iconName)
                                    .font(.system(size: 11.5))
                                Text(theme.title)
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                            }
                            .foregroundStyle(selected ? .white : palette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 7.5)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected ? palette.accentFill : palette.card)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(selected ? palette.accentFill : palette.border, lineWidth: 1)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            settingsSection(title: "Mode Akses") {
                HStack(spacing: 6) {
                    ForEach(DisplayMode.allCases) { mode in
                        let selected = store.preferences.displayMode == mode
                        let icon = mode == .notchAndMenuBar ? "macbook.gen2" : "menubar.rectangle"
                        Button {
                            withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                                store.setDisplayMode(mode)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: icon)
                                    .font(.system(size: 12.5))
                                Text(mode == .notchAndMenuBar ? "Notch + Bar" : "Menu Bar Saja")
                                    .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(selected ? .white : palette.textSecondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8.5)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected ? palette.accentFill : palette.card)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(selected ? palette.accentFill : palette.border, lineWidth: 1)
                            )
                            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            settingsSection(title: "Opsi Bar & Notch") {
                settingsCard {
                    if store.preferences.isNotchEnabled {
                        compactToggleRow(
                            icon: "cursorarrow.motionlines",
                            title: "Buka Notch saat Hover",
                            isOn: Binding(
                                get: { store.preferences.hoverToOpen },
                                set: { val in store.updatePreferences { $0.hoverToOpen = val } }
                            )
                        )
                        Divider().overlay(palette.divider).padding(.leading, 40)
                    }

                    compactToggleRow(
                        icon: "number.circle",
                        title: "Jumlah Tugas di Menu Bar",
                        isOn: Binding(
                            get: { store.preferences.showBadgeCountInMenuBar },
                            set: { val in store.updatePreferences { $0.showBadgeCountInMenuBar = val } }
                        )
                    )

                    Divider().overlay(palette.divider).padding(.leading, 40)

                    compactToggleRow(
                        icon: "timer",
                        title: "Timer Pomodoro di Menu Bar",
                        isOn: Binding(
                            get: { wellnessStore.preferences.showPomodoroInMenuBar },
                            set: { val in wellnessStore.updatePreferences { $0.showPomodoroInMenuBar = val } }
                        )
                    )

                    Divider().overlay(palette.divider).padding(.leading, 40)

                    compactToggleRow(
                        icon: "dock.rectangle",
                        title: "Tampilkan Ikon di Dock",
                        isOn: Binding(
                            get: { store.preferences.showInDock },
                            set: { val in store.updatePreferences { $0.showInDock = val } }
                        )
                    )
                }
            }
        }
    }

    // MARK: - Tab 2: Pengingat

    private var remindersContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            settingsSection(title: "Notifikasi") {
                settingsCard {
                    compactToggleRow(
                        icon: "speaker.wave.2.fill",
                        title: "Suara Pengingat",
                        isOn: Binding(
                            get: { wellnessStore.preferences.soundEnabled },
                            set: { val in wellnessStore.updatePreferences { $0.soundEnabled = val } }
                        )
                    )

                    Divider().overlay(palette.divider).padding(.leading, 40)

                    compactToggleRow(
                        icon: "bell.badge.fill",
                        title: "Popup Banner Layar",
                        isOn: Binding(
                            get: { wellnessStore.preferences.floatingBannerEnabled },
                            set: { val in wellnessStore.updatePreferences { $0.floatingBannerEnabled = val } }
                        )
                    )

                    if wellnessStore.preferences.floatingBannerEnabled {
                        Divider().overlay(palette.divider).padding(.leading, 40)

                        let isPermanent = wellnessStore.preferences.floatingBannerDurationSeconds == 0

                        HStack(spacing: 10) {
                            Image(systemName: "timer")
                                .font(.system(size: 12.5))
                                .foregroundStyle(palette.accent)
                                .frame(width: 20)

                            Text("Durasi Banner")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.textPrimary)

                            Spacer(minLength: 6)

                            HStack(spacing: 3) {
                                Button {
                                    let restored = max(1, lastAutoBannerSeconds)
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        wellnessStore.updatePreferences { $0.floatingBannerDurationSeconds = restored }
                                    }
                                } label: {
                                    Text("Otomatis")
                                        .font(.system(size: 10.5, weight: !isPermanent ? .semibold : .medium))
                                        .foregroundStyle(!isPermanent ? .white : palette.textSecondary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(!isPermanent ? palette.accentFill : Color.clear, in: Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    let current = wellnessStore.preferences.floatingBannerDurationSeconds
                                    if current > 0 { lastAutoBannerSeconds = current }
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        wellnessStore.updatePreferences { $0.floatingBannerDurationSeconds = 0 }
                                    }
                                } label: {
                                    Text("Permanen")
                                        .font(.system(size: 10.5, weight: isPermanent ? .semibold : .medium))
                                        .foregroundStyle(isPermanent ? .white : palette.textSecondary)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 4)
                                        .background(isPermanent ? palette.accentFill : Color.clear, in: Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(2)
                            .background(palette.subtleFill, in: Capsule())
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8.5)

                        if !isPermanent {
                            Divider().overlay(palette.divider).padding(.leading, 40)

                            FlexibleNumberSettingRow(
                                icon: "hourglass",
                                title: "Tutup Otomatis",
                                unit: "dtk",
                                value: wellnessStore.preferences.floatingBannerDurationSeconds,
                                range: 1...300,
                                step: 5,
                                palette: palette
                            ) { val in
                                lastAutoBannerSeconds = val
                                wellnessStore.updatePreferences { $0.floatingBannerDurationSeconds = val }
                            }
                        }
                    }
                }
            }

            settingsSection(title: "Interval & Jadwal") {
                settingsCard {
                    FlexibleNumberSettingRow(
                        icon: "drop.fill",
                        title: "Minum Air",
                        unit: "mnt",
                        value: wellnessStore.preferences.waterIntervalMinutes,
                        range: 1...240,
                        step: 5,
                        palette: palette
                    ) { val in
                        wellnessStore.updatePreferences { $0.waterIntervalMinutes = val }
                    }

                    Divider().overlay(palette.divider).padding(.leading, 40)

                    FlexibleNumberSettingRow(
                        icon: "cup.and.saucer.fill",
                        title: "Target Gelas Harian",
                        unit: "gls",
                        value: wellnessStore.preferences.waterDailyGoalGlasses,
                        range: 1...24,
                        step: 1,
                        palette: palette
                    ) { val in
                        wellnessStore.updatePreferences { $0.waterDailyGoalGlasses = val }
                    }

                    Divider().overlay(palette.divider).padding(.leading, 40)

                    FlexibleNumberSettingRow(
                        icon: "figure.stand",
                        title: "Pengingat Berdiri",
                        unit: "mnt",
                        value: wellnessStore.preferences.standIntervalMinutes,
                        range: 1...240,
                        step: 5,
                        palette: palette
                    ) { val in
                        wellnessStore.updatePreferences { $0.standIntervalMinutes = val }
                    }

                    Divider().overlay(palette.divider).padding(.leading, 40)

                    HStack(spacing: 10) {
                        Image(systemName: "clock.arrow.2.circlepath")
                            .font(.system(size: 12.5))
                            .foregroundStyle(palette.accent)
                            .frame(width: 20)

                        Text("Koreksi Sholat")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textPrimary)

                        Spacer()

                        HStack(spacing: 6) {
                            Button {
                                let next = max(-5, wellnessStore.preferences.prayerMinuteOffset - 1)
                                wellnessStore.updatePreferences { $0.prayerMinuteOffset = next }
                            } label: {
                                Image(systemName: "minus")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(palette.textPrimary)
                                    .frame(width: 22, height: 22)
                                    .background(palette.subtleFill, in: Circle())
                            }
                            .buttonStyle(.plain)

                            let offset = wellnessStore.preferences.prayerMinuteOffset
                            Text(offset > 0 ? "+\(offset)m" : "\(offset)m")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(palette.textPrimary)
                                .frame(minWidth: 30)

                            Button {
                                let next = min(5, wellnessStore.preferences.prayerMinuteOffset + 1)
                                wellnessStore.updatePreferences { $0.prayerMinuteOffset = next }
                            } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(palette.textPrimary)
                                    .frame(width: 22, height: 22)
                                    .background(palette.subtleFill, in: Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                }
            }

            settingsSection(title: "Tes Notifikasi & Pratinjau") {
                let cols = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]
                LazyVGrid(columns: cols, spacing: 6) {
                    testReminderButton(
                        icon: "flame.fill",
                        title: "Pomodoro",
                        tint: palette.accentFill
                    ) {
                        wellnessStore.triggerTestReminder(.pomodoro)
                    }
                    testReminderButton(
                        icon: "drop.fill",
                        title: "Minum Air",
                        tint: Color(red: 0.14, green: 0.68, blue: 0.94)
                    ) {
                        wellnessStore.triggerTestReminder(.water)
                    }
                    testReminderButton(
                        icon: "figure.stand",
                        title: "Berdiri",
                        tint: palette.success
                    ) {
                        wellnessStore.triggerTestReminder(.standUp)
                    }
                    testReminderButton(
                        icon: "moon.stars.fill",
                        title: "Sholat",
                        tint: palette.star
                    ) {
                        wellnessStore.triggerTestReminder(.prayer)
                    }
                }
            }
        }
    }

    // MARK: - Tab 3: Data

    private var dataContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            settingsSection(title: "Penyimpanan Lokal") {
                settingsCard {
                    Button {
                        NSWorkspace.shared.open(store.storageDirectoryURL)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "folder")
                                .font(.system(size: 12.5))
                                .foregroundStyle(palette.accent)
                                .frame(width: 20)
                            Text("Buka Folder Data")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(palette.textMuted)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Divider().overlay(palette.divider).padding(.leading, 40)

                    Button {
                        AppUninstaller.confirmAndWipeDataOnly(store: store, wellnessStore: wellnessStore)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "eraser")
                                .font(.system(size: 12.5))
                                .foregroundStyle(palette.danger)
                                .frame(width: 20)
                            Text("Reset Semua Data Lokal")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.danger)
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            settingsSection(title: "Aplikasi") {
                VStack(spacing: 8) {
                    Button {
                        AppUninstaller.confirmAndUninstallApp(store: store, wellnessStore: wellnessStore)
                    } label: {
                        HStack(spacing: 7) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 11.5))
                            Text("Uninstall Mizan & Hapus Semua Data")
                                .font(.system(size: 11.5, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9.5)
                        .background(palette.danger, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        NSApp.terminate(nil)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "power")
                                .font(.system(size: 11))
                            Text("Keluar Mizan")
                                .font(.system(size: 11.5, weight: .medium))
                        }
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8.5)
                        .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Reusable Compact Components

    private func testReminderButton(
        icon: String,
        title: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(tint)
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                Spacer(minLength: 2)
                Image(systemName: "play.fill")
                    .font(.system(size: 8.5))
                    .foregroundStyle(palette.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(palette.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(palette.border, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(palette.textMuted)
                .padding(.leading, 4)
            content()
        }
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(palette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }

    private func compactToggleRow(icon: String, title: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12.5))
                .foregroundStyle(palette.accent)
                .frame(width: 20)

            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textPrimary)

            Spacer(minLength: 8)

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(palette.accentFill)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9.5)
    }
}

/// Compact row with `-` / editable number field / `+` so users can type any custom interval
/// directly (e.g., 15, 25, 40, 75 menit) or nudge quickly with stepper buttons.
private struct FlexibleNumberSettingRow: View {
    let icon: String
    let title: String
    let unit: String
    let value: Int
    let range: ClosedRange<Int>
    let step: Int
    let palette: AppPalette
    let onCommit: (Int) -> Void

    @State private var text: String
    @FocusState private var isFocused: Bool

    init(
        icon: String,
        title: String,
        unit: String,
        value: Int,
        range: ClosedRange<Int>,
        step: Int,
        palette: AppPalette,
        onCommit: @escaping (Int) -> Void
    ) {
        self.icon = icon
        self.title = title
        self.unit = unit
        self.value = value
        self.range = range
        self.step = step
        self.palette = palette
        self.onCommit = onCommit
        self._text = State(initialValue: "\(value)")
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12.5))
                .foregroundStyle(palette.accent)
                .frame(width: 20)

            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textPrimary)

            Spacer(minLength: 6)

            HStack(spacing: 5) {
                Button {
                    let next = max(range.lowerBound, value - step)
                    applyValue(next)
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(value <= range.lowerBound ? palette.textMuted.opacity(0.5) : palette.textPrimary)
                        .frame(width: 22, height: 22)
                        .background(palette.subtleFill, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(value <= range.lowerBound)

                HStack(spacing: 2) {
                    TextField("", text: $text)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .multilineTextAlignment(.trailing)
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 30)
                        .focused($isFocused)
                        .onChange(of: text) { _, newValue in
                            let digits = String(newValue.filter(\.isNumber).prefix(3))
                            if digits != newValue {
                                text = digits
                            }
                        }
                        .onSubmit {
                            commitText()
                            isFocused = false
                        }
                        .onChange(of: isFocused) { _, focused in
                            if !focused {
                                commitText()
                            }
                        }

                    Text(unit)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(palette.textMuted)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(palette.subtleFill, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .stroke(isFocused ? palette.accentFill : Color.clear, lineWidth: 1.2)
                )

                Button {
                    let next = min(range.upperBound, value + step)
                    applyValue(next)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(value >= range.upperBound ? palette.textMuted.opacity(0.5) : palette.textPrimary)
                        .frame(width: 22, height: 22)
                        .background(palette.subtleFill, in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(value >= range.upperBound)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8.5)
        .onChange(of: value) { _, newVal in
            if !isFocused {
                text = "\(newVal)"
            }
        }
    }

    private func commitText() {
        guard let parsed = Int(text), parsed > 0 else {
            text = "\(value)"
            return
        }
        let clamped = min(max(parsed, range.lowerBound), range.upperBound)
        applyValue(clamped)
    }

    private func applyValue(_ next: Int) {
        text = "\(next)"
        if next != value {
            onCommit(next)
        }
    }
}
