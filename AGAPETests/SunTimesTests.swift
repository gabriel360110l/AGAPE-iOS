import XCTest
@testable import AGAPE

/** SunTimesTest.kt and SunScheduleTest.kt, with the same places, days and expectations. */
final class SunTimesTests: XCTestCase {
    private let amsterdam = TimeZone(identifier: "Europe/Amsterdam")!

    private func minutes(_ hhmm: String) -> Int {
        let p = hhmm.split(separator: ":").compactMap { Int($0) }
        return p[0] * 60 + p[1]
    }

    private func near(_ expected: String, _ actual: Double?, within: Double = 3, file: StaticString = #filePath, line: UInt = #line) {
        guard let actual else { return XCTFail("expected about \(expected), got nothing", file: file, line: line) }
        XCTAssertLessThanOrEqual(abs(Double(minutes(expected)) - actual), within, "expected about \(expected), got \(actual)", file: file, line: line)
    }

    func testAmsterdamMidsummerAndMidwinter() {
        let june = SunTimes.of(CivilDate(2026, 6, 21), latitude: 52.3676, longitude: 4.9041, zone: amsterdam)
        near("05:18", june.sunrise)
        near("22:06", june.sunset)
        near("13:41", june.noon)
        let december = SunTimes.of(CivilDate(2026, 12, 21), latitude: 52.3676, longitude: 4.9041, zone: amsterdam)
        near("08:48", december.sunrise)
        near("16:29", december.sunset)
    }

    func testCairoEquinox() {
        let t = SunTimes.of(CivilDate(2026, 3, 20), latitude: 30.0444, longitude: 31.2357, zone: TimeZone(identifier: "Africa/Cairo")!)
        near("05:59", t.sunrise)
        near("18:05", t.sunset)
    }

    func testNoSunsetInPolarSummer() {
        let t = SunTimes.of(CivilDate(2026, 6, 21), latitude: 78.22, longitude: 15.65, zone: TimeZone(identifier: "Arctic/Longyearbyen")!)
        XCTAssertNil(t.sunrise)
        XCTAssertNil(t.sunset)
    }

    private let sun = SunTimes(dawn: 330, sunrise: 360, noon: 730, sunset: 1080, dusk: 1110)

    func testHoursFollowTheSun() {
        XCTAssertEqual(SunSchedule.timeFor("matins", sun: sun, fixed: 330, agpeya: false), 330)
        XCTAssertEqual(SunSchedule.timeFor("first", sun: sun, fixed: 420, agpeya: false), 360)
        XCTAssertEqual(SunSchedule.timeFor("third", sun: sun, fixed: 540, agpeya: false), 540)
        XCTAssertEqual(SunSchedule.timeFor("sixth", sun: sun, fixed: 720, agpeya: false), 730)
        XCTAssertEqual(SunSchedule.timeFor("vespers", sun: sun, fixed: 1080, agpeya: false), 1080)
        XCTAssertEqual(SunSchedule.timeFor("compline", sun: sun, fixed: 1260, agpeya: false), 1170)
    }

    func testAgpeyaCountsElevenAndTwelve() {
        XCTAssertEqual(SunSchedule.timeFor("vespers", sun: sun, fixed: 1020, agpeya: true), 1020)
        XCTAssertEqual(SunSchedule.timeFor("compline", sun: sun, fixed: 1080, agpeya: true), 1080)
    }

    func testUnknownHoursAndPolarDaysKeepTheirTime() {
        XCTAssertEqual(SunSchedule.timeFor("midnight", sun: sun, fixed: 0, agpeya: false), 0)
        var polar = sun
        polar.sunrise = nil
        polar.sunset = nil
        XCTAssertEqual(SunSchedule.timeFor("third", sun: polar, fixed: 540, agpeya: false), 540)
    }

    func testPlaceRoundTrips() {
        let p = Place(latitude: 52.3676, longitude: 4.9041, label: "Amsterdam; NL")
        XCTAssertEqual(Place.decode(p.encoded), Place(latitude: 52.3676, longitude: 4.9041, label: "Amsterdam, NL"))
        XCTAssertNil(Place.decode("100;0;Nowhere"))
    }
}
