import Foundation

// MARK: - Pomodoro

enum PomodoroPhase: String, Codable, CaseIterable {
    case focus
    case shortBreak

    var title: String {
        switch self {
        case .focus: return "Fokus"
        case .shortBreak: return "Istirahat"
        }
    }

    var iconName: String {
        switch self {
        case .focus: return "flame.fill"
        case .shortBreak: return "cup.and.saucer.fill"
        }
    }
}

// MARK: - Indonesian Cities (for offline Kemenag RI prayer times)

struct PrayerCity: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double
    /// UTC offset in hours (WIB = 7, WITA = 8, WIT = 9)
    let timeZoneHours: Int

    var zoneLabel: String {
        switch timeZoneHours {
        case 7: return "WIB"
        case 8: return "WITA"
        case 9: return "WIT"
        default: return "UTC+\(timeZoneHours)"
        }
    }

    static let presets: [PrayerCity] = [
        PrayerCity(id: "jakarta", name: "Jakarta", latitude: -6.2088, longitude: 106.8456, timeZoneHours: 7),
        PrayerCity(id: "bogor", name: "Bogor", latitude: -6.5971, longitude: 106.8060, timeZoneHours: 7),
        PrayerCity(id: "depok", name: "Depok", latitude: -6.4025, longitude: 106.7942, timeZoneHours: 7),
        PrayerCity(id: "tangerang", name: "Tangerang", latitude: -6.1783, longitude: 106.6319, timeZoneHours: 7),
        PrayerCity(id: "bekasi", name: "Bekasi", latitude: -6.2383, longitude: 106.9756, timeZoneHours: 7),
        PrayerCity(id: "bandung", name: "Bandung", latitude: -6.9175, longitude: 107.6191, timeZoneHours: 7),
        PrayerCity(id: "semarang", name: "Semarang", latitude: -6.9667, longitude: 110.4167, timeZoneHours: 7),
        PrayerCity(id: "yogyakarta", name: "Yogyakarta", latitude: -7.7956, longitude: 110.3695, timeZoneHours: 7),
        PrayerCity(id: "solo", name: "Surakarta (Solo)", latitude: -7.5755, longitude: 110.8243, timeZoneHours: 7),
        PrayerCity(id: "surabaya", name: "Surabaya", latitude: -7.2575, longitude: 112.7521, timeZoneHours: 7),
        PrayerCity(id: "malang", name: "Malang", latitude: -7.9666, longitude: 112.6326, timeZoneHours: 7),
        PrayerCity(id: "medan", name: "Medan", latitude: 3.5952, longitude: 98.6722, timeZoneHours: 7),
        PrayerCity(id: "padang", name: "Padang", latitude: -0.9471, longitude: 100.4172, timeZoneHours: 7),
        PrayerCity(id: "pekanbaru", name: "Pekanbaru", latitude: 0.5071, longitude: 101.4478, timeZoneHours: 7),
        PrayerCity(id: "palembang", name: "Palembang", latitude: -2.9761, longitude: 104.7754, timeZoneHours: 7),
        PrayerCity(id: "batam", name: "Batam", latitude: 1.0456, longitude: 104.0305, timeZoneHours: 7),
        PrayerCity(id: "lampung", name: "Bandar Lampung", latitude: -5.4292, longitude: 105.2610, timeZoneHours: 7),
        PrayerCity(id: "pontianak", name: "Pontianak", latitude: -0.0263, longitude: 109.3425, timeZoneHours: 7),
        PrayerCity(id: "denpasar", name: "Denpasar", latitude: -8.6705, longitude: 115.2126, timeZoneHours: 8),
        PrayerCity(id: "banjarmasin", name: "Banjarmasin", latitude: -3.3194, longitude: 114.5908, timeZoneHours: 8),
        PrayerCity(id: "balikpapan", name: "Balikpapan", latitude: -1.2379, longitude: 116.8529, timeZoneHours: 8),
        PrayerCity(id: "makassar", name: "Makassar", latitude: -5.1477, longitude: 119.4327, timeZoneHours: 8),
        PrayerCity(id: "manado", name: "Manado", latitude: 1.4748, longitude: 124.8421, timeZoneHours: 8),
        PrayerCity(id: "mataram", name: "Mataram", latitude: -8.5833, longitude: 116.1167, timeZoneHours: 8),
        PrayerCity(id: "ambon", name: "Ambon", latitude: -3.6954, longitude: 128.1814, timeZoneHours: 9),
        PrayerCity(id: "jayapura", name: "Jayapura", latitude: -2.5916, longitude: 140.6690, timeZoneHours: 9),
    ]

    static func find(id: String) -> PrayerCity {
        presets.first(where: { $0.id == id }) ?? presets[0]
    }
}

enum PrayerKind: String, Codable, CaseIterable, Identifiable {
    case fajr
    case dhuhr
    case asr
    case maghrib
    case isha

    var id: String { rawValue }

    var name: String {
        switch self {
        case .fajr: return "Subuh"
        case .dhuhr: return "Dzuhur"
        case .asr: return "Ashar"
        case .maghrib: return "Maghrib"
        case .isha: return "Isya"
        }
    }

    var iconName: String {
        switch self {
        case .fajr: return "sunrise.fill"
        case .dhuhr: return "sun.max.fill"
        case .asr: return "sun.haze.fill"
        case .maghrib: return "sunset.fill"
        case .isha: return "moon.stars.fill"
        }
    }
}

struct PrayerEntry: Identifiable, Equatable {
    let kind: PrayerKind
    let time: Date

    var id: String { kind.rawValue }
}

struct DailyPrayerSchedule: Equatable {
    let date: Date
    let city: PrayerCity
    let sunrise: Date
    let prayers: [PrayerEntry]
}

// MARK: - Wellness Settings & Daily Progress

struct WellnessPreferences: Codable, Equatable {
    // Notifications
    var soundEnabled: Bool = true
    var floatingBannerEnabled: Bool = true
    /// How long floating reminder banners stay visible in seconds. `0` = permanent (manual dismiss only).
    var floatingBannerDurationSeconds: Int = 12

    // Pomodoro
    var pomodoroFocusMinutes: Int = 25
    var pomodoroShortBreakMinutes: Int = 5
    var pomodoroLongBreakMinutes: Int = 15
    var pomodoroSessionsBeforeLongBreak: Int = 4
    var showPomodoroInMenuBar: Bool = true

    // Water reminder
    var waterReminderEnabled: Bool = true
    var waterIntervalMinutes: Int = 45
    var waterDailyGoalGlasses: Int = 8

    // Stand-up reminder
    var standReminderEnabled: Bool = true
    var standIntervalMinutes: Int = 60

    // Prayer reminder
    var prayerReminderEnabled: Bool = true
    var prayerCityId: String = "jakarta"
    var prayerLeadMinutes: Int = 5   // 0 = tepat waktu, 5/10/15 = sebelum adzan
    var prayerMinuteOffset: Int = 0  // manual adjustment -5...+5 min

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        floatingBannerEnabled = try c.decodeIfPresent(Bool.self, forKey: .floatingBannerEnabled) ?? true
        floatingBannerDurationSeconds = try c.decodeIfPresent(Int.self, forKey: .floatingBannerDurationSeconds) ?? 12
        pomodoroFocusMinutes = try c.decodeIfPresent(Int.self, forKey: .pomodoroFocusMinutes) ?? 25
        pomodoroShortBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .pomodoroShortBreakMinutes) ?? 5
        pomodoroLongBreakMinutes = try c.decodeIfPresent(Int.self, forKey: .pomodoroLongBreakMinutes) ?? 15
        pomodoroSessionsBeforeLongBreak = try c.decodeIfPresent(Int.self, forKey: .pomodoroSessionsBeforeLongBreak) ?? 4
        showPomodoroInMenuBar = try c.decodeIfPresent(Bool.self, forKey: .showPomodoroInMenuBar) ?? true
        waterReminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .waterReminderEnabled) ?? true
        waterIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .waterIntervalMinutes) ?? 45
        waterDailyGoalGlasses = try c.decodeIfPresent(Int.self, forKey: .waterDailyGoalGlasses) ?? 8
        standReminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .standReminderEnabled) ?? true
        standIntervalMinutes = try c.decodeIfPresent(Int.self, forKey: .standIntervalMinutes) ?? 60
        prayerReminderEnabled = try c.decodeIfPresent(Bool.self, forKey: .prayerReminderEnabled) ?? true
        prayerCityId = try c.decodeIfPresent(String.self, forKey: .prayerCityId) ?? "jakarta"
        prayerLeadMinutes = try c.decodeIfPresent(Int.self, forKey: .prayerLeadMinutes) ?? 5
        prayerMinuteOffset = try c.decodeIfPresent(Int.self, forKey: .prayerMinuteOffset) ?? 0
    }
}

struct DailyWellnessLog: Codable, Equatable {
    var dayKey: String
    var completedPomodoros: Int = 0
    var waterGlassesDrunk: Int = 0
    var standBreaksTaken: Int = 0
    var notifiedPrayerKeys: [String] = []

    static func todayKey(for date: Date = Date()) -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

struct PersistedWellnessState: Codable {
    var preferences: WellnessPreferences
    var dailyLog: DailyWellnessLog
}

// MARK: - Active Reminder Banner Model

enum ReminderKind: Equatable {
    case pomodoroFinished(completedPhase: PomodoroPhase, nextPhase: PomodoroPhase)
    case drinkWater
    case standUp
    case prayerTime(kind: PrayerKind, minutesBefore: Int)
}

struct ActiveReminderBanner: Identifiable, Equatable {
    let id = UUID()
    let kind: ReminderKind
    let title: String
    let message: String
    let iconName: String
    let primaryActionTitle: String?
    var isPreview: Bool = false
}
