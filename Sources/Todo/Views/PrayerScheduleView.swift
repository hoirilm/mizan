import SwiftUI

struct PrayerScheduleView: View {
    @Bindable var wellnessStore: WellnessStore
    let palette: AppPalette

    private var city: PrayerCity { wellnessStore.currentCity }
    private var nextInfo: (entry: PrayerEntry, isTomorrow: Bool) { wellnessStore.nextPrayerInfo }

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                nextPrayerHeroCard
                scheduleListCard
                reminderQuickBar
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Next Prayer Hero

    private var nextPrayerHeroCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                // City selector menu
                Menu {
                    ForEach(PrayerCity.presets) { preset in
                        Button {
                            wellnessStore.updatePreferences { $0.prayerCityId = preset.id }
                        } label: {
                            HStack {
                                Text("\(preset.name) (\(preset.zoneLabel))")
                                if preset.id == city.id {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "location.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(palette.success)
                        Text("\(city.name) · \(city.zoneLabel)")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(palette.subtleFill, in: Capsule())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Spacer()

                Text("Kemenag RI")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(palette.textMuted)
            }

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(nextInfo.isTomorrow ? "BESOK · SHOLAT BERIKUTNYA" : "SHOLAT BERIKUTNYA")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(palette.success)

                    HStack(spacing: 7) {
                        Image(systemName: nextInfo.entry.kind.iconName)
                            .font(.system(size: 18))
                            .foregroundStyle(palette.star)
                        Text(nextInfo.entry.kind.name)
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                    }
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(PrayerTimeFormatter.hhmm(nextInfo.entry.time, city: city))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.textPrimary)

                    Text(wellnessStore.countdownToNextPrayerText)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.success)
                }
            }
        }
        .padding(13)
        .background(
            LinearGradient(
                colors: [
                    palette.success.opacity(palette.isDark ? 0.16 : 0.10),
                    palette.card
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.success.opacity(0.32), lineWidth: 1)
        )
    }

    // MARK: - 5 Daily Prayers List

    private var scheduleListCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(wellnessStore.todaySchedule.prayers.enumerated()), id: \.element.id) { index, entry in
                let isNext = !nextInfo.isTomorrow && nextInfo.entry.kind == entry.kind
                let hasPassed = entry.time <= wellnessStore.now

                HStack(spacing: 10) {
                    Image(systemName: entry.kind.iconName)
                        .font(.system(size: 13))
                        .foregroundStyle(
                            isNext
                                ? palette.star
                                : (hasPassed ? palette.textMuted.opacity(0.6) : palette.textSecondary)
                        )
                        .frame(width: 22)

                    Text(entry.kind.name)
                        .font(.system(size: 13, weight: isNext ? .semibold : .medium))
                        .foregroundStyle(
                            isNext
                                ? palette.textPrimary
                                : (hasPassed ? palette.textMuted : palette.textPrimary)
                        )

                    if isNext {
                        Text("Berikutnya")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(palette.success)
                            .padding(.horizontal, 6.5)
                            .padding(.vertical, 2)
                            .background(palette.success.opacity(0.16), in: Capsule())
                    }

                    Spacer()

                    Text(PrayerTimeFormatter.hhmm(entry.time, city: city))
                        .font(.system(size: 13, weight: isNext ? .bold : .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(
                            isNext
                                ? palette.textPrimary
                                : (hasPassed ? palette.textMuted : palette.textSecondary)
                        )

                    if hasPassed {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.success.opacity(0.6))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9.5)
                .background(isNext ? palette.success.opacity(0.08) : Color.clear)

                if index < wellnessStore.todaySchedule.prayers.count - 1 {
                    Divider().overlay(palette.divider).padding(.leading, 44)
                }
            }

            Divider().overlay(palette.divider)

            // Sunrise (Syuruq) info footer
            HStack {
                Image(systemName: "sun.horizon")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
                Text("Terbit (Syuruq)")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.textMuted)
                Spacer()
                Text(PrayerTimeFormatter.hhmm(wellnessStore.todaySchedule.sunrise, city: city))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(palette.textMuted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7.5)
            .background(palette.subtleBanner)
        }
        .background(palette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }

    // MARK: - Quick Reminder Controls

    private var reminderQuickBar: some View {
        VStack(spacing: 8) {
            HStack {
                HStack(spacing: 7) {
                    Image(systemName: "bell.badge.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.star)
                    Text("Pengingat Sholat")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { wellnessStore.preferences.prayerReminderEnabled },
                    set: { enabled in
                        wellnessStore.updatePreferences { $0.prayerReminderEnabled = enabled }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(palette.success)
            }

            if wellnessStore.preferences.prayerReminderEnabled {
                HStack(spacing: 5) {
                    Text("Ingatkan:")
                        .font(.system(size: 11))
                        .foregroundStyle(palette.textMuted)
                    Spacer()
                    ForEach([0, 5, 10, 15], id: \.self) { mins in
                        let selected = wellnessStore.preferences.prayerLeadMinutes == mins
                        Button {
                            withAnimation(.easeOut(duration: 0.15)) {
                                wellnessStore.updatePreferences { $0.prayerLeadMinutes = mins }
                            }
                        } label: {
                            Text(mins == 0 ? "Tepat" : "-\(mins)m")
                                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                                .foregroundStyle(selected ? .white : palette.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3.5)
                                .background(
                                    selected ? palette.success : palette.subtleFill,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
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
