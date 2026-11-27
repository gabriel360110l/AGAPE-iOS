import XCTest
@testable import AGAPE

/** CopticReadingsTest.kt, taken over: api.coptic.io references to the app's passages. */
final class CopticReadingsTests: XCTestCase {
    private let bookIds = OnlineReadings.englishBookIds(ContentRepository().books)
    private func refs(_ raw: String) -> [String] { OnlineReadings.copticRefs(raw, bookIds: bookIds) }

    func testMapsEnglishBookNamesAndRanges() {
        XCTAssertEqual(refs("Matthew 4:23-25"), ["MAT 4:23-25"])
        XCTAssertEqual(refs("2 Timothy 3:10-17"), ["2TI 3:10-17"])
        XCTAssertEqual(refs("1 Peter 5:1-14"), ["1PE 5:1-14"])
        XCTAssertEqual(refs("1 John 5:5-21"), ["1JN 5:5-21"])
        XCTAssertEqual(refs("Jude 1:1-13"), ["JUD 1:1-13"])
        XCTAssertEqual(refs("Acts 25:13-26:1"), ["ACT 25:13-26:1"])
        XCTAssertEqual(refs("Isaiah 8:13-9:7"), ["ISA 8:13-9:7"])
        XCTAssertEqual(refs("Jonah 1:1-2:1"), ["JON 1:1-2:1"])
    }

    func testSplitsSemicolonsAndBrokenSeparators() {
        XCTAssertEqual(refs("Psalms 132:9-10;Psalms 132:17-18"), ["PSA 132:9-10", "PSA 132:17-18"])
        XCTAssertEqual(refs("Psalms 73:23-24: Psalms 73:28"), ["PSA 73:23-24", "PSA 73:28"])
        XCTAssertEqual(refs("Psalms 73:23-24:Psalms 73:28"), ["PSA 73:23-24", "PSA 73:28"])
        XCTAssertEqual(refs("Matthew 21:1-17;Mark 11:1-11;Luke 19:29-48;Psalms 64:1-2;John 12:12-19"),
                       ["MAT 21:1-17", "MRK 11:1-11", "LUK 19:29-48", "PSA 64:1-2", "JHN 12:12-19"])
    }

    func testHandlesCommaVerses() {
        XCTAssertEqual(refs("Psalms 27:14,13"), ["PSA 27:13-14"])
        XCTAssertEqual(refs("Psalms 32:1,2"), ["PSA 32:1-2"])
        XCTAssertEqual(refs("Psalms 80:3,1,2"), ["PSA 80:1-3"])
        XCTAssertEqual(refs("Psalms 103:1,8"), ["PSA 103:1", "PSA 103:8"])
    }

    func testAssignsLiturgicalRolesInOrder() {
        let today = OnlineReadings.parseCoptic([
            "VPsalm": "Psalms 132:9-10;Psalms 132:17-18", "VGospel": "Matthew 4:23-25;Matthew 5:1-16",
            "MPsalm": "Psalms 110:4-5;Psalms 110:7", "MGospel": "Luke 6:17-23",
            "Pauline": "2 Timothy 3:10-17;2 Timothy 4:1-22", "Catholic": "1 Peter 5:1-14", "Acts": "Acts 20:17-38",
            "LPsalm": "Psalms 73:23-24: Psalms 73:28", "LGospel": "John 10:1-16",
        ], bookIds: bookIds)
        XCTAssertEqual(today.map { "\($0.role) \($0.passage)" }, [
            "vespers_psalm PSA 132:9-10", "vespers_psalm PSA 132:17-18", "vespers_gospel MAT 4:23-25", "vespers_gospel MAT 5:1-16",
            "matins_psalm PSA 110:4-5", "matins_psalm PSA 110:7", "matins_gospel LUK 6:17-23",
            "pauline 2TI 3:10-17", "pauline 2TI 4:1-22", "catholic_epistle 1PE 5:1-14", "acts ACT 20:17-38",
            "liturgy_psalm PSA 73:23-24", "liturgy_psalm PSA 73:28", "liturgy_gospel JHN 10:1-16",
        ])
    }

    func testIncludesLentPropheciesAndEleventhHour() {
        let lent = OnlineReadings.parseCoptic([
            "Prophecies": "Proverbs 1:20-33;Isaiah 8:13-9:7", "MPsalm": "Psalms 32:1,2", "Pauline": "1 Corinthians 5:9-6:5",
            "EPPsalm": "Psalms 31:10-11", "EPGospel": "John 4:19-24",
        ], bookIds: bookIds)
        XCTAssertEqual(lent.first?.role, "prophecy")
        XCTAssertEqual(lent.filter { $0.role == "prophecy" }.map(\.passage.description), ["PRO 1:20-33", "ISA 8:13-9:7"])
        XCTAssertEqual(lent.filter { $0.role == "pauline" }.map(\.passage.description), ["1CO 5:9-6:5"])
        XCTAssertEqual(lent.filter { $0.role == "eleventh_hour_gospel" }.map(\.passage.description), ["JHN 4:19-24"])
    }

    func testEmptyWhenReadingsAreMissing() {
        XCTAssertTrue(OnlineReadings.parseCoptic([:], bookIds: bookIds).isEmpty)
        XCTAssertTrue(refs("").isEmpty)
        XCTAssertTrue(refs("Not a reference").isEmpty)
    }
}
