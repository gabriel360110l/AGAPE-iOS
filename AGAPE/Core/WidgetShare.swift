import Foundation

/**
 * The few choices the widgets need from the app: the Church, the language and the style. Kept in the App Group
 * `group.agape.app` when that capability is added; without it the widgets fall back to their own setting (long press
 * › Edit widget) and the phone's language.
 */
enum WidgetShare {
    static let suite = "group.agape.app"

    private static var defaults: UserDefaults? { UserDefaults(suiteName: suite) }

    /** Keeps the choices for the widgets. True when one of them is new, so the widgets have to be drawn again. */
    static func save(tradition: Tradition, language: AppLanguage, style: VisualStyle) -> Bool {
        guard let defaults else { return false }
        let choices = ["tradition": tradition.rawValue, "language": language.rawValue, "style": style.rawValue]
        guard choices.contains(where: { defaults.string(forKey: $0.key) != $0.value }) else { return false }
        for (key, value) in choices { defaults.set(value, forKey: key) }
        return true
    }

    static var tradition: Tradition? { defaults?.string(forKey: "tradition").flatMap(Tradition.init(rawValue:)) }
    static var language: AppLanguage? { defaults?.string(forKey: "language").flatMap(AppLanguage.init(rawValue:)) }
    static var style: VisualStyle? { defaults?.string(forKey: "style").flatMap(VisualStyle.init(rawValue:)) }
}
