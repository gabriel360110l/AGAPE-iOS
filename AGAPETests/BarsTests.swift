import XCTest
@testable import AGAPE

/** The reader's bars (BarsTest.kt and ReaderBarsTest.kt). The scroll offset grows while reading on, unlike on Android. */
final class BarsTests: XCTestCase {
    private let rows: [CGFloat] = [288, 328, 361, 398]
    private let steps: [CGFloat] = (0...200).map { CGFloat($0) / 200 }

    func testBarsFoldOnReadingOnAndOpenOnScrollingBack() {
        var f = ScrollFold(threshold: 40)
        XCTAssertNil(f.onScroll(20))
        XCTAssertEqual(f.onScroll(25), true)
        XCTAssertNil(f.onScroll(-30))
        XCTAssertEqual(f.onScroll(-15), false)
        XCTAssertNil(f.onScroll(0))
    }

    func testAfterATapTheNextPixelDoesNotFoldTheBarsAgain() {
        var f = ScrollFold(threshold: 40)
        XCTAssertEqual(f.onScroll(500), true)
        f.reset()
        XCTAssertNil(f.onScroll(5))
        XCTAssertEqual(f.onScroll(40), true)
    }

    func testThePillNeverTouchesTheTabsOrTheirBubbles() {
        for row in rows {
            for t in steps {
                let pill = BarGeometry.pill(t, row: row)
                XCTAssertLessThanOrEqual(pill.width, row)
                if pill.bottom >= BarGeometry.tabBar { continue } // still above the tabs' row
                let left = (row - pill.width) / 2
                XCTAssertGreaterThanOrEqual(left - BarGeometry.glassWidth(t, row: row), 11.99, "row \(row), fold \(t)")
                XCTAssertGreaterThanOrEqual(left - BarGeometry.tabBar, 11.99, "row \(row), fold \(t)")
            }
        }
    }

    func testFoldedThePillIsCentredOnTheBubblesAndOpenItFillsTheRow() {
        for row in rows {
            let folded = BarGeometry.pill(1, row: row)
            XCTAssertEqual(folded.bottom + folded.height / 2, BarGeometry.tabBar / 2, accuracy: 0.01)
            XCTAssertGreaterThanOrEqual(folded.width, 120)
            XCTAssertEqual(BarGeometry.pill(0, row: row), BarGeometry.Pill(width: row, height: 56, bottom: 76))
        }
    }

    func testOvershootOfTheSpringIsClamped() {
        XCTAssertEqual(BarGeometry.pill(1, row: 328), BarGeometry.pill(1.08, row: 328))
        XCTAssertEqual(BarGeometry.pill(0, row: 328), BarGeometry.pill(-0.08, row: 328))
        XCTAssertEqual(BarGeometry.glassWidth(1.08, row: 328), BarGeometry.tabBar)
    }

    func testMarkAsReadWaitsForRealReading() {
        XCTAssertEqual(ReadGate.minReadMs(words: 0), ReadGate.minReadMs)
        XCTAssertEqual(ReadGate.minReadMs(words: 700), 60_000)
        XCTAssertEqual(ReadGate.minReadMs(words: 10_000), ReadGate.maxReadMs)
        XCTAssertFalse(ReadGate.open(readMs: 60_000, endMs: 1_000, words: 700))
        XCTAssertFalse(ReadGate.open(readMs: 30_000, endMs: 2_000, words: 700))
        XCTAssertTrue(ReadGate.open(readMs: 60_000, endMs: 1_500, words: 700))
        XCTAssertEqual(ReadGate.progress(readMs: 30_000, endMs: 9_000, words: 700), 0.5, accuracy: 0.001)
    }

    func testThePillShowsWhatCanBeDoneNow() {
        XCTAssertEqual(pillMode(atEnd: false, isRead: false, gateOpen: true, justMarked: false), .chapter)
        XCTAssertEqual(pillMode(atEnd: true, isRead: false, gateOpen: false, justMarked: false), .locked)
        XCTAssertEqual(pillMode(atEnd: true, isRead: false, gateOpen: true, justMarked: false), .ready)
        XCTAssertEqual(pillMode(atEnd: true, isRead: true, gateOpen: true, justMarked: true), .done)
        XCTAssertEqual(pillMode(atEnd: true, isRead: true, gateOpen: true, justMarked: false), .chapter)
    }
}
