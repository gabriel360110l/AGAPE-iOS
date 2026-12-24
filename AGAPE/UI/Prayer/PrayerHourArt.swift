import SwiftUI

/**
 * The seven paintings of the hours of prayer, shared by the hours of the three Churches (PrayerHourArt.kt); the files
 * are Content/prayer_art/<NAME>.jpg.
 */
enum PrayerArtScene: String, CaseIterable {
    case dawn = "DAWN", morning = "MORNING", midday = "MIDDAY", afternoon = "AFTERNOON"
    case vespers = "VESPERS", compline = "COMPLINE", midnight = "MIDNIGHT"

    var path: String { "prayer_art/\(rawValue).jpg" }

    /** The scene of an hour, by its id; an hour (or service) not named here goes by the time, in minutes after midnight. */
    static func of(_ hourId: String, minutes: Int) -> PrayerArtScene {
        let h = minutes / 60
        switch hourId {
        case "midnight": return .midnight
        case "matins", "morning", "first", "prime", "lauds", "readings": return .dawn
        case "third", "terce": return .morning
        case "sixth", "sext": return .midday
        case "ninth", "none": return .afternoon
        case "vespers": return .vespers
        case "compline": return h < 19 ? .vespers : .compline
        case "evening", "veil": return .compline
        default: break
        }
        switch h {
        case 0...3: return .midnight
        case 4...7: return .dawn
        case 8...10: return .morning
        case 11...13: return .midday
        case 14...16: return .afternoon
        case 17...19: return .vespers
        default: return .compline
        }
    }
}

/** The painting of a scene, cropped to fill; until it is read, the sky of that time of day. */
struct PrayerArtImage: View {
    @Environment(\.agape) private var theme
    let scene: PrayerArtScene
    let minutes: Int

    @State private var image: UIImage?

    var body: some View {
        let sky = DaySky.at(hour: minutes / 60, dark: theme.colors.isDark)
        // The painting lies over a colour that takes the size offered, so it can never stretch the card.
        LinearGradient(colors: [sky.top, sky.bottom], startPoint: .top, endPoint: .bottom)
            .overlay {
                if let image = image ?? BibleArt.cached(scene.path) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipped()
            .accessibilityHidden(true)
            .task(id: scene) { image = await BibleArt.load(scene.path) }
    }
}
