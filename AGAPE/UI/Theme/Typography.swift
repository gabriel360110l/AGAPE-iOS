import CoreText
import SwiftUI
import UIKit

/**
 * The bundled variable fonts (the same files as Android), by PostScript name. A weight is set on the `wght` axis so
 * each face renders at exactly the weight the Android app uses.
 */
enum AgapeFont: String {
    case sourceSans = "SourceSans3-Roman"
    case literata = "Literata-Regular"
    case cormorant = "CormorantGaramond-Light"
    case ebGaramond = "EBGaramond-Regular"
    case cinzel = "Cinzel-Regular"
    case lora = "Lora-Regular"

    func font(size: CGFloat, weight: CGFloat, slanted: Bool = false) -> Font {
        Font(uiFont(size: size, weight: weight, slanted: slanted))
    }

    /**
     * The same face as a UIFont, for measuring text (the drop cap). None of the bundled faces has an italic, and
     * SwiftUI's `italic()` then changes nothing, so `slanted` leans the upright letters, as Android does by itself.
     */
    func uiFont(size: CGFloat, weight: CGFloat, slanted: Bool = false) -> UIFont {
        Fonts.ensure(self)
        let wghtAxis = 0x7767_6874 // 'wght'
        var descriptor = UIFontDescriptor(name: rawValue, size: size)
            .addingAttributes([UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [wghtAxis: weight]])
        if slanted { descriptor = descriptor.withMatrix(CGAffineTransform(a: 1, b: 0, c: 0.21, d: 1, tx: 0, ty: 0)) }
        return UIFont(descriptor: descriptor, size: size)
    }
}

/** A text role: font, size and line spacing. */
struct TextRole {
    let family: AgapeFont
    let size: CGFloat
    let weight: CGFloat
    let lineHeight: CGFloat
    var tracking: CGFloat = 0
    var uppercase = false
    var slanted = false

    var font: Font { family.font(size: size, weight: weight, slanted: slanted) }
    var uiFont: UIFont { family.uiFont(size: size, weight: weight, slanted: slanted) }
    var lineSpacing: CGFloat { max(0, lineHeight - size * 1.2) }

    func scaled(_ factor: CGFloat) -> TextRole {
        TextRole(family: family, size: size * factor, weight: weight, lineHeight: lineHeight * factor, tracking: tracking,
                 uppercase: uppercase, slanted: slanted)
    }
}

/** Material's type scale plus the style-specific roles, with the same values per style as Type.kt. */
struct AgapeType {
    let displayLarge, displayMedium, displaySmall: TextRole
    let headlineLarge, headlineMedium, headlineSmall, titleLarge: TextRole
    let titleMedium, titleSmall: TextRole
    let bodyLarge, bodyMedium, bodySmall: TextRole
    let labelLarge, labelMedium, labelSmall: TextRole
    let kicker: TextRole
    let scripture: TextRole
    let verseNumber: TextRole
    let display: AgapeFont
    let reading: AgapeFont

    /** `scale` is that of the app and the phone together, `phone` that of the phone alone. */
    init(style: VisualStyle, scale s: CGFloat, phone: CGFloat = 1) {
        let (display, reading, kickerFamily, kickerSpacing): (AgapeFont, AgapeFont, AgapeFont, CGFloat) = switch style {
        case .navyCream: (.cormorant, .literata, .sourceSans, 0.14)
        case .classicSacred: (.ebGaramond, .ebGaramond, .cinzel, 0.12)
        case .warmTerracotta: (.lora, .lora, .sourceSans, 0.1)
        // Olive & Gold: Lora headings over Literata, a calm serif made for long reading on screens.
        case .oliveGold: (.lora, .literata, .sourceSans, 0.12)
        // Royal Plum: classic Garamond throughout, with Cinzel capitals for kickers.
        case .royalPlum: (.ebGaramond, .ebGaramond, .cinzel, 0.14)
        // Cloister & Silver: modern and tight, one sans for headings, reading and kickers.
        case .cloisterSilver: (.sourceSans, .sourceSans, .sourceSans, 0.18)
        }
        self.display = display
        self.reading = reading
        // Cormorant runs small, so it gets a little more size than the other display faces.
        let d: CGFloat = style == .navyCream ? 1.12 : 1
        func heading(_ size: CGFloat, _ weight: CGFloat = 600) -> TextRole {
            TextRole(family: display, size: size * d * s, weight: weight, lineHeight: size * d * s * 1.18)
        }
        func body(_ size: CGFloat, _ weight: CGFloat = 400, _ line: CGFloat = 1.45) -> TextRole {
            TextRole(family: .sourceSans, size: size * s, weight: weight, lineHeight: size * s * line)
        }
        displayLarge = heading(44); displayMedium = heading(36); displaySmall = heading(30)
        headlineLarge = heading(28); headlineMedium = heading(24); headlineSmall = heading(21); titleLarge = heading(20)
        titleMedium = body(16.5, 600, 1.3); titleSmall = body(14.5, 600, 1.3)
        bodyLarge = body(16.5); bodyMedium = body(15); bodySmall = body(13)
        labelLarge = body(15, 600, 1.2); labelMedium = body(13, 600, 1.2); labelSmall = body(11.5, 600, 1.2)
        kicker = TextRole(family: kickerFamily, size: 11.5 * phone, weight: 600, lineHeight: 14 * phone,
                          tracking: 11.5 * phone * kickerSpacing, uppercase: true)
        let readingSize = (style == .classicSacred || style == .royalPlum ? 20 : 18.5) * s
        scripture = TextRole(family: reading, size: readingSize, weight: 400, lineHeight: readingSize * 1.62)
        verseNumber = TextRole(family: .sourceSans, size: readingSize * 0.58, weight: 600, lineHeight: readingSize)
    }
}

extension View {
    /** Applies a text role: `Text("…").textRole(theme.type.bodyLarge)`. */
    func textRole(_ role: TextRole) -> some View {
        font(role.font).lineSpacing(role.lineSpacing).tracking(role.tracking)
            .textCase(role.uppercase ? .uppercase : nil)
    }
}

extension TextRole {
    /** The same role at another weight on the font's `wght` axis (400 regular, 600 semibold, 700 bold). */
    func weight(_ weight: CGFloat) -> TextRole {
        TextRole(family: family, size: size, weight: weight, lineHeight: lineHeight, tracking: tracking, uppercase: uppercase, slanted: slanted)
    }

    /** The same role in italics: `Text("…").textRole(theme.type.bodyMedium.italic)`, never `.italic()` (see AgapeFont). */
    var italic: TextRole {
        TextRole(family: family, size: size, weight: weight, lineHeight: lineHeight, tracking: tracking, uppercase: uppercase, slanted: true)
    }
}
