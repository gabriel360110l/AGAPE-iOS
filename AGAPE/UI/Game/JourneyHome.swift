import SwiftUI

/**
 * The Bible Journey's own page to play from (JourneyHome.kt): a calm title page over the landscape where the reader
 * stands, one big button to go on, hearts and talents kept small, the cards at the top right, and below it the daily
 * goal, the stop of the day and the review. Every time the game is opened, clouds part over it first (see
 * `JourneyOpening`); a tap skips them, and with Reduce Motion it only fades in.
 */
struct JourneyHome: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /**
     * Once each time the game is opened: kept while the page is in the navigation stack, so coming back from a level
     * or the cards does not play it again.
     */
    @State private var opening = true

    var body: some View {
        ZStack {
            JourneyPlayPage(covered: opening)
            if opening {
                CloudOpening(reduced: reduceMotion) { opening = false }
            }
        }
    }
}

private struct JourneyPlayPage: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    /** True while the opening lies over the page: the bar with the way back and the cards waits until it is gone. */
    let covered: Bool
    @State private var titles: [String: String] = [:]

    var body: some View {
        let lang = theme.language
        let ink = theme.gameInk
        let game = model.game.state
        let worlds = model.game.worlds(model.content, model.tradition, lang)
        let index = GamePath.startWorld(worlds, game.stars)
        let journey = JourneyContent(content: model.content, bible: model.bible)
        GeometryReader { outer in
            let top = outer.safeAreaInsets.top
            ScrollView {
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
                    VStack(spacing: 0) {
                        // The landscape where the reader stands, edge to edge under the bar, with the story's roundel
                        // (or Tobias) in front of it.
                        ZStack(alignment: .bottom) {
                            LivingZoneScene(zone: zone)
                            Group {
                                if let scene {
                                    SceneRoundel(scene: scene, tone: Scenes.tone(scene, game.stars), size: 120, cardsOpen: true)
                                } else {
                                    OpensCard(figure: Figures.tobias) { Tobias(size: 96).accessibilityHidden(true) }
                                }
                            }
                            .padding(.bottom, 16)
                        }
                        .frame(maxWidth: .infinity).frame(height: 300 + top)
                        .clipped()
                        // A thin gold band where the picture meets the page, as on the cards.
                        Rectangle().fill(GameColors.gold).frame(height: 3).accessibilityHidden(true)

                        VStack(spacing: 4) {
                            VStack(spacing: 4) {
                                GameCaption(world.title[lang], color: ink.rubric)
                                Text(theme.t("journey_title"))
                                    .gameText(GameType.display.sized(34)).foregroundStyle(ink.ink)
                                    .multilineTextAlignment(.center)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isHeader)
                            Rectangle().fill(GameColors.gold).frame(width: 56, height: 2).padding(.vertical, 4)
                                .accessibilityHidden(true)
                            Text(next == nil ? theme.t("journey_world_done") : [stopName, title].compactMap { $0 }.joined(separator: " · "))
                                .gameText(GameType.lead).foregroundStyle(ink.muted)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 24).padding(.top, 24)

                        VStack(spacing: 8) {
                            if let next {
                                let label = game.stars.isEmpty ? theme.t("journey_begin") : theme.t("journey_go_on", stopName ?? "")
                                GameButton(label, minHeight: 64) { nav.open(.journeyLevel(id: next.id)) }
                            }
                            GameOutlineButton(theme.t("journey_open_map")) { nav.open(.journeyMap) }
                        }
                        .padding(.horizontal, 24).padding(.top, 16)

                        // Hearts and talents, small and quiet under the buttons; a tap on the hearts still opens their sheet.
                        JourneyClock { hud in HudRow(hud: hud) }
                            .scaleEffect(0.9)
                            .opacity(0.9)
                            .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 8)

                        VStack(spacing: 16) {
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
                    .task(id: "\(world.index)|\(lang.tag)|\(model.tradition.rawValue)") {
                        let journey = JourneyContent(content: model.content, bible: model.bible)
                        titles = await Task.detached(priority: .userInitiated) { journey.titles(world, lang) }.value
                    }
                }
            }
            .ignoresSafeArea(edges: .top)
        }
        .background(ink.ground.ignoresSafeArea())
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar(covered ? .hidden : .visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CardsButton { nav.open(.journeyCards()) }
            }
        }
    }
}

/** The way to "My cards" at the top right: a small stack of gold-edged cards and the words. */
private struct CardsButton: View {
    @Environment(\.agape) private var theme
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            HStack(spacing: 8) {
                Canvas { ctx, size in
                    let w = size.width * 0.62, h = size.height * 0.8
                    for (i, col) in [GameColors.goldDeep, GameColors.crimson].enumerated() {
                        let x = CGFloat(i) * size.width * 0.3
                        let y = CGFloat(1 - i) * size.height * 0.16
                        ctx.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: 3), with: .color(GameColors.goldLight))
                        ctx.fill(Path(roundedRect: CGRect(x: x + 2, y: y + 2, width: w - 4, height: h - 4), cornerRadius: 2), with: .color(col))
                    }
                }
                .frame(width: 22, height: 24)
                .accessibilityHidden(true)
                Text(theme.t("cards_title")).gameText(GameType.body.weight(600)).foregroundStyle(GameColors.sepiaInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14).padding(.vertical, 4)
            .frame(minHeight: 44)
            .background(GameColors.parchment.opacity(0.94), in: Capsule())
            .overlay(Capsule().strokeBorder(GameColors.gold, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.t("cards_title"))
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

/** The warm sky behind the clouds, the colour of the cards' painted evenings. */
private let openingSky = GameRGB(argb: 0xFFF2CF8E)
private let openingSun = Color(argb: 0xFFFFF1C4)

/**
 * Clouds over a warm sky part to both sides as the sun comes through; no gradient and no text in the drawing. At most
 * `JourneyOpening.durationMs`; a tap anywhere ends it. With Reduce Motion only a parchment veil fades away.
 */
private struct CloudOpening: View {
    @Environment(\.agape) private var theme
    let reduced: Bool
    let onDone: () -> Void
    @State private var start = Date()
    @State private var done = false

    var body: some View {
        TimelineView(.animation) { timeline in
            let ms = Self.heldAt ?? Int(timeline.date.timeIntervalSince(start) * 1000)
            if reduced {
                GameColors.parchment.opacity(1 - JourneyOpening.faded(ms))
            } else {
                let parted = JourneyOpening.parted(ms)
                ZStack(alignment: .bottom) {
                    // The sky stays solid and the clouds are opaque; only at the very end does the whole layer fade,
                    // so nothing looks smudged where two clouds overlap.
                    Canvas { ctx, size in draw(ctx, size, parted) }
                        .opacity(1 - fade(parted))
                    Text(theme.t("journey_opening_skip")).gameText(GameType.caption).foregroundStyle(GameColors.sepia)
                        .opacity(1 - fade(parted))
                        .padding(.bottom, 32)
                }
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
            // Held still for the CI screenshots (one picture takes longer there than the whole opening).
            if Self.heldAt != nil { return }
            // A task cancelled because the page was rebuilt (as a navigation push can do) is not the end of the
            // opening: only a sleep that ran its course, or a tap, ends it.
            do {
                try await Task.sleep(for: .milliseconds(JourneyOpening.durationMs(reducedMotion: reduced)))
            } catch {
                return
            }
            finish()
        }
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, _ parted: Double) {
        let w = size.width, h = size.height
        ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(openingSky.color))
        // The sun behind the clouds, in three solid rings, growing a little as they open.
        let sun = CGPoint(x: w / 2, y: h * 0.42)
        let r0 = w * (0.16 + 0.06 * parted)
        let sunLeft = max(1 - parted * 1.8, 0)
        let rings: [(CGFloat, Double)] = [(1.9, 0.35), (1.4, 0.55), (1.0, 1.0)]
        for (k, alpha) in rings {
            let r = r0 * k
            ctx.fill(Path(ellipseIn: CGRect(x: sun.x - r, y: sun.y - r, width: 2 * r, height: 2 * r)),
                     with: .color(openingSun.opacity(alpha * sunLeft)))
        }
        let drift = w * 0.85 * parted
        let shade = GameRGB(argb: GameColors.ARGB.parchmentShade).lerp(openingSky, 0.35).color
        let lit = GameRGB(argb: GameColors.ARGB.parchment).lerp(GameRGB(argb: GameColors.ARGB.goldLight), 0.45).color
        let rows = 7
        for i in 0..<rows {
            let y = h * (CGFloat(i) + 0.5) / CGFloat(rows)
            let r = w * (0.2 + 0.05 * CGFloat((i * 37) % 3))
            // Each row slides at its own pace, the lower rows a little slower, so the opening has depth.
            let d = drift * (1 - 0.06 * CGFloat(i))
            for at in [CGPoint(x: w * 0.22 - d, y: y), CGPoint(x: w * 0.78 + d, y: y + h * 0.04)] {
                // A shaded underside first, then the lit cloud a little higher: a painted cloud, not a blot.
                cloud(ctx, CGPoint(x: at.x, y: at.y + r * 0.14), r, shade)
                cloud(ctx, at, r, i % 2 == 0 ? GameColors.parchment : lit)
            }
        }
    }

    /** A moment to hold the opening at, given at launch as -agape_hold_opening_ms (CI screenshots only). */
    private static let heldAt: Int? = {
        let ms = UserDefaults(suiteName: UserDefaults.argumentDomain)?.integer(forKey: "agape_hold_opening_ms") ?? 0
        return ms > 0 ? ms : nil
    }()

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
