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
    /** `-agape_reader_folded YES`: the reader's bars start folded. */
    static let readerFolded: Bool = text("agape_reader_folded") == "YES"

    private static func text(_ key: String) -> String? {
        #if DEBUG
        return UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain)[key].map { "\($0)" }
        #else
        return nil
        #endif
    }

    private static func number(_ key: String) -> Double? { text(key).flatMap(Double.init) }
}
