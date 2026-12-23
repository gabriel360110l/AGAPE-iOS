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

    /** At a size from which neither the smallest nor the largest of these steps passes the app's own limits. */
    func testEveryStepOfThePhoneIsLargerThanTheOneBefore() {
        let sizes = DynamicTypeSize.allCases.filter { $0 <= .xxxLarge }.map { size(1.1, $0) }
        XCTAssertEqual(sizes, sizes.sorted())
        XCTAssertEqual(Set(sizes).count, sizes.count)
    }

    /** The small headings above a card or a list. */
    func testSmallHeadingsFollowThePhoneOnly() {
        XCTAssertEqual(AgapeTheme.phoneScale(.small), 1, accuracy: 0.001)
        XCTAssertEqual(AgapeTheme.phoneScale(.large), 1, accuracy: 0.001)
        XCTAssertEqual(AgapeTheme.phoneScale(.xxLarge), 21 / 17, accuracy: 0.001)
        XCTAssertEqual(AgapeTheme.phoneScale(.accessibility5), 1.35, accuracy: 0.001)
        func heading(app: CGFloat, phone: CGFloat) -> CGFloat {
            AgapeTheme(style: .navyCream, dark: false, fontScale: app, phoneScale: phone, language: .dutch).type.kicker.size
        }
        XCTAssertEqual(heading(app: 1.6, phone: 1), 11.5, accuracy: 0.001)
        XCTAssertEqual(heading(app: 1.6, phone: 1.2), 13.8, accuracy: 0.001)
    }

    /** The longest words are wider than a phone in large letters; they broke off in the middle. */
    @MainActor
    func testATitleKeepsItsWordsWhole() {
        let role = AgapeTheme(style: .navyCream, dark: false, fontScale: 1.6, language: .dutch).type.displaySmall
        func height(_ title: String, width: CGFloat) -> CGFloat {
            UIHostingController(rootView: TitleText(title, role)).sizeThatFits(in: CGSize(width: width, height: 2000)).height
        }
        let line = height("Amen", width: 360)
        XCTAssertGreaterThan(TitleText.widestWord(of: "Het Gewetensonderzoek", in: role), 360)
        XCTAssertLessThan(height("Gewetensonderzoek", width: 360), line, "one line, in smaller letters")
        XCTAssertGreaterThan(height("Gewetensonderzoek", width: 360), line * 0.7, "and no smaller than it has to be")
        XCTAssertEqual(height("Gewetensonderzoek", width: 600), line, accuracy: 1, "as large as the others where there is room")
        XCTAssertGreaterThan(height("Heer Jezus Christus, Zoon van God", width: 360), line * 1.5, "words still go on to the next line")
    }

    /** A line may end after a hyphen, so the parts count by themselves. */
    @MainActor
    func testAHyphenEndsAWord() {
        let role = AgapeTheme(style: .navyCream, dark: false, fontScale: 1, language: .dutch).type.displaySmall
        XCTAssertLessThan(TitleText.widestWord(of: "Maria-Tenhemelopneming", in: role), TitleText.widestWord(of: "MariaTenhemelopneming", in: role))
        XCTAssertEqual(TitleText.widestWord(of: "", in: role), 1)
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
