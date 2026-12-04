import SwiftUI

// MARK: - The header: lamp, hearts and talents

/** What the journey's header shows: the lamp, the hearts (with the wait for the next one) and the talents. */
struct JourneyHud {
    let lamp: Lamp.State
    let hearts: Int
    let nextHeartMs: Int64
    let talents: Int
    let readToday: Bool
    /** Whether a heart can be bought now, and for how many talents (nil once today's three are bought). */
    var shop: HeartShop.Status = .full
    var heartPrice: Int? = nil
}

/**
 * The time for the hearts: it moves once a second only while a heart is on its way back, and stops when they are all
 * there, so nothing ticks on Home or the path with full hearts.
 */
struct HeartSchedule: TimelineSchedule {
    let start: Date
    /** When every heart is back; nil when they all are. */
    let until: Date?

    func entries(from startDate: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var next: Date? = start
        let end = until
        return AnyIterator {
            guard let current = next else { return nil }
            if let end, current < end {
                next = min(current.addingTimeInterval(1), end.addingTimeInterval(0.05))
            } else {
                next = nil
            }
            return current
        }
    }
}

/** Gives `content` the journey's header values, kept up to date while a heart comes back. */
struct JourneyClock<Content: View>: View {
    @Environment(AppModel.self) private var model
    @ViewBuilder let content: (JourneyHud) -> Content

    var body: some View {
        let game = model.game.state
        let readDays = model.progress.readDays
        let start = Date()
        // The hearts run on the game's trusted clock (TrustedClock); between two readings it moves with real time, so
        // the countdown is the wall clock shifted by the difference measured now.
        let offset = model.game.trustedNow() - GameStore.millis(start)
        let full = Hearts.fullAt(game, GameStore.millis(start) + offset).map { Date(timeIntervalSince1970: Double($0 - offset) / 1000) }
        TimelineView(HeartSchedule(start: start, until: full)) { context in
            let now = GameStore.millis(context.date) + offset
            let today = Streaks.dayNumber(context.date)
            let shopDay = TrustedClock.day(now)
            content(JourneyHud(lamp: Lamp.state(game.playedDays.union(readDays), today: today), hearts: Hearts.now(game, now),
                               nextHeartMs: Hearts.nextIn(game, now), talents: game.talents, readToday: readDays.contains(today),
                               shop: HeartShop.status(game, now, shopDay), heartPrice: HeartShop.price(game, shopDay)))
        }
    }
}

/** "4:59": minutes and seconds until the next heart. */
func formatWait(_ ms: Int64) -> String {
    let s = (ms + 999) / 1000
    return String(format: "%d:%02d", Int(s / 60), Int(s % 60))
}

/**
 * The way to a heart with talents: a button with today's price, or one plain line saying why not (too few talents,
 * or today's three are bought). Nothing when the hearts are full. (BuyHeart in JourneyScreen.kt)
 */
struct BuyHeart: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let hud: JourneyHud
    var onBought: () -> Void = {}

    var body: some View {
        let c = theme.colors
        switch hud.shop {
        case .full:
            EmptyView()
        case .canBuy:
            PrimaryButton(title: theme.t("journey_buy_heart", hud.heartPrice ?? 0)) {
                if model.game.buyHeart() { onBought() }
            }
        case .tooFewTalents:
            Text(theme.t("journey_buy_heart_too_few", hud.heartPrice ?? 0, hud.talents))
                .textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        case .dayLimit:
            Text(theme.t("journey_buy_heart_limit", HeartShop.perDay))
                .textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/** Tapping the hearts in the header: the rules, the wait for the next heart, and buying one with talents. */
struct HeartsSheet: View {
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let c = theme.colors
        NavigationStack {
            JourneyClock { hud in
                ScrollView {
                    VStack(spacing: 16) {
                        HStack(spacing: 4) {
                            ForEach(0..<Hearts.max, id: \.self) { i in
                                Image(systemName: i < hud.hearts ? "heart.fill" : "heart").font(.system(size: 24)).foregroundStyle(c.danger)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(theme.t("journey_hearts_label", hud.hearts, Hearts.max))
                        Text(theme.t("journey_hearts_rules", Hearts.max, Int(Hearts.regenMs / 60_000)))
                            .textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        if hud.hearts < Hearts.max {
                            Text(theme.t("journey_next_heart_in", formatWait(hud.nextHeartMs)))
                                .textRole(theme.type.titleMedium).foregroundStyle(c.primary).monospacedDigit()
                        }
                        BuyHeart(hud: hud) { if hud.hearts + 1 >= Hearts.max { dismiss() } }
                    }
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle(theme.t("journey_hearts_title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(theme.t("journey_hearts_close")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .agapeSheetBackground()
    }
}

struct HudRow: View {
    @Environment(\.agape) private var theme
    let hud: JourneyHud
    /** Off inside a card that is a button itself (Home), where the whole card opens the Journey. */
    var opensHearts = true
    @State private var heartsOpen = false

    var body: some View {
        let c = theme.colors
        HStack {
            pill {
                OilLamp(size: 20, lit: hud.lamp.days > 0, dimmed: hud.lamp.dimmed)
                Text("\(hud.lamp.days)").textRole(theme.type.labelLarge).foregroundStyle(c.ink)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(theme.plural("journey_lamp_days", hud.lamp.days))
            Spacer(minLength: 8)
            if opensHearts {
                Button { heartsOpen = true } label: { heartsPill.contentShape(Capsule()) }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(theme.t("journey_hearts_label", hud.hearts, Hearts.max))
                    // What a tap does, as Android's onClickLabel: "Hearts and buy" / "Hartjes en kopen".
                    .accessibilityHint(theme.t("journey_hearts_open"))
                    .accessibilityAddTraits(.isButton)
                    .sheet(isPresented: $heartsOpen) { HeartsSheet() }
            } else {
                heartsPill
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(theme.t("journey_hearts_label", hud.hearts, Hearts.max))
            }
            Spacer(minLength: 8)
            pill {
                Image(systemName: "circle.circle.fill").font(.system(size: 15)).foregroundStyle(c.accent)
                Text("\(hud.talents)").textRole(theme.type.labelLarge).foregroundStyle(c.ink)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(theme.t("journey_talents_label", hud.talents))
        }
    }

    private var heartsPill: some View {
        pill {
            ForEach(0..<Hearts.max, id: \.self) { i in
                Image(systemName: i < hud.hearts ? "heart.fill" : "heart").font(.system(size: 13)).foregroundStyle(theme.colors.danger)
            }
            if hud.hearts < Hearts.max {
                Text(formatWait(hud.nextHeartMs)).textRole(theme.type.labelMedium).foregroundStyle(theme.colors.inkMuted).monospacedDigit()
            }
        }
    }

    private func pill<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(spacing: 5) { content() }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(theme.colors.surface, in: Capsule())
            .overlay(Capsule().stroke(theme.colors.line, lineWidth: 1))
    }
}

func zoneNameKey(_ zone: Zone) -> String {
    switch zone {
    case .eden: "journey_zone_eden"
    case .flood: "journey_zone_flood"
    case .babel: "journey_zone_babel"
    case .egypt: "journey_zone_egypt"
    case .land: "journey_zone_land"
    case .exile: "journey_zone_exile"
    case .galilee: "journey_zone_galilee"
    case .church: "journey_zone_church"
    }
}

// MARK: - The path's sizes and colours

private enum PathMetrics {
    static let node: CGFloat = 64
    static let seal: CGFloat = 84
    static let nodeTop: CGFloat = 14
    static let row: CGFloat = 132
    static let sealRow: CGFloat = 156
    static let swing: CGFloat = 84

    /**
     * How far a stop sits from the middle. Two waves of different length make bends that vary (wide, then tight, then
     * almost straight), so the path never looks like the same curve again and again.
     */
    static func swingAt(_ i: Int) -> CGFloat {
        let a = 0.62 * sin(Double(i) * 0.9)
        let b = 0.38 * sin(Double(i) * 0.37 + 1.1)
        return CGFloat(min(max(a + b, -1), 1))
    }

    static func rowHeight(_ level: Level) -> CGFloat { level.milestone ? sealRow : row }
    static func nodeSize(_ level: Level) -> CGFloat { level.milestone ? seal : node }
}

/** The path's colours: sand, its shaded edge, and gold where the reader has already walked. */
private enum PathInk {
    static let walked = Color(argb: 0xFFF2C14E)
    static let walkedGlow = Color(argb: 0x66FFE08A)
    static let current = Color(argb: 0xFFE0603E)
    static let currentDeep = Color(argb: 0xFFB2452A)
    static let gold = Color(argb: 0xFFF2C14E)
    static let goldDeep = Color(argb: 0xFFC98E1C)
    static let stone = Color(argb: 0xFFE6DFD2)
    static let stoneDeep = Color(argb: 0xFFBDB3A2)
}

// MARK: - The Journey

/**
 * The Bible Journey: the eight worlds as tabs, and the chosen world's path through its landscapes. Only the stops
 * already reached, the level to play and the next few are shown; further on the road fades into mist, so the
 * reader never faces a total count. Tobias stands by the level to play next. (JourneyScreen.kt)
 */
struct JourneyView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var chosen: Int?
    @State private var pages = 0
    @State private var lockedNote: Int?
    @State private var titles: [String: String] = [:]

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let worlds = model.game.worlds(model.content, model.tradition, lang)
        let stars = model.game.state.stars
        let shown = min(chosen ?? GamePath.startWorld(worlds, stars), max(worlds.count - 1, 0))
        VStack(spacing: 0) {
            JourneyClock { hud in HudRow(hud: hud) }
                .padding(.horizontal, 16).padding(.bottom, 8)
            worldTabs(worlds, stars, shown)
            if let i = lockedNote, worlds.indices.contains(i), i > 0 {
                lockedBanner(worlds[i], worlds[i - 1])
                    .padding(.horizontal, 16).padding(.top, 8)
                    .transition(.opacity)
            }
            if worlds.indices.contains(shown) {
                path(worlds, worlds[shown], stars)
            }
        }
        .padding(.top, 4)
        .background(c.background.ignoresSafeArea())
        .navigationTitle(theme.t("journey_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task(id: "\(shown)|\(lang.tag)|\(model.tradition.rawValue)") {
            guard worlds.indices.contains(shown) else { return }
            let journey = JourneyContent(content: model.content, bible: model.bible), world = worlds[shown]
            titles = await Task.detached(priority: .userInitiated) { journey.titles(world, lang) }.value
        }
        .task(id: lockedNote) {
            guard lockedNote != nil else { return }
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            withAnimation { lockedNote = nil }
        }
    }

    // MARK: World tabs

    private func worldTabs(_ worlds: [World], _ stars: [String: Int], _ shown: Int) -> some View {
        let c = theme.colors
        let lang = theme.language
        return ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(worlds) { w in
                        let selected = w.index == shown
                        let open = GamePath.worldOpen(worlds, w.index, stars)
                        let pal = zonePalette(w.levels.first.map(Zones.of) ?? .eden, dark: c.isDark)
                        Button {
                            withAnimation(.snappy) {
                                if open { chosen = w.index; pages = 0; lockedNote = nil } else { lockedNote = w.index }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if open {
                                    Circle().fill(LinearGradient(colors: [pal.skyTop, pal.ground], startPoint: .top, endPoint: .bottom))
                                        .overlay(Circle().stroke(Color.white.opacity(0.6), lineWidth: 1))
                                        .frame(width: 14, height: 14)
                                } else {
                                    Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(c.inkFaint)
                                }
                                Text("\(w.index + 1) · \(w.title[lang])").textRole(theme.type.labelLarge).lineLimit(1)
                                    .foregroundStyle(selected ? c.onPrimary : open ? c.ink : c.inkMuted)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(selected ? c.primary : c.surface, in: Capsule())
                            .overlay(Capsule().stroke(selected ? c.primary : c.line, lineWidth: 1))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .id(w.index)
                        .accessibilityLabel(open ? "\(w.index + 1) · \(w.title[lang])" : theme.t("journey_world_locked_label", w.title[lang]))
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                    }
                }
                .padding(.horizontal, 16)
            }
            .onAppear { proxy.scrollTo(shown, anchor: .center) }
            .onChange(of: shown) { _, new in withAnimation { proxy.scrollTo(new, anchor: .center) } }
        }
    }

    /** A locked world was tapped: say kindly what opens it. */
    private func lockedBanner(_ world: World, _ before: World) -> some View {
        let c = theme.colors
        let lang = theme.language
        return HStack(spacing: 10) {
            Image(systemName: "lock.fill").foregroundStyle(c.accent)
            Text(theme.t("journey_world_locked", world.title[lang], before.title[lang]))
                .textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { withAnimation { lockedNote = nil } } label: {
                Image(systemName: "xmark").foregroundStyle(c.inkMuted).padding(6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(theme.t("close"))
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(c.surfaceSunken, in: theme.cardShape)
        .accessibilityElement(children: .combine)
    }

    // MARK: The path

    private func path(_ worlds: [World], _ world: World, _ stars: [String: Int]) -> some View {
        let lang = theme.language
        let current = GamePath.current(world, stars)
        let visible = GamePath.visible(world, stars)
        // A long walked world stays short: only the last stretch, with earlier stops a tap away.
        let start = min(GamePath.firstShown(world, stars, pages), max(visible.count - 1, 0))
        let stops = Array(visible.dropFirst(start))
        let atEnd = visible.last == world.levels.last
        let nextWorld = worlds.indices.contains(world.index + 1) ? worlds[world.index + 1] : nil
        let due = Review.due(model.game.state.mistakes, model.game.today(), max: Int.max).count
        let journey = JourneyContent(content: model.content, bible: model.bible)
        let focus = current?.id ?? stops.last?.id
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    WorldHero(world: world).id("hero")
                    JourneyClock { hud in
                        GoalCard(done: DailyGoal.done(model.game.state, model.game.today(), readToday: hud.readToday))
                    }
                    .padding(.horizontal, 16).padding(.vertical, 4)
                    if due > 0 {
                        ReviewCard(due: due) { nav.open(.journeyLevel(id: "", review: true)) }
                            .padding(.horizontal, 16).padding(.vertical, 4)
                    }
                    Color.clear.frame(height: 8)
                    if start > 0 {
                        Button {
                            withAnimation(.snappy) { pages += 1 }
                        } label: {
                            Label(theme.t("journey_show_earlier"), systemImage: "chevron.up").textRole(theme.type.labelLarge)
                                .frame(maxWidth: .infinity).padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(theme.colors.primary)
                    }
                    ForEach(Array(stops.enumerated()), id: \.element.id) { i, level in
                        let zone = Zones.of(level)
                        let prev = i > 0 ? stops[i - 1] : nil
                        let next = i + 1 < stops.count ? stops[i + 1] : nil
                        let levelStars = stars[level.id] ?? 0
                        VStack(spacing: 0) {
                            // A new landscape begins: its painted scene stands across the path.
                            if let prev, Zones.of(prev) != zone { ZoneBand(zone: zone, book: level.book) }
                            LevelStop(
                                level: level, zone: zone,
                                label: journey.title(level, lang),
                                title: level.milestone ? journey.milestoneRange(level, lang) : titles[level.id],
                                bookTitle: !level.milestone && level.chapter == 1 && i > 0 ? model.content.bookName(level.book, lang) : nil,
                                stars: levelStars, isCurrent: level == current,
                                unlocked: GamePath.unlocked(worlds, level, stars),
                                prev: prev.flatMap { Zones.of($0) == zone ? $0 : nil }, next: next,
                                walkedIn: prev.map { (stars[$0.id] ?? 0) > 0 && (levelStars > 0 || level == current) } ?? false,
                                walkedOut: next.map { levelStars > 0 && ((stars[$0.id] ?? 0) > 0 || $0 == current) } ?? false,
                                ahead: current.map { max(level.indexInWorld - $0.indexInWorld, 0) } ?? 0
                            ) {
                                nav.open(.journeyLevel(id: level.id))
                            }
                        }
                        .id(level.id)
                    }
                    end(world, current: current, nextWorld: nextWorld, atEnd: atEnd, last: visible.last)
                }
                .padding(.bottom, 32)
            }
            .onAppear { scroll(proxy, to: focus, start: start, current: current) }
            .onChange(of: world.index) { _, _ in scroll(proxy, to: focus, start: start, current: current) }
        }
    }

    /** Opens with the level to play in view (or the world's picture at its start). */
    private func scroll(_ proxy: ScrollViewProxy, to id: String?, start: Int, current: Level?) {
        guard let id else { return }
        if start == 0 && (current?.indexInWorld ?? 99) < 2 {
            proxy.scrollTo("hero", anchor: .top)
        } else {
            proxy.scrollTo(id, anchor: UnitPoint(x: 0.5, y: 0.4))
        }
    }

    @ViewBuilder
    private func end(_ world: World, current: Level?, nextWorld: World?, atEnd: Bool, last: Level?) -> some View {
        if atEnd, let nextWorld {
            // The end of the world is in sight: its gate to the next world, open once the world is walked.
            WorldGate(next: nextWorld, open: current == nil) {
                withAnimation(.snappy) { chosen = nextWorld.index; pages = 0 }
            }
        } else if current == nil {
            Text(theme.t("journey_world_done")).textRole(theme.type.titleMedium).foregroundStyle(theme.colors.primary)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(24)
        } else if let last {
            MistEnd(zone: Zones.of(last))
        }
    }
}

// MARK: - Pieces of the path

/** The world's opening picture: its first landscape, with its name on a plate and its figure. */
private struct WorldHero: View {
    @Environment(\.agape) private var theme
    let world: World

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let first = world.levels.first {
            let zone = Zones.of(first)
            ZStack(alignment: .topLeading) {
                ZoneScene(zone: zone)
                VStack(alignment: .leading, spacing: 2) {
                    Text(world.subtitle[lang]).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                    Text(world.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                }
                .padding(.horizontal, 14).padding(.vertical, 8)
                .frame(maxWidth: 230, alignment: .leading)
                .background(c.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(12)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                FigureMedallion(figure: figuresOf(zone, first.book)[0], zone: zone, size: 72)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .topTrailing)
            }
            .frame(height: 196)
            .clipShape(theme.cardShape)
            .padding(.horizontal, 16).padding(.vertical, 8)
        }
    }
}

/** Where one landscape gives way to the next: a wide painted band with the new landscape's name. */
private struct ZoneBand: View {
    @Environment(\.agape) private var theme
    let zone: Zone
    let book: String

    var body: some View {
        let c = theme.colors
        ZStack(alignment: .top) {
            ZoneScene(zone: zone)
            HStack(spacing: 8) {
                FigureMedallion(figure: figuresOf(zone, book)[0], zone: zone, size: 36)
                Text(theme.t(zoneNameKey(zone))).textRole(theme.type.titleSmall).foregroundStyle(c.ink)
            }
            .padding(.leading, 6).padding(.trailing, 16).padding(.vertical, 6)
            .background(c.surface.opacity(0.92), in: Capsule())
            .padding(.top, 12)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
        .frame(height: 150)
        .clipped()
    }
}

/**
 * The gate at the end of a world, in the next world's landscape. Closed, it says kindly that finishing this world
 * opens it; open, it celebrates and leads into the next world.
 */
private struct WorldGate: View {
    @Environment(\.agape) private var theme
    let next: World
    let open: Bool
    let enter: () -> Void

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let zone = next.levels.first.map(Zones.of) ?? .eden
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                WorldGateArt(zone: zone, open: open)
                VStack(spacing: 2) {
                    Text(next.gate[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    Text(theme.t(open ? "journey_gate_open" : "journey_gate_locked")).textRole(theme.type.bodySmall)
                        .foregroundStyle(open ? c.accentText : c.inkMuted)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(c.surface.opacity(0.93), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.top, 12)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)
                if !open {
                    Image(systemName: "lock.fill").font(.system(size: 16)).foregroundStyle(.white)
                        .frame(width: 30, height: 30).background(Color.black.opacity(0.6), in: Circle())
                        .frame(maxHeight: .infinity).padding(.top, 56)
                        .accessibilityHidden(true)
                }
            }
            .frame(height: 250)
            .clipped()
            if open {
                PrimaryButton(title: theme.t("journey_gate_enter", next.title[lang]), action: enter)
                    .padding(.horizontal, 24).padding(.vertical, 12)
            }
        }
        .padding(.bottom, 16)
    }
}

/** The end of what can be seen: the ground fades into mist. */
private struct MistEnd: View {
    @Environment(\.agape) private var theme
    let zone: Zone

    var body: some View {
        let c = theme.colors
        let pal = zonePalette(zone, dark: c.isDark)
        let background = c.background
        ZStack {
            Canvas { ctx, size in
                drawGround(ctx, size, zone, pal, seed: 7)
                ctx.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .linearGradient(Gradient(colors: [pal.mist.opacity(0.86), background]), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
                // Banks of cloud drifting over the road.
                let banks: [(CGFloat, CGFloat)] = [(0.18, 0.25), (0.5, 0.15), (0.8, 0.3), (0.32, 0.5), (0.68, 0.55)]
                for (x, y) in banks {
                    cloud(ctx, CGPoint(x: size.width * x, y: size.height * y), size.width * 0.12, pal.mist.opacity(0.9))
                }
            }
            Text(theme.t("journey_mist")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                .multilineTextAlignment(.center).padding(.horizontal, 40)
        }
        .frame(height: 170)
    }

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

/** The daily goal: one level, or a chapter read; a simple check when it is done. */
private struct GoalCard: View {
    @Environment(\.agape) private var theme
    let done: Int

    var body: some View {
        let c = theme.colors
        let reached = done >= DailyGoal.levels
        AgapeCard(padding: 14) {
            HStack(spacing: 12) {
                OilLamp(size: 28, lit: reached)
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.t("journey_goal")).textRole(theme.type.titleSmall).foregroundStyle(c.ink)
                    Text(theme.t(reached ? "journey_goal_done" : "journey_goal_todo")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if reached {
                    Image(systemName: "checkmark").font(.system(size: 18, weight: .semibold)).foregroundStyle(c.primary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ReviewCard: View {
    @Environment(\.agape) private var theme
    let due: Int
    let open: () -> Void

    var body: some View {
        let c = theme.colors
        AgapeCard(padding: 14, action: open) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 22)).foregroundStyle(c.accent).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.t("journey_review")).textRole(theme.type.titleSmall).foregroundStyle(c.ink)
                    Text(theme.plural("journey_review_due", due)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
            }
        }
    }
}

/** The level to play breathes gently, so the eye finds it at once (still when animations are off). */
private struct Breathing: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let on: Bool
    @State private var big = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(on && big && !reduceMotion ? 1.07 : 1)
            .onAppear {
                guard on, !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { big = true }
            }
            .onChange(of: reduceMotion) { _, still in if still { big = false } }
    }
}

/**
 * One stop of the path on its own patch of landscape. The trail from the stop before and to the stop after is drawn
 * in two halves, each clipped to its own row, so the ground of the next row never covers it. Stops further ahead
 * than the current one sink into mist (`ahead` steps away).
 */
private struct LevelStop: View {
    @Environment(\.agape) private var theme
    let level: Level
    let zone: Zone
    let label: String
    let title: String?
    let bookTitle: String?
    let stars: Int
    let isCurrent: Bool
    let unlocked: Bool
    let prev: Level?
    let next: Level?
    let walkedIn: Bool
    let walkedOut: Bool
    let ahead: Int
    let onTap: () -> Void

    var body: some View {
        let c = theme.colors
        let pal = zonePalette(zone, dark: c.isDark)
        let height = PathMetrics.rowHeight(level)
        let nodeSize = PathMetrics.nodeSize(level)
        let swing = PathMetrics.swingAt(level.indexInWorld)
        let x = PathMetrics.swing * swing
        let side: CGFloat = swing > 0 ? -1 : 1
        let mist = ahead <= 0 ? 0 : min(Double(ahead) / Double(GamePath.ahead + 1), 0.9)
        let figures = figuresOf(zone, level.book)
        let figure: Figure? = !level.milestone && level.step % 6 == 3 && bookTitle == nil && !isCurrent
            ? figures[(level.step / 6) % figures.count] : nil
        let showProp = figure == nil && bookTitle == nil && !isCurrent && level.indexInWorld % 2 == 1 && !level.milestone
        let stateLabel: String = stars > 0 ? theme.plural("journey_stars", stars)
            : isCurrent ? theme.t("journey_next") : !unlocked ? theme.t("journey_locked") : ""
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .top) {
                Canvas { ctx, size in
                    drawGround(ctx, size, zone, pal, seed: QuizGenerator.seed(level.id))
                    let center = CGPoint(x: size.width / 2 + x, y: PathMetrics.nodeTop + nodeSize / 2)
                    // The landmark of this stretch, on the far side of the bend.
                    if showProp {
                        let props = propsOf(zone)
                        let s: CGFloat = 78
                        let px = size.width / 2 + x + 148 * side - s / 2
                        drawProp(ctx, props[(level.indexInWorld / 2) % props.count], pal, at: CGPoint(x: px, y: 10), side: s)
                    }
                    if let prev {
                        let from = CGPoint(x: size.width / 2 + PathMetrics.swing * PathMetrics.swingAt(prev.indexInWorld),
                                           y: PathMetrics.nodeTop + PathMetrics.nodeSize(prev) / 2 - PathMetrics.rowHeight(prev))
                        trail(ctx, from, center, pal, walkedIn)
                    }
                    if let next {
                        if Zones.of(next) == zone {
                            let to = CGPoint(x: size.width / 2 + PathMetrics.swing * PathMetrics.swingAt(next.indexInWorld),
                                             y: height + PathMetrics.nodeTop + PathMetrics.nodeSize(next) / 2)
                            trail(ctx, center, to, pal, walkedOut)
                        } else {
                            // The trail runs on into the next landscape's band.
                            trail(ctx, center, CGPoint(x: center.x, y: size.height + 40), pal, walkedOut)
                        }
                    }
                    if prev == nil && level.indexInWorld > 0 { trail(ctx, CGPoint(x: center.x, y: -40), center, pal, walkedIn) }
                    // A warm glow under a finished stop, a stronger one under the one to play.
                    if stars > 0 || isCurrent {
                        let r = nodeSize * 0.95
                        ctx.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r)),
                                 with: .radialGradient(Gradient(colors: [isCurrent ? Color(argb: 0x88FFD27A) : PathInk.walkedGlow, .clear]),
                                                       center: center, startRadius: 0, endRadius: r))
                    }
                    if mist > 0 { ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(pal.mist.opacity(mist * 0.8))) }
                }
                .accessibilityHidden(true)

                Group {
                    if let figure {
                        VStack(spacing: 2) {
                            FigureMedallion(figure: figure, zone: zone, size: 70)
                            Text(theme.t(figure.nameKey)).textRole(theme.type.labelSmall).foregroundStyle(c.ink).lineLimit(1)
                                .padding(.horizontal, 8).padding(.vertical, 1)
                                .background(c.surface.opacity(0.9), in: Capsule())
                        }
                        .offset(x: x + 146 * side, y: 10)
                        .accessibilityElement(children: .combine)
                    }
                    // A new book starts here: its name on a sign beside the path, on the side away from the bend.
                    if let bookTitle {
                        let limit = max(w / 2 - 70, 0)
                        Text(bookTitle).textRole(theme.type.titleSmall).foregroundStyle(c.ink).lineLimit(1)
                            .padding(.horizontal, 12).padding(.vertical, 4)
                            .background(c.surface.opacity(0.94), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(PathInk.goldDeep.opacity(0.7), lineWidth: 1.5))
                            .offset(x: min(max(x + 128 * side, -limit), limit), y: PathMetrics.nodeTop + 16)
                    }
                    VStack(spacing: 4) {
                        Button(action: onTap) { node(nodeSize) }
                            .buttonStyle(PressableStyle())
                            .disabled(!unlocked)
                            .modifier(Breathing(on: isCurrent))
                            .accessibilityLabel([label, title, stateLabel].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". "))
                        plate
                    }
                    .padding(.top, PathMetrics.nodeTop)
                    .offset(x: x)
                    if isCurrent {
                        Tobias(size: 60)
                            .offset(x: x + (nodeSize / 2 + 44) * side, y: 4)
                    }
                }
                .opacity(1 - mist * 0.75)
            }
            .frame(width: w, height: height)
        }
        .frame(height: height)
        .clipped()
    }

    @ViewBuilder
    private func node(_ size: CGFloat) -> some View {
        if level.milestone {
            MilestoneSeal(size: size, done: stars > 0, locked: !unlocked)
        } else {
            ZStack {
                StoneNode(done: stars > 0, current: isCurrent, unlocked: unlocked)
                Image(systemName: !unlocked ? "lock.fill" : stars > 0 ? "checkmark" : "book.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(isCurrent ? Color.white : stars > 0 ? Color(argb: 0xFF6B4A0E) : Color(argb: 0xFF8C8270))
                    .offset(y: -2)
            }
            .frame(width: size, height: size)
        }
    }

    /** Name and title on a small plate, so the trail never runs through the words. */
    private var plate: some View {
        let c = theme.colors
        return VStack(spacing: 1) {
            Text(label).textRole(theme.type.labelMedium).fontWeight(isCurrent ? .bold : nil).foregroundStyle(unlocked ? c.ink : c.inkMuted)
            if let title, !title.isEmpty {
                Text(title).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted).lineLimit(1).truncationMode(.tail)
                    .multilineTextAlignment(.center).frame(maxWidth: 160)
            }
            if stars > 0 {
                HStack(spacing: 1) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: "star.fill").font(.system(size: 11)).foregroundStyle(i < stars ? PathInk.goldDeep : c.line)
                    }
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 2)
        .background(c.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
    }
}

/** A sandy path with a soft shadow and stepping stones; gold where it is walked. */
private func trail(_ ctx: GraphicsContext, _ from: CGPoint, _ to: CGPoint, _ pal: ZonePalette, _ walked: Bool) {
    let mid = (from.y + to.y) / 2
    var p = Path()
    p.move(to: from)
    p.addCurve(to: to, control1: CGPoint(x: from.x, y: mid), control2: CGPoint(x: to.x, y: mid))
    let shadow = p.offsetBy(dx: 0, dy: 4)
    ctx.stroke(shadow, with: .color(Color.black.opacity(0.12)), style: StrokeStyle(lineWidth: 26, lineCap: .round))
    ctx.stroke(p, with: .color(walked ? PathInk.goldDeep : pal.pathEdge), style: StrokeStyle(lineWidth: 26, lineCap: .round))
    ctx.stroke(p, with: .color(walked ? PathInk.walked : pal.path), style: StrokeStyle(lineWidth: 20, lineCap: .round))
    let shine = walked ? Color(argb: 0xFFFFE9A8) : pal.path.blend(.white, 0.35)
    ctx.stroke(p, with: .color(shine.opacity(0.7)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    ctx.stroke(p, with: .color((walked ? PathInk.goldDeep : pal.pathEdge).opacity(0.55)),
               style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [1, 16], dashPhase: 8))
}

/** A round stepping stone with depth: a darker base under a lit top. */
private struct StoneNode: View {
    let done: Bool
    let current: Bool
    let unlocked: Bool

    var body: some View {
        let top = current ? PathInk.current : done ? PathInk.gold : PathInk.stone
        let base = current ? PathInk.currentDeep : done ? PathInk.goldDeep : PathInk.stoneDeep
        Canvas { ctx, size in
            let r = size.width / 2 - 2
            let lift: CGFloat = 5
            let cx = size.width / 2
            let cy = size.height / 2 - lift / 2
            func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: 2 * radius, height: 2 * radius))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy + lift + r * 0.55, width: r * 2, height: r * 0.7)), with: .color(Color.black.opacity(0.18)))
            ctx.fill(disc(cx, cy + lift, r), with: .color(base))
            ctx.fill(disc(cx, cy, r), with: .radialGradient(Gradient(colors: [top.blend(.white, 0.35), top]),
                                                            center: CGPoint(x: cx - r * 0.3, y: cy - r * 0.35), startRadius: 0, endRadius: r * 1.3))
            ctx.stroke(disc(cx, cy, r * 0.82), with: .color(Color.white.opacity(unlocked ? 0.45 : 0.25)), lineWidth: 1.5)
            if current { ctx.stroke(disc(cx, cy + lift / 2, r + 3), with: .color(PathInk.gold.opacity(0.6)), lineWidth: 3) }
        }
    }
}

// MARK: - Entries

/** The journey on Home: a glimpse of the current landscape, Tobias, the next level, and the lamp, hearts and talents. */
struct JourneyHomeCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let worlds = model.game.worlds(model.content, model.tradition, lang)
        let stars = model.game.state.stars
        let index = GamePath.startWorld(worlds, stars)
        if worlds.indices.contains(index) {
            let world = worlds[index]
            let next = GamePath.current(world, stars)
            let zone = (next ?? world.levels.last).map(Zones.of) ?? .eden
            let journey = JourneyContent(content: model.content, bible: model.bible)
            AgapeCard(padding: 0, action: { nav.open(.journey) }) {
                ZStack(alignment: .bottomLeading) {
                    ZoneScene(zone: zone)
                    Tobias(size: 58).padding(.leading, 20)
                    Text(theme.t(zoneNameKey(zone))).textRole(theme.type.labelMedium).foregroundStyle(c.ink).lineLimit(1)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(c.surface.opacity(0.9), in: Capsule())
                        .padding(8)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
                .frame(height: 92)
                .clipped()
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Kicker(theme.t("journey_title"), color: c.inkMuted)
                            Text(next.map { journey.title($0, lang) } ?? world.title[lang])
                                .textRole(theme.type.headlineSmall).foregroundStyle(c.ink).padding(.top, 4)
                            Text(world.title[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                    }
                    JourneyClock { hud in HudRow(hud: hud, opensHearts: false) }.padding(.top, 12)
                }
                .padding(16)
            }
        }
    }
}

/** The calm entry in the Bible tab: Tobias and a line on what the Journey is. */
struct JourneyBibleCard: View {
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        AgapeCard(action: { nav.open(.journey) }, tonal: true) {
            HStack(spacing: 14) {
                Tobias(size: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(theme.t("journey_title")).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    Text(theme.t("journey_bible_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
            }
        }
    }
}
