import SwiftUI

/** The one quiet "i" on a page: legends, sources and explanations wait behind it instead of filling the page (InfoSheet.kt). */
struct InfoButton: View {
    @Environment(\.agape) private var theme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "info.circle")
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(theme.colors.inkMuted)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.t("info_about_page"))
    }
}

/** A sheet with a title and short sections; what an `InfoButton` opens. */
struct InfoSheet<Content: View>: View {
    @Environment(\.agape) private var theme
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).textRole(theme.type.headlineSmall).foregroundStyle(theme.colors.ink)
                    .accessibilityAddTraits(.isHeader)
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 24).padding(.top, 28).padding(.bottom, 28)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
    }
}

/** One part of an `InfoSheet`: a small heading and its text, or anything else below the heading. */
struct InfoSection<Extra: View>: View {
    @Environment(\.agape) private var theme
    let heading: String
    var text: String? = nil
    @ViewBuilder var extra: Extra

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Kicker(heading)
            if let text {
                Text(text).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            extra
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 20)
    }
}

extension InfoSection where Extra == EmptyView {
    init(_ heading: String, _ text: String) {
        self.init(heading: heading, text: text) { EmptyView() }
    }
}

/**
 * A card that folds: closed it shows its `title` and a short `summary` (the reading references, the names), open it
 * shows everything. It opens smoothly, or at once with Reduce Motion (CollapsibleCard in InfoSheet.kt).
 */
struct CollapsibleCard<Content: View>: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let summary: String?
    @Binding var open: Bool
    /** What a tap does, for VoiceOver ("Show other churches"), as Android's onClickLabel; the title already names the card. */
    var hint: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        let c = theme.colors
        AgapeCard(padding: 0) {
            Button {
                if reduceMotion { open.toggle() } else { withAnimation(.snappy(duration: 0.3)) { open.toggle() } }
            } label: {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Kicker(title)
                        if !open, let summary, !summary.isEmpty {
                            Text(summary).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                                .lineLimit(2).multilineTextAlignment(.leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(c.inkFaint)
                        .rotationEffect(.degrees(open ? 180 : 0))
                }
                .padding(.horizontal, 18).padding(.vertical, 14)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(theme.t(open ? "section_expanded" : "section_collapsed"))
            .accessibilityHint(hint ?? "")
            if open {
                VStack(alignment: .leading, spacing: 0) { content }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 14)
                    .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .clipShape(theme.cardShape)
    }
}
