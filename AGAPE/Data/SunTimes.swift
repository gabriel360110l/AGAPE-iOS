import Foundation

/**
 * Sunrise, sunset, solar noon and civil twilight for a place and day, computed on the phone (NOAA's solar position
 * equations, accurate to about a minute below the polar circles), in minutes after local midnight. Nil when the sun
 * does not rise or set that day (SunTimes.kt).
 */
struct SunTimes: Equatable {
    var dawn: Double?
    var sunrise: Double?
    var noon: Double
    var sunset: Double?
    var dusk: Double?

    static func of(_ date: CivilDate, latitude: Double, longitude: Double, zone: TimeZone = .current) -> SunTimes {
        // Julian century at local noon of the date, then the sun's declination and the equation of time.
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let noonUtc = calendar.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: 12)) ?? Date()
        let jd = noonUtc.timeIntervalSince1970 / 86400 + 2440587.5
        let t = (jd - 2451545.0) / 36525.0
        let l0 = norm(280.46646 + t * (36000.76983 + t * 0.0003032))
        let m = 357.52911 + t * (35999.05029 - 0.0001537 * t)
        let e = 0.016708634 - t * (0.000042037 + 0.0000001267 * t)
        let c = sin(rad(m)) * (1.914602 - t * (0.004817 + 0.000014 * t)) + sin(rad(2 * m)) * (0.019993 - 0.000101 * t) + sin(rad(3 * m)) * 0.000289
        let lambda = l0 + c - 0.00569 - 0.00478 * sin(rad(125.04 - 1934.136 * t))
        let eps0 = 23.0 + (26.0 + (21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))) / 60.0) / 60.0
        let eps = eps0 + 0.00256 * cos(rad(125.04 - 1934.136 * t))
        let decl = asin(sin(rad(eps)) * sin(rad(lambda)))
        let y = tan(rad(eps / 2)) * tan(rad(eps / 2))
        let eqTime = 4 * deg(
            y * sin(2 * rad(l0)) - 2 * e * sin(rad(m)) + 4 * e * y * sin(rad(m)) * cos(2 * rad(l0))
                - 0.5 * y * y * sin(4 * rad(l0)) - 1.25 * e * e * sin(2 * rad(m))
        )
        let offsetMin = Double(zone.secondsFromGMT(for: noonUtc)) / 60
        let noonMin = 720 - 4 * longitude - eqTime + offsetMin

        func at(_ altitude: Double, rising: Bool) -> Double? {
            let cosH = (sin(rad(altitude)) - sin(rad(latitude)) * sin(decl)) / (cos(rad(latitude)) * cos(decl))
            if cosH < -1 || cosH > 1 { return nil }
            let h = deg(acos(cosH))
            return wrap(rising ? noonMin - 4 * h : noonMin + 4 * h)
        }
        return SunTimes(dawn: at(-6, rising: true), sunrise: at(-0.833, rising: true), noon: wrap(noonMin),
                        sunset: at(-0.833, rising: false), dusk: at(-6, rising: false))
    }

    private static func wrap(_ minutes: Double) -> Double { (minutes.truncatingRemainder(dividingBy: 1440) + 1440).truncatingRemainder(dividingBy: 1440) }
    private static func rad(_ d: Double) -> Double { d * .pi / 180 }
    private static func deg(_ r: Double) -> Double { r * 180 / .pi }
    private static func norm(_ d: Double) -> Double { (d.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) }
}

/**
 * The prayer hours on the old reckoning, where the day runs from sunrise to sunset in twelve "hours" whose length
 * changes with the season: the third hour is a quarter of the daylight after sunrise, the sixth is solar noon, the
 * ninth three quarters. Morning prayer is at sunrise, Matins and the Office of Readings at first light, Vespers at
 * sunset (in the Agpeya the eleventh hour, Compline the twelfth) and the night prayers an hour after dusk. Hours this
 * does not know, and every hour on days without sunrise or sunset, keep their fixed time (SunSchedule.kt).
 */
enum SunSchedule {
    private static let following: Set<String> = ["matins", "readings", "morning", "first", "prime", "lauds", "third", "terce",
                                                 "sixth", "sext", "ninth", "none", "vespers", "compline", "veil", "evening"]

    /** Whether the hour moves with the sun (Midnight, for one, keeps its time). */
    static func follows(_ hourId: String) -> Bool { following.contains(hourId) }

    /** The time of `hourId` on `date` in minutes after midnight: `fixed`, or its place in the day of the sun. */
    static func timeOn(_ hourId: String, fixed: Int, place: Place?, sunTimes: Bool, tradition: Tradition, date: CivilDate,
                       zone: TimeZone = .current) -> Int {
        guard sunTimes, let place else { return fixed }
        return timeFor(hourId, sun: SunTimes.of(date, latitude: place.latitude, longitude: place.longitude, zone: zone),
                       fixed: fixed, agpeya: tradition == .orientalOrthodox)
    }

    static func timeFor(_ hourId: String, sun: SunTimes, fixed: Int, agpeya: Bool) -> Int {
        guard let rise = sun.sunrise, let set = sun.sunset, set > rise else { return fixed }
        let day = set - rise
        func hour(_ n: Double) -> Double { rise + day * n / 12 }
        let dusk = sun.dusk ?? set + 40
        let t: Double? = switch hourId {
        case "matins", "readings": sun.dawn ?? rise - 40
        case "morning", "first", "prime", "lauds": rise
        case "third", "terce": hour(3)
        case "sixth", "sext": sun.noon
        case "ninth", "none": hour(9)
        case "vespers": agpeya ? hour(11) : set
        case "compline": agpeya ? set : dusk + 60
        case "veil": dusk + 60
        case "evening": dusk + 120
        default: nil
        }
        guard let t else { return fixed }
        return (Int(t.rounded(.down)) % 1440 + 1440) % 1440
    }
}

/** Where the sun times are computed for: a chosen city, or the phone's rough location. Stored as `lat;lon;label` (Place.kt). */
struct Place: Equatable, Hashable {
    let latitude: Double
    let longitude: Double
    let label: String

    var encoded: String { String(format: "%.4f;%.4f;%@", locale: Locale(identifier: "en_US_POSIX"), latitude, longitude, label.replacingOccurrences(of: ";", with: ",")) }

    static func decode(_ value: String?) -> Place? {
        guard let parts = value?.split(separator: ";", maxSplits: 2, omittingEmptySubsequences: false), parts.count == 3,
              let lat = Double(parts[0]), (-90...90).contains(lat),
              let lon = Double(parts[1]), (-180...180).contains(lon) else { return nil }
        return Place(latitude: lat, longitude: lon, label: String(parts[2]))
    }

    /** Cities to choose from without sharing a location: the Low Countries and the old patriarchal sees. */
    static let cities: [Place] = [
        Place(latitude: 52.3676, longitude: 4.9041, label: "Amsterdam"), Place(latitude: 51.9244, longitude: 4.4777, label: "Rotterdam"),
        Place(latitude: 52.0705, longitude: 4.3007, label: "Den Haag"), Place(latitude: 52.0907, longitude: 5.1214, label: "Utrecht"),
        Place(latitude: 51.4416, longitude: 5.4697, label: "Eindhoven"), Place(latitude: 53.2194, longitude: 6.5665, label: "Groningen"),
        Place(latitude: 50.8514, longitude: 5.6910, label: "Maastricht"), Place(latitude: 52.2215, longitude: 6.8937, label: "Enschede"),
        Place(latitude: 51.2194, longitude: 4.4025, label: "Antwerpen"), Place(latitude: 50.8503, longitude: 4.3517, label: "Brussel"),
        Place(latitude: 51.0543, longitude: 3.7174, label: "Gent"), Place(latitude: 51.5074, longitude: -0.1278, label: "London"),
        Place(latitude: 41.9028, longitude: 12.4964, label: "Rome"), Place(latitude: 41.0082, longitude: 28.9784, label: "Istanbul"),
        Place(latitude: 31.2001, longitude: 29.9187, label: "Alexandrië"), Place(latitude: 30.0444, longitude: 31.2357, label: "Cairo"),
        Place(latitude: 36.2021, longitude: 37.1343, label: "Aleppo"), Place(latitude: 33.5138, longitude: 36.2765, label: "Damascus"),
        Place(latitude: 31.7683, longitude: 35.2137, label: "Jeruzalem"), Place(latitude: 37.9838, longitude: 23.7275, label: "Athene"),
        Place(latitude: 55.7558, longitude: 37.6173, label: "Moskou"), Place(latitude: 40.1792, longitude: 44.4991, label: "Jerevan"),
        Place(latitude: 9.0300, longitude: 38.7400, label: "Addis Abeba"), Place(latitude: 15.3229, longitude: 38.9251, label: "Asmara"),
    ]
}
