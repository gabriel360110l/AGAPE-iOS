import SwiftUI
import XCTest
@testable import AGAPE

/**
 * What opens over a page or before the app itself, the sheets and the first steps, and the counter that stands far down
 * an hour, each in a window of its own. None stays empty, and the CI run keeps a picture of each to look at, as nobody
 * taps them open there.
 */
@MainActor
final class SheetsTests: XCTestCase {
    func testSettings() async throws {
        let stage = try Stage { _ in QuickSettingsView() }
        defer { stage.close() }
        try await look(at: stage, "sheet-settings")
        await stage.scroll(to: 0.6)
        try await look(at: stage, "sheet-settings-further")
        await stage.scroll(to: 1)
        try await look(at: stage, "sheet-settings-end")
        stage.model.auth.signInLocallyWith("test")
        await stage.scroll(to: 1)
        try await look(at: stage, "sheet-settings-account")
        await stage.model.auth.signOut()
    }

    /** What opens over a page, on a phone set to very large letters. */
    func testSheetsInTheLargestLetters() async throws {
        let verse = try await john316()
        let sheets: [(name: String, sheet: AnyView)] = [
            ("settings", AnyView(QuickSettingsView())), ("day", AnyView(DayStatusSheet(day: CivilDate(), tradition: .easternOrthodox) {})),
            ("verse", AnyView(VerseSheet(verse: verse, openReference: { _, _, _ in }, openMeaning: {}))),
            ("picture", AnyView(VerseCardSheet(verses: [verse], reference: "Johannes 3:16"))),
            ("short-prayer", AnyView(ShortPrayerNotice(onConfirm: { _ in }, onCancel: {}))),
            ("books", AnyView(BookChapterPicker(currentBook: "JHN", currentChapter: 3) { _, _ in })),
        ]
        for (name, sheet) in sheets {
            let stage = try Stage(letters: .accessibilityExtraLarge) { _ in sheet }
            defer { stage.close() }
            try await look(at: stage, "big-sheet-\(name)")
            guard name == "settings" else { continue }
            for (part, share) in [("b", 0.3), ("c", 0.6), ("d", 1)] {
                await stage.scroll(to: share)
                try await look(at: stage, "big-sheet-settings-\(part)")
            }
        }
    }

    func testHelp() async throws {
        let stage = try Stage(dark: true) { _ in NavigationStack { HelpView() } }
        defer { stage.close() }
        try await look(at: stage, "sheet-help")
    }

    func testTheFeastOrFastOfADay() async throws {
        let stage = try Stage { _ in DayStatusSheet(day: CivilDate(), tradition: .easternOrthodox) {} }
        defer { stage.close() }
        try await look(at: stage, "sheet-day")
    }

    func testAVerse() async throws {
        let verse = try await john316()
        let stage = try Stage { _ in VerseSheet(verse: verse, openReference: { _, _, _ in }, openMeaning: {}) }
        defer { stage.close() }
        try await look(at: stage, "sheet-verse")
        await stage.scroll(to: 1)
        try await look(at: stage, "sheet-verse-end")
    }

    func testAVerseAsAPicture() async throws {
        let verse = try await john316()
        let stage = try Stage { _ in VerseCardSheet(verses: [verse], reference: "Johannes 3:16") }
        defer { stage.close() }
        try await look(at: stage, "sheet-picture")
    }

    func testBooksAndChapters() async throws {
        let stage = try Stage(.orientalOrthodox) { _ in BookChapterPicker(currentBook: "JHN", currentChapter: 3) { _, _ in } }
        defer { stage.close() }
        try await look(at: stage, "sheet-books")
    }

    func testTheCounterOfAnHour() async throws {
        let key = "test.\(UUID().uuidString)"
        DailyCounts.save(key, PrayerCount(40, 12))
        defer { UserDefaults.standard.removeObject(forKey: "count.\(key)") }
        let stage = try Stage { _ in PrayerCounter(title: "", phrase: "Κύριε ἐλέησον", total: 40, key: key) }
        defer { stage.close() }
        try await look(at: stage, "hour-counter")
    }

    func testThePagesOfTheProfile() async throws {
        let pages: [(name: String, page: AnyView)] = [
            ("medals", AnyView(AchievementsView())), ("activity", AnyView(ActivityView())), ("saved", AnyView(SavedView { _ in })),
            ("privacy", AnyView(LegalView(doc: "privacy").glowGround())), ("sign-in", AnyView(SignInView())),
        ]
        for (name, page) in pages {
            let stage = try Stage(dark: name == "medals" || name == "saved", auth: realAccounts()) { model in
                Stage.use(model)
                return NavigationStack { page }
            }
            defer { stage.close() }
            try await look(at: stage, "profile-\(name)")
        }
    }

    func testWhatATapOpens() async throws {
        let content = ContentRepository()
        let book = try XCTUnwrap(content.prayerBook(.easternOrthodox))
        let genesis = try XCTUnwrap(content.canon(.easternOrthodox, .dutch).first)
        try await open("tap-chapters") { ChapterPickerSheet(book: genesis, read: Set(1...12)) { _ in } }
        try await open("tap-bible-info") { BibleInfoSheet() }
        try await open("tap-calendar-info", dark: true) { CalendarInfoSheet(tradition: .orientalOrthodox) }
        try await open("tap-prayer-intro") { PrayerIntroSheet(title: book.book[.dutch], intro: book.intro[.dutch], onEnable: {}, onLater: {}) }
        try await open("tap-short-prayer", dark: true) { ShortPrayerNotice(onConfirm: { _ in }, onCancel: {}) }
        try await open("tap-reminder") { CustomReminderSheet(existing: nil) }
        try await open("tap-place") { PlaceSheet() }
    }

    /** That sheet, opened over an empty page. */
    private func open<Sheet: View>(_ name: String, dark: Bool = false, @ViewBuilder _ sheet: @escaping () -> Sheet) async throws {
        let stage = try Stage(dark: dark) { _ in AmbientBackground().sheet(isPresented: .constant(true)) { sheet() } }
        defer { stage.close() }
        try await look(at: stage, name)
    }

    func testAVerseWithANote() async throws {
        let verse = try await john316()
        let stage = try Stage(dark: true) { model in
            Stage.use(model)
            return VerseSheet(verse: verse, openReference: { _, _, _ in }, openMeaning: {}).background(AmbientBackground())
        }
        defer { stage.close() }
        try await look(at: stage, "tap-verse-note")
    }

    /** Dark on purpose, so it has few sharp edges. */
    func testQuietMode() async throws {
        let counter = CounterState(100, .wrap)
        let stage = try Stage { model in
            counter.open(model.settings, kept: PrayerCount(100, 33), seconds: 0, marker: { _ in false }, save: { _ in }, onComplete: {})
            return QuietCounter(counter: counter, headline: "33", detail: "van 100", text: "Heer Jezus Christus, Zoon van God, ontferm U over mij, zondaar.",
                                description: "") {}
        }
        defer { stage.close() }
        await stage.rest()
        stage.picture("tap-quiet")
        XCTAssertGreaterThan(stage.edges(), 10)
    }

    func testTheTour() async throws {
        let stage = try Stage { model in
            model.settings.tourSeen = []
            return MainTabView()
        }
        defer { stage.close() }
        try await look(at: stage, "tap-tour")
    }

    func testTheRosaryPrayedToItsEnd() async throws {
        let all = Rosary.steps.count
        DailyCounts.save(RosaryView.id, PrayerCount(all, all))
        defer { UserDefaults.standard.removeObject(forKey: "count.\(RosaryView.id)") }
        let stage = try Stage(.catholic) { _ in NavigationStack { RosaryView().plainGround() } }
        defer { stage.close() }
        try await look(at: stage, "tap-rosary-end")
    }

    func testTheFirstSteps() async throws {
        let steps: [(name: String, done: (SettingsStore) -> Void)] = [
            ("first-welcome", { _ in }),
            ("first-terms", { $0.welcomeSeen = true }),
            ("first-church", { $0.welcomeSeen = true; $0.termsAccepted = true }),
            ("first-style", { $0.welcomeSeen = true; $0.termsAccepted = true; $0.tradition = .easternOrthodox }),
            ("first-account", { $0.welcomeSeen = true; $0.termsAccepted = true; $0.tradition = .easternOrthodox; $0.style = .navyCream }),
        ]
        let phones: [(name: String, size: CGSize?, letters: UIContentSizeCategory?)] = [
            ("", nil, nil), ("small-", Stage.smallPhone, nil), ("big-", nil, .accessibilityExtraLarge),
        ]
        for step in steps {
            for phone in phones {
                let stage = try Stage(size: phone.size, letters: phone.letters, auth: realAccounts()) { model in
                    model.settings.tradition = nil
                    step.done(model.settings)
                    return OnboardingView()
                }
                defer { stage.close() }
                try await look(at: stage, phone.name + step.name)
            }
        }
    }

    func testTheOpeningOnASmallPhone() async throws {
        let stage = try Stage(size: Stage.smallPhone) { _ in AgapeOpening(tradition: .catholic) {} }
        defer { stage.close() }
        try await Task.sleep(for: .seconds(1.6))
        stage.picture("small-opening")
        XCTAssertGreaterThan(stage.edges(), Stage.something)
    }

    func testTheAccountAtEachStep() async throws {
        for step in AccountStep.allCases {
            let stage = try Stage(dark: step == .signIn || step == .reset, auth: realAccounts()) { _ in
                ZStack {
                    AmbientBackground()
                    AccountForm(step: .constant(step)) {}
                }
            }
            defer { stage.close() }
            try await look(at: stage, "account-\(step)")
        }
    }

    /** Accounts as in the App Store, without the card that says there is no server. */
    private func realAccounts() throws -> AuthStore {
        AuthStore(config: SupabaseConfig(url: try XCTUnwrap(URL(string: "https://project.example.org/")), anonKey: "key"),
                  keychain: Keychain(service: "agape.app.auth.test"))
    }

    private func look(at stage: Stage, _ name: String) async throws {
        let seen = await stage.wait({ stage.edges() }, until: { $0 > Stage.something })
        XCTAssertGreaterThan(seen, Stage.something, "\(name) stays empty")
        await stage.rest()
        stage.picture(name)
    }

    private func john316() async throws -> Verse {
        let chapter = await BibleRepository().chapter("JHN", 3, .dutch)
        return try XCTUnwrap(chapter.first { $0.verse == 16 })
    }
}
