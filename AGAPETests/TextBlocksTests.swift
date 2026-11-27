import XCTest
@testable import AGAPE

/** TextBlocksTest.kt, taken over with the same texts and expectations. */
final class TextBlocksTests: XCTestCase {
    private func flat(_ s: String) -> String { s.filter { !$0.isWhitespace } }

    func testLabelledSectionsSplitAtTheLabel() {
        let t = "Form and fullness: the six days form two panels (1:3, 6, 9). Numbers: 'And God said' occurs ten times (1:3, 6); good is said seven times. "
            + "The beginning: Bereshit is echoed in John 1:1. It means the start."
        let b = TextBlocks.split(t, .patterns)
        XCTAssertEqual(b.map(\.label), ["Form and fullness", "Numbers", "The beginning"])
        XCTAssertEqual(b[0].text, "the six days form two panels (1:3, 6, 9).")
        XCTAssertTrue(b[1].text.hasSuffix("seven times."))
        XCTAssertEqual(b[2].text, "Bereshit is echoed in John 1:1. It means the start.")
    }

    func testReferencesAndQuotesDoNotSplit() {
        let t = "Light: God said 'Let there be light.' And there was light (Genesis 1:3). See St. Paul in 2 Corinthians 4:6. Next: more."
        let b = TextBlocks.split(t, .patterns)
        XCTAssertEqual(b.map(\.label), ["Light", "Next"])
        XCTAssertTrue(b[0].text.contains("St. Paul in 2 Corinthians 4:6."))
    }

    func testItemListsSplitPerSentence() {
        let t = "Prayer for all people (1 Timothy 2:1-2; Jeremiah 29:7). God wants all to be saved (1 Timothy 2:4; John 3:17). One God and one mediator (1 Timothy 2:5)."
        let b = TextBlocks.split(t, .patterns)
        XCTAssertEqual(b.count, 3)
        XCTAssertEqual(b[2].text, "One God and one mediator (1 Timothy 2:5).")
    }

    func testLongProseBecomesParagraphsAndShortStaysWhole() {
        let sentence = "The Chronicler begins with a list of names without any story and the nations are named one by one."
        let long = Array(repeating: sentence, count: 12).joined(separator: " ")
        let b = TextBlocks.split(long)
        XCTAssertTrue((3...5).contains(b.count), "\(b.count)")
        XCTAssertEqual(flat(long), flat(b.map(\.text).joined()))
        XCTAssertEqual(TextBlocks.split("Short one. Another short one.").count, 1)
    }

    /** Over every chapter in both languages: nothing but whitespace changes. */
    func testNeverChangesTheTextOfAnyChapter() {
        let content = ContentRepository()
        for book in content.books {
            for chapter in 1...max(1, book.chapterCount(.english)) {
                guard let c = content.commentary(book.id, chapter) else { continue }
                for lang in AppLanguage.allCases {
                    for (text, kind) in [(c.patterns?[lang] ?? "", TextBlocks.Kind.patterns), (c.longSummary?[lang] ?? "", .prose), (c.summary[lang], .prose)] {
                        let blocks = TextBlocks.split(text, kind)
                        XCTAssertEqual(flat(text), flat(blocks.map { ($0.label.map { $0 + ":" } ?? "") + $0.text }.joined()), "\(book.id) \(chapter) \(lang)")
                    }
                }
            }
        }
    }
}
