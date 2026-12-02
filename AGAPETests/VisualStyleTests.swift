import XCTest
@testable import AGAPE

/** The six styles: stored by their Android names, and named and described in English and Dutch. */
final class VisualStyleTests: XCTestCase {
    func testSixStylesInAndroidOrder() {
        XCTAssertEqual(VisualStyle.allCases.map(\.rawValue),
                       ["NAVY_CREAM", "CLASSIC_SACRED", "WARM_TERRACOTTA", "OLIVE_GOLD", "ROYAL_PLUM", "CLOISTER_SILVER"])
    }

    func testStoredValueReadsBack() {
        for s in VisualStyle.allCases { XCTAssertEqual(VisualStyle(rawValue: s.rawValue), s) }
    }

    func testEveryStyleHasNameAndDescriptionInBothLanguages() {
        for language in AppLanguage.allCases {
            for s in VisualStyle.allCases {
                for key in [s.nameKey, s.descriptionKey] {
                    XCTAssertNotEqual(Strings.shared.text(key, language), key, "\(key) missing in \(language)")
                }
            }
        }
        XCTAssertEqual(Strings.shared.text("style_olive", .dutch), "Olijf & Goud")
        XCTAssertEqual(Strings.shared.text("style_plum", .english), "Royal Plum")
        XCTAssertEqual(Strings.shared.text("style_cloister", .dutch), "Klooster & Zilver")
    }
}
