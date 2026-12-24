import SwiftUI
import XCTest
@testable import AGAPE

/** A question to iOS 26, not a test: by what does its glass tab bar choose between light and dark? Taken out again once answered. */
@MainActor
final class TabBarProbe: XCTestCase {
    enum Way: String, CaseIterable { case asItWas, noEdge, hardEdge, keptOut }

    func testWhatMakesTheBarDark() async throws {
        for way in Way.allCases {
            let stage = try Stage { _ in FiveTabs { Page(way: way).overlay { BottomVeil(reach: 36, half: 0.5) } } }
            await stage.rest()
            stage.picture("probe-\(way.rawValue)")
            await stage.scroll(to: 0.1)
            await stage.rest()
            stage.picture("probe-\(way.rawValue)-moved")
            stage.close()
        }
    }

    private struct Page: View {
        let way: Way

        var body: some View {
            let dark = ScrollView { Color(white: 0.13).frame(height: 3000) }
            if #available(iOS 26.0, *) {
                switch way {
                case .asItWas: dark
                case .noEdge: dark.scrollEdgeEffectHidden(true, for: .bottom)
                case .hardEdge: dark.scrollEdgeEffectStyle(.hard, for: .bottom)
                case .keptOut: dark.padding(.bottom, 1)
                }
            } else {
                dark
            }
        }
    }
}
