import XCTest
@testable import AGAPE

/** A quick start: Home prepared behind the logo, one prayer book per Church, progress read off the main thread. */
final class StartupTests: XCTestCase {
    func testHomeIsWholeForEveryChurchBeforeItShows() async {
        let content = ContentRepository()
        let saints = SaintsRepository(content: content), bible = BibleRepository()
        for tradition in Tradition.allCases {
            let day = await HomeDay.prepare(tradition, .dutch, CivilDate(2026, 12, 25), content: content, saints: saints, bible: bible)
            XCTAssertFalse(day.hours.isEmpty, "\(tradition)")
            XCTAssertNotNil(day.verse, "\(tradition)")
            XCTAssertFalse(day.verseText.isEmpty, "\(tradition)")
            XCTAssertNotNil(day.saint, "\(tradition)")
            // The pictures are in memory, so nothing fades in after the page itself.
            let background = content.background(for: CivilDate(2026, 12, 25).date, tradition: tradition)
            for file in [background?.file, day.saint?.icon?.file].compactMap({ $0 }) {
                let picture = await BundledImages.shared.cached(file)
                XCTAssertNotNil(picture, file)
            }
        }
    }

    func testAnythingIsMadeOnlyOnceAlsoWhenManyAskAtTheSameMoment() async {
        let counter = NSCountedSet()
        let lock = NSLock()
        let once = Once { () -> Int in
            lock.lock(); defer { lock.unlock() }
            counter.add("made")
            return 7
        }
        let answers = await withTaskGroup(of: Int.self, returning: Int.self) { group in
            for _ in 0..<20 { group.addTask { once.value } }
            return await group.reduce(0, +)
        }
        XCTAssertEqual(answers, 140)
        XCTAssertEqual(counter.count(for: "made"), 1)
    }

    func testAPlanKeepsItsDaysPerChurchAndLanguage() throws {
        let content = ContentRepository()
        let plan = try XCTUnwrap(content.plan("bible-1y"))
        let orthodox = content.planDays(plan, .easternOrthodox, .dutch)
        XCTAssertEqual(content.planDays(plan, .easternOrthodox, .dutch), orthodox)
        XCTAssertNotEqual(content.planDays(plan, .catholic, .dutch), orthodox)
    }

    /** An account only keeps progress in sync between devices: the app opens without one. */
    func testTheAppOpensWithoutAnAccountOnceThatStepIsBehindUs() throws {
        let name = "account-test-\(UUID().uuidString)"
        let d = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { d.removePersistentDomain(forName: name) }
        let s = SettingsStore(defaults: d)
        XCTAssertFalse(s.opensApp(signedIn: true))
        s.welcomeSeen = true; s.termsAccepted = true; s.tradition = .catholic; s.style = .navyCream
        XCTAssertTrue(s.opensApp(signedIn: true))
        XCTAssertFalse(s.opensApp(signedIn: false))
        s.accountStepDone = true
        XCTAssertTrue(SettingsStore(defaults: d).opensApp(signedIn: false))
        // Signing out forgets the person, not the choices made for this phone.
        s.prayerIntentions = ["1|LIVING|Maria"]
        s.lastPosition = ReadingPosition(book: "JHN", chapter: 3, verse: 16)
        s.clearPersonal()
        let after = SettingsStore(defaults: d)
        XCTAssertTrue(after.prayerIntentions.isEmpty)
        XCTAssertNil(after.lastPosition)
        XCTAssertEqual(after.tradition, .catholic)
        XCTAssertTrue(after.opensApp(signedIn: false))
    }

    func testOnlyTheChosenChurchsPrayerBookIsRead() async {
        let content = ContentRepository()
        XCTAssertTrue(content.loadedPrayerBookTraditions.isEmpty)
        await content.preloadPrayerBook(.orientalOrthodox)
        XCTAssertEqual(content.loadedPrayerBookTraditions, [.orientalOrthodox])
        XCTAssertNil(content.loadedPrayerBook(.easternOrthodox))
        XCTAssertNil(content.loadedPrayerBook(.catholic))
    }

    func testEachChurchGetsItsOwnBookAndSwitchingBackIsCached() async {
        let content = ContentRepository()
        for tradition in Tradition.allCases {
            await content.preloadPrayerBook(tradition)
            let book = content.loadedPrayerBook(tradition)
            XCTAssertNotNil(book, "\(tradition)")
            XCTAssertEqual(book?.tradition, tradition)
            XCTAssertFalse(book?.hours.isEmpty ?? true, "\(tradition)")
        }
        XCTAssertEqual(content.loadedPrayerBookTraditions, Set(Tradition.allCases))
        // Back to the first Church: already in memory, nothing is read again.
        let first = content.loadedPrayerBook(.easternOrthodox)
        await content.preloadPrayerBook(.easternOrthodox)
        XCTAssertEqual(content.loadedPrayerBook(.easternOrthodox)?.hours.map(\.id), first?.hours.map(\.id))
    }

    func testAPrayerEntryStillReadsItsBookWhenAskedDirectly() {
        let content = ContentRepository()
        let book = content.prayerBook(.catholic)
        XCTAssertNotNil(book)
        let id = book?.hours.first?.id ?? ""
        XCTAssertEqual(content.prayerEntry(.catholic, id)?.id, id)
    }

    @MainActor
    func testProgressIsReadInTheBackgroundAndAChangeBeforeThatIsKept() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }

        let first = ProgressStore(file: file)
        await first.load()
        first.markChapterRead("JHN", 3)

        // A new start: nothing is read in init.
        let later = ProgressStore(file: file)
        XCTAssertFalse(later.isLoaded)
        XCTAssertEqual(later.chaptersRead, 0)
        await later.load()
        XCTAssertTrue(later.isLoaded)
        XCTAssertTrue(later.isRead("JHN", 3))

        // A change made before the background read lands on top of what was saved.
        let early = ProgressStore(file: file)
        early.markChapterRead("GEN", 1)
        XCTAssertTrue(early.isRead("JHN", 3))
        XCTAssertTrue(early.isRead("GEN", 1))
        await early.load()
        XCTAssertTrue(early.isRead("JHN", 3))
        XCTAssertTrue(early.isRead("GEN", 1))
    }
}
