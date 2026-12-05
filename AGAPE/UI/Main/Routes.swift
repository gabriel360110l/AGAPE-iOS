import Foundation
import Observation

/** The pages that open on top of a tab, like the Android routes. */
enum Route: Hashable {
    /** A chapter, optionally scrolled to a verse (0 = the top). Deep link: agape://bible/JHN/3?verse=16 */
    case reader(book: String, chapter: Int, verse: Int = 0)
    /** An hour or service of the prayer book. Deep link: agape://prayer/vespers */
    case hour(String)
    /** One prayer from prayers_extra.json. */
    case prayerText(String)
    /** The Church: an article, the councils, one council, the Fathers, one Father, the heads of the churches. */
    case article(String)
    case councils
    case council(String)
    case fathers
    case father(String)
    case leaders
    /** The Saints section: all saints by group, and one saint. */
    case saints
    case saint(String)
    /** The prayer rope for the Jesus Prayer. */
    case chotki
    /** How the Church fasts: today's rule, the seasons and why. */
    case fasting
    /** My day of prayer: the hours and their bells, the sun, own moments, the beads (PrayerDayScreen.kt). */
    case prayerDay
    /** Remembered in prayer: the names read at the end of every hour (IntentionsScreen.kt). */
    case intentions
    case plans
    case plan(String)
    case planDay(plan: String, day: Int)
    /** A quiz by key (`chapter:MAT.1`, `book:MRK`, `plan:<id>:<day>`, `council:<id>`); from a plan day it completes that day. */
    case quiz(key: String, title: String, plan: String = "", day: Int = 0)
    /** The Bible Journey's play page: the scene where the reader stands, the next stop and the stop of the day. Deep link: agape://journey */
    case journey
    /** The Bible Journey's map: the path through the eight worlds. */
    case journeyMap
    /** The Journey's card collection, "My cards"; `open` names a card shown at once (agape://journey/cards/x.abel). */
    case journeyCards(open: String = "", back: Bool = false)
    /** A Journey level ("GEN.1", "MS.0.1"), or the review of earlier mistakes when `review` is set. */
    case journeyLevel(id: String, review: Bool = false)
}

enum AppTab: Hashable {
    case home, bible, calendar, prayer, search
}

/** Where each tab is in its own stack, so a tab keeps its place when you switch away and back. */
@Observable
final class Navigation {
    var tab: AppTab = .home
    var home: [Route] = []
    var bible: [Route] = []
    var calendar: [Route] = []
    var prayer: [Route] = []
    var search: [Route] = []

    /** Opens a chapter on the stack of the current tab. */
    func open(_ route: Route) {
        switch tab {
        case .home: home.append(route)
        case .bible: bible.append(route)
        case .calendar: calendar.append(route)
        case .prayer: prayer.append(route)
        case .search: search.append(route)
        }
    }

    /**
     * Puts `route` in place of the page on top of the current tab, so Back still goes to the page before it: the
     * Journey's "Next level" and "Go to my stop" do not pile up levels.
     */
    func replaceTop(with route: Route) {
        func swap(_ stack: inout [Route]) {
            if stack.isEmpty { stack.append(route) } else { stack[stack.count - 1] = route }
        }
        switch tab {
        case .home: swap(&home)
        case .bible: swap(&bible)
        case .calendar: swap(&calendar)
        case .prayer: swap(&prayer)
        case .search: swap(&search)
        }
    }

    /** agape://bible/JHN/3?verse=16, agape://home, agape://journey, agape://prayer/vespers, agape://plan/bible-1y */
    func handle(_ url: URL) {
        guard url.scheme == "agape" else { return }
        let parts = url.pathComponents.filter { $0 != "/" }
        switch url.host {
        case "home": tab = .home
        case "journey":
            // agape://journey, from the Journey's invitation: its play page on Home.
            tab = .home
            home = [.journey]
            // agape://journey/cards, or agape://journey/cards/x.abel?side=back with one card open.
            if parts.first == "cards" {
                let side = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "side" }?.value
                home.append(.journeyCards(open: parts.count > 1 ? parts[1] : "", back: side == "back"))
            }
        case "fasting":
            tab = .prayer
            prayer = [.fasting]
        case "prayer":
            tab = .prayer
            if let id = parts.first { prayer = [.hour(id)] }
        case "plan":
            // agape://plan/<id>, from the daily reading-plan reminder.
            tab = .home
            if let id = parts.first { home = [.plan(id)] }
        case "bible":
            tab = .bible
            if parts.count >= 2, let chapter = Int(parts[1]) {
                let verse = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "verse" }?.value.flatMap(Int.init) ?? 0
                bible = [.reader(book: parts[0].uppercased(), chapter: chapter, verse: verse)]
            }
        default: break
        }
    }
}
