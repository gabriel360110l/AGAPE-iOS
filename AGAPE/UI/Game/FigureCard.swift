import SwiftUI
import UIKit

// The collectible card of a Journey figure (FigureCard.kt): the painted picture inside a carved gold frame, the name on
// a red ribbon, and an i-button that turns the card over to a short story from the Bible. The frame and every word are
// drawn here, never baked into the picture, so the same picture serves both sides and both languages.

/** Whether a card speaks of a man, a woman, or a sign (the tree of life), for its "Who was he/she?" headings. */
enum CardSubject { case he, she, it }

/** The picture and the texts of one figure's card, all looked up by the figure's fixed id. */
struct FigureCardContent: Equatable {
    let figureId: String
    /** The short key of the figure's strings: card_<key>_subtitle and so on. */
    let key: String
    /** The picture's file in Content/cards, without ".webp". */
    let art: String
    let subject: CardSubject
    /** Where the face is in the picture (0..1 across and down) and how far the round portrait on the back zooms in. */
    var faceX: CGFloat = 0.5
    var faceY: CGFloat = 0.2
    var portraitZoom: CGFloat = 2.2

    var subtitle: String { "card_\(key)_subtitle" }
    var who: String { "card_\(key)_who" }
    var what: String { "card_\(key)_what" }
    var source: String { "card_\(key)_source" }
    var virtue: String { "card_\(key)_virtue" }
    var from: String { "card_\(key)_from" }
}

enum FigureCards {
    private static func card(_ f: JourneyFigure, _ key: String, _ art: String, _ subject: CardSubject,
                             _ faceX: CGFloat, _ faceY: CGFloat, _ zoom: CGFloat) -> FigureCardContent {
        FigureCardContent(figureId: f.id, key: key, art: art, subject: subject, faceX: faceX, faceY: faceY, portraitZoom: zoom)
    }

    static let all: [FigureCardContent] = [
        card(Figures.adam, "adam", "card_gen_adam", .he, 0.47, 0.13, 2.2),
        card(Figures.eve, "eve", "card_gen_eve", .she, 0.5, 0.24, 2.2),
        card(Figures.tobias, "tobias", "card_tob_tobias", .he, 0.5, 0.24, 2.2),
        card(Figures.treeOfLife, "tree", "card_gen_tree_of_life", .it, 0.5, 0.35, 1.3),
        card(Figures.noah, "noah", "card_gen_noah", .he, 0.48, 0.28, 2.2),
        card(Figures.abraham, "abraham", "card_gen_abraham", .he, 0.5, 0.17, 2.2),
        card(Figures.joseph, "joseph", "card_gen_joseph", .he, 0.48, 0.14, 2.2),
        card(Figures.moses, "moses", "card_exo_moses", .he, 0.48, 0.27, 2.2),
        card(Figures.david, "david", "card_sa1_david", .he, 0.47, 0.2, 2.2),
        card(Figures.solomon, "solomon", "card_sa2_solomon", .he, 0.48, 0.35, 2.2),
        card(Figures.elijah, "elijah", "card_ki1_elijah", .he, 0.4, 0.35, 2.2),
        card(Figures.isaiah, "isaiah", "card_isa_isaiah", .he, 0.48, 0.47, 2.2),
        card(Figures.peter, "peter", "card_mat_peter", .he, 0.5, 0.2, 2.2),
        card(Figures.paul, "paul", "card_act_paul", .he, 0.45, 0.1, 2.2),
    ]

    private static let index: [String: FigureCardContent] = Dictionary(uniqueKeysWithValues: all.map { ($0.figureId, $0) })

    /** The card of `figureId`; nil for an unknown id and always nil for Christ or God the Father, who are never a card. */
    static func of(_ figureId: String) -> FigureCardContent? { Figures.isNeverPlayable(figureId) ? nil : index[figureId] }

    /** The decoded picture of a card, kept after the first look. */
    static func picture(_ card: FigureCardContent) -> UIImage? { picture(art: card.art) }

    /** The decoded picture Content/cards/`art`.webp, kept after the first look. */
    static func picture(art: String) -> UIImage? {
        if let hit = cache.object(forKey: art as NSString) { return hit }
        guard let data = ContentFiles.data("cards/\(art).webp"), let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: art as NSString)
        return image
    }

    nonisolated(unsafe) private static let cache = NSCache<NSString, UIImage>()
}

/** The colours of the carved gold frame (frame C). Solid bands only: the bevel is made of layers, not gradients. */
private enum CardGold {
    static let edge = Color(argb: 0xFF5C3A14)
    static let light = Color(argb: 0xFFFFE28C)
    static let bright = Color(argb: 0xFFF6C85C)
    static let base = Color(argb: 0xFFD6A034)
    static let shade = Color(argb: 0xFF9C681E)
    static let body = Color(argb: 0xFFFAEED4)
    static let parchment = Color(argb: 0xFFF5E6C6)
    static let panel = Color(argb: 0xFFF4E2BE)
    static let panelEdge = Color(argb: 0xFFC49646)
    static let ribbon = Color(argb: 0xFFB03428)
    static let ribbonLight = Color(argb: 0xFFCF5440)
    static let ribbonDark = Color(argb: 0xFF78221A)
    static let ribbonLine = Color(argb: 0xFFF08C6E)
    static let nameStroke = Color(argb: 0xFF461810)
    static let ink = Color(argb: 0xFF46301E)
    static let sub = Color(argb: 0xFF82461E)
    static let virtue = Color(argb: 0xFF4E7A3A)
}

enum FigureCardLayout {
    /** Width over height of a card. */
    static let aspect: CGFloat = 0.75
    /** How long the turn of the card takes, in milliseconds (at once with Reduce Motion). */
    static let flipMs = 400

    /** When VoiceOver is told which side is showing: just after the 400 ms turn, or at once with Reduce Motion. */
    static func announceDelayMs(reduceMotion: Bool) -> Int { reduceMotion ? 0 : 450 }

    /**
     * The width of the card in a pop-up on a screen of `screen` points: at most three quarters of the screen's height
     * (so also in landscape and with large text), 360 points wide at most, 16 points from the sides, never under 160.
     */
    static func dialogWidth(_ screen: CGSize) -> CGFloat {
        max(min(360, screen.height * 0.75 * aspect, screen.width - 32), 160)
    }

    /**
     * The shift of the round portrait on the back, as a share of its size: the face in the middle of the round frame,
     * never past the picture's edge. `tall` is the picture's height over its width.
     */
    static func portraitShift(_ card: FigureCardContent, tall: CGFloat) -> CGSize {
        portraitShift(faceX: card.faceX, faceY: card.faceY, zoom: card.portraitZoom, tall: tall)
    }

    /** The same shift for a face at (`faceX`, `faceY`) and a zoom of `zoom`, as for the collection's cards. */
    static func portraitShift(faceX: CGFloat, faceY: CGFloat, zoom z: CGFloat, tall: CGFloat) -> CGSize {
        let tx = min(max((0.5 - faceX) * z, 0.5 - 0.5 * z), 0.5 * z - 0.5)
        let ty = min(max((0.5 - faceY * tall) * z, 0.5 - (tall - 0.5) * z), 0.5 * z - 0.5)
        return CGSize(width: tx, height: ty)
    }
}

/** The card lettering (Lilita One), at a size already grown with Dynamic Type (see `fs`). */
private func cardFont(_ size: CGFloat) -> Font {
    Fonts.ensureFile("lilita_one")
    return .custom("Lilita One", fixedSize: size)
}

/**
 * The card of `figure`. Tapping the gold i-button turns it over (a turn about its upright axis, 400 ms long, or at once
 * with Reduce Motion); the arrow on the back turns it back. Christ and God the Father never get a card.
 */
struct FigureCard: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    let figure: JourneyFigure
    var startFlipped = false
    @State private var flipped: Bool? = nil

    var body: some View {
        if let card = FigureCards.of(figure.id) {
            let isFlipped = flipped ?? startFlipped
            let name = theme.figureName(figure)
            GeometryReader { geo in
                let u = geo.size.width / 750
                CardFlipper(angle: isFlipped ? 180 : 0,
                            front: CardFront(art: card.art, subtitle: theme.t(card.subtitle), name: name, u: u, flip: { turn(to: true) }),
                            back: CardBack(card: card, figure: figure, name: name, u: u, flip: { turn(to: false) }))
            }
            .aspectRatio(FigureCardLayout.aspect, contentMode: .fit)
            .accessibilityElement(children: .contain)
            .accessibilityValue(theme.t(isFlipped ? "card_side_back" : "card_side_front"))
        }
    }

    private func turn(to side: Bool) {
        let animation: Animation? = reduceMotion ? nil : .timingCurve(0.4, 0, 0.2, 1, duration: Double(FigureCardLayout.flipMs) / 1000)
        withAnimation(animation) { flipped = side }
        // VoiceOver says which side is showing once the card has turned (at once with Reduce Motion).
        let text = theme.t(side ? "card_side_back" : "card_side_front")
        let delay = FigureCardLayout.announceDelayMs(reduceMotion: reduceMotion)
        Task { @MainActor in
            if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }
}

/** Turns between two faces about the upright axis; the back shows once the card is edge-on. */
private struct CardFlipper<Front: View, Back: View>: View, Animatable {
    var angle: Double
    let front: Front
    let back: Back

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        ZStack {
            if angle <= 90 {
                front
            } else {
                back.rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
            }
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
    }
}

/** Lettering `factor` design units tall on a 750-unit card, grown with Dynamic Type, and never under 12 points. */
private func fs(_ u: CGFloat, _ factor: CGFloat, _ dynamicType: DynamicTypeSize) -> CGFloat {
    gameScaled(max(12, u * factor), dynamicType)
}

private struct CardFront: View {
    @Environment(\.agape) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicType
    let art: String
    let subtitle: String
    let name: String
    let u: CGFloat
    let flip: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            CarvedFrame()
            // The picture, in a window inside the frame; its feet stand above the ribbon.
            CardPicture(art: art, width: 670 * u, height: 820 * u, biasY: 0.6)
                .clipShape(RoundedRectangle(cornerRadius: 32 * u))
                .overlay(RoundedRectangle(cornerRadius: 32 * u).strokeBorder(CardGold.edge, lineWidth: 5 * u))
                .overlay(RoundedRectangle(cornerRadius: 28 * u).strokeBorder(CardGold.light, lineWidth: 2 * u).padding(5 * u))
                .offset(x: 40 * u, y: 40 * u)
                .accessibilityHidden(true)
            Corners(keepTopRight: false)
            BookBadge().frame(width: 100 * u, height: 100 * u).offset(x: 36 * u, y: 36 * u)
            // The ribbon with the name, and the subtitle on a small cream plate under it.
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                NameRibbon(name: name, u: u, size: fs(u, 50, dynamicType))
                    .frame(height: 64 * u)
                Text(subtitle)
                    .font(.system(size: fs(u, 27, dynamicType), weight: .bold))
                    .foregroundStyle(CardGold.sub)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 12 * u).padding(.vertical, 2 * u)
                    .frame(width: 430 * u)
                    .frame(minHeight: 44 * u)
                    .background(CardGold.panel, in: RoundedRectangle(cornerRadius: 15 * u))
                    .overlay(RoundedRectangle(cornerRadius: 15 * u).strokeBorder(CardGold.panelEdge, lineWidth: 4 * u))
                    .padding(.top, 4 * u)
            }
            .padding(.bottom, 40 * u)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
            GoldButton(u: u, label: theme.t("card_more_info", name), action: flip) { ctx, r, c in infoGlyph(ctx, r, c) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }
}

private struct CardBack: View {
    @Environment(\.agape) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicType
    let card: FigureCardContent
    let figure: JourneyFigure
    let name: String
    let u: CGFloat
    let flip: () -> Void

    var body: some View {
        let text = fs(u, 29, dynamicType)
        let titles = headings(card.subject)
        ZStack(alignment: .topLeading) {
            CarvedFrame()
            RoundedRectangle(cornerRadius: 30 * u).fill(CardGold.parchment)
                .overlay(RoundedRectangle(cornerRadius: 30 * u).strokeBorder(CardGold.panelEdge, lineWidth: 3 * u))
                .padding(42 * u)
                .accessibilityHidden(true)
            Corners(keepTopRight: false)
            ScrollView {
                VStack(spacing: 0) {
                    Portrait(art: card.art, faceX: card.faceX, faceY: card.faceY, zoom: card.portraitZoom, size: 196 * u, ring: 5 * u)
                    NameRibbon(name: name, u: u, size: fs(u, 54, dynamicType))
                        .frame(height: 70 * u)
                        .padding(.top, 6 * u)
                        .accessibilityAddTraits(.isHeader)
                    if let role = roleLabel(figure.role) {
                        Text(theme.t(role))
                            .font(.system(size: fs(u, 22, dynamicType), weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16 * u).padding(.vertical, 2 * u)
                            .background(CardGold.shade, in: Capsule())
                            .padding(.top, 6 * u)
                    }
                    VStack(alignment: .leading, spacing: 0) {
                        CardSection(title: theme.t(titles.0), text: theme.t(card.who), u: u, textSize: text)
                        CardSection(title: theme.t(titles.1), text: theme.t(card.what), u: u, textSize: text)
                        Rectangle().fill(CardGold.panelEdge).frame(height: 2 * u).padding(.vertical, 10 * u)
                            .accessibilityHidden(true)
                        FactRow(label: theme.t("card_label_source"), textSize: text) {
                            Text(theme.t(card.source)).font(.system(size: text, weight: .semibold)).foregroundStyle(CardGold.ink)
                        }
                        FactRow(label: theme.t("card_label_virtue"), textSize: text) {
                            Text(theme.t(card.virtue)).font(.system(size: text, weight: .bold)).foregroundStyle(.white)
                                .padding(.horizontal, 16 * u).padding(.vertical, 1 * u)
                                .background(CardGold.virtue, in: Capsule())
                        }
                        FactRow(label: theme.t("card_label_from"), textSize: text) {
                            Text(theme.t(card.from)).font(.system(size: text, weight: .semibold)).foregroundStyle(CardGold.ink)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 76 * u).padding(.vertical, 8 * u)
                }
                .padding(.top, 52 * u).padding(.bottom, 70 * u)
            }
            .scrollIndicators(.hidden)
            GoldButton(u: u, label: theme.t("card_flip_back", name), action: flip) { ctx, r, c in flipBackGlyph(ctx, r, c) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }

    /** The headings of the two stories: "Who was he?", "Who was she?" or "What is it?", and what they did. */
    private func headings(_ subject: CardSubject) -> (String, String) {
        switch subject {
        case .he: ("card_who_he", "card_what_he")
        case .she: ("card_who_she", "card_what_she")
        case .it: ("card_who_it", "card_what_it")
        }
    }

    private func roleLabel(_ role: FigureRole) -> String? {
        switch role {
        case .playable: "card_role_playable"
        case .guide: "card_role_guide"
        case .symbol: "card_role_symbol"
        case .portrait: nil
        }
    }
}

/** The picture filling a `width` by `height` window, cropped, its vertical place set by `biasY` (-1 top, 1 bottom). */
private struct CardPicture: View {
    let art: String
    let width: CGFloat
    let height: CGFloat
    let biasY: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            CardGold.panel
            if let image = FigureCards.picture(art: art), image.size.width > 0, image.size.height > 0 {
                let scale = max(width / image.size.width, height / image.size.height)
                let w = image.size.width * scale, h = image.size.height * scale
                Image(uiImage: image).resizable().interpolation(.high)
                    .frame(width: w, height: h)
                    .offset(x: (width - w) / 2, y: (height - h) * (1 + biasY) / 2)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipped()
    }
}

/** A round crop of the picture on the back: the face and shoulders, in two gold rings. */
private struct Portrait: View {
    let art: String
    let faceX: CGFloat
    let faceY: CGFloat
    let zoom: CGFloat
    let size: CGFloat
    let ring: CGFloat

    var body: some View {
        let inner = size - ring * 4
        ZStack {
            Circle().fill(CardGold.edge)
            Circle().fill(CardGold.light).padding(ring)
            if let image = FigureCards.picture(art: art), image.size.width > 0 {
                let tall = image.size.height / image.size.width
                let shift = FigureCardLayout.portraitShift(faceX: faceX, faceY: faceY, zoom: zoom, tall: tall)
                // Cropped to the width and set at the top, then zoomed in about the middle and moved to the face.
                ZStack(alignment: .top) {
                    Image(uiImage: image).resizable().interpolation(.high).frame(width: inner, height: inner * tall)
                }
                .frame(width: inner, height: inner, alignment: .top)
                .scaleEffect(zoom)
                .offset(x: shift.width * inner, y: shift.height * inner)
                .frame(width: inner, height: inner)
                .clipShape(Circle())
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct CardSection: View {
    let title: String
    let text: String
    let u: CGFloat
    let textSize: CGFloat
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        Text(title).font(cardFont(fs(u, 33, dynamicType))).foregroundStyle(CardGold.ribbon)
            .padding(.top, 8 * u)
            .accessibilityAddTraits(.isHeader)
        Text(text).font(.system(size: textSize, weight: .medium)).foregroundStyle(CardGold.ink)
            .lineSpacing(textSize * 0.22)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct FactRow<Value: View>: View {
    let label: String
    let textSize: CGFloat
    @ViewBuilder let value: () -> Value

    var body: some View {
        HStack(spacing: 6) {
            Text("\(label):").font(.system(size: textSize, weight: .bold)).foregroundStyle(CardGold.sub)
            value()
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/** The red ribbon with the name in white, outlined like a game card. */
private struct NameRibbon: View {
    let name: String
    let u: CGFloat
    let size: CGFloat

    var body: some View {
        // A long name ("De boom des levens") gets smaller letters so it stays on the ribbon.
        let fit = min(max(11 / CGFloat(max(name.count, 1)), 0.55), 1)
        let font = cardFont(size * fit)
        let outline = 5 * u
        ZStack {
            Canvas { ctx, s in
                let k = s.width / 750
                let h = s.height
                // The swallow-tail ends behind the band.
                for left in [true, false] {
                    let x0 = left ? 18 * k : s.width - 18 * k
                    let x1 = left ? 80 * k : s.width - 80 * k
                    let xm = left ? 44 * k : s.width - 44 * k
                    var p = Path()
                    p.move(to: CGPoint(x: x0, y: h * 0.3)); p.addLine(to: CGPoint(x: x1, y: h * 0.3))
                    p.addLine(to: CGPoint(x: x1, y: h * 1.12)); p.addLine(to: CGPoint(x: x0, y: h * 1.12))
                    p.addLine(to: CGPoint(x: xm, y: h * 0.72)); p.closeSubpath()
                    ctx.fill(p, with: .color(CardGold.ribbonDark))
                }
                ctx.fill(Path(roundedRect: CGRect(x: 60 * k, y: 0, width: s.width - 120 * k, height: h), cornerRadius: 20 * k), with: .color(CardGold.edge))
                ctx.fill(Path(roundedRect: CGRect(x: 66 * k, y: 6 * k, width: s.width - 132 * k, height: h - 12 * k), cornerRadius: 16 * k), with: .color(CardGold.ribbon))
                ctx.fill(Path(roundedRect: CGRect(x: 66 * k, y: 6 * k, width: s.width - 132 * k, height: (h - 12 * k) * 0.42), cornerRadius: 16 * k), with: .color(CardGold.ribbonLight))
                var line = Path()
                line.move(to: CGPoint(x: 90 * k, y: 14 * k)); line.addLine(to: CGPoint(x: s.width - 90 * k, y: 14 * k))
                ctx.stroke(line, with: .color(CardGold.ribbonLine), style: StrokeStyle(lineWidth: 3 * k, lineCap: .round))
            }
            .accessibilityHidden(true)
            // The outline: the name in the dark stroke colour, laid round the white letters.
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    let a = Double(i) * .pi / 4
                    Text(name).font(font).foregroundStyle(CardGold.nameStroke)
                        .offset(x: cos(a) * outline, y: sin(a) * outline)
                }
            }
            .lineLimit(1)
            .accessibilityHidden(true)
            Text(name).font(font).foregroundStyle(.white).lineLimit(1)
        }
    }
}

/** The thick carved gold frame: layered bevel bands, a row of small carved diamonds all round. */
private struct CarvedFrame: View {
    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 750
            let bands = [CardGold.edge, CardGold.light, CardGold.bright, CardGold.base, CardGold.base, CardGold.base, CardGold.shade, CardGold.edge]
            for (i, col) in bands.enumerated() {
                let inset = (6 + CGFloat(i) * 3) * k
                ctx.fill(Path(roundedRect: CGRect(x: inset, y: inset, width: size.width - inset * 2, height: size.height - inset * 2),
                              cornerRadius: (54 - CGFloat(i) * 3) * k), with: .color(col))
            }
            ctx.fill(Path(roundedRect: CGRect(x: 36 * k, y: 36 * k, width: size.width - 72 * k, height: size.height - 72 * k), cornerRadius: 34 * k),
                     with: .color(CardGold.body))
            func diamond(_ x: CGFloat, _ y: CGFloat) {
                for (r, col) in [(6 * k, CardGold.shade), (3 * k, CardGold.light)] {
                    var p = Path()
                    p.move(to: CGPoint(x: x, y: y - r)); p.addLine(to: CGPoint(x: x + r, y: y))
                    p.addLine(to: CGPoint(x: x, y: y + r)); p.addLine(to: CGPoint(x: x - r, y: y)); p.closeSubpath()
                    ctx.fill(p, with: .color(col))
                }
            }
            var x = 90 * k
            while x < size.width - 90 * k { diamond(x, 19 * k); diamond(x, size.height - 19 * k); x += 36 * k }
            var y = 100 * k
            while y < size.height - 100 * k { diamond(19 * k, y); diamond(size.width - 19 * k, y); y += 36 * k }
        }
        .accessibilityHidden(true)
    }
}

/** The carved rosettes in the corners; the top-right one makes way for the gold button. */
private struct Corners: View {
    let keepTopRight: Bool

    var body: some View {
        Canvas { ctx, size in
            let k = size.width / 750
            let bottom = size.height / k - 40
            var spots = [CGPoint(x: 40, y: 40)]
            if keepTopRight { spots.append(CGPoint(x: 710, y: 40)) }
            spots.append(CGPoint(x: 40, y: bottom)); spots.append(CGPoint(x: 710, y: bottom))
            func disc(_ c: CGPoint, _ r: CGFloat, _ col: Color) {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(col))
            }
            for s in spots {
                let c = CGPoint(x: s.x * k, y: s.y * k)
                disc(c, 22 * k, CardGold.edge); disc(c, 18 * k, CardGold.light); disc(c, 12 * k, CardGold.base)
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4
                    disc(CGPoint(x: c.x + 9 * cos(a) * k, y: c.y + 9 * sin(a) * k), 3 * k, CardGold.bright)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/** The round badge in the top-left corner: an open book, the Bible the figure comes from. */
private struct BookBadge: View {
    var body: some View {
        Canvas { ctx, size in
            let r = min(size.width, size.height) / 2
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            func disc(_ rr: CGFloat, _ col: Color) {
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr, width: rr * 2, height: rr * 2)), with: .color(col))
            }
            disc(r, CardGold.edge); disc(r * 0.92, CardGold.light); disc(r * 0.8, CardGold.ribbon)
            // An open book.
            let w = r * 0.5, h = r * 0.62
            let page = Color(argb: 0xFFF2E6C8), ink = Color(argb: 0xFF6E5A46)
            for dir in [-1.0, 1.0] {
                var p = Path()
                p.move(to: CGPoint(x: c.x, y: c.y - h * 0.38)); p.addLine(to: CGPoint(x: c.x + dir * w, y: c.y - h * 0.5))
                p.addLine(to: CGPoint(x: c.x + dir * w, y: c.y + h * 0.42)); p.addLine(to: CGPoint(x: c.x, y: c.y + h * 0.54)); p.closeSubpath()
                ctx.fill(p, with: .color(page))
            }
            func line(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat, round: Bool) {
                var p = Path(); p.move(to: a); p.addLine(to: b)
                ctx.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: width, lineCap: round ? .round : .butt))
            }
            line(CGPoint(x: c.x, y: c.y - h * 0.38), CGPoint(x: c.x, y: c.y + h * 0.54), r * 0.05, round: false)
            for i in 0...2 {
                let y = c.y - h * 0.15 + CGFloat(i) * h * 0.22
                line(CGPoint(x: c.x - w * 0.8, y: y - h * 0.05), CGPoint(x: c.x - w * 0.18, y: y), r * 0.04, round: true)
                line(CGPoint(x: c.x + w * 0.18, y: y), CGPoint(x: c.x + w * 0.8, y: y - h * 0.05), r * 0.04, round: true)
            }
        }
        .accessibilityHidden(true)
    }
}

/** A round gold button in the top-right corner, at least 48 points to tap. */
private struct GoldButton: View {
    let u: CGFloat
    let label: String
    let action: () -> Void
    let glyph: (GraphicsContext, CGFloat, CGPoint) -> Void

    var body: some View {
        Button(action: action) {
            Canvas { ctx, size in
                let r = min(size.width, size.height) / 2
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                func disc(_ rr: CGFloat, _ at: CGPoint, _ col: Color) {
                    ctx.fill(Path(ellipseIn: CGRect(x: at.x - rr, y: at.y - rr, width: rr * 2, height: rr * 2)), with: .color(col))
                }
                disc(r, c, CardGold.edge)
                disc(r * 0.88, c, CardGold.light)
                disc(r * 0.76, CGPoint(x: c.x, y: c.y + r * 0.06), CardGold.base)
                glyph(ctx, r, c)
            }
            .frame(width: 72 * u, height: 72 * u)
            .frame(width: max(92 * u, 48), height: max(92 * u, 48))
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(6 * u)
        .accessibilityLabel(label)
    }
}

private func infoGlyph(_ ctx: GraphicsContext, _ r: CGFloat, _ c: CGPoint) {
    for (col, grow) in [(CardGold.nameStroke, r * 0.08), (Color.white, 0)] {
        let dot = r * 0.13 + grow
        ctx.fill(Path(ellipseIn: CGRect(x: c.x - dot, y: c.y - r * 0.34 - dot, width: dot * 2, height: dot * 2)), with: .color(col))
        ctx.fill(Path(roundedRect: CGRect(x: c.x - r * 0.11 - grow, y: c.y - r * 0.12 - grow, width: r * 0.22 + grow * 2, height: r * 0.58 + grow * 2),
                      cornerRadius: r * 0.08), with: .color(col))
    }
}

private func flipBackGlyph(_ ctx: GraphicsContext, _ r: CGFloat, _ c: CGPoint) {
    let rr = r * 0.4
    for (col, w) in [(CardGold.nameStroke, r * 0.26), (Color.white, r * 0.14)] {
        // From 40 degrees, 280 degrees clockwise on the screen (as Compose's drawArc), as short straight steps.
        var p = Path()
        for i in 0...48 {
            let t = (40 + 280 * Double(i) / 48) * .pi / 180
            let pt = CGPoint(x: c.x + rr * cos(t), y: c.y + rr * sin(t))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        ctx.stroke(p, with: .color(col), style: StrokeStyle(lineWidth: w, lineCap: .round))
    }
    let a = 40.0 * .pi / 180
    let e = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
    for (col, s) in [(CardGold.nameStroke, (0.32, 0.06, 0.26, 0.12, 0.02, 0.34)), (Color.white, (0.2, 0.02, 0.16, 0.07, 0.02, 0.2))] {
        var p = Path()
        p.move(to: CGPoint(x: e.x - r * s.0, y: e.y - r * s.1))
        p.addLine(to: CGPoint(x: e.x + r * s.2, y: e.y - r * s.3))
        p.addLine(to: CGPoint(x: e.x + r * s.4, y: e.y + r * s.5))
        p.closeSubpath()
        ctx.fill(p, with: .color(col))
    }
}

/** The card of `figure` in a pop-up over the screen, closed by tapping beside it (or the VoiceOver escape gesture). */
private struct FigureCardPopup: View {
    @Environment(\.agape) private var theme
    let figure: JourneyFigure
    let dismiss: () -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.55).ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: dismiss)
                    .accessibilityHidden(true)
                FigureCard(figure: figure)
                    .frame(width: FigureCardLayout.dialogWidth(geo.size))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityAction(.escape, dismiss)
        .accessibilityAddTraits(.isModal)
    }
}

extension View {
    /** Shows the card of `figure` over the screen while it is set; a figure without a card shows nothing. */
    func figureCard(_ figure: Binding<JourneyFigure?>) -> some View {
        fullScreenCover(item: figure.cardItem) { item in
            FigureCardPopup(figure: item.figure) { figure.wrappedValue = nil }
                .presentationBackground(.clear)
        }
    }
}

/** A figure as the item of a pop-up. */
struct FigureCardItem: Identifiable {
    let figure: JourneyFigure
    var id: String { figure.id }
}

private extension Binding where Value == JourneyFigure? {
    var cardItem: Binding<FigureCardItem?> {
        Binding<FigureCardItem?>(
            get: { wrappedValue.flatMap { FigureCards.of($0.id) != nil ? FigureCardItem(figure: $0) : nil } },
            set: { wrappedValue = $0?.figure }
        )
    }
}

/** Makes `content` open the card of `figure` when tapped (a pop-up, no new screen). A figure without a card is shown as it was. */
struct OpensCard<Content: View>: View {
    @Environment(\.agape) private var theme
    let figure: JourneyFigure
    @ViewBuilder let content: () -> Content
    @State private var shown: JourneyFigure?

    var body: some View {
        if FigureCards.of(figure.id) == nil {
            content()
        } else {
            Button { shown = figure } label: { content() }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.figureName(figure))
                .accessibilityHint(theme.t("card_open", theme.figureName(figure)))
                .figureCard($shown)
        }
    }
}

// MARK: - The collection's cards (CollectionCard in FigureCard.kt)

extension AgapeTheme {
    /** The name on a card of the collection: its figure's name for the first fourteen, otherwise its own. */
    func cardName(_ card: CardEntry) -> String {
        card.figureId.map { t(figureNameKey($0)) } ?? t(card.nameKey)
    }
}

/**
 * A card of the collection (see `CardCollection`). The fourteen first cards are shown as `FigureCard`; every other
 * card has the same carved frame and ribbon, and on its back the round portrait, its role, its short story and where
 * it is found in the Bible.
 */
struct CollectionCard: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let card: CardEntry
    var startFlipped = false
    @State private var flipped: Bool? = nil

    var body: some View {
        if let id = card.figureId {
            if let figure = Figures.byId(id) { FigureCard(figure: figure, startFlipped: startFlipped) }
        } else {
            let isFlipped = flipped ?? startFlipped
            let name = theme.cardName(card)
            GeometryReader { geo in
                let u = geo.size.width / 750
                CardFlipper(angle: isFlipped ? 180 : 0,
                            front: CardFront(art: card.art, subtitle: theme.t(card.subtitleKey), name: name, u: u, flip: { turn(to: true) }),
                            back: CollectionCardBack(card: card, name: name, u: u, flip: { turn(to: false) }))
            }
            .aspectRatio(FigureCardLayout.aspect, contentMode: .fit)
            .accessibilityElement(children: .contain)
            .accessibilityValue(theme.t(isFlipped ? "card_side_back" : "card_side_front"))
        }
    }

    private func turn(to side: Bool) {
        let animation: Animation? = reduceMotion ? nil : .timingCurve(0.4, 0, 0.2, 1, duration: Double(FigureCardLayout.flipMs) / 1000)
        withAnimation(animation) { flipped = side }
        let text = theme.t(side ? "card_side_back" : "card_side_front")
        let delay = FigureCardLayout.announceDelayMs(reduceMotion: reduceMotion)
        Task { @MainActor in
            if delay > 0 { try? await Task.sleep(for: .milliseconds(delay)) }
            UIAccessibility.post(notification: .announcement, argument: text)
        }
    }
}

private struct CollectionCardBack: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dynamicTypeSize) private var dynamicType
    let card: CardEntry
    let name: String
    let u: CGFloat
    let flip: () -> Void

    var body: some View {
        let text = fs(u, 29, dynamicType)
        ZStack(alignment: .topLeading) {
            CarvedFrame()
            RoundedRectangle(cornerRadius: 30 * u).fill(CardGold.parchment)
                .overlay(RoundedRectangle(cornerRadius: 30 * u).strokeBorder(CardGold.panelEdge, lineWidth: 3 * u))
                .padding(42 * u)
                .accessibilityHidden(true)
            Corners(keepTopRight: false)
            ScrollView {
                VStack(spacing: 0) {
                    Portrait(art: card.art, faceX: CGFloat(card.faceX), faceY: CGFloat(card.faceY), zoom: CGFloat(card.zoom),
                             size: 196 * u, ring: 5 * u)
                    NameRibbon(name: name, u: u, size: fs(u, 54, dynamicType))
                        .frame(height: 70 * u)
                        .padding(.top, 6 * u)
                        .accessibilityAddTraits(.isHeader)
                    Text(theme.t(card.playable ? "card_role_playable" : "card_role_collect"))
                        .font(.system(size: fs(u, 22, dynamicType), weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16 * u).padding(.vertical, 2 * u)
                        .background(CardGold.shade, in: Capsule())
                        .padding(.top, 6 * u)
                    VStack(alignment: .leading, spacing: 0) {
                        CardSection(title: theme.t("card_story"), text: theme.t(card.aboutKey), u: u, textSize: text)
                        Rectangle().fill(CardGold.panelEdge).frame(height: 2 * u).padding(.vertical, 10 * u)
                            .accessibilityHidden(true)
                        FactRow(label: theme.t("card_label_from"), textSize: text) {
                            Text(reference).font(.system(size: text, weight: .semibold)).foregroundStyle(CardGold.ink)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 76 * u).padding(.vertical, 8 * u)
                }
                .padding(.top, 52 * u).padding(.bottom, 70 * u)
            }
            .scrollIndicators(.hidden)
            GoldButton(u: u, label: theme.t("card_flip_back", name), action: flip) { ctx, r, c in flipBackGlyph(ctx, r, c) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
        }
    }

    /** "Genesis 4:4": the book's name in the reader's language and the place in it, in that language's numbering. */
    private var reference: String {
        let lang = theme.language
        let ref = CardCollection.reference(card, dutch: lang == .dutch)
        return "\(model.content.bookName(ref.book, lang)) \(ref.chapter):\(ref.verse)"
    }
}

/** A card of the collection in a pop-up over the screen, closed by tapping beside it (or the VoiceOver escape gesture). */
private struct CollectionCardPopup: View {
    let card: CardEntry
    var startFlipped = false
    let dismiss: () -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(0.55).ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: dismiss)
                    .accessibilityHidden(true)
                CollectionCard(card: card, startFlipped: startFlipped)
                    .frame(width: FigureCardLayout.dialogWidth(geo.size))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityAction(.escape, dismiss)
        .accessibilityAddTraits(.isModal)
    }
}

extension View {
    /** Shows `card` of the collection over the screen while it is set. */
    func collectionCard(_ card: Binding<CardEntry?>, startFlipped: Bool = false) -> some View {
        fullScreenCover(item: card) { item in
            CollectionCardPopup(card: item, startFlipped: startFlipped) { card.wrappedValue = nil }
                .presentationBackground(.clear)
        }
    }
}
