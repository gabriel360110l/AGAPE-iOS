import SwiftUI
import UIKit

/**
 * A verse on its own: the text, a bookmark, a personal note, sharing and the four highlight colours, then the
 * commentary on the verse, the Fathers on this verse and passage, and where else it is echoed (VerseSheet.kt).
 */
struct VerseSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss

    let verse: Verse
    let openReference: (String, Int, Int) -> Void
    /** Opens what the chapter means (the chapter guide); nil when the chapter has no written commentary. */
    var openMeaning: (() -> Void)? = nil

    /** A verse without its own note gets one quiet way to the chapter's meaning, but only when there is one (VerseSheet.kt). */
    static func showsMeaningButton(noteCount: Int, chapterHasCommentary: Bool) -> Bool {
        noteCount == 0 && chapterHasCommentary
    }

    private struct RefPreview: Hashable {
        let passage: Passage
        let text: String
    }

    @State private var quotes: [FatherQuote] = []
    @State private var fathers: [FatherNote] = []
    @State private var refs: [RefPreview] = []
    @State private var editingNote = false
    @State private var showImage = false
    @State private var noteText = ""

    private var lang: AppLanguage { theme.language }
    private var label: String { model.content.passageLabel(Passage(verse.book, verse.chapter, verse.verse), lang) }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Kicker(label)
                Text(verse.text).textRole(theme.type.scripture).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                actions
                highlightRow
                if editingNote || !savedNote.isEmpty { noteEditor }

                // A verse with its own note shows it. Without one, a single quiet way to what the chapter means,
                // instead of a promise of commentary that is not there yet.
                let commentary = model.content.verseNotes(verse.ref.key, model.tradition, lang)
                if !commentary.isEmpty {
                    Kicker(theme.t("verse_commentary")).padding(.top, 8)
                    ForEach(commentary, id: \.self) { note in
                        Text(note).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                    }
                } else if let openMeaning, Self.showsMeaningButton(noteCount: commentary.count, chapterHasCommentary: true) {
                    // The visible text is what VoiceOver reads; no extra label needed.
                    Button(action: openMeaning) {
                        Label(theme.t("verse_open_meaning"), systemImage: "book")
                            .textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                    .agapeGlass(.surface, in: theme.cardShape, interactive: true)
                    .padding(.top, 8)
                }

                if !quotes.isEmpty {
                    Kicker(theme.t("verse_father_quotes")).padding(.top, 8)
                    if lang == .dutch {
                        Text(theme.t("info_quotes_english")).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                    }
                    ForEach(quotes, id: \.self) { q in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(q.year > 0 ? "\(q.father) · \(q.year)" : q.father).textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                            FatherStatus(quote: q)
                            Text(q.text).textRole(theme.type.scripture.scaled(0.82)).foregroundStyle(c.ink)
                                .fixedSize(horizontal: false, vertical: true)
                            if !q.source.isEmpty { Text(q.source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint) }
                        }
                    }
                }

                if !fathers.isEmpty {
                    Kicker(theme.t("verse_fathers")).padding(.top, 8)
                    ForEach(fathers, id: \.self) { f in
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(f.father) · \(f.work) (\(f.date))").textRole(theme.type.titleSmall).foregroundStyle(c.ink)
                            Text(f.note).textRole(theme.type.bodyMedium).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                            if !f.source.isEmpty { Text(f.source).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint) }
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
        .sheet(isPresented: $showImage) { VerseCardSheet(verses: [verse], reference: label) }
        .presentationDragIndicator(.visible)
        .agapeSheetBackground()
        .task {
            let bible = model.bible
            noteText = savedNote
            let filters = model.content.traditionFilters
            let tradition = model.tradition
            let chapterRef = "\(verse.book).\(verse.chapter)"
            quotes = await bible.fatherQuotes(verse.ref, lang).filter { TraditionView.sees(filters, $0, tradition) }
            let v = verse.verse
            fathers = await bible.fatherNotes(verse.book, verse.chapter, lang)
                .filter { $0.verseFrom <= v && v <= $0.verseTo && TraditionView.seesNote(filters, chapterRef, $0, tradition) }
            var previews: [RefPreview] = []
            for r in await bible.crossRefs(verse.ref, lang) {
                let p = Passage(r.book, r.chapter, r.verse, endVerse: r.verseEnd)
                let text = await bible.passageText(p, lang)
                if !text.isEmpty { previews.append(RefPreview(passage: p, text: text)) }
            }
            refs = previews
        }
    }

    // MARK: Keeping the verse

    private var savedNote: String { model.progress.note(verse.ref) }

    /**
     * One row: the two that keep the verse with their word, and the three that send it on as signs in one shape, closer
     * together on a small phone. In larger letters the row is wider than the screen and scrolls sideways, so no word is
     * broken in two.
     */
    private var actions: some View {
        ViewThatFits(in: .horizontal) {
            actionRow(sign: 44)
            actionRow(sign: 37)
            actionRow(sign: 31)
            ScrollView(.horizontal, showsIndicators: false) { actionRow(sign: 44) }
                .scrollClipDisabled()
        }
    }

    private func actionRow(sign width: CGFloat) -> some View {
        let bookmarked = model.progress.isBookmarked(verse.ref)
        return GlassGroup(spacing: 4) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.snappy) { model.progress.setBookmark(verse.ref, !bookmarked, title: label) }
                } label: {
                    Label(theme.t(bookmarked ? "verse_bookmarked" : "verse_bookmark"), systemImage: bookmarked ? "bookmark.fill" : "bookmark")
                        .textRole(theme.type.labelLarge)
                        .foregroundStyle(bookmarked ? theme.colors.onPrimary : theme.colors.primary)
                }
                .agapeGlassButton(prominent: bookmarked)
                Button { withAnimation(.snappy) { editingNote.toggle() } } label: {
                    Label(theme.t("verse_note"), systemImage: "square.and.pencil").textRole(theme.type.labelLarge)
                }
                .agapeGlassButton()
                HStack(spacing: 0) {
                    ShareLink(item: "“\(verse.text)”\n— \(label)") { sign("square.and.arrow.up", theme.t("verse_share"), width) }
                    Button { showImage = true } label: { sign("photo", theme.t("verse_image"), width) }
                    Button {
                        UIPasteboard.general.string = "“\(verse.text)” — \(label)"
                    } label: {
                        sign("doc.on.doc", lang == .dutch ? "Kopieer" : "Copy", width)
                    }
                }
                .buttonStyle(PressableStyle())
                .agapeGlass(.clear, in: Capsule(), interactive: true)
            }
            .lineLimit(1)
            .fixedSize()
        }
    }

    /** One of the signs, as high as the buttons with a word beside it. */
    private func sign(_ icon: String, _ name: String, _ width: CGFloat) -> some View {
        Image(systemName: icon)
            .font(.system(size: theme.type.labelLarge.size * 1.1, weight: .medium))
            .foregroundStyle(theme.colors.primary)
            .frame(minWidth: width * max(1, theme.fontScale), maxHeight: .infinity)
            .contentShape(Rectangle())
            .accessibilityLabel(name)
    }

    private var highlightRow: some View {
        let c = theme.colors
        let current = model.progress.highlight(verse.ref)
        return VStack(alignment: .leading, spacing: 8) {
            Text(theme.t("verse_highlight")).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
            HStack(spacing: 12) {
                ForEach(Array(c.highlights.enumerated()), id: \.offset) { i, color in
                    let chosen = current == i
                    Button {
                        withAnimation(.snappy) { model.progress.setHighlight(verse.ref, chosen ? nil : i, title: label) }
                    } label: {
                        Circle().fill(color.opacity(0.9))
                            .overlay(Circle().strokeBorder(chosen ? c.primary : c.line, lineWidth: chosen ? 3 : 1))
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(theme.t(VerseSelection.colorKeys[min(i, 3)]))
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }
                if current != nil {
                    Button {
                        withAnimation(.snappy) { model.progress.setHighlight(verse.ref, nil, title: label) }
                    } label: {
                        Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(c.inkMuted)
                            .frame(width: 34, height: 34)
                            .overlay(Circle().strokeBorder(c.line, lineWidth: 1))
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(theme.t("verse_clear_highlight"))
                }
            }
        }
        .padding(.top, 4)
    }

    private var noteEditor: some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 8) {
            Text(theme.t("verse_note")).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
            TextField(theme.t("verse_note"), text: $noteText, axis: .vertical)
                .lineLimit(3...10)
                .textRole(theme.type.bodyLarge)
                .padding(12)
                .background(c.surfaceSunken, in: theme.cardShape)
                .overlay(theme.cardShape.strokeBorder(c.line, lineWidth: 1))
            if noteText != savedNote {
                PrimaryButton(title: theme.t("save")) {
                    model.progress.saveNote(verse.ref, noteText, title: label)
                    withAnimation(.snappy) { editingNote = false }
                }
            }
        }
    }
}
