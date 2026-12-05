import SwiftUI
import XCTest
@testable import AGAPE

/** BookArtTest.kt: every book has its own scene, and the ink on the card's veil keeps 4.5:1 in every style. */
final class BookArtTests: XCTestCase {
    /** Every book of every tradition's canon has its own painted card, deuterocanonical books included. */
    func testEveryBookHasItsOwnScene() {
        let ids = ContentRepository().books.map(\.id)
        XCTAssertFalse(ids.isEmpty)
        let missing = ids.filter { !bookArtBooks.contains($0) }
        XCTAssertTrue(missing.isEmpty, "books without a scene: \(missing)")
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

    /** The painter's random numbers are Kotlin's Random(seed), number for number, so stars fall as on Android. */
    func testTheSeededRandomMatchesKotlin() {
        let r = KRandom(7)
        XCTAssertEqual([r.nextInt(), r.nextInt(), r.nextInt()], [-182312124, 11901178, -1941452650])
        XCTAssertEqual(r.nextFloat(), 0.37255895137786865, accuracy: 1e-9)
        XCTAssertEqual(r.nextInt(5), 2)
        XCTAssertEqual(r.nextInt(8), 5)
        let q = KRandom(-123456)
        XCTAssertEqual(q.nextInt(), -1794400236)
        XCTAssertEqual(q.nextInt(1000), 19)
    }

    /** Painting every scene, light and dark, at card size, never traps. */
    @MainActor
    func testEveryScenePaints() {
        for book in bookArtBooks.sorted() {
            for night in [false, true] {
                let view = Canvas { ctx, size in BookArtPainter.paint(book, night: night, in: ctx, size: size) }
                    .frame(width: 120, height: 102)
                XCTAssertNotNil(ImageRenderer(content: view).cgImage, book)
            }
        }
    }
}
