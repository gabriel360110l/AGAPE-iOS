import SwiftUI

/**
 * Launch arguments for the screenshots of the CI run (tools/ci_screenshots.sh): they hold an animation at one moment or
 * open a page, which `simctl` cannot do otherwise. Read only from the process's own arguments, and only in debug builds.
 */
enum LaunchArguments {
    /** `-agape_hold_splash_ms 300`: the logo at the start stands still there and never gives way to the app. */
    static let holdSplashMs: Double? = number("agape_hold_splash_ms")
    /** `-agape_ready_file <path>`: an empty file is written there once the logo has given way, so the script knows when to look. */
    static func logoIsGone() {
        if let path = text("agape_ready_file") { FileManager.default.createFile(atPath: path, contents: nil) }
    }
    /** `-agape_hold_opening_ms 1500`: the opening stands still there. */
    static let holdOpeningMs: Double? = number("agape_hold_opening_ms")
    /** `-agape_hold_church CATHOLIC -agape_hold_church_ms 2600`: that Church's transition stands still there. */
    static let holdChurch: Tradition? = text("agape_hold_church").flatMap(Tradition.init(rawValue:))
    static let holdChurchMs: Double? = number("agape_hold_church_ms")
    /** `-agape_open_link agape://bible/GEN/1` */
    static let openLink: URL? = text("agape_open_link").flatMap(URL.init(string:))
    /** `-agape_open_link_delay 5`: the link is opened after that many seconds, as if tapped once the opening is gone. */
    static let openLinkDelay: Double = number("agape_open_link_delay") ?? 0
    /** `-agape_bible_church YES`: the Bible tab starts on its Church half. */
    static let bibleChurch: Bool = text("agape_bible_church") == "YES"
    /** `-agape_settings YES`: Settings is open. */
    static let settings: Bool = text("agape_settings") == "YES" || about != nil
    /** `-agape_about pictures`: Settings opens at that page of About AGAPE (`YES`: at its buttons). */
    static let about: String? = text("agape_about")
    /** `-agape_search bread`: the Search tab starts with those words. */
    static let search: String = text("agape_search") ?? ""
    /** `-agape_page_at 1`: Home, Prayer, an hour, a Church page, a struggle or About AGAPE starts at its foot (0.5: half way). */
    static let pageAt: UnitPoint? = number("agape_page_at").map { UnitPoint(x: 0.5, y: $0) }
    /** `-agape_reader_folded YES`: the reader's bars start folded. */
    static let readerFolded: Bool = text("agape_reader_folded") == "YES"
    /** `-agape_text_size YES`: the reader opens with the slider for the text size under its button. */
    static let textSize: Bool = text("agape_text_size") == "YES"
    /** `-agape_short_hour YES`: an hour of the Agpeya opens in its short version; `ASK` shows the notice first. */
    static let shortHour: String? = text("agape_short_hour")
    /** `-agape_rosary_step 20`: the Rosary opens on that step. */
    static let rosaryStep: Int? = number("agape_rosary_step").map(Int.init)

    private static func text(_ key: String) -> String? {
        #if DEBUG
        return UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)[key].map { "\($0)" }
        #else
        return nil
        #endif
    }

    private static func number(_ key: String) -> Double? { text(key).flatMap(Double.init) }
}
