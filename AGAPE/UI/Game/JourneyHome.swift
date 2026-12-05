import SwiftUI

/**
 * The Bible Journey's own page to play from (JourneyHome.kt): the reader's next stop with its story, one button to
 * play it, the daily goal, the stop of the day and the review, and the way to the map. Once a day it opens with
 * clouds parting over the landscape (see `JourneyOpening`); a tap skips them, and with Reduce Motion they are not
 * shown at all.
 */
struct JourneyHome: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /** Decided once when the page opens, so coming back from a level does not play it again. */
    @State private var opening: Bool?

    var body: some View {
        ZStack {
            JourneyPlayPage()
            if opening == true {
                CloudOpening {
                    model.game.markOpeningShown()
                    opening = false
                }
                .transition(.opacity)
            }
        }
        .onAppear {
            if opening == nil { opening = JourneyOpening.due(model.game.openingShownDay(), model.game.today(), reducedMotion: reduceMotion) }
        }
    }
}

private struct JourneyPlayPage: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @State private var titles: [String: String] = [:]

    var body: some View {
        let lang = theme.language
        let ink = theme.gameInk
        let game = model.game.state
        let worlds = model.game.worlds(model.content, model.tradition, lang)
        let index = GamePath.startWorld(worlds, game.stars)
        let journey = JourneyContent(content: model.content, bible: model.bible)
        VStack(spacing: 0) {
            JourneyClock { hud in HudRow(hud: hud) }
                .padding(.horizontal, 16).padding(.bottom, 8)
            if worlds.indices.contains(index) {
                let world = worlds[index]
                let next = GamePath.current(world, game.stars)
                let at = next ?? world.levels.last
                let zone = at.map(Zones.of) ?? .eden
                let scene = at.flatMap { $0.milestone ? nil : Scenes.of(model.game.scenes, $0.book, $0.chapter) }
                let stopName = next.map { journey.title($0, lang) }
                let title = at.flatMap { $0.milestone ? nil : titles[$0.id] }
                let due = Review.due(game.mistakes, model.game.today(), max: Int.max).count
                // The stop of the day hangs on the trusted clock's day, so a clock or time zone set by hand cannot change it.
                let daily = DailyStop.pick(worlds, game.stars, day: model.game.trustedDay())
                ScrollView {
                    VStack(spacing: 16) {
                        // The landscape where the reader stands, with the story's roundel (or Tobias) in front of it.
                        ZStack(alignment: .bottom) {
                            LivingZoneScene(zone: zone)
                            Group {
                                if let scene {
                                    SceneRoundel(scene: scene, tone: Scenes.tone(scene, game.stars), size: 132, cardsOpen: true)
                                } else {
                                    OpensCard(figure: Figures.tobias) { Tobias(size: 96).accessibilityHidden(true) }
                                }
                            }
                            .padding(.bottom, 16)
                        }
                        .frame(maxWidth: .infinity).frame(height: 220)
                        .clipShape(GameBorders.panel)
                        .overlay(GameBorders.panel.strokeBorder(ink.rule, lineWidth: GameBorders.hairline))
                        .padding(.horizontal, 16)

                        VStack(spacing: 4) {
                            GameCaption(world.title[lang], color: ink.rubric)
                            Text(next == nil ? theme.t("journey_world_done") : stopName ?? "")
                                .gameText(GameType.display.sized(GameType.sizeTitle)).foregroundStyle(ink.ink)
                                .multilineTextAlignment(.center)
                            if let title {
                                Text(title).gameText(GameType.lead).foregroundStyle(ink.muted).multilineTextAlignment(.center)
                            }
                            // A short gold rule under the title, as on a title page.
                            Rectangle().fill(ink.rule).frame(width: 40, height: GameBorders.hairline).padding(.top, 4)
                                .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 24)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)

                        VStack(spacing: 8) {
                            if let next {
                                GameButton(theme.t("journey_play_stop", stopName ?? "")) { nav.open(.journeyLevel(id: next.id)) }
                            }
                            GameOutlineButton(theme.t("journey_open_map")) { nav.open(.journeyMap) }
                        }
                        .padding(.horizontal, 24)

                        VStack(spacing: 8) {
                            JourneyClock { hud in
                                GoalCard(done: DailyGoal.done(game, model.game.today(), readToday: hud.readToday))
                            }
                            if let daily {
                                DailyStopCard(level: daily, allStars: game.stars, name: journey.title(daily, lang)) {
                                    nav.open(.journeyLevel(id: daily.id))
                                }
                            }
                            if due > 0 {
                                ReviewCard(due: due) { nav.open(.journeyLevel(id: "", review: true)) }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .padding(.bottom, 32)
                }
                .task(id: "\(world.index)|\(lang.tag)|\(model.tradition.rawValue)") {
                    let journey = JourneyContent(content: model.content, bible: model.bible)
                    titles = await Task.detached(priority: .userInitiated) { journey.titles(world, lang) }.value
                }
            }
        }
        .padding(.top, 4)
        .background(ink.ground.ignoresSafeArea())
        .navigationTitle(theme.t("journey_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
    }
}

/**
 * An earlier stop to walk again today, with its story's roundel. Only an invitation: no extra talents, and the
 * stars it can still give are the ordinary ones.
 */
private struct DailyStopCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let level: Level
    let allStars: [String: Int]
    let name: String
    let open: () -> Void

    var body: some View {
        let ink = theme.gameInk
        let lang = theme.language
        let scene = Scenes.of(model.game.scenes, level.book, level.chapter)
        let stars = allStars[level.id] ?? 0
        GamePanel {
            HStack(spacing: 12) {
                if let scene {
                    SceneRoundel(scene: scene, tone: Scenes.tone(scene, allStars), size: 56)
                } else {
                    Tobias(size: 48)
                }
                VStack(alignment: .leading, spacing: 2) {
                    GameCaption(theme.t("journey_daily"))
                    Text(name).gameText(GameType.body.weight(600)).foregroundStyle(ink.ink)
                    if let scene {
                        Text(scene.title[lang]).gameText(GameType.small).foregroundStyle(ink.muted)
                    }
                    Text(stars >= 3 ? theme.t("journey_daily_full") : theme.plural("journey_daily_stars", stars))
                        .gameText(GameType.small).foregroundStyle(ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            GameOutlineButton(theme.t("journey_daily_play", name), action: open)
        }
    }
}

/**
 * Clouds over the journey's sky part to both sides; a plain parchment ground, no gradient and no text in the
 * drawing. At most `JourneyOpening.durationMs`; a tap anywhere ends it.
 */
private struct CloudOpening: View {
    @Environment(\.agape) private var theme
    let onDone: () -> Void
    @State private var start = Date()
    @State private var done = false

    var body: some View {
        TimelineView(.animation) { timeline in
            let ms = Int(timeline.date.timeIntervalSince(start) * 1000)
            let parted = JourneyOpening.parted(ms)
            ZStack(alignment: .bottom) {
                // The clouds are opaque and slide apart; only at the very end does the whole layer fade, so nothing
                // looks smudged where two clouds overlap.
                Canvas { ctx, size in
                    let w = size.width, h = size.height
                    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(GameColors.parchment.opacity(1 - parted)))
                    let drift = w * 0.8 * parted
                    let rows = 7
                    for i in 0..<rows {
                        let y = h * (CGFloat(i) + 0.5) / CGFloat(rows)
                        let r = w * (0.2 + 0.05 * CGFloat((i * 37) % 3))
                        for at in [CGPoint(x: w * 0.22 - drift, y: y), CGPoint(x: w * 0.78 + drift, y: y + h * 0.04)] {
                            // A shaded underside first, then the lit cloud a little higher: a painted cloud, not a blot.
                            cloud(ctx, CGPoint(x: at.x, y: at.y + r * 0.12), r, GameColors.parchmentShade)
                            cloud(ctx, at, r, i % 2 == 0 ? GameColors.parchment
                                  : GameRGB(argb: GameColors.ARGB.parchment).lerp(GameRGB(argb: GameColors.ARGB.goldLight), 0.35).color)
                        }
                    }
                }
                .opacity(1 - fade(parted))
                Text(theme.t("journey_opening_skip")).gameText(GameType.caption).foregroundStyle(GameColors.sepia)
                    .opacity(1 - parted)
                    .padding(.bottom, 32)
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.t("journey_opening_label"))
        .accessibilityHint(theme.t("journey_opening_skip"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { finish() }
        .task {
            start = Date()
            try? await Task.sleep(for: .milliseconds(JourneyOpening.durationMs))
            finish()
        }
    }

    private func finish() {
        guard !done else { return }
        done = true
        onDone()
    }

    private func fade(_ parted: Double) -> Double { min(max((parted - 0.75) / 0.25, 0), 1) }

    private func cloud(_ ctx: GraphicsContext, _ at: CGPoint, _ r: CGFloat, _ color: Color) {
        func dot(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
            ctx.fill(Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius)), with: .color(color))
        }
        dot(at.x - r * 0.7, at.y + r * 0.15, r * 0.7)
        dot(at.x, at.y, r)
        dot(at.x + r * 0.8, at.y + r * 0.2, r * 0.75)
        ctx.fill(Path(CGRect(x: at.x - r * 1.2, y: at.y + r * 0.1, width: r * 2.6, height: r * 0.75)), with: .color(color))
    }
}
