import SwiftUI
import UIKit

// The classical paintings behind the Bible (BibleArtAssets.kt, BookCardArt.kt, ChapterArt.kt): one painting per book
// on the Bible grid (Content/bible_art/books/<BOOK>.jpg) and one per stretch of Scripture above verse 1 of a chapter
// (Content/bible_art/banners/<SCENE>.jpg). They are synced from Android unchanged. They are decoration only:
// VoiceOver passes over them and reads the card's name. At night they lie under a thin dusk veil, so the grid never
// glares in dark mode.

/** Loads the paintings off the main thread and keeps the decoded ones in a small memory cache. */
enum BibleArt {
    static let booksFolder = "bible_art/books"
    static let bannersFolder = "bible_art/banners"

    /** The night veil over a painting: the same dusk as Android. */
    static let dusk = Color(red: 0x0D / 255, green: 0x12 / 255, blue: 0x22 / 255)

    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 24 * 1024 * 1024
        return c
    }()

    static func path(book: String) -> String { "\(booksFolder)/\(book).jpg" }
    static func path(scene: ChapterScene) -> String { "\(bannersFolder)/\(scene.artName).jpg" }

    static func exists(_ path: String) -> Bool { ContentFiles.url(path) != nil }

    static func cached(_ path: String) -> UIImage? { cache.object(forKey: path as NSString) }

    /** Decodes the painting at `path` (once; later calls come from the cache). Nil when the file is not there. */
    static func load(_ path: String) async -> UIImage? {
        if let hit = cached(path) { return hit }
        let image: UIImage? = await Task.detached(priority: .userInitiated) {
            guard let url = ContentFiles.url(path), let raw = UIImage(contentsOfFile: url.path) else { return nil }
            // Decode now, here in the background, instead of on the main thread at the first draw.
            return raw.preparingForDisplay() ?? raw
        }.value
        if let image {
            let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
            cache.setObject(image, forKey: path as NSString, cost: cost)
        }
        return image
    }
}

extension ChapterScene {
    /** The file name of the scene's banner painting, as on Android (the enum's name: BURNING_BUSH). */
    var artName: String {
        switch self {
        case .eden: "EDEN"
        case .flood: "FLOOD"
        case .tents: "TENTS"
        case .joseph: "JOSEPH"
        case .burningBush: "BURNING_BUSH"
        case .sinai: "SINAI"
        case .land: "LAND"
        case .psalms: "PSALMS"
        case .wisdom: "WISDOM"
        case .prophets: "PROPHETS"
        case .galilee: "GALILEE"
        case .pascha: "PASCHA"
        case .acts: "ACTS"
        case .epistles: "EPISTLES"
        case .revelation: "REVELATION"
        }
    }
}

/** A painting from Content/bible_art, cropped to fill the place it is given and no more, with the dusk veil at night. */
struct BibleArtImage: View {
    @Environment(\.agape) private var theme
    let path: String
    /** How much dusk lies over the painting in dark mode. */
    var nightVeil: Double = 0.28

    @State private var image: UIImage?

    var body: some View {
        let c = theme.colors
        // The card's own sunken colour, for while the painting is read and for a book without one. The painting lies over
        // it: beside it, it would ask for all of its own width and make the card wider than its column.
        c.surfaceSunken
            .overlay {
                if let image = image ?? BibleArt.cached(path) {
                    Image(uiImage: image).resizable().scaledToFill().allowsHitTesting(false)
                }
            }
            .overlay { if c.isDark { BibleArt.dusk.opacity(nightVeil) } }
            .clipped()
            .accessibilityHidden(true)
            .task(id: path) { image = await BibleArt.load(path) }
    }
}

/** The painted scene of `book` behind its card on the Bible grid (BookCardArt.kt). */
struct BookArtView: View {
    let book: String

    var body: some View {
        BibleArtImage(path: BibleArt.path(book: book))
    }
}

/** The banner above verse 1 of a chapter: a wide painting with rounded corners (ChapterArt.kt). */
struct ChapterBanner: View {
    let book: String
    let chapter: Int
    var height: CGFloat = 148

    var body: some View {
        BibleArtImage(path: BibleArt.path(scene: ChapterScenes.of(book, chapter)), nightVeil: 0.25)
            .frame(maxWidth: .infinity).frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/** The veil under a book card's name: one flat layer of the card's own colour, so the name always reads. */
enum BookCardVeil {
    /** How much of the card colour lies over the picture under the name, chapter count and progress bar. */
    static let alpha = 0.9

    static func color(_ surface: Color) -> Color { surface.opacity(alpha) }

    /** What the veil looks like over a `backdrop` pixel of the picture (source-over in sRGB, as Compose's compositeOver). */
    static func over(_ surface: Color, _ backdrop: Color) -> Color {
        let env = EnvironmentValues()
        let s = surface.resolve(in: env), b = backdrop.resolve(in: env)
        let a = alpha * Double(s.opacity)
        func mix(_ x: Float, _ y: Float) -> Double { Double(x) * a + Double(y) * (1 - a) }
        return Color(.sRGB, red: mix(s.red, b.red), green: mix(s.green, b.green), blue: mix(s.blue, b.blue), opacity: 1)
    }
}
