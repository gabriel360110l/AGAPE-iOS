import CoreText
import Foundation

/** Registers the bundled variable fonts (the .ttf files in Fonts, copied from the Android app) for this process. */
enum Fonts {
    static func register() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in urls {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}
