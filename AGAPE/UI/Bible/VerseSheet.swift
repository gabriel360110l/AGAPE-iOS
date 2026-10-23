import SwiftUI
import UIKit

/**
 * A verse on its own: the text, sharing, its note from the commentary, the Fathers on this verse and where else it
 * is echoed. Highlights, bookmarks and personal notes follow with the user database.
 */
struct VerseSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss

    let verse: Verse
    let openReference: (String, Int, Int) -> Void

    private struct RefPreview: Hashable {
        let passage: Passage
        let text: String
    }

    @State private var quotes: [FatherQuote] = []
    @State private var refs: [RefPreview] = []

    private var lang: AppLanguage { theme.language }
    private var label: String { model.content.passageLabel(Passage(verse.book, verse.chapter, verse.verse), lang) }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Kicker(label)
                Text(verse.text).textRole(theme.type.scripture).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                GlassGroup {
                    HStack(spacing: 10) {
                        ShareLink(item: "“\(verse.text)”\n— \(label)") {
                            Label(theme.t("verse_share"), systemImage: "square.and.arrow.up").textRole(theme.type.labelLarge)
                        }
                        .agapeGlassButton()
                        Button {
                            UIPasteboard.general.string = "“\(verse.text)” — \(label)"
                        } label: {
                            Image(systemName: "doc.on.doc").accessibilityLabel("Copy")
                        }
                        .agapeGlassButton()
                    }
                }

                if !quotes.isEmpty {
                    Kicker(theme.t("verse_father_quotes")).padding(.top, 8)
                    if lang == .dutch {
                        Text(theme.t("info_quotes_english")).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                    }
                    ForEach(quotes.prefix(6), id: \.self) { q in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(q.father).textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                            Text(q.text).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).lineLimit(10)
                            if !q.source.isEmpty { Text(q.source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint) }
                        }
                    }
                }

                if !refs.isEmpty {
                    Kicker(theme.t("verse_cross_refs")).padding(.top, 8)
                    ForEach(refs, id: \.self) { r in
                        Button {
                            dismiss()
                            openReference(r.passage.book, r.passage.chapter, r.passage.startVerse ?? 0)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(model.content.passageLabel(r.passage, lang)).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                                Text(r.text).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).lineLimit(3)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressableStyle())
                        .agapeGlass(.surface, in: theme.cardShape, interactive: true)
                    }
                }
            }
            .padding(24)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
        .task {
            let bible = model.bible
            quotes = await bible.fatherQuotes(verse.ref)
            var previews: [RefPreview] = []
            for r in await bible.crossRefs(verse.ref, limit: 8) {
                let p = Passage(r.book, r.chapter, r.verse, endVerse: r.verseEnd)
                let text = await bible.passageText(p, lang)
                if !text.isEmpty { previews.append(RefPreview(passage: p, text: text)) }
            }
            refs = previews
        }
    }
}
