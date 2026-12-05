import XCTest
@testable import AGAPE

/** The Bible Journey's style tokens (GameStyleTest.kt): contrast at WCAG AA, the pace of motion, earth-pigment medallions. */
final class GameStyleTests: XCTestCase {
    private func channel(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    private func lum(_ c: GameRGB) -> Double { 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b) }
    private func ratio(_ a: UInt32, _ b: UInt32) -> Double {
        let x = lum(GameRGB(argb: a)), y = lum(GameRGB(argb: b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    func testEveryTextColourMeetsAaOnItsGround() {
        let failures = gameContrastPairs.compactMap { p -> String? in
            let r = ratio(p.text, p.ground)
            return r < p.min ? "\(p.name): \(String(format: "%.2f", r)) < \(p.min)" : nil
        }
        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
    }

    func testTheMainGroundsAreChecked() {
        let grounds = Set(gameContrastPairs.map(\.ground))
        let a = GameColors.ARGB.self
        for g in [a.parchment, a.parchmentShade, a.crimson, a.vellumNight, a.vellumNightRaised] {
            XCTAssertTrue(grounds.contains(g), "ground \(String(g, radix: 16)) has no text checked on it")
        }
        XCTAssertTrue(gameContrastPairs.allSatisfy { $0.ground >> 24 == 0xFF && $0.text >> 24 == 0xFF })
    }

    func testLeafGoldStaysAsItWas() {
        // The gold of the existing drawings (JourneyArt's frames) is the token, unchanged.
        XCTAssertEqual(GameColors.ARGB.gold, 0xFFE9B949)
    }

    func testThePathIconsAreChecked() {
        let names = gameContrastPairs.map(\.name)
        for n in ["onPathCurrent/pathCurrent", "pathIconDone/pathWalked (icon)", "pathIconIdle/pathStone (icon)"] {
            XCTAssertTrue(names.contains(n), n)
        }
    }

    func testFullMotionKeepsItsDurations() {
        let m = GameMotion.full
        XCTAssertEqual(m.duration(GameDurations.long), GameDurations.long)
        XCTAssertEqual(m.duration(GameDurations.breath, .ambient), GameDurations.breath)
        XCTAssertEqual(m.stagger(2), GameDurations.stagger * 2)
        XCTAssertTrue(m.loops)
        XCTAssertEqual(m.speed, 1)
    }

    func testReducedMotionIsShortOrNone() {
        let m = GameMotion.reducedMotion
        XCTAssertEqual(m.duration(GameDurations.breath, .ambient), 0)
        XCTAssertEqual(m.duration(GameDurations.long, .transition), GameDurations.reducedMax)
        XCTAssertEqual(m.duration(GameDurations.tap, .feedback), GameDurations.tap)
        XCTAssertLessThanOrEqual(m.duration(GameDurations.medium, .feedback), GameDurations.reducedMax)
        XCTAssertEqual(m.stagger(5), 0)
        XCTAssertFalse(m.loops)
        XCTAssertEqual(m.speed, 0)
        XCTAssertEqual(m.stillProgress, 1)
    }

    func testMedallionColoursAreEarthPigmentsNotScreenColours() {
        let all = medallionColours
        XCTAssertGreaterThan(all.count, 20)
        for c in all { XCTAssertLessThanOrEqual(c.saturation, iconSaturation + 0.01, "\(c)") }
        // Noah's blue mantle stays blue, only quieter.
        let noah = GameRGB(argb: 0xFF3E6E9E)
        let toned = iconTone(noah)
        XCTAssertLessThan(toned.saturation, noah.saturation)
        XCTAssertGreaterThan(toned.b, toned.r)
        // A grey stays (almost) grey.
        XCTAssertLessThanOrEqual(iconTone(GameRGB(argb: 0xFF808080)).saturation, iconSaturation)
    }
}
