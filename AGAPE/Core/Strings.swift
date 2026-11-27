import Foundation

/**
 * The app's texts, shared with the Android app (`Content/strings/en.json` and `nl.json`, converted from its
 * strings.xml by tools/sync_content.py). The language is the app's own choice, not the phone's, so the tables are
 * looked up directly instead of through Localizable.strings.
 */
final class Strings {
    static let shared = Strings()

    private var tables: [AppLanguage: [String: Any]] = [:]

    private init() {
        for language in AppLanguage.allCases {
            // ios_<lang>.json: texts only the iOS screens still use (Android removed or renamed them). The shared
            // table wins where both have a key; tools/sync_content.py never touches the ios_ files.
            let own = Self.table("strings/ios_\(language.tag).json") ?? [:]
            guard let shared = Self.table("strings/\(language.tag).json") else { continue }
            tables[language] = own.merging(shared) { _, new in new }
        }
    }

    private static func table(_ path: String) -> [String: Any]? {
        guard let url = ContentFiles.url(path), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    }

    func text(_ key: String, _ language: AppLanguage) -> String {
        (tables[language]?[key] as? String) ?? (tables[.english]?[key] as? String) ?? key
    }

    func format(_ key: String, _ language: AppLanguage, _ args: [CVarArg]) -> String {
        String(format: text(key, language), locale: language.locale, arguments: args)
    }
}

/** Shorthand used by every screen: `L("home_read", lang)` or `L("reader_end_of", lang, title)`. */
func L(_ key: String, _ language: AppLanguage, _ args: CVarArg...) -> String {
    args.isEmpty ? Strings.shared.text(key, language) : Strings.shared.format(key, language, args)
}

/** Files bundled from the Android app's assets, kept in their folders under `Content/` in the app bundle. */
enum ContentFiles {
    static let root: URL? = {
        var bundle = Bundle.main.bundleURL
        // The widgets run from AGAPE.app/PlugIns/AGAPEWidgets.appex and read the content of the app around them.
        if bundle.pathExtension == "appex" { bundle = bundle.deletingLastPathComponent().deletingLastPathComponent() }
        return bundle.appendingPathComponent("Content", isDirectory: true)
    }()

    static func url(_ path: String) -> URL? {
        guard let url = root?.appendingPathComponent(path), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    static func data(_ path: String) -> Data? {
        url(path).flatMap { try? Data(contentsOf: $0) }
    }
}
