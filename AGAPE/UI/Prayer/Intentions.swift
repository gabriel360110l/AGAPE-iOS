import SwiftUI

/** The three lists of the diptychs: the living (and the sick), the departed, and thanksgiving (IntentionKind). */
enum IntentionCategory: String, CaseIterable {
    case living = "LIVING"
    case departed = "DEPARTED"
    case thanksgiving = "THANKS"

    /** Also reads what earlier iOS builds stored, before the kinds matched the Android names. */
    init?(stored: String) {
        if stored == "THANKSGIVING" { self = .thanksgiving } else { self.init(rawValue: stored) }
    }

    var titleKey: String {
        switch self {
        case .living: "intentions_living"
        case .departed: "intentions_departed"
        case .thanksgiving: "intentions_thanks"
        }
    }

    /** What the Church says before the names, read at the end of every hour. */
    var prayerKey: String { titleKey + "_prayer" }
}

/** A name or intention to remember while praying, stored as `id|KIND|text` like the Android app. */
struct PrayerIntention: Hashable, Identifiable {
    let id: String
    let category: IntentionCategory
    let text: String

    static let maxLength = 60

    var encoded: String { "\(id)|\(category.rawValue)|\(text.replacingOccurrences(of: "|", with: " ").trimmingCharacters(in: .whitespaces))" }

    static func decode(_ value: String) -> PrayerIntention? {
        let parts = value.split(separator: "|", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3 else { return nil }
        let text = parts[2].trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return nil }
        return PrayerIntention(id: String(parts[0]), category: IntentionCategory(stored: String(parts[1])) ?? .living, text: text)
    }

    static func all(_ settings: SettingsStore) -> [PrayerIntention] {
        settings.prayerIntentions.compactMap(decode).sorted { $0.text.localizedCaseInsensitiveCompare($1.text) == .orderedAscending }
    }
}

/**
 * Remembered in prayer: one card for each list of the diptychs, with the words the Church says before the names, the
 * names themselves and a field to add one (IntentionsScreen.kt). The names stay on the phone.
 */
struct IntentionsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(theme.t("intentions_intro")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(IntentionCategory.allCases, id: \.self) { kind in
                    IntentionKindCard(kind: kind)
                }
                Text(theme.t("intentions_private")).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16).padding(.vertical, 12).padding(.bottom, 24)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(theme.t("intentions_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

/** One list: its prayer, its names with a cross to take one off, and a field to add a name. */
private struct IntentionKindCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let kind: IntentionCategory

    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        let c = theme.colors
        let items = PrayerIntention.all(model.settings).filter { $0.category == kind }
        AgapeCard {
            Kicker(theme.t(kind.titleKey))
            Text(theme.t(kind.prayerKey)).textRole(theme.type.bodyMedium.italic).foregroundStyle(c.inkMuted)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            ForEach(items) { item in
                HStack(spacing: 8) {
                    Text(item.text).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                    Spacer(minLength: 0)
                    Button { remove(item) } label: {
                        Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(c.inkMuted)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(theme.t("delete")) \(item.text)")
                }
                .padding(.vertical, -6)
            }
            .padding(.top, 4)
            HStack(spacing: 8) {
                TextField(theme.t("intentions_add_hint"), text: $text)
                    .textRole(theme.type.bodyLarge)
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(c.surfaceSunken, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .focused($focused)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .onChange(of: text) { _, new in
                        if new.count > PrayerIntention.maxLength { text = String(new.prefix(PrayerIntention.maxLength)) }
                    }
                Button(theme.t("intentions_add"), action: add)
                    .quietButton()
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.top, 10)
        }
    }

    private func add() {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let entry = PrayerIntention(id: String(UUID().uuidString.prefix(8)).lowercased(), category: kind, text: clean)
        withAnimation(.snappy) { _ = model.settings.prayerIntentions.insert(entry.encoded) }
        text = ""
    }

    private func remove(_ item: PrayerIntention) {
        withAnimation(.snappy) { model.settings.prayerIntentions = model.settings.prayerIntentions.filter { !$0.hasPrefix(item.id + "|") } }
    }
}

/** Inside an hour, just before Amen: everyone the user asked to remember, after the words of each list. */
struct IntentionsInHour: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let intentions = PrayerIntention.all(model.settings)
        if !intentions.isEmpty {
            AgapeCard {
                Kicker(theme.t("intentions_title"))
                ForEach(IntentionCategory.allCases, id: \.self) { kind in
                    let items = intentions.filter { $0.category == kind }
                    if !items.isEmpty {
                        Text(theme.t(kind.prayerKey)).textRole(theme.type.bodyMedium.italic).foregroundStyle(c.inkMuted)
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 10)
                        Text(items.map(\.text).joined(separator: ", ")).textRole(theme.type.scripture).foregroundStyle(c.ink)
                            .fixedSize(horizontal: false, vertical: true).padding(.top, 4)
                    }
                }
            }
        }
    }
}

/** Lays its children out in rows, wrapping to the next row when one is full. */
struct FlowLayout: Layout {
    var spacing: CGFloat = 8
    /** Each row in the middle of the page instead of at its start. */
    var centred = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(proposal.width ?? .infinity, subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.reduce(0) { $0 + $1.height } + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(bounds.width, subviews) {
            var x = bounds.minX + (centred ? max(bounds.width - row.width, 0) / 2 : 0)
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
