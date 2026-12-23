import SwiftUI

/** The Terms of Use, the Privacy Policy or the font licences, from `Content/legal/<doc>_<lang>.md`. Only `#` headings and paragraphs. */
struct LegalView: View {
    @Environment(\.agape) private var theme
    let doc: String

    private var blocks: [String] {
        let text = ContentFiles.data("legal/\(doc)_\(theme.language.tag).md").flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /** The title of `doc`: the Privacy Policy, the font licences or the Terms of Use. */
    private var titleKey: String {
        switch doc {
        case "privacy": "legal_privacy"
        case "fonts": "legal_fonts"
        default: "legal_terms"
        }
    }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                    if block.hasPrefix("## ") {
                        Text(block.dropFirst(3)).textRole(theme.type.titleLarge).foregroundStyle(c.ink).padding(.top, 12)
                    } else if block.hasPrefix("# ") {
                        Text(block.dropFirst(2)).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                    } else {
                        Text(block).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .navigationTitle(theme.t(titleKey))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/** The same page over the onboarding, to read before accepting it. */
struct LegalSheet: View {
    @Environment(\.dismiss) private var dismiss
    let doc: String

    var body: some View {
        NavigationStack {
            LegalView(doc: doc)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button { dismiss() } label: { Image(systemName: "checkmark") }
                    }
                }
        }
        .presentationDetents([.large])
        .agapeSheetBackground()
    }
}
