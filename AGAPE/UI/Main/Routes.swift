import Foundation
import Observation

/** The pages that open on top of a tab, like the Android routes. They are kept between launches (Places.swift). */
enum Route: Hashable, Codable {
    /**
     * A chapter, optionally brought to a verse that lights up (0 = the top). `at` is the verse that stood at the top of the
     * page when the app closed: the chapter opens there again, and nothing lights up. Deep link: agape://bible/JHN/3?verse=16
     */
    case reader(book: String, chapter: Int, verse: Int = 0, at: Int = 0)
    /** "Meaning & Church Fathers" of a chapter, opened at one of its three parts. */
    case meaning(book: String, chapter: Int, part: MeaningPart = .short)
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
    /** "What are you struggling with?": the seven capital sins and other struggles, and the page of one of them. */
    case struggles
    case struggle(String)
    case plans
    case plan(String)
    case planDay(plan: String, day: Int)
    /** A quiz by key (`chapter:MAT.1`, `book:MRK`, `plan:<id>:<day>`, `council:<id>`); from a plan day it completes that day. */
    case quiz(key: String, title: String, plan: String = "", day: Int = 0)
    /** The verse of one day as a picture ("2026-12-21"); `pick` opens the photo picker at once (VerseDayScreen.kt). */
    case verseDay(date: String, pick: Bool)
    /** The verse of every day of the past year (VerseArchiveScreen.kt). */
    case verseArchive
}

enum AppTab: String, Codable {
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

    /** Starts on Home, or at the place where the app was closed. */
    init(_ place: LastPlace? = nil) {
        guard let place else { return }
        tab = place.tab
        self[place.tab] = place.pages
    }

    /** The pages open on a tab. */
    private subscript(_ tab: AppTab) -> [Route] {
        get {
            switch tab {
            case .home: home
            case .bible: bible
            case .calendar: calendar
            case .prayer: prayer
            case .search: search
            }
        }
        set {
            switch tab {
            case .home: home = newValue
            case .bible: bible = newValue
            case .calendar: calendar = newValue
            case .prayer: prayer = newValue
            case .search: search = newValue
            }
        }
    }

    /** What is on screen, to open again on the next launch. */
    var place: LastPlace { LastPlace(tab: tab, pages: self[tab]) }

    /** Opens a page on the stack of the current tab. */
    func open(_ route: Route) { self[tab].append(route) }

    /** Back to the current tab's own page. */
    func popToRoot() { self[tab] = [] }

    /** agape://bible/JHN/3?verse=16, agape://home, agape://prayer, agape://prayer/vespers, agape://rope, agape://plan/bible-1y */
    func handle(_ url: URL) {
        guard url.scheme == "agape" else { return }
        let parts = url.pathComponents.filter { $0 != "/" }
        switch url.host {
        case "home", "journey":
            // agape://journey comes from an old Journey invitation: the game now lives in its own app, so Home opens.
            tab = .home
            home = []
        case "fasting":
            tab = .prayer
            prayer = [.fasting]
        case "prayer":
            tab = .prayer
            prayer = parts.first.map { [.hour($0)] } ?? []
        case "rope":
            tab = .prayer
            prayer = [.chotki]
        case "plan":
            // agape://plan/<id>, from the daily reading-plan reminder.
            tab = .home
            if let id = parts.first { home = [.plan(id)] }
        case "bible":
            tab = .bible
            if parts.count >= 2, let chapter = Int(parts[1]) {
                let verse = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "verse" }?.value.flatMap(Int.init) ?? 0
                // A link may still name the old book Psalm 151.
                let book = parts[0].uppercased()
                bible = [.reader(book: Psalm151.book(book), chapter: Psalm151.chapter(book, chapter), verse: verse)]
            }
        default: break
        }
    }
}
