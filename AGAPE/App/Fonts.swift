import CoreText
import Foundation

/**
 * The bundled variable fonts (the .ttf files in Fonts, copied from the Android app), registered for this process one
 * at a time when a text first asks for that family, instead of all six (about 4 MB) before the first frame. The
 * rest are registered in the background right after launch.
 */
enum Fonts {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var registered = Set<String>()

    /** The file of each family. */
    static func file(_ font: AgapeFont) -> String {
        switch font {
        case .sourceSans: "source_sans"
        case .literata: "literata"
        case .cormorant: "cormorant_garamond"
        case .ebGaramond: "eb_garamond"
        case .cinzel: "cinzel"
        case .lora: "lora"
        }
    }

    /** Registers the family's file the first time it is asked for; cheap afterwards. Safe from any thread. */
    static func ensure(_ font: AgapeFont) { ensureFile(file(font)) }

    /** Registers the font file `name`.ttf the first time it is asked for. */
    static func ensureFile(_ name: String) {
        lock.lock(); defer { lock.unlock() }
        guard !registered.contains(name) else { return }
        registered.insert(name)
        guard let url = Bundle.main.url(forResource: name, withExtension: "ttf") else { return }
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    /** Registers the families not asked for yet, off the main thread and off the few threads that all tasks share. */
    static func registerRestInBackground() {
        DispatchQueue.global(qos: .utility).async {
            for font in [AgapeFont.sourceSans, .literata, .cormorant, .ebGaramond, .cinzel, .lora] { Fonts.ensure(font) }
        }
    }
}
