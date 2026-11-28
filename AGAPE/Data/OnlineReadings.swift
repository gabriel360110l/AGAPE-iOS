import Foundation

/** A reading with its place in the service (`vespers_psalm`, `liturgy_gospel`, …) and its passage. */
struct DailyReading: Hashable {
    let role: String
    let passage: Passage
}

/**
 * The readings of a day for the days the bundled dataset has none (DailyRepository.kt): the Byzantine readings from
 * orthocal.info and the Coptic ones from api.coptic.io. Online only and best effort: without a connection the
 * calendar says it has no readings for the day.
 */
enum OnlineReadings {
    /** The readings for a tradition and day, or nil when offline; the Catholic readings are bundled. */
    static func forDay(_ tradition: Tradition, _ date: CivilDate, books: [Book]) async -> [DailyReading]? {
        switch tradition {
        case .easternOrthodox:
            return await orthodox(date, books: books)?.map { DailyReading(role: role(of: $0, books: books), passage: $0) }
        case .orientalOrthodox:
            return await coptic(date, books: books)
        case .catholic:
            return nil
        }
    }

    /** psalm, gospel, apostle or old_testament, by the book, for sources that do not name the role. */
    static func role(of p: Passage, books: [Book]) -> String {
        if p.book == "PSA" { return "psalm" }
        if ["MAT", "MRK", "LUK", "JHN"].contains(p.book) { return "gospel" }
        return books.first { $0.id == p.book }?.testament == .NT ? "apostle" : "old_testament"
    }

    // MARK: api.coptic.io

    static func coptic(_ date: CivilDate, books: [Book]) async -> [DailyReading]? {
        let day = String(format: "%04d-%02d-%02d", date.year, date.month, date.day)
        guard let url = URL(string: "https://api.coptic.io/api/readings/\(day)") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if (o["readingsAvailable"] as? Bool) == false { return [] }
        guard let reference = o["reference"] as? [String: Any] else { return [] }
        var fields: [String: String] = [:]
        for (key, value) in reference where key != "id" {
            if let text = (value as? String)?.trimmingCharacters(in: .whitespaces), !text.isEmpty { fields[key] = text }
        }
        return parseCoptic(fields, bookIds: englishBookIds(books))
    }

    /** The fields of api.coptic.io's `reference`, in the order of the services, with the role each one has. */
    static let copticRoleOrder: [(String, String)] = [
        ("VPsalm", "vespers_psalm"), ("VGospel", "vespers_gospel"), ("Prophecies", "prophecy"),
        ("MPsalm", "matins_psalm"), ("MGospel", "matins_gospel"), ("Pauline", "pauline"),
        ("Catholic", "catholic_epistle"), ("Acts", "acts"), ("LPsalm", "liturgy_psalm"), ("LGospel", "liturgy_gospel"),
        ("EPPsalm", "eleventh_hour_psalm"), ("EPGospel", "eleventh_hour_gospel"),
    ]

    static func parseCoptic(_ fields: [String: String], bookIds: [String: String]) -> [DailyReading] {
        copticRoleOrder.flatMap { key, role in
            copticRefs(fields[key] ?? "", bookIds: bookIds).compactMap { Passage.parse($0).map { DailyReading(role: role, passage: $0) } }
        }
    }

    /** Lower-case English book name → app book code, as in books.json. */
    static func englishBookIds(_ books: [Book]) -> [String: String] {
        var map: [String: String] = [:]
        for book in books where map[book.name.en.lowercased()] == nil { map[book.name.en.lowercased()] = book.id }
        if map["psalm"] == nil { map["psalm"] = map["psalms"] ?? "PSA" }
        return map
    }

    /** A colon before a book name is a broken separator, e.g. "Psalms 73:23-24: Psalms 73:28". */
    private static let brokenSeparator = try! NSRegularExpression(pattern: #":(?=\s*(?:[1-3]\s+)?[A-Za-z])"#)
    private static let copticRef = try! NSRegularExpression(pattern: #"^(.+?)\s+(\d+):(\d+)(?:-(\d+)(?::(\d+))?)?((?:,\d+)*)$"#)

    /** One value of `reference`, split and mapped into passages in the app's notation ("PSA 132:9-10"). */
    static func copticRefs(_ raw: String, bookIds: [String: String]) -> [String] {
        guard !raw.trimmingCharacters(in: .whitespaces).isEmpty else { return [] }
        let fixed = brokenSeparator.stringByReplacingMatches(in: raw, range: NSRange(raw.startIndex..., in: raw), withTemplate: ";")
        return fixed.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            .flatMap { oneCopticRef($0, bookIds: bookIds) }
    }

    private static func oneCopticRef(_ part: String, bookIds: [String: String]) -> [String] {
        guard let m = copticRef.firstMatch(in: part, range: NSRange(part.startIndex..., in: part)) else { return [] }
        func group(_ i: Int) -> String { Range(m.range(at: i), in: part).map { String(part[$0]) } ?? "" }
        guard let book = bookId(group(1), bookIds), let chapter = Int(group(2)), let start = Int(group(3)) else { return [] }
        let (a, b, commas) = (group(4), group(5), group(6))
        var texts: [String]
        if a.isEmpty && !commas.isEmpty {
            var verses = [start]
            for v in commas.split(separator: ",").compactMap({ Int($0) }) where !verses.contains(v) { verses.append(v) }
            let sorted = verses.sorted()
            if sorted.last! - sorted.first! + 1 == sorted.count {
                texts = [sorted.count == 1 ? "\(book) \(chapter):\(sorted[0])" : "\(book) \(chapter):\(sorted.first!)-\(sorted.last!)"]
            } else {
                texts = verses.map { "\(book) \(chapter):\($0)" }
            }
        } else if a.isEmpty {
            texts = ["\(book) \(chapter):\(start)"]
        } else if !b.isEmpty {
            texts = ["\(book) \(chapter):\(start)-\(a):\(b)"]
        } else {
            texts = ["\(book) \(chapter):\(start)-\(a)"]
        }
        return texts.filter { Passage.parse($0) != nil }
    }

    private static func bookId(_ raw: String, _ bookIds: [String: String]) -> String? {
        var name = raw.trimmingCharacters(in: .whitespaces)
        for (roman, digit) in [("III", "3"), ("II", "2"), ("I", "1")] {
            if let r = name.range(of: "^\(roman)\\s+", options: .regularExpression) { name = digit + " " + name[r.upperBound...]; break }
        }
        name = name.replacingOccurrences(of: #"^(?i)Psalm\b"#, with: "Psalms", options: .regularExpression)
        name = name.lowercased().replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return bookIds[name]
    }

    // MARK: orthocal.info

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
