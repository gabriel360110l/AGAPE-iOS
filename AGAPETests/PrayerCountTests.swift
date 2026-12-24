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

    func testTheMysteriesPrayedAreKeptForTheDayToo() {
        let defaults = UserDefaults(suiteName: "DailyCountsTests")!
        defaults.removePersistentDomain(forName: "DailyCountsTests")
        let today = CivilDate(2026, 12, 23)
        DailyCounts.saveText("rosary_set", "2", today: today, defaults: defaults)
        XCTAssertEqual(DailyCounts.text("rosary_set", today: today, defaults: defaults), "2")
        XCTAssertNil(DailyCounts.text("rosary_set", today: today.plusDays(1), defaults: defaults))
        XCTAssertNil(DailyCounts.load("rosary_set", today: today, defaults: defaults), "that is no count")
    }
}

/** The one counter behind the prayer rope, the Rosary and the counters of the hours (PrayerCounterTest.kt). */
@MainActor
final class CounterStateTests: XCTestCase {
    /** What was kept and told while praying. */
    private final class Heard {
        var saved: [PrayerCount] = []
        var completed = 0
    }

    private func make(_ total: Int, _ atEnd: AtEnd, kept: PrayerCount? = nil, wait seconds: TimeInterval = 0) -> (CounterState, Heard) {
        let settings = SettingsStore(defaults: UserDefaults(suiteName: "counter-test-\(UUID().uuidString)")!)
        settings.paceWait = seconds > 0
        let heard = Heard()
        let counter = CounterState(total, atEnd)
        counter.open(settings, kept: kept, seconds: seconds, marker: { $0.complete }, save: { heard.saved.append($0) },
                     onComplete: { heard.completed += 1 })
        return (counter, heard)
    }

    func testATapSaysOnePrayerAndEveryStepIsKept() {
        let (counter, heard) = make(3, .stop)
        for _ in 0..<5 { counter.tap() }
        XCTAssertEqual(counter.count, PrayerCount(3, 3, 1))
        XCTAssertEqual(heard.saved.map(\.done), [1, 2, 3], "nothing is said after the end")
        XCTAssertEqual(heard.completed, 1)
        counter.back()
        XCTAssertEqual(counter.count, PrayerCount(3, 2, 0))
        XCTAssertEqual(heard.saved.last, counter.count)
    }

    func testItGoesOnWhereItWasLeft() {
        let (counter, heard) = make(33, .wrap, kept: PrayerCount(33, 12, 2))
        XCTAssertEqual(counter.count, PrayerCount(33, 12, 2))
        XCTAssertTrue(heard.saved.isEmpty)
        counter.tap()
        XCTAssertEqual(counter.count.done, 13)
    }

    func testTheCounterOfAnHourBeginsAgainAfterItsLast() {
        let (counter, _) = make(12, .restart, kept: PrayerCount(12, 12, 1))
        counter.tap()
        XCTAssertEqual(counter.count.done, 0)
    }

    func testATapDuringTheWaitOnABeadSaysNothing() {
        let (counter, heard) = make(10, .stop, wait: 60)
        counter.tap()
        XCTAssertEqual(counter.count.done, 0)
        XCTAssertTrue(heard.saved.isEmpty)
        // A bead tapped by itself is gone to at once.
        counter.jump(to: 4)
        XCTAssertEqual(counter.count.done, 4)
        counter.tap()
        XCTAssertEqual(counter.count.done, 4)
        counter.back()
        XCTAssertEqual(counter.count.done, 3)
    }

    func testAnotherSizeOfRopeStartsFromNothing() {
        let (counter, heard) = make(100, .wrap, kept: PrayerCount(100, 42, 3))
        counter.restart(33)
        XCTAssertEqual(counter.count, PrayerCount(33))
        XCTAssertEqual(heard.saved, [PrayerCount(33)])
    }
}

/** The ring of the Rosary on every size of screen. */
final class RosaryLayoutTests: XCTestCase {
    /** What the ring is given on the smallest iPhone, an ordinary one, the largest, and in a wide window. */
    private let places = [CGSize(width: 296, height: 200), CGSize(width: 369, height: 341), CGSize(width: 416, height: 382),
                          CGSize(width: 616, height: 400)]

    func testItFitsWithEveryBeadClearOfTheOthers() {
        for place in places {
            let ring = RosaryLayout.fitting(width: place.width, height: place.height)
            XCTAssertLessThanOrEqual(ring.height, place.height + 0.5, "\(place)")
            let box = CGRect(x: 0, y: 0, width: place.width, height: ring.height)
            for (b, p) in ring.beads.enumerated() {
                let r = ring.radius(b)
                XCTAssertTrue(box.contains(CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), "bead \(b) in \(place)")
                for other in (b + 1)..<max(ring.beads.count, b + 1) {
                    let q = ring.beads[other]
                    XCTAssertGreaterThan(hypot(p.x - q.x, p.y - q.y), r + ring.radius(other) + 1, "beads \(b) and \(other) in \(place)")
                }
            }
        }
    }

    func testATapFindsItsBeadAndTheWordsInsideAreNoBead() {
        for place in places {
            let ring = RosaryLayout.fitting(width: place.width, height: place.height)
            for (b, p) in ring.beads.enumerated() { XCTAssertEqual(ring.bead(at: p, touch: 16), b, "\(place)") }
            XCTAssertNil(ring.bead(at: ring.centre, touch: 16), "\(place)")
        }
    }
}
