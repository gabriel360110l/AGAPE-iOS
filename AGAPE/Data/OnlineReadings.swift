import Foundation

/**
 * The Byzantine readings of a day from orthocal.info, for the days the bundled dataset has none (DailyRepository.kt).
 * Online only and best effort: without a connection the calendar says it has no readings for the day.
 */
enum OnlineReadings {
    static func orthodox(_ date: CivilDate, books: [Book]) async -> [Passage]? {
        guard let url = URL(string: "https://orthocal.info/api/gregorian/\(date.year)/\(date.month)/\(date.day)/") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let day = try? JSONDecoder().decode(Day.self, from: data) else { return nil }
        return (day.readings ?? []).compactMap { $0.display.flatMap { passage($0, books: books) } }
    }

    private struct Day: Decodable {
        let readings: [Reading]?
    }

    private struct Reading: Decodable {
        let display: String?
    }

    private static let citation = try! NSRegularExpression(pattern: #"^(.+?)\s+(\d+)\.(\d+)(?:-(\d+)(?:\.(\d+))?)?"#)

    /** "Colossians 1.18-23" or "II Corinthians 4.6-15" → COL 1:18-23. */
    static func passage(_ display: String, books: [Book]) -> Passage? {
        let s = display.trimmingCharacters(in: .whitespaces)
        guard let m = citation.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        func group(_ i: Int) -> String { Range(m.range(at: i), in: s).map { String(s[$0]) } ?? "" }
        var name = group(1)
        for (roman, digit) in [("III ", "3 "), ("II ", "2 "), ("I ", "1 ")] where name.hasPrefix(roman) {
            name = digit + name.dropFirst(roman.count)
            break
        }
        name = name.replacingOccurrences(of: "Psalm ", with: "Psalms ").lowercased()
        guard let book = books.first(where: { $0.name.en.lowercased() == name || $0.name.en.lowercased().hasPrefix(name) }) else { return nil }
        let (chapter, v1, a, b) = (group(2), group(3), group(4), group(5))
        let text = a.isEmpty ? "\(book.id) \(chapter):\(v1)" : b.isEmpty ? "\(book.id) \(chapter):\(v1)-\(a)" : "\(book.id) \(chapter):\(v1)-\(a):\(b)"
        return Passage.parse(text)
    }
}
