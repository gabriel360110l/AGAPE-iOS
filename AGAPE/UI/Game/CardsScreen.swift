import SwiftUI

/**
 * "My cards" (CardsScreen.kt): every card of the journey, grouped by the part of the Bible it belongs to, in the Bible's
 * order. An earned card shows in full colour and opens to turn over; a card still to earn is a dim silhouette with
 * only its name.
 */
struct CardsScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    /** A card to show at once, from a link; only an earned card opens. */
    var openId = ""
    var openBack = false
    @State private var open: CardEntry?
    @State private var linked = false

    var body: some View {
        let ink = theme.gameInk
        let cards = CardCollection.all
        let earned = CardCollection.earnedIds(model.game.state.stars)
        let groups = Dictionary(grouping: cards, by: \.group)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(theme.t(earned.count == 1 ? "cards_count#one" : "cards_count#other", earned.count, cards.count))
                        .gameText(GameType.title).foregroundStyle(ink.rubric)
                    Text(theme.t("cards_hint")).gameText(GameType.body).foregroundStyle(ink.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
                ForEach(groups.keys.sorted(), id: \.self) { group in
                    let list = groups[group] ?? []
                    GameCaption(theme.t(list.first?.groupKey ?? ""))
                        .padding(.top, 16)
                        .accessibilityAddTraits(.isHeader)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8, alignment: .top)], spacing: 8) {
                        ForEach(list) { card in
                            CardTile(card: card, earned: earned.contains(card.id)) { open = card }
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .background(ink.ground.ignoresSafeArea())
        .navigationTitle(theme.t("cards_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .collectionCard($open, startFlipped: openBack && open?.id == openId)
        .onAppear {
            guard !linked else { return }
            linked = true
            if let card = CardCollection.of(openId), CardCollection.earned(card, model.game.state.stars) { open = card }
        }
    }
}

/** One card in the grid: its picture and its name; a silhouette when it is still to earn. */
private struct CardTile: View {
    @Environment(\.agape) private var theme
    let card: CardEntry
    let earned: Bool
    let onOpen: () -> Void

    var body: some View {
        let ink = theme.gameInk
        let name = theme.cardName(card)
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let tile = VStack(spacing: 4) {
            Color.clear
                .aspectRatio(FigureCardLayout.aspect, contentMode: .fit)
                .overlay { CardThumb(art: art, earned: earned) }
                .clipShape(shape)
                .overlay(shape.strokeBorder(earned ? GameColors.gold : ink.rule, lineWidth: earned ? 2 : 1))
            // Grows with the reader's text size; a long name wraps to a second or third line.
            Text(name).gameText(GameType.body.sized(13, lineHeight: 16))
                .foregroundStyle(earned ? ink.ink : ink.muted)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        if earned {
            Button(action: onOpen) { tile.contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(name)
                .accessibilityHint(theme.t("card_open", name))
                .accessibilityAddTraits(.isButton)
        } else {
            tile
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(theme.t("cards_locked", name))
        }
    }

    /** The picture of the card, from its own entry or from the figure card it stands for. */
    private var art: String {
        card.figureId.flatMap { FigureCards.of($0)?.art } ?? card.art
    }
}

/** The picture filling the tile; a locked card's picture is turned grey and dark, so only a dim silhouette shows. */
private struct CardThumb: View {
    let art: String
    let earned: Bool

    var body: some View {
        if let image = FigureCards.picture(art: art) {
            let picture = Image(uiImage: image).resizable().interpolation(.medium).scaledToFill()
            if earned {
                picture
            } else {
                // Android's silhouette matrix: about a quarter of the light, in a warm dark brown.
                picture.grayscale(1).colorMultiply(Color(red: 0.31, green: 0.26, blue: 0.21)).brightness(0.03)
            }
        } else {
            GameColors.parchmentShade
        }
    }
}
