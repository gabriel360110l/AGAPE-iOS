import SwiftUI

// The pages of a level around the questions: read first, a level not reached yet, and out of hearts. (LevelPages.kt)

/**
 * Before the questions: read the chapter first. Not read yet, reading is the main way on; read (today or before), the
 * questions are, with the chapter still a tap away. The chapter's story stands above as its picture, with the verse
 * it rests on.
 */
struct ReadFirst: View {
    @Environment(\.agape) private var theme
    let chapterTitle: String
    let readIt: Bool
    let read: () -> Void
    let start: () -> Void
    var scene: JourneyScene?
    var sceneTone: SceneTone = .sepia
    var sceneVerse: String?

    var body: some View {
        let ink = theme.gameInk
        let lang = theme.language
        ScrollView {
            VStack(spacing: 16) {
                // The story of this chapter as its picture, with the verse it rests on; Tobias where there is no picture yet.
                if let scene {
                    SceneRoundel(scene: scene, tone: sceneTone, size: 156).padding(.top, 12)
                    Text(scene.title[lang]).gameText(GameType.title).foregroundStyle(ink.ink)
                    if let sceneVerse {
                        Text(theme.t("journey_scene_verse", sceneVerse)).gameText(GameType.body.weight(600)).foregroundStyle(ink.muted)
                    }
                } else {
                    Tobias(size: 96).padding(.top, 12)
                }
                Text(theme.t("journey_read_first_title", chapterTitle)).gameText(GameType.title).foregroundStyle(ink.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(theme.t(readIt ? "journey_read_done_text" : "journey_read_first_text", chapterTitle))
                    .gameText(GameType.lead).foregroundStyle(ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Color.clear.frame(height: 4)
                if readIt {
                    GameButton(theme.t("journey_start"), action: start)
                    GameOutlineButton(theme.t("journey_reread", chapterTitle), action: read)
                } else {
                    GameButton(theme.t("journey_read_chapter_btn"), action: read)
                    GameOutlineButton(theme.t("journey_already_read"), action: start)
                }
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

/** A level the Journey has not reached yet: no way round the lock, but a way to the current stop. */
struct LockedLevel: View {
    @Environment(\.agape) private var theme
    let chapterTitle: String
    let stopTitle: String?
    let goCurrent: () -> Void
    let leave: () -> Void

    var body: some View {
        let ink = theme.gameInk
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "lock").font(.system(size: 36)).foregroundStyle(ink.muted).padding(.top, 24)
                    .accessibilityHidden(true)
                Text(theme.t("journey_level_locked_title")).gameText(GameType.title).foregroundStyle(ink.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(theme.t("journey_level_locked_text", chapterTitle)).gameText(GameType.lead).foregroundStyle(ink.muted)
                    .fixedSize(horizontal: false, vertical: true)
                Color.clear.frame(height: 4)
                if let stopTitle { GameButton(theme.t("journey_go_current", stopTitle), action: goCurrent) }
                GameOutlineButton(theme.t("journey_back_to_path"), action: leave)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

struct OutOfHearts: View {
    @Environment(\.agape) private var theme
    let hud: JourneyHud
    let chapterTitle: String
    let canRead: Bool
    let missed: Int
    let read: () -> Void
    let practise: () -> Void
    let goOn: () -> Void
    let leave: () -> Void

    var body: some View {
        let ink = theme.gameInk
        ScrollView {
            VStack(spacing: 16) {
                Tobias(size: 96, sad: hud.hearts == 0).padding(.top, 12)
                Text(theme.t("journey_out_title")).gameText(GameType.title).foregroundStyle(ink.ink)
                    .accessibilityAddTraits(.isHeader)
                if hud.hearts > 0 {
                    Text(theme.t("journey_out_back")).gameText(GameType.lead).foregroundStyle(ink.muted)
                    GameButton(theme.t("journey_continue"), action: goOn)
                } else {
                    Text(theme.t("journey_out_text")).gameText(GameType.lead).foregroundStyle(ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(formatWait(hud.nextHeartMs)).gameText(GameType.display).foregroundStyle(ink.rubric).monospacedDigit()
                    Text(theme.t("journey_out_wait")).gameText(GameType.caption).foregroundStyle(ink.muted)
                    Color.clear.frame(height: 4)
                    // A heart for talents, the one way to go on at once; reading and practising stay, without hearts.
                    BuyHeart(hud: hud)
                    if canRead { GameOutlineButton(theme.t("journey_read_chapter", chapterTitle), action: read) }
                    if missed > 0 { GameOutlineButton(theme.plural("journey_out_practise", missed), action: practise) }
                }
                GameOutlineButton(theme.t("journey_back_to_path"), action: leave)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

/** The second action of a screen: a wide glass button. */
struct SecondaryButton: View {
    @Environment(\.agape) private var theme
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).textRole(theme.type.labelLarge).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .agapeGlassButton()
        .controlSize(.large)
        .tint(theme.colors.primary)
    }
}

struct HeartsRow: View {
    @Environment(\.agape) private var theme
    let hearts: Int

    var body: some View {
        let c = theme.colors
        HStack(spacing: 2) {
            ForEach(0..<Hearts.max, id: \.self) { i in
                // A heart that is lost shrinks away; one that comes back grows in.
                Image(systemName: i < hearts ? "heart.fill" : "heart")
                    .font(.system(size: 19))
                    .foregroundStyle(i < hearts ? c.danger : c.danger.opacity(0.45))
                    .scaleEffect(i < hearts ? 1 : 0.8)
                    .animation(.spring(response: 0.35, dampingFraction: 0.4), value: hearts)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.t("journey_hearts_label", hearts, Hearts.max))
    }
}
