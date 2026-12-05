import XCTest
@testable import AGAPE

/**
 * The clock the hearts run on, the same cases as the Android TrustedClockTest: moving the phone's clock forward or
 * back gives nothing, a reboot counts wall time from the latest ever seen and is capped at one full set of hearts, and
 * the heart shop's day is a UTC day that no time zone moves. (iOS has no "automatic time" setting to read, so the
 * one-heart cap Android uses without it does not exist here.)
 */
final class TrustedClockTests: XCTestCase {
    private let min: Int64 = 60_000
    private var hour: Int64 { 60 * min }
    private let t0: Int64 = 1_800_000_000_000 // a wall-clock time

    private func start() -> ClockMark { TrustedClock.advance(nil, wall: t0, elapsed: 5 * hour, boot: "A") }

    private func emptied(_ s: GameState) -> GameState {
        var s = s
        for _ in 0..<Hearts.max { s = Hearts.lose(s, s.clock!.trusted) }
        return s
    }

    func testFirstReadingStartsAtTheWallClock() {
        XCTAssertEqual(start(), ClockMark(trusted: t0, wall: t0, elapsed: 5 * hour, boot: "A", maxWall: t0))
    }

    func testNormalTimePassesNormally() {
        let m = TrustedClock.advance(start(), wall: t0 + 10 * min, elapsed: 5 * hour + 10 * min, boot: "A")
        XCTAssertEqual(m.trusted, t0 + 10 * min)
    }

    func testClockForwardInTheSameBootGivesNothingExtra() {
        // One minute really passes, but the phone's clock is moved three hours ahead.
        let m = TrustedClock.advance(start(), wall: t0 + 3 * hour + min, elapsed: 5 * hour + min, boot: "A")
        XCTAssertEqual(m.trusted, t0 + min)
        XCTAssertEqual(m.maxWall, t0 + 3 * hour + min)
    }

    func testClockBackGivesNoLossAndNoGain() {
        // Ten real minutes, clock set back two hours: the ten minutes still count, nothing more, nothing less.
        let back = TrustedClock.advance(start(), wall: t0 - 2 * hour + 10 * min, elapsed: 5 * hour + 10 * min, boot: "A")
        XCTAssertEqual(back.trusted, t0 + 10 * min)
        // Setting it right again (forward two hours) after one more real minute gives one minute.
        let again = TrustedClock.advance(back, wall: t0 + 11 * min, elapsed: 5 * hour + 11 * min, boot: "A")
        XCTAssertEqual(again.trusted, t0 + 11 * min)
    }

    func testAfterARebootTheWallClockCountsButNeverBehindTheLatestSeen() {
        let forward = TrustedClock.advance(start(), wall: t0 + 3 * hour, elapsed: 5 * hour + min, boot: "A") // trusted t0+1min
        // Reboot (since-boot clock back near 0, a new boot session); clock still three hours ahead, 30 real minutes on.
        let rebooted = TrustedClock.advance(forward, wall: t0 + 3 * hour + 30 * min, elapsed: 2 * min, boot: "B")
        XCTAssertEqual(rebooted.trusted, t0 + min + 30 * min)
        // A wall clock behind the latest ever seen adds nothing.
        let behind = TrustedClock.advance(forward, wall: t0 + hour, elapsed: min, boot: "B")
        XCTAssertEqual(behind.trusted, forward.trusted)
    }

    func testARebootIsSeenEvenWithoutABootSession() {
        let m0 = TrustedClock.advance(nil, wall: t0, elapsed: 5 * hour, boot: nil)
        let m1 = TrustedClock.advance(m0, wall: t0 + 20 * min, elapsed: 3 * min, boot: nil) // elapsed went back: a reboot
        XCTAssertEqual(m1.trusted, t0 + 20 * min)
    }

    func testANewBootSessionIsARebootEvenWhenTheUptimeIsLonger() {
        // Rebooted and then up for longer than before: the session id still tells, so the step is capped.
        let m = TrustedClock.advance(start(), wall: t0 + 24 * hour, elapsed: 30 * hour, boot: "B")
        XCTAssertEqual(m.trusted - t0, Int64(Hearts.max) * Hearts.regenMs)
    }

    func testHeartsCannotBeWonByMovingTheClock() {
        let s = emptied(GameState(clock: start()))
        // A minute later the phone's clock says ten hours later: still no heart.
        let now = TrustedClock.advance(s.clock, wall: t0 + 10 * hour, elapsed: 5 * hour + min, boot: "A").trusted
        XCTAssertEqual(Hearts.now(s, now), 0)
        // After a real half hour, one heart.
        let later = TrustedClock.advance(s.clock, wall: t0 + 10 * hour, elapsed: 5 * hour + 30 * min, boot: "A").trusted
        XCTAssertEqual(Hearts.now(s, later), 1)
    }

    func testADayForwardAndARebootGivesAtMostAFullSetOfHearts() {
        let s = emptied(GameState(clock: start()))
        let m = TrustedClock.advance(s.clock, wall: t0 + 24 * hour, elapsed: 2 * min, boot: "B")
        XCTAssertEqual(m.trusted - s.clock!.trusted, Int64(Hearts.max) * Hearts.regenMs)
        XCTAssertEqual(Hearts.now(s, m.trusted), Hearts.max)
        // ...and it does not buy a second day of purchases.
        XCTAssertEqual(TrustedClock.day(m.trusted), TrustedClock.day(t0 + 3 * hour))
    }

    func testTheShopDayDoesNotMoveWithThePhonesDate() {
        var s = emptied(GameState(talents: 500, clock: start()))
        let day = TrustedClock.day(s.clock!.trusted)
        for _ in 0..<3 { s = HeartShop.buy(s, s.clock!.trusted, day) }
        // The phone's date is moved a day ahead a minute later: the trusted day is unchanged, the limit holds.
        let m = TrustedClock.advance(s.clock, wall: t0 + 24 * hour + min, elapsed: 5 * hour + min, boot: "A")
        XCTAssertEqual(TrustedClock.day(m.trusted), day)
        XCTAssertEqual(HeartShop.status(s, m.trusted, TrustedClock.day(m.trusted)), .dayLimit)
    }

    func testChangingTheTimeZoneDoesNotResetTheDailyLimit() {
        let before = NSTimeZone.default
        defer { NSTimeZone.default = before }
        var s = emptied(GameState(talents: 500, clock: start()))
        NSTimeZone.default = TimeZone(identifier: "Pacific/Auckland")!
        let day = TrustedClock.day(s.clock!.trusted)
        for _ in 0..<3 { s = HeartShop.buy(s, s.clock!.trusted, day) }
        // The same instant, seen from every zone, is the same shop day.
        for zone in ["America/Los_Angeles", "Europe/Amsterdam", "Pacific/Kiritimati", "UTC"] {
            NSTimeZone.default = TimeZone(identifier: zone)!
            XCTAssertEqual(TrustedClock.day(s.clock!.trusted), day, zone)
            XCTAssertEqual(HeartShop.status(s, s.clock!.trusted, TrustedClock.day(s.clock!.trusted)), .dayLimit, zone)
        }
        // The day turns over at 00:00 UTC.
        XCTAssertEqual(TrustedClock.day(Int64(day + 1) * 24 * hour), day + 1)
        XCTAssertEqual(TrustedClock.day(Int64(day + 1) * 24 * hour - 1), day)
    }

    func testSurvivesAForceQuitThroughTheSavedState() throws {
        var s = GameState(clock: start())
        s = Hearts.lose(s, s.clock!.trusted)
        let saved = try JSONEncoder().encode(s)
        // The app is killed and opened again 40 minutes later, same boot, phone clock moved a day ahead.
        let back = try JSONDecoder().decode(GameState.self, from: saved)
        XCTAssertNotNil(back.clock)
        let now = TrustedClock.advance(back.clock, wall: t0 + 24 * hour, elapsed: 5 * hour + 40 * min, boot: "A").trusted
        XCTAssertEqual(now, t0 + 40 * min)
        XCTAssertEqual(Hearts.now(back, now), Hearts.max)
        XCTAssertEqual(Hearts.now(back, t0 + 10 * min), Hearts.max - 1)
    }

    func testOldSavedStatesWithoutAClockStillLoad() throws {
        let s = try JSONDecoder().decode(GameState.self, from: Data(#"{"talents":40,"hearts":2,"heartsSince":123}"#.utf8))
        XCTAssertNil(s.clock)
        XCTAssertEqual(s.talents, 40)
        XCTAssertEqual(s.heartsBoughtToday, 0)
    }

    /** A clock the test moves by hand, to drive the store as the phone would. */
    private final class FakeClock: ClockSource {
        var wallMs: Int64, elapsedMs: Int64, bootId: String?
        init(wall: Int64, elapsed: Int64, boot: String?) { wallMs = wall; elapsedMs = elapsed; bootId = boot }
        func wall() -> Int64 { wallMs }
        func elapsed() -> Int64 { elapsedMs }
        func boot() -> String? { bootId }
    }

    func testTheStoreRunsOnTheTrustedClockAndClampsAHeartTimerAhead() {
        let clock = FakeClock(wall: t0, elapsed: 5 * hour, boot: "A")
        let store = GameStore(file: nil, clock: clock)
        for _ in 0..<Hearts.max { store.loseHeart() }
        XCTAssertEqual(store.heartsNow(), 0)
        // Clock forward ten hours, one real minute: still nothing.
        clock.wallMs = t0 + 10 * hour; clock.elapsedMs = 5 * hour + min
        XCTAssertEqual(store.heartsNow(), 0)
        // Clock forward a day and a reboot: one full set at most, never more.
        clock.wallMs = t0 + 24 * hour; clock.elapsedMs = 2 * min; clock.bootId = "B"
        XCTAssertEqual(store.heartsNow(), Hearts.max)
        XCTAssertLessThanOrEqual(store.trustedNow() - t0, Int64(Hearts.max) * Hearts.regenMs + min)
    }

    func testAHeartTimerNeverStartsAfterTheTrustedClock() throws {
        // A document saved with a heart timer far ahead (a clock that was set forward under an older version).
        let ahead = #"{"hearts":2,"heartsSince":\#(t0 + 10 * 3_600_000)}"#
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("game-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        try Data(ahead.utf8).write(to: file)
        let clock = FakeClock(wall: t0, elapsed: 5 * hour, boot: "A")
        let store = GameStore(file: file, clock: clock)
        store.keepMistakes([]) // any saved change clamps it
        XCTAssertEqual(store.state.heartsSince, t0)
        clock.wallMs = t0 + 30 * min; clock.elapsedMs = 5 * hour + 30 * min
        XCTAssertEqual(store.heartsNow(), 3)
    }
}
