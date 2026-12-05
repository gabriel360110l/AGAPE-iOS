import XCTest
@testable import AGAPE

/** The stop of the day on the play page (DailyStopTest.kt). */
final class DailyStopTests: XCTestCase {
    private let worlds = GamePath.worlds([
        PathBook(id: "GEN", testament: .OT, deuterocanonical: false, chapters: 50),
        PathBook(id: "MAT", testament: .NT, deuterocanonical: false, chapters: 28),
    ])
    private let walked: [String: Int] = Dictionary(uniqueKeysWithValues: (1...12).map { ("GEN.\($0)", $0 % 3 == 0 ? 3 : 2) })

    func testANewReaderHasNoStopOfTheDay() {
        XCTAssertNil(DailyStop.pick(worlds, [:], day: 20_000))
        // Only the current stop and nothing walked yet: still nothing to look back on.
        XCTAssertNil(DailyStop.pick(worlds, ["GEN.1": 0], day: 20_000))
    }

    func testTheSameTrustedDayAlwaysGivesTheSameStop() {
        let a = DailyStop.pick(worlds, walked, day: 20_431)
        for _ in 0..<5 { XCTAssertEqual(DailyStop.pick(worlds, walked, day: 20_431)?.id, a?.id) }
    }

    func testItIsAStopAlreadyWalkedAndNeverTheCurrentOneOrAMilestone() throws {
        let current = GamePath.currentStop(worlds, walked)?.id
        for day in 20_000..<20_200 {
            let stop = try XCTUnwrap(DailyStop.pick(worlds, walked, day: day))
            XCTAssertGreaterThan(walked[stop.id] ?? 0, 0)
            XCTAssertNotEqual(stop.id, current)
            XCTAssertFalse(stop.milestone)
        }
    }

    func testStopsThatCanStillGrowComeFirst() throws {
        for day in 20_000..<20_100 {
            let stop = try XCTUnwrap(DailyStop.pick(worlds, walked, day: day))
            XCTAssertLessThan(walked[stop.id] ?? 0, 3)
        }
        let allFull = walked.mapValues { _ in 3 }
        XCTAssertNotNil(DailyStop.pick(worlds, allFull, day: 20_000).flatMap { allFull[$0.id] })
    }

    func testTheStopChangesFromDayToDay() {
        let month = (20_000..<20_030).compactMap { DailyStop.pick(worlds, walked, day: $0)?.id }
        XCTAssertEqual(month.count, 30)
        XCTAssertGreaterThanOrEqual(Set(month).count, 5)
        XCTAssertLessThan(zip(month, month.dropFirst()).filter { $0 == $1 }.count, 10)
    }

    func testTheMixIsAndroidsArithmetic() {
        // Never negative, and the same for the same day.
        for day in [0, 1, 20_431, -5, Int(Int32.max)] {
            XCTAssertGreaterThanOrEqual(DailyStop.mix(day), 0)
            XCTAssertEqual(DailyStop.mix(day), DailyStop.mix(day))
        }
        XCTAssertEqual(DailyStop.mix(0), 0)
    }
}
