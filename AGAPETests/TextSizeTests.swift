import SwiftUI
import XCTest
@testable import AGAPE

/** How large the letters are: the size chosen in the app and the one the phone is set to, together. */
final class TextSizeTests: XCTestCase {
    private func size(_ chosen: Double, _ phone: DynamicTypeSize) -> CGFloat { AgapeTheme.fontScale(chosen: chosen, phone: phone) }

    func testBothSizesCount() {
        XCTAssertEqual(size(1, .large), 1, accuracy: 0.001)
        XCTAssertEqual(size(1.2, .large), 1.2, accuracy: 0.001)
        XCTAssertEqual(size(1, .xxxLarge), 23 / 17, accuracy: 0.001)
        XCTAssertEqual(size(0.9, .xxxLarge), 0.9 * 23 / 17, accuracy: 0.001)
    }

    func testNoFurtherThanTheAppCanBeSetTo() {
        XCTAssertEqual(size(1, .accessibility5), 1.6, accuracy: 0.001)
        XCTAssertEqual(size(1.6, .xLarge), 1.6, accuracy: 0.001)
        XCTAssertEqual(size(0.85, .xSmall), 0.85, accuracy: 0.001)
    }

    func testEveryStepOfThePhoneIsLargerThanTheOneBefore() {
        let sizes = DynamicTypeSize.allCases.filter { $0 <= .accessibility1 }.map { size(0.95, $0) }
        XCTAssertEqual(sizes, sizes.sorted())
        XCTAssertEqual(Set(sizes).count, sizes.count)
    }

    func testRoomGrowsWithTheLetters() {
        func room(_ scale: CGFloat, share: CGFloat = 1) -> CGFloat {
            AgapeTheme(style: .navyCream, dark: false, fontScale: scale, language: .dutch).room(100, share)
        }
        XCTAssertEqual(room(1), 100, accuracy: 0.001)
        XCTAssertEqual(room(1.5), 150, accuracy: 0.001)
        XCTAssertEqual(room(1.5, share: 0.5), 125, accuracy: 0.001)
        // Nothing gets smaller than it is drawn.
        XCTAssertEqual(room(0.85), 100, accuracy: 0.001)
    }
}
