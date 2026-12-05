import SwiftUI

/**
 * The tradition and status line of a quoted writer (e.g. "Oriental Orthodox · …", Origen's status, "via the Catena
 * Aurea"), if any (FatherStatus.kt).
 */
struct FatherStatus: View {
    @Environment(\.agape) private var theme
    let quote: FatherQuote

    var body: some View {
        let church = Tradition(rawValue: quote.tradition).map { theme.t($0.nameKey) }
        let status = quote.status(theme.language)
        let catena = quote.viaCatena ? theme.t("father_via_catena") : nil
        let line = [church, status.isEmpty ? nil : status, catena].compactMap { $0 }.joined(separator: " · ")
        if !line.isEmpty {
            Text(line).textRole(theme.type.labelSmall).foregroundStyle(theme.colors.accentText).fixedSize(horizontal: false, vertical: true)
        }
    }
}
