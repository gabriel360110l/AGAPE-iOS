import SwiftUI
import XCTest
@testable import AGAPE

/** BookArtTest.kt: the ink on the card's veil keeps 4.5:1 in every style; and a painting stays within its card. */
final class BookArtTests: XCTestCase {
    /** A painting is wider than a card is; it is cut off there and never makes the card wider than its column. */
    @MainActor
    func testAPaintingTakesTheRoomOfItsCardAndNoMore() async {
        let path = BibleArt.path(book: "GEN"), card = CGSize(width: 165, height: 140)
        let painting = await BibleArt.load(path)
        XCTAssertNotNil(painting)
        let size = UIHostingController(rootView: BibleArtImage(path: path)).sizeThatFits(in: card)
        XCTAssertEqual(size.width, card.width, accuracy: 0.5)
        XCTAssertEqual(size.height, card.height, accuracy: 0.5)
    }

    private func luminance(_ color: Color) -> Double {
        let r = color.resolve(in: EnvironmentValues())
        return 0.2126 * Double(r.linearRed) + 0.7152 * Double(r.linearGreen) + 0.0722 * Double(r.linearBlue)
    }

    private func ratio(_ a: Color, _ b: Color) -> Double {
        let x = luminance(a), y = luminance(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    /**
     * The name (ink) and the chapter count (inkMuted) on the veil keep 4.5:1 in every style, light and dark (and dark
     * on real black), whatever the picture shows under the veil: checked over pure black and pure white.
     */
    func testInkOnTheVeilMeetsAAInEveryStyle() {
        var failures: [String] = []
        for style in VisualStyle.allCases {
            for dark in [false, true] {
                var palettes = [Palettes.of(style, dark: dark)]
                if dark { palettes.append(Palettes.of(style, dark: true).trueBlack()) }
                for p in palettes {
                    for (backdropName, backdrop) in [("black", Color.black), ("white", Color.white)] {
                        let ground = BookCardVeil.over(p.surface, backdrop)
                        for (role, ink) in [("ink", p.ink), ("inkMuted", p.inkMuted)] {
                            let r = ratio(ink, ground)
                            if r < 4.5 { failures.append("\(style) \(dark ? "dark" : "light") \(role) over \(backdropName): \(String(format: "%.2f", r))") }
                        }
                    }
                }
            }
        }
        XCTAssertTrue(failures.isEmpty, failures.joined(separator: "\n"))
    }
}
