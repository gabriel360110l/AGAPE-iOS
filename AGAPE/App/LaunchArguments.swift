import Foundation

/**
 * Launch arguments for the screenshots of the CI run (tools/ci_screenshots.sh): they hold an animation at one moment or
 * open a page, which `simctl` cannot do otherwise. Read only from the process's own arguments, and only in debug builds.
 */
enum LaunchArguments {
    /** `-agape_hold_opening_ms 1500`: the opening stands still there. */
    static let holdOpeningMs: Double? = number("agape_hold_opening_ms")
    /** `-agape_hold_church CATHOLIC -agape_hold_church_ms 2600`: that Church's transition stands still there. */
    static let holdChurch: Tradition? = text("agape_hold_church").flatMap(Tradition.init(rawValue:))
    static let holdChurchMs: Double? = number("agape_hold_church_ms")
    /** `-agape_open_link agape://bible/GEN/1` */
    static let openLink: URL? = text("agape_open_link").flatMap(URL.init(string:))
    /** `-agape_open_link_delay 5`: the link is opened after that many seconds, as if tapped once the opening is gone. */
    static let openLinkDelay: Double = number("agape_open_link_delay") ?? 0
    /** `-agape_reader_folded YES`: the reader's bars start folded. */
    static let readerFolded: Bool = text("agape_reader_folded") == "YES"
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
