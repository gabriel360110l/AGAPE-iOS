import SwiftUI

enum IntentionCategory: String, CaseIterable {
    case living = "LIVING"
    case departed = "DEPARTED"
    case thanksgiving = "THANKSGIVING"

    var title: L10n {
        switch self {
        case .living: L10n(en: "For the living & the sick", nl: "Voor de levenden & zieken")
        case .departed: L10n(en: "For the departed", nl: "Voor de ontslapenen")
        case .thanksgiving: L10n(en: "Thanksgiving & intentions", nl: "Dankzegging & intenties")
        }
    }
}

/** A name or intention to remember while praying, stored as `id|CATEGORY|text` like the Android app. */
struct PrayerIntention: Hashable, Identifiable {
    let id: String
    let category: IntentionCategory
    let text: String

    var encoded: String { "\(id)|\(category.rawValue)|\(text.replacingOccurrences(of: "|", with: " ").trimmingCharacters(in: .whitespaces))" }

    static func decode(_ value: String) -> PrayerIntention? {
        let parts = value.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let text = parts[2].trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return PrayerIntention(id: String(parts[0]), category: IntentionCategory(rawValue: String(parts[1])) ?? .living, text: text)
    }

    static func all(_ settings: SettingsStore) -> [PrayerIntention] {
        settings.prayerIntentions.compactMap(decode).sorted { $0.text.localizedCaseInsensitiveCompare($1.text) == .orderedAscending }
    }
}

/** The Diptycha on the Prayer tab: the names and intentions, by category, to add to or remove from. */
struct IntentionsCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @State private var adding = false

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let dutch = lang == .dutch
        let intentions = PrayerIntention.all(model.settings)
        AgapeCard {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Kicker(dutch ? "Persoonlijke gebedsintenties & namen" : "Personal Prayer Intentions & Names")
                    Text(dutch ? "Namen die u tijdens het bidden gedenkt" : "Names & intentions remembered during prayer")
                        .textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                }
                Spacer(minLength: 8)
                Button { adding = true } label: {
                    Label(dutch ? "Toevoegen" : "Add", systemImage: "plus")
                        .textRole(theme.type.labelMedium).foregroundStyle(c.primary)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(c.primary.opacity(0.14), in: Capsule())
                        .overlay(Capsule().strokeBorder(c.primary.opacity(0.4), lineWidth: 1))
                }
                .buttonStyle(PressableStyle())
            }
            if intentions.isEmpty {
                Text(dutch
                    ? "Voeg namen van dierbaren (levenden, zieken of ontslapenen) of persoonlijke intenties toe zodat ze in elk gebedsuur verschijnen."
                    : "Add names of loved ones (living, sick, or departed) or personal intentions so they appear inside every prayer hour.")
                    .textRole(theme.type.bodySmall).italic().foregroundStyle(c.inkMuted).padding(.top, 8)
            } else {
                ForEach(IntentionCategory.allCases, id: \.self) { category in
                    let items = intentions.filter { $0.category == category }
                    if !items.isEmpty {
                        Text(category.title[lang]).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                            .padding(.top, 12).padding(.bottom, 4)
                        FlowLayout(spacing: 8) {
                            ForEach(items) { item in
                                HStack(spacing: 6) {
                                    Text(item.text).textRole(theme.type.bodySmall).foregroundStyle(c.ink)
                                    Button { remove(item) } label: {
                                        Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(c.inkMuted)
                                            .frame(width: 22, height: 22).contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(dutch ? "Verwijderen" : "Remove")
                                }
                                .padding(.leading, 10).padding(.trailing, 4).padding(.vertical, 3)
                                .background(c.surfaceSunken, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $adding) { AddIntentionSheet() }
    }

    private func remove(_ item: PrayerIntention) {
        withAnimation(.snappy) { model.settings.prayerIntentions = model.settings.prayerIntentions.filter { !$0.hasPrefix(item.id + "|") } }
    }
}

/** A name or intention, under one of the three categories. */
private struct AddIntentionSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var category = IntentionCategory.living
    @FocusState private var focused: Bool

    var body: some View {
        let c = theme.colors
        let dutch = theme.language == .dutch
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text(dutch
                    ? "Kies een categorie en voer een naam of persoonlijke intentie in. Deze verschijnt tijdens het bidden van de gebedsuren."
                    : "Choose a category and enter a name or personal intention. It will appear while praying the hours.")
                    .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                FlowLayout(spacing: 8) {
                    ForEach(IntentionCategory.allCases, id: \.self) { cat in
                        ChoicePill(text: cat.title[theme.language], selected: category == cat) { category = cat }
                    }
                }
                TextField(dutch ? "Naam of gebedsintentie" : "Name or prayer intention", text: $text)
                    .textRole(theme.type.bodyLarge)
                    .padding(12)
                    .background(c.surfaceSunken, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .focused($focused)
                    .submitLabel(.done)
                    .onSubmit(save)
                Spacer()
            }
            .padding(20)
            .navigationTitle(dutch ? "Naam of gebedsintentie toevoegen" : "Add Name or Prayer Intention")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(theme.t("cancel")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(dutch ? "Toevoegen" : "Add", action: save)
                        .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
        .agapeSheetBackground()
        .onAppear { focused = true }
    }

    private func save() {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let entry = PrayerIntention(id: String(UUID().uuidString.prefix(8)).lowercased(), category: category, text: clean)
        model.settings.prayerIntentions.insert(entry.encoded)
        dismiss()
    }
}

/** Inside an hour, just before Amen: everyone the user asked to remember, by category. */
struct IntentionsInHour: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let dutch = lang == .dutch
        let intentions = PrayerIntention.all(model.settings)
        if !intentions.isEmpty {
            AgapeCard {
                Kicker(dutch ? "Persoonlijke gebedsintenties & namen" : "Personal Prayer Intentions & Names")
                Text(dutch ? "Gedenk, o Heer, uw dienaren en verhoor onze gebeden:" : "Remember, O Lord, Your servants and hear our prayers:")
                    .textRole(theme.type.bodySmall).italic().foregroundStyle(c.inkMuted).padding(.top, 6)
                ForEach(IntentionCategory.allCases, id: \.self) { category in
                    let items = intentions.filter { $0.category == category }
                    if !items.isEmpty {
                        Text(category.title[lang]).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                            .padding(.top, 12).padding(.bottom, 2)
                        ForEach(items) { item in
                            Text("• \(item.text)").textRole(theme.type.scripture).foregroundStyle(c.ink).padding(.vertical, 2)
                        }
                    }
                }
            }
        }
    }
}

/** Lays its children out in rows, wrapping to the next row when one is full. */
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal.width ?? .infinity, subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(bounds.width, subviews) {
            var x = bounds.minX
            for i in row.items {
                let size = subviews[i].sizeThatFits(.unspecified)
                subviews[i].place(at: CGPoint(x: x, y: y + (row.height - size.height) / 2), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ maxWidth: CGFloat, _ subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for i in subviews.indices {
            let size = subviews[i].sizeThatFits(.unspecified)
            if !row.items.isEmpty && row.width + spacing + size.width > maxWidth {
                rows.append(row)
                row = Row()
            }
            row.width += (row.items.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.items.append(i)
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}
