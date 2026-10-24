import Foundation

/**
 * The few choices the widgets need from the app: the Church, the language and the style. Kept in the App Group
 * `group.agape.app` when that capability is added; without it the widgets fall back to their own setting (long press
 * › Edit widget) and the phone's language.
 */
enum WidgetShare {
    static let suite = "group.agape.app"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: suite) }

    static func save(tradition: Tradition, language: AppLanguage, style: VisualStyle) {
        defaults?.set(tradition.rawValue, forKey: "tradition")
        defaults?.set(language.rawValue, forKey: "language")
        defaults?.set(style.rawValue, forKey: "style")
    }

    static var tradition: Tradition? { defaults?.string(forKey: "tradition").flatMap(Tradition.init(rawValue:)) }
    static var language: AppLanguage? { defaults?.string(forKey: "language").flatMap(AppLanguage.init(rawValue:)) }
    static var style: VisualStyle? { defaults?.string(forKey: "style").flatMap(VisualStyle.init(rawValue:)) }
}
