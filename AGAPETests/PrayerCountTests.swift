import XCTest
@testable import AGAPE

/** PrayerCounterTest.kt, PrayerRopeTest.kt and RosaryTest.kt, taken over. */
final class PrayerCountTests: XCTestCase {
    func testEachEndBehavesAsItsCounter() {
        XCTAssertEqual(PrayerCount(3, 3, 1).next(.wrap), PrayerCount(3, 1, 1))
        XCTAssertEqual(PrayerCount(3, 3, 1).next(.restart), PrayerCount(3, 0, 1))
        XCTAssertEqual(PrayerCount(3, 3, 1).next(.stop), PrayerCount(3, 3, 1))
    }

    func testCountsRoundsAndStartsAgain() {
        var c = PrayerCount(33)
        for _ in 0..<33 { c = c.next(.wrap) }
        XCTAssertTrue(c.complete)
        XCTAssertEqual(c.rounds, 1)
        c = c.next(.wrap)
        XCTAssertEqual(c.done, 1)
        XCTAssertEqual(c.rounds, 1)
        XCTAssertEqual(PrayerCount(41).back().done, 0)
    }

    func testCountsManyRounds() {
        var c = PrayerCount(50)
        for _ in 0..<(50 * 3 + 7) { c = c.next(.wrap) }
        XCTAssertEqual(c.done, 7)
        XCTAssertEqual(c.rounds, 3)
    }

    func testBackAfterAFullRoundTakesTheRoundOff() {
        var c = PrayerCount(33)
        for _ in 0..<33 { c = c.next(.wrap) }
        c = c.back()
        XCTAssertEqual(c, PrayerCount(33, 32, 0))
        c = c.next(.wrap)
        XCTAssertEqual(c, PrayerCount(33, 33, 1))
    }

    func testBackUndoesNextInEveryMode() {
        for mode in [AtEnd.wrap, .restart, .stop] {
            var c = PrayerCount(12)
            var seen = [c]
            for _ in 0..<12 { c = c.next(mode); seen.append(c) }
            for expected in seen.reversed().dropFirst() {
                c = c.back()
                XCTAssertEqual(c, expected, "\(mode)")
            }
        }
    }

    func testTappingABeadJumpsAndLeavingTheEndTakesTheRoundOff() {
        let total = Rosary.steps.count
        var c = PrayerCount(total).jump(Rosary.firstStep(on: 30))
        XCTAssertEqual(c.done, Rosary.firstStep(on: 30))
        for _ in 0..<total { c = c.next(.stop) }
        XCTAssertTrue(c.complete)
        XCTAssertEqual(c.rounds, 1)
        XCTAssertEqual(c.jump(0), PrayerCount(total, 0, 0))
    }

    func testRopeMarkers() {
        let marks = (1...33).filter { PrayerRope.isMarker($0, every: 10) }
        XCTAssertEqual(marks, [10, 20, 30])
        XCTAssertFalse(PrayerRope.isMarker(5, every: 0))
        XCTAssertNotNil(PrayerRope.markerPrayer(.easternOrthodox))
        XCTAssertNil(PrayerRope.markerPrayer(.orientalOrthodox))
        XCTAssertNil(PrayerRope.markerPrayer(.catholic))
    }

    func testVibrationAndQuietMarkersFollowSettings() {
        XCTAssertEqual(buzzFor(marker: true, vibration: false, quiet: true, quietMarkers: true), .none)
        XCTAssertEqual(buzzFor(marker: true, vibration: true, quiet: false, quietMarkers: false), .mark)
        XCTAssertEqual(buzzFor(marker: true, vibration: true, quiet: true, quietMarkers: true), .mark)
        XCTAssertEqual(buzzFor(marker: true, vibration: true, quiet: true, quietMarkers: false), .tick)
        XCTAssertEqual(buzzFor(marker: false, vibration: true, quiet: true, quietMarkers: true), .tick)
    }

    func testPaceGate() {
        var gate = PaceGate(minSeconds: 2)
        let t0 = Date(timeIntervalSince1970: 1000)
        XCTAssertTrue(gate.open(t0))
        gate.restart(t0)
        XCTAssertFalse(gate.open(t0.addingTimeInterval(0.5)))
        XCTAssertTrue(gate.open(t0.addingTimeInterval(2)))
        XCTAssertTrue(PaceGate(minSeconds: 0).open(t0))
    }

    func testSavedCountsComeBackAndBadOnesDoNot() {
        let c = PrayerCount(100, 42, 3)
        XCTAssertEqual(PrayerCount.decode(c.encode()), c)
        XCTAssertEqual(PrayerCount.decode("33|12|2"), PrayerCount(33, 12, 2))
        for bad in [nil, "", "33|40|0", "0|0|0", "33|-1|0", "33|1|-1", "rubbish", "1|2"] as [String?] {
            XCTAssertNil(PrayerCount.decode(bad), bad ?? "nil")
        }
    }

    // MARK: Rosary (RosaryTest.kt)

    func testBeadsMakeARosary() {
        let kinds = (0..<Rosary.beadCount).map(Rosary.kind)
        XCTAssertEqual(kinds.filter { $0 == .crucifix }.count, 1)
        XCTAssertEqual(kinds.filter { $0 == .medal }.count, 1)
        XCTAssertEqual(kinds.filter { $0 == .large }.count, 6)
        XCTAssertEqual(kinds.filter { $0 == .small }.count, 53)
    }

    func testPrayerCounts() {
        let prayers = Rosary.steps.flatMap(\.prayers)
        XCTAssertEqual(prayers.filter { $0 == .hailMary }.count, 53)
        XCTAssertEqual(prayers.filter { $0 == .ourFather }.count, 6)
        XCTAssertEqual(prayers.filter { $0 == .gloryBe }.count, 6)
        XCTAssertEqual(prayers.filter { $0 == .fatima }.count, 5)
        XCTAssertEqual(Rosary.steps.filter(\.announce).count, 5)
    }

    func testEveryMysteryHasItsMeditationInBothLanguages() {
        let all = MysterySet.allCases.flatMap(Rosary.mysteries)
        XCTAssertEqual(all.count, 20)
        for m in all {
            for t in [m.title, m.fruit] {
                XCTAssertFalse(t.en.isEmpty, "\(t)")
                XCTAssertFalse(t.nl.isEmpty, "\(t)")
            }
            XCTAssertNotNil(m.passage.flatMap(Passage.parse), m.title.en)
        }
        XCTAssertEqual(Set(all.map(\.fruit.en)).count, 20)
        XCTAssertEqual(Set(all.compactMap(\.passage)).count, 20)
    }
}

/** The counters of the hours keep their count for the day only. */
final class DailyCountsTests: XCTestCase {
    func testKeptForTheDayOnly() {
        let defaults = UserDefaults(suiteName: "DailyCountsTests")!
        defaults.removePersistentDomain(forName: "DailyCountsTests")
        let today = CivilDate(2026, 11, 28)
        DailyCounts.save("hour:none:3", PrayerCount(41, 12), today: today, defaults: defaults)
        XCTAssertEqual(DailyCounts.load("hour:none:3", today: today, defaults: defaults), PrayerCount(41, 12))
        XCTAssertNil(DailyCounts.load("hour:none:3", today: today.plusDays(1), defaults: defaults))
        XCTAssertNil(DailyCounts.load("hour:none:4", today: today, defaults: defaults))
    }
}
