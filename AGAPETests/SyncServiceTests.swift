import XCTest
@testable import AGAPE

/** Sending the progress replaces the whole copy in the account, so that may never happen before the copy was merged in. */
@MainActor
final class SyncServiceTests: XCTestCase {
    /** The account: its copy, and what was asked of it. Like the network, it does nothing for a task that was broken off. */
    private final class Account: SnapshotStore {
        var user: String? = "u1"
        var copy = ProgressStore.Remote()
        var steps: [String] = []
        var failLoad = false
        var failSave = false
        var onLoad: () -> Void = {}

        func load(userId: String) async throws -> ProgressStore.Remote? {
            try await answer(fails: failLoad)
            steps.append("load \(userId)")
            onLoad()
            return copy
        }

        func save(userId: String, _ progress: ProgressStore.Remote) async throws {
            try await answer(fails: failSave)
            steps.append("save \(userId)")
            copy = progress
        }

        private func answer(fails: Bool) async throws {
            try await Task.sleep(for: .milliseconds(5))
            if fails { throw URLError(.notConnectedToInternet) }
        }

        var chapters: Set<String> { Set(copy.chaptersRead.map { "\($0.book) \($0.chapter)" }) }
    }

    /** John 3 was read on this phone, Genesis 1 on another one that is in the account. */
    private func phone(file: URL? = nil) -> (ProgressStore, Account, SyncService) {
        let progress = ProgressStore(file: file), account = Account()
        progress.markChapterRead("JHN", 3)
        account.copy.chaptersRead = [.init(book: "GEN", chapter: 1, readAt: 1_700_000_000_000)]
        return (progress, account, SyncService(store: account, progress: progress, delay: .milliseconds(50)) { account.user })
    }

    func testTheCopyIsMergedOnceAndAfterThatOnlySent() async {
        let (progress, account, sync) = phone()
        let first = await sync.push(), second = await sync.push()
        XCTAssertTrue(first && second)
        XCTAssertEqual(account.steps, ["load u1", "save u1", "save u1"])
        XCTAssertEqual(account.chapters, ["GEN 1", "JHN 3"])
        XCTAssertTrue(progress.isRead("GEN", 1))
    }

    func testNothingIsSentWhileTheCopyCannotBeRead() async {
        let (_, account, sync) = phone()
        account.failLoad = true
        let offline = await sync.push()
        XCTAssertFalse(offline)
        XCTAssertEqual(account.steps, [])
        XCTAssertEqual(account.chapters, ["GEN 1"])
        account.failLoad = false
        let online = await sync.push()
        XCTAssertTrue(online)
        XCTAssertEqual(account.steps, ["load u1", "save u1"])
    }

    func testAFailureToSendIsReported() async {
        let (_, account, sync) = phone()
        account.failSave = true
        let sent = await sync.push()
        XCTAssertFalse(sent)
    }

    func testAnotherAccountIsReadFirstToo() async {
        let (_, account, sync) = phone()
        await sync.push()
        account.user = "u2"
        account.steps = []
        let sent = await sync.push()
        XCTAssertTrue(sent)
        XCTAssertEqual(account.steps, ["load u2", "save u2"])
    }

    func testACopyThatArrivesAfterSigningOutIsDropped() async {
        let (progress, account, sync) = phone()
        account.onLoad = { account.user = nil }
        await sync.push()
        XCTAssertEqual(account.steps, ["load u1"])
        XCTAssertFalse(progress.isRead("GEN", 1))
    }

    func testWithoutAnAccountThereIsNothingToSend() async {
        let (_, account, sync) = phone()
        account.user = nil
        let sent = await sync.push()
        XCTAssertTrue(sent)
        XCTAssertEqual(account.steps, [])
    }

    func testAfterTheAccountWasLeftItsCopyIsReadAgain() async {
        let (progress, account, sync) = phone()
        await sync.push()
        sync.forget()
        progress.clear()
        await sync.push()
        XCTAssertEqual(account.steps, ["load u1", "save u1", "load u1", "save u1"])
        XCTAssertEqual(account.chapters, ["GEN 1", "JHN 3"])
    }

    func testTwoExchangesDoNotCross() async {
        let (_, account, sync) = phone()
        async let back = sync.pull()
        async let sent = sync.push()
        _ = await (back, sent)
        XCTAssertEqual(account.steps.first, "load u1")
        XCTAssertEqual(account.steps.filter { $0 == "save u1" }.count, 2)
        XCTAssertFalse(zip(account.steps, account.steps.dropFirst()).contains { $0 == "load u1" && $1 == "load u1" }, "\(account.steps)")
    }

    func testAChangeIsSentByItselfAMomentLater() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("sync-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let (progress, account, sync) = phone(file: file)
        await sync.push()
        progress.markChapterRead("ROM", 8)
        for _ in 0..<100 where !account.chapters.contains("ROM 8") { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(account.chapters, ["GEN 1", "JHN 3", "ROM 8"])
    }

    /** As Android writes it (UserSnapshot in UserRepository.kt): one account works on both phones. */
    func testTheCopyOfAnAndroidPhoneIsRead() throws {
        let android = """
        {"bookmarks":[{"book":"JHN","chapter":3,"verse":16,"createdAt":1766480000000}],
         "highlights":[{"book":"PSA","chapter":23,"verse":1,"color":2,"createdAt":1766480000000}],
         "notes":[{"book":"plan:mark","chapter":4,"verse":0,"text":"Stil","updatedAt":1766480000000}],
         "chaptersRead":[{"book":"MRK","chapter":4,"readAt":1766480000000}],
         "activity":[{"type":"PRAYED_HOUR","ref":"hour:vespers","epochDay":20445,"title":"Vespers","at":1766480000000}],
         "plans":[{"planId":"mark","startedAt":1766480000000,"completedDays":[1,2,3],"active":true}],
         "quizResults":[{"key":"chapter:MRK.4","score":4,"total":5,"passed":true,"at":1766480000000}],
         "favorites":[{"id":"hour:vespers","addedAt":1766480000000}],
         "something_new":{"from":"a later version"}}
        """
        let progress = ProgressStore(file: nil)
        progress.merge(try JSONDecoder().decode(ProgressStore.Remote.self, from: Data(android.utf8)))
        XCTAssertTrue(progress.isBookmarked(VerseRef(book: "JHN", chapter: 3, verse: 16)))
        XCTAssertEqual(progress.highlight(VerseRef(book: "PSA", chapter: 23, verse: 1)), 2)
        XCTAssertEqual(progress.planNote("mark", 4), "Stil")
        XCTAssertTrue(progress.isRead("MRK", 4))
        XCTAssertEqual(progress.hoursPrayed, 1)
        XCTAssertEqual(progress.activePlan?.completedDays, [1, 2, 3])
        XCTAssertTrue(progress.quizPassed("chapter:MRK.4"))
        XCTAssertTrue(progress.isFavorite("hour:vespers"))
    }

    /** Left out in silence, it would be gone from the account with the next change on this phone. */
    func testACopyThatCannotBeReadIsNotTakenForAnEmptyOne() {
        for broken in [#"{"notes":[{"book":"JHN"}]}"#, #"{"plans":{"mark":1}}"#] {
            XCTAssertThrowsError(try JSONDecoder().decode(ProgressStore.Remote.self, from: Data(broken.utf8)), broken)
        }
    }
}
