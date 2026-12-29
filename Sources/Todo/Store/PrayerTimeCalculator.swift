import Foundation

/// Offline astronomical prayer-time calculator calibrated to Kementerian Agama RI (Kemenag) standards:
/// - Fajr (Subuh): 20° below horizon
/// - Isha (Isya): 18° below horizon
/// - Asr (Ashar): Shafi'i / Standard (shadow factor = 1)
/// - Ikhtiyat (safety margin): +2 minutes for all 5 obligatory prayers
enum PrayerTimeCalculator {

    static func schedule(
        for date: Date = Date(),
        city: PrayerCity,
        minuteOffset: Int = 0
    ) -> DailyPrayerSchedule {
        let tz = TimeZone(secondsFromGMT: city.timeZoneHours * 3600) ?? .current
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = tz

        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 2026
        let month = comps.month ?? 1
        let day = comps.day ?? 1

        let baseDay = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 0, minute: 0, second: 0)) ?? date
        let jd = julianDate(year: year, month: month, day: day) - city.longitude / (15.0 * 24.0)

        // Initial approximations (in fractional days)
        var tFajr = 5.0 / 24.0
        var tSunrise = 6.0 / 24.0
        var tDhuhr = 12.0 / 24.0
        var tAsr = 15.0 / 24.0
        var tMaghrib = 18.0 / 24.0
        var tIsha = 19.0 / 24.0

        // Two refinement iterations give sub-second astronomical precision
        for _ in 0..<2 {
            tFajr = sunAngleTime(angle: 20.0, jd: jd + tFajr, lat: city.latitude, ccw: true) / 24.0
            tSunrise = sunAngleTime(angle: 0.833, jd: jd + tSunrise, lat: city.latitude, ccw: true) / 24.0
            tDhuhr = midDay(jd: jd + tDhuhr) / 24.0
            tAsr = asrTime(factor: 1.0, jd: jd + tAsr, lat: city.latitude) / 24.0
            tMaghrib = sunAngleTime(angle: 0.833, jd: jd + tMaghrib, lat: city.latitude, ccw: false) / 24.0
            tIsha = sunAngleTime(angle: 18.0, jd: jd + tIsha, lat: city.latitude, ccw: false) / 24.0
        }

        let tzShift = Double(city.timeZoneHours) - city.longitude / 15.0
        let ikhtiyatHours = 2.0 / 60.0
        let extraOffsetHours = Double(minuteOffset) / 60.0

        func makeDate(fractionalDay: Double, includeIkhtiyat: Bool) -> Date {
            var hours = fractionalDay * 24.0 + tzShift + extraOffsetHours
            if includeIkhtiyat {
                hours += ikhtiyatHours
            }
            // Round to nearest minute for clean prayer schedules
            let totalMinutes = Int((hours * 60.0).rounded())
            return calendar.date(byAdding: .minute, value: totalMinutes, to: baseDay) ?? baseDay
        }

        let sunriseDate = makeDate(fractionalDay: tSunrise, includeIkhtiyat: false)
        let prayers: [PrayerEntry] = [
            PrayerEntry(kind: .fajr, time: makeDate(fractionalDay: tFajr, includeIkhtiyat: true)),
            PrayerEntry(kind: .dhuhr, time: makeDate(fractionalDay: tDhuhr, includeIkhtiyat: true)),
            PrayerEntry(kind: .asr, time: makeDate(fractionalDay: tAsr, includeIkhtiyat: true)),
            PrayerEntry(kind: .maghrib, time: makeDate(fractionalDay: tMaghrib, includeIkhtiyat: true)),
            PrayerEntry(kind: .isha, time: makeDate(fractionalDay: tIsha, includeIkhtiyat: true)),
        ]

        return DailyPrayerSchedule(
            date: baseDay,
            city: city,
            sunrise: sunriseDate,
            prayers: prayers
        )
    }

    // MARK: - Solar Position Equations

    private static func julianDate(year: Int, month: Int, day: Int) -> Double {
        var y = year
        var m = month
        if m <= 2 {
            y -= 1
            m += 12
        }
        let a = floor(Double(y) / 100.0)
        let b = 2.0 - a + floor(a / 4.0)
        return floor(365.25 * Double(y + 4716)) + floor(30.6001 * Double(m + 1)) + Double(day) + b - 1524.5
    }

    private static func sunPosition(jd: Double) -> (declination: Double, equationOfTime: Double) {
        let d = jd - 2451545.0
        let g = fixAngle(357.529 + 0.98560028 * d)
        let q = fixAngle(280.459 + 0.98564736 * d)
        let l = fixAngle(q + 1.915 * dsin(g) + 0.020 * dsin(2.0 * g))

        let e = 23.439 - 0.00000036 * d
        let ra = darctan2(dcos(e) * dsin(l), dcos(l)) / 15.0
        let eqt = q / 15.0 - fixHour(ra)
        let decl = darcsin(dsin(e) * dsin(l))
        return (decl, eqt)
    }

    private static func midDay(jd: Double) -> Double {
        let (_, eqt) = sunPosition(jd: jd)
        return fixHour(12.0 - eqt)
    }

    private static func sunAngleTime(angle: Double, jd: Double, lat: Double, ccw: Bool) -> Double {
        let (decl, _) = sunPosition(jd: jd)
        let noon = midDay(jd: jd)
        let numerator = -dsin(angle) - dsin(decl) * dsin(lat)
        let denominator = dcos(decl) * dcos(lat)
        let ratio = max(-1.0, min(1.0, numerator / denominator))
        let t = darccos(ratio) / 15.0
        return noon + (ccw ? -t : t)
    }

    private static func asrTime(factor: Double, jd: Double, lat: Double) -> Double {
        let (decl, _) = sunPosition(jd: jd)
        let angle = -darccot(factor + dtan(abs(lat - decl)))
        return sunAngleTime(angle: angle, jd: jd, lat: lat, ccw: false)
    }

    // MARK: - Degree Trig Helpers

    private static func dtr(_ d: Double) -> Double { d * .pi / 180.0 }
    private static func rtd(_ r: Double) -> Double { r * 180.0 / .pi }

    private static func dsin(_ d: Double) -> Double { sin(dtr(d)) }
    private static func dcos(_ d: Double) -> Double { cos(dtr(d)) }
    private static func dtan(_ d: Double) -> Double { tan(dtr(d)) }
    private static func darcsin(_ x: Double) -> Double { rtd(asin(x)) }
    private static func darccos(_ x: Double) -> Double { rtd(acos(x)) }
    private static func darctan2(_ y: Double, _ x: Double) -> Double { rtd(atan2(y, x)) }
    private static func darccot(_ x: Double) -> Double { rtd(atan(1.0 / x)) }

    private static func fixAngle(_ a: Double) -> Double {
        let r = a - 360.0 * floor(a / 360.0)
        return r < 0 ? r + 360.0 : r
    }

    private static func fixHour(_ h: Double) -> Double {
        let r = h - 24.0 * floor(h / 24.0)
        return r < 0 ? r + 24.0 : r
    }
}
