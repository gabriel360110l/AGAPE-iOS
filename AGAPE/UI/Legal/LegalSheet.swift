import SwiftUI

/** The Terms of Use, the Privacy Policy, the font licences or the credits, from `Content/legal/<doc>_<lang>.md`. Only `#` headings and paragraphs. */
struct LegalSheet: View {
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    let doc: String

    private var blocks: [String] {
        let text = ContentFiles.data("legal/\(doc)_\(theme.language.tag).md").flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return text.components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    /** The title of `doc`: the Privacy Policy, the font licences, the credits or the Terms of Use. */
    static func titleKey(_ doc: String) -> String {
        switch doc {
        case "privacy": "legal_privacy"
        case "fonts": "legal_fonts"
        case "credits": "legal_credits"
        default: "legal_terms"
        }
    }

    var body: some View {
        let c = theme.colors
        NavigationStack {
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
                .padding(20)
            }
            .navigationTitle(theme.t(Self.titleKey(doc)))
            .navigationBarTitleDisplayMode(.inline)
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
