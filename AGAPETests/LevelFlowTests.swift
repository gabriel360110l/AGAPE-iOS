import XCTest
@testable import AGAPE

/** The order of a level, without a screen (LevelFlowTest.kt). */
final class LevelFlowTests: XCTestCase {
    func testALevelOpensWhereItShould() {
        XCTAssertEqual(LevelFlow.start(review: true, hearts: 0, milestone: false, chapter: 0).phase, .play)
        XCTAssertEqual(LevelFlow.start(review: false, hearts: 0, milestone: false, chapter: 3).phase, .out)
        XCTAssertEqual(LevelFlow.start(review: false, hearts: 5, milestone: false, chapter: 3).phase, .intro)
        XCTAssertEqual(LevelFlow.start(review: false, hearts: 5, milestone: true, chapter: 0).phase, .play)
    }

    func testAChoiceIsKeptUntilCheckedAndThenFixed() {
        var f = LevelFlow.start(review: false, hearts: 5, milestone: false, chapter: 1).play().respond([2])
        XCTAssertEqual(f.response, [2])
        f = f.check("GEN.1#0", right: true, review: false, practising: false)
        XCTAssertTrue(f.checked)
        XCTAssertEqual(f.respond([1]), f)
    }

    func testAWrongAnswerInTheLevelCountsOnceAndIsKept() {
        let f = LevelFlow(phase: .play).check("q1", right: false, review: false, practising: false)
        XCTAssertEqual(f.mistakes, 1)
        XCTAssertEqual(f.wrongIds, ["q1"])
        // Not in the review, not while practising, not when right.
        XCTAssertEqual(LevelFlow(phase: .play).check("q1", right: false, review: true, practising: false).mistakes, 0)
        XCTAssertEqual(LevelFlow(phase: .practice).check("q1", right: false, review: false, practising: true).mistakes, 0)
        XCTAssertEqual(LevelFlow(phase: .play).check("q1", right: true, review: false, practising: false).mistakes, 0)
    }

    func testNextGoesOnClearsTheAnswerAndEndsAtTheResult() {
        var f = LevelFlow(phase: .play, response: [1], checked: true)
        f = f.next("q0", wasRight: true, practising: false, total: 3, review: false, heartsNow: 5)
        XCTAssertEqual(f.index, 1)
        XCTAssertEqual(f.phase, .play)
        XCTAssertTrue(f.response.isEmpty)
        XCTAssertFalse(f.checked)
        f = f.next("q1", wasRight: true, practising: false, total: 3, review: false, heartsNow: 5)
        f = f.next("q2", wasRight: true, practising: false, total: 3, review: false, heartsNow: 5)
        XCTAssertEqual(f.phase, .result)
        XCTAssertEqual(f.index, 2)
    }

    func testWithoutHeartsTheLevelRestsButTheLastAnswerStillEndsIt() {
        let mid = LevelFlow(phase: .play, index: 0).next("q0", wasRight: false, practising: false, total: 3, review: false, heartsNow: 0)
        XCTAssertEqual(mid.phase, .out)
        XCTAssertEqual(mid.index, 1)
        let last = LevelFlow(phase: .play, index: 2).next("q2", wasRight: false, practising: false, total: 3, review: false, heartsNow: 0)
        XCTAssertEqual(last.phase, .result)
        // The review never runs out of hearts.
        XCTAssertEqual(LevelFlow(phase: .play).next("q0", wasRight: false, practising: false, total: 3, review: true, heartsNow: 0).phase, .play)
    }

    func testPracticeGoesRoundTheMissedQuestionsUntilAllAreRight() {
        var f = LevelFlow(phase: .out, index: 2, mistakes: 3, wrongIds: ["a", "b", "a"]).practise()
        XCTAssertEqual(f.phase, .practice)
        XCTAssertEqual(f.practiceIds, ["a", "b"])
        XCTAssertTrue(f.inPractice(2))
        XCTAssertFalse(f.inPractice(0))
        f = f.next("a", wasRight: false, practising: true, total: 5, review: false, heartsNow: 0)
        XCTAssertEqual(f.practiceIds, ["a", "b", "a"])
        XCTAssertEqual(f.practiceIndex, 1)
        f = f.next("b", wasRight: true, practising: true, total: 5, review: false, heartsNow: 0)
        XCTAssertEqual(f.practiceIndex, 2)
        f = f.next("a", wasRight: true, practising: true, total: 5, review: false, heartsNow: 0)
        // All answered, still no hearts: back to the rest page; practice never changes the level's own count.
        XCTAssertEqual(f.phase, .out)
        XCTAssertEqual(f.mistakes, 3)
        XCTAssertEqual(f.index, 2)
        XCTAssertEqual(LevelFlow(phase: .practice, practiceIds: ["a"]).next("a", wasRight: true, practising: true, total: 5, review: false, heartsNow: 1).phase, .play)
    }

    func testTheFlowSurvivesSaving() throws {
        let f = LevelFlow(phase: .practice, index: 3, response: [2, 0], checked: true, mistakes: 2, wrongIds: ["x", "y"], practiceIds: ["y"], practiceIndex: 0)
        XCTAssertEqual(try JSONDecoder().decode(LevelFlow.self, from: JSONEncoder().encode(f)), f)
    }
}

/** When the parts of the result come in (ResultTimingTest.kt). */
final class ResultTimingTests: XCTestCase {
    func testGloryComesAfterTheLastStar() {
        let m = GameMotion.full
        XCTAssertLessThan(ResultTiming.star(m, 0), ResultTiming.star(m, 1))
        XCTAssertLessThan(ResultTiming.star(m, 2), ResultTiming.glory(m))
        // Calm, but not slow: the whole moment is in place within about two seconds.
        XCTAssertLessThanOrEqual(ResultTiming.glory(m), 1_500)
    }

    func testTheLastStarHasLandedWithin900Ms() {
        let m = GameMotion.full
        XCTAssertEqual(ResultTiming.star(m, 0), 0)
        XCTAssertLessThanOrEqual(ResultTiming.star(m, 2) + ResultTiming.starMs, 900)
        XCTAssertLessThanOrEqual(ResultTiming.lastStarDone(m), ResultTiming.lastStarDoneMax)
        XCTAssertGreaterThanOrEqual(ResultTiming.glory(m), ResultTiming.lastStarDone(m))
    }

    func testWithReduceMotionEverythingIsThereAtOnce() {
        let m = GameMotion.reducedMotion
        for i in 0...2 { XCTAssertEqual(ResultTiming.star(m, i), 0) }
        XCTAssertEqual(ResultTiming.glory(m), 0)
    }
}
