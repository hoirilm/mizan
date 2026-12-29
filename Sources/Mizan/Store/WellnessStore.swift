import AppKit
import Foundation
import SwiftUI

@MainActor
@Observable
final class WellnessStore {
    var preferences: WellnessPreferences = WellnessPreferences()
    var dailyLog: DailyWellnessLog = DailyWellnessLog(dayKey: DailyWellnessLog.todayKey())

    // MARK: - Pomodoro Live State
    var pomodoroPhase: PomodoroPhase = .focus
    var pomodoroRemainingSeconds: Int = 25 * 60
    var pomodoroIsRunning: Bool = false
    var pomodoroSessionCountInCycle: Int = 0
    var linkedTaskId: UUID? = nil

    // MARK: - Wellness Countdown Timers
    var nextWaterDate: Date = Date().addingTimeInterval(45 * 60)
    var nextStandDate: Date = Date().addingTimeInterval(60 * 60)
    var now: Date = Date()

    // MARK: - Prayer Schedule
    var todaySchedule: DailyPrayerSchedule
    var tomorrowSchedule: DailyPrayerSchedule

    // MARK: - Active Reminder Callback
    var onTriggerReminder: ((ActiveReminderBanner) -> Void)?
    var suppressPersistence: Bool = false

    private let storageURL: URL
    private var tickTimer: Timer?

    init(ephemeral: Bool = false) {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDir = appSupport.appendingPathComponent("Mizan", isDirectory: true)
        self.storageURL = appDir.appendingPathComponent("wellness.json")

        let defaultCity = PrayerCity.presets[0]
        let today = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        self.todaySchedule = PrayerTimeCalculator.schedule(for: today, city: defaultCity)
        self.tomorrowSchedule = PrayerTimeCalculator.schedule(for: tomorrow, city: defaultCity)

        if ephemeral {
            self.suppressPersistence = true
            return
        }

        try? FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)

        // Automatically migrate existing wellness preferences/log from legacy Todo folder
        let legacyFile = appSupport
            .appendingPathComponent("Todo", isDirectory: true)
            .appendingPathComponent("wellness.json")
        if !FileManager.default.fileExists(atPath: storageURL.path),
           FileManager.default.fileExists(atPath: legacyFile.path) {
            try? FileManager.default.copyItem(at: legacyFile, to: storageURL)
        }

        load()
        pomodoroRemainingSeconds = durationSeconds(for: .focus)
        refreshPrayerSchedules()
        resetWaterTimer()
        resetStandTimer()
        startTickLoop()
    }

    // MARK: - Computed Properties

    var currentCity: PrayerCity {
        PrayerCity.find(id: preferences.prayerCityId)
    }

    var pomodoroTotalSeconds: Int {
        max(1, durationSeconds(for: pomodoroPhase))
    }

    var pomodoroProgress: Double {
        let total = Double(pomodoroTotalSeconds)
        let elapsed = total - Double(pomodoroRemainingSeconds)
        return min(max(elapsed / total, 0), 1)
    }

    var isPomodoroActive: Bool {
        pomodoroIsRunning || pomodoroRemainingSeconds < pomodoroTotalSeconds
    }

    var pomodoroTimeFormatted: String {
        let mins = pomodoroRemainingSeconds / 60
        let secs = pomodoroRemainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var shouldShowPomodoroInMenuBar: Bool {
        preferences.showPomodoroInMenuBar && pomodoroIsRunning
    }

    var secondsUntilWater: Int {
        max(0, Int(nextWaterDate.timeIntervalSince(now)))
    }

    var secondsUntilStand: Int {
        max(0, Int(nextStandDate.timeIntervalSince(now)))
    }

    var nextPrayerInfo: (entry: PrayerEntry, isTomorrow: Bool) {
        if let upcoming = todaySchedule.prayers.first(where: { $0.time > now }) {
            return (upcoming, false)
        }
        return (tomorrowSchedule.prayers[0], true)
    }

    var countdownToNextPrayerText: String {
        let seconds = max(0, Int(nextPrayerInfo.entry.time.timeIntervalSince(now)))
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        if hours > 0 {
            return "\(hours)j \(minutes)m lagi"
        } else if minutes > 0 {
            return "\(minutes) mnt lagi"
        } else {
            return "Sebentar lagi"
        }
    }

    func durationSeconds(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: return max(1, preferences.pomodoroFocusMinutes) * 60
        case .shortBreak: return max(1, preferences.pomodoroShortBreakMinutes) * 60
        }
    }

    static func shortCountdownText(seconds: Int) -> String {
        let mins = max(0, (seconds + 59) / 60)
        if mins >= 60 {
            let h = mins / 60
            let m = mins % 60
            return m > 0 ? "\(h)j \(m)m" : "\(h)j"
        }
        return "\(mins)m"
    }

    // MARK: - Pomodoro Controls

    func togglePomodoro() {
        pomodoroIsRunning.toggle()
    }

    func startPomodoro() {
        pomodoroIsRunning = true
    }

    func pausePomodoro() {
        pomodoroIsRunning = false
    }

    func resetPomodoro() {
        pomodoroIsRunning = false
        pomodoroRemainingSeconds = durationSeconds(for: pomodoroPhase)
    }

    func selectPomodoroPhase(_ phase: PomodoroPhase) {
        // Protect an active session from accidental phase switches
        guard !isPomodoroActive else { return }
        pomodoroPhase = phase
        pomodoroRemainingSeconds = durationSeconds(for: phase)
    }

    func skipPomodoroPhase() {
        pomodoroIsRunning = false
        advancePomodoroPhase(completedNaturally: false)
    }

    func applyPomodoroPreset(focus: Int, shortBreak: Int) {
        preferences.pomodoroFocusMinutes = focus
        preferences.pomodoroShortBreakMinutes = shortBreak
        if !isPomodoroActive {
            pomodoroRemainingSeconds = durationSeconds(for: pomodoroPhase)
        }
        save()
    }

    private func advancePomodoroPhase(completedNaturally: Bool) {
        let finishedPhase = pomodoroPhase
        let nextPhase: PomodoroPhase

        if finishedPhase == .focus {
            if completedNaturally {
                dailyLog.completedPomodoros += 1
                pomodoroSessionCountInCycle += 1
                save()
            }
            nextPhase = .shortBreak
        } else {
            nextPhase = .focus
        }

        pomodoroPhase = nextPhase
        pomodoroRemainingSeconds = durationSeconds(for: nextPhase)

        if completedNaturally {
            let banner = ActiveReminderBanner(
                kind: .pomodoroFinished(completedPhase: finishedPhase, nextPhase: nextPhase),
                title: finishedPhase == .focus ? "Sesi Fokus Selesai!" : "Istirahat Selesai!",
                message: finishedPhase == .focus
                    ? "Waktunya \(nextPhase.title.lowercased()) selama \(durationSeconds(for: nextPhase) / 60) menit."
                    : "Siap lanjut sesi fokus \(preferences.pomodoroFocusMinutes) menit berikutnya?",
                iconName: nextPhase.iconName,
                primaryActionTitle: "Mulai \(nextPhase.title)"
            )
            onTriggerReminder?(banner)
        }
    }

    // MARK: - Water Controls

    func logWaterGlass() {
        rolloverDayIfNeeded()
        dailyLog.waterGlassesDrunk += 1
        resetWaterTimer()
        save()
    }

    func decrementWaterGlass() {
        rolloverDayIfNeeded()
        dailyLog.waterGlassesDrunk = max(0, dailyLog.waterGlassesDrunk - 1)
        save()
    }

    func resetWaterTimer() {
        nextWaterDate = Date().addingTimeInterval(Double(max(5, preferences.waterIntervalMinutes)) * 60)
    }

    // MARK: - Stand-up Controls

    func logStandUp() {
        rolloverDayIfNeeded()
        dailyLog.standBreaksTaken += 1
        resetStandTimer()
        save()
    }

    func resetStandTimer() {
        nextStandDate = Date().addingTimeInterval(Double(max(5, preferences.standIntervalMinutes)) * 60)
    }

    // MARK: - Settings Updates

    func updatePreferences(_ mutate: (inout WellnessPreferences) -> Void) {
        let oldCity = preferences.prayerCityId
        let oldOffset = preferences.prayerMinuteOffset
        let oldWaterInterval = preferences.waterIntervalMinutes
        let oldStandInterval = preferences.standIntervalMinutes
        let oldFocusMin = preferences.pomodoroFocusMinutes
        let oldShortMin = preferences.pomodoroShortBreakMinutes
        let oldLongMin = preferences.pomodoroLongBreakMinutes

        mutate(&preferences)

        if oldCity != preferences.prayerCityId || oldOffset != preferences.prayerMinuteOffset {
            refreshPrayerSchedules()
        }
        if oldWaterInterval != preferences.waterIntervalMinutes {
            resetWaterTimer()
        }
        if oldStandInterval != preferences.standIntervalMinutes {
            resetStandTimer()
        }
        if !pomodoroIsRunning && (
            oldFocusMin != preferences.pomodoroFocusMinutes ||
            oldShortMin != preferences.pomodoroShortBreakMinutes ||
            oldLongMin != preferences.pomodoroLongBreakMinutes
        ) {
            pomodoroRemainingSeconds = durationSeconds(for: pomodoroPhase)
        }
        save()
    }

    func refreshPrayerSchedules() {
        let city = currentCity
        let today = Date()
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: today) ?? today
        todaySchedule = PrayerTimeCalculator.schedule(for: today, city: city, minuteOffset: preferences.prayerMinuteOffset)
        tomorrowSchedule = PrayerTimeCalculator.schedule(for: tomorrow, city: city, minuteOffset: preferences.prayerMinuteOffset)
    }

    // MARK: - Reminder Banner Action Handler & Preview Tests

    func handleReminderPrimaryAction(_ banner: ActiveReminderBanner) {
        guard !banner.isPreview else { return }
        switch banner.kind {
        case .pomodoroFinished:
            startPomodoro()
        case .drinkWater:
            logWaterGlass()
        case .standUp:
            logStandUp()
        case .prayerTime:
            break
        }
    }

    enum TestReminderType {
        case pomodoro
        case water
        case standUp
        case prayer
    }

    func triggerTestReminder(_ type: TestReminderType) {
        let banner: ActiveReminderBanner
        switch type {
        case .pomodoro:
            banner = ActiveReminderBanner(
                kind: .pomodoroFinished(completedPhase: .focus, nextPhase: .shortBreak),
                title: "Sesi Fokus Selesai!",
                message: "Waktunya istirahat selama \(preferences.pomodoroShortBreakMinutes) menit. (Tes)",
                iconName: PomodoroPhase.shortBreak.iconName,
                primaryActionTitle: "Mulai Istirahat",
                isPreview: true
            )
        case .water:
            banner = ActiveReminderBanner(
                kind: .drinkWater,
                title: "Waktunya Minum Air",
                message: "Jaga hidrasi! Hari ini \(dailyLog.waterGlassesDrunk) dari \(preferences.waterDailyGoalGlasses) gelas. (Tes)",
                iconName: "drop.fill",
                primaryActionTitle: "Sudah Minum (+1)",
                isPreview: true
            )
        case .standUp:
            banner = ActiveReminderBanner(
                kind: .standUp,
                title: "Waktunya Berdiri & Peregangan",
                message: "Sudah duduk \(preferences.standIntervalMinutes) menit. Berdiri sejenak dan regangkan bahu & punggung. (Tes)",
                iconName: "figure.stand",
                primaryActionTitle: "Sudah Berdiri",
                isPreview: true
            )
        case .prayer:
            let next = nextPrayerInfo.entry
            let timeText = PrayerTimeFormatter.hhmm(next.time, city: currentCity)
            let lead = preferences.prayerLeadMinutes
            let title = lead > 0
                ? "\(lead) Menit Menuju \(next.kind.name)"
                : "Waktu Sholat \(next.kind.name)"
            let message = lead > 0
                ? "Jadwal \(next.kind.name) untuk \(currentCity.name) pukul \(timeText) \(currentCity.zoneLabel). (Tes)"
                : "Telah masuk waktu \(next.kind.name) untuk wilayah \(currentCity.name) (\(timeText) \(currentCity.zoneLabel)). (Tes)"
            banner = ActiveReminderBanner(
                kind: .prayerTime(kind: next.kind, minutesBefore: lead),
                title: title,
                message: message,
                iconName: next.kind.iconName,
                primaryActionTitle: nil,
                isPreview: true
            )
        }
        onTriggerReminder?(banner)
    }

    // MARK: - 1-Second Heartbeat

    private func startTickLoop() {
        tickTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func tick() {
        now = Date()
        rolloverDayIfNeeded()

        // 1. Pomodoro tick
        if pomodoroIsRunning {
            if pomodoroRemainingSeconds > 1 {
                pomodoroRemainingSeconds -= 1
            } else {
                pomodoroRemainingSeconds = 0
                pomodoroIsRunning = false
                advancePomodoroPhase(completedNaturally: true)
            }
        }

        // 2. Water reminder check
        if preferences.waterReminderEnabled && now >= nextWaterDate {
            resetWaterTimer()
            let banner = ActiveReminderBanner(
                kind: .drinkWater,
                title: "Waktunya Minum Air",
                message: "Jaga hidrasi! Hari ini baru \(dailyLog.waterGlassesDrunk) dari \(preferences.waterDailyGoalGlasses) gelas.",
                iconName: "drop.fill",
                primaryActionTitle: "Sudah Minum (+1)"
            )
            onTriggerReminder?(banner)
        }

        // 3. Stand-up reminder check
        if preferences.standReminderEnabled && now >= nextStandDate {
            resetStandTimer()
            let banner = ActiveReminderBanner(
                kind: .standUp,
                title: "Waktunya Berdiri & Peregangan",
                message: "Sudah duduk \(preferences.standIntervalMinutes) menit. Berdiri sejenak dan regangkan bahu & punggung.",
                iconName: "figure.stand",
                primaryActionTitle: "Sudah Berdiri"
            )
            onTriggerReminder?(banner)
        }

        // 4. Prayer time check
        if preferences.prayerReminderEnabled {
            checkPrayerReminders()
        }
    }

    private func checkPrayerReminders() {
        let leadSeconds = TimeInterval(max(0, preferences.prayerLeadMinutes) * 60)

        for entry in todaySchedule.prayers {
            let notifyAt = entry.time.addingTimeInterval(-leadSeconds)
            let diff = now.timeIntervalSince(notifyAt)
            // Fire within a 90-second window after the target reminder time, once per prayer per day
            if diff >= 0 && diff <= 90 {
                let key = "\(dailyLog.dayKey)-\(entry.kind.rawValue)-\(preferences.prayerLeadMinutes)"
                if !dailyLog.notifiedPrayerKeys.contains(key) {
                    dailyLog.notifiedPrayerKeys.append(key)
                    save()

                    let timeText = PrayerTimeFormatter.hhmm(entry.time, city: currentCity)
                    let title: String
                    let message: String
                    if preferences.prayerLeadMinutes > 0 {
                        title = "\(preferences.prayerLeadMinutes) Menit Menuju \(entry.kind.name)"
                        message = "Jadwal \(entry.kind.name) untuk \(currentCity.name) pukul \(timeText) \(currentCity.zoneLabel)."
                    } else {
                        title = "Waktu Sholat \(entry.kind.name)"
                        message = "Telah masuk waktu \(entry.kind.name) untuk wilayah \(currentCity.name) (\(timeText) \(currentCity.zoneLabel))."
                    }

                    let banner = ActiveReminderBanner(
                        kind: .prayerTime(kind: entry.kind, minutesBefore: preferences.prayerLeadMinutes),
                        title: title,
                        message: message,
                        iconName: entry.kind.iconName,
                        primaryActionTitle: nil
                    )
                    onTriggerReminder?(banner)
                }
            }
        }
    }

    private func rolloverDayIfNeeded() {
        let todayKey = DailyWellnessLog.todayKey(for: now)
        if dailyLog.dayKey != todayKey {
            dailyLog = DailyWellnessLog(dayKey: todayKey)
            refreshPrayerSchedules()
            save()
        }
    }

    // MARK: - Persistence

    func resetAllData() {
        preferences = WellnessPreferences()
        dailyLog = DailyWellnessLog(dayKey: DailyWellnessLog.todayKey())
        pomodoroIsRunning = false
        pomodoroPhase = .focus
        pomodoroRemainingSeconds = durationSeconds(for: .focus)
        pomodoroSessionCountInCycle = 0
        refreshPrayerSchedules()
        resetWaterTimer()
        resetStandTimer()
    }

    func save() {
        guard !suppressPersistence else { return }
        let dir = storageURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let state = PersistedWellnessState(preferences: preferences, dailyLog: dailyLog)
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(state)
            try data.write(to: storageURL, options: .atomic)
        } catch {
            NSLog("Mizan: failed to save wellness state: \(error.localizedDescription)")
        }
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { return }
        do {
            let data = try Data(contentsOf: storageURL)
            let state = try JSONDecoder().decode(PersistedWellnessState.self, from: data)
            self.preferences = state.preferences
            if state.dailyLog.dayKey == DailyWellnessLog.todayKey() {
                self.dailyLog = state.dailyLog
            } else {
                self.dailyLog = DailyWellnessLog(dayKey: DailyWellnessLog.todayKey())
            }
        } catch {
            NSLog("Mizan: failed to load wellness state: \(error.localizedDescription)")
        }
    }

    func teardown() {
        tickTimer?.invalidate()
        tickTimer = nil
    }
}

enum PrayerTimeFormatter {
    static func hhmm(_ date: Date, city: PrayerCity) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = TimeZone(secondsFromGMT: city.timeZoneHours * 3600) ?? .current
        return formatter.string(from: date)
    }
}
