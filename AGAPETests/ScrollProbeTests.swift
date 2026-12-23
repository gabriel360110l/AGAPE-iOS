import SwiftUI
import XCTest
@testable import AGAPE

/** Temporary: which ways of bringing a page to a row work on iOS 27. Writes what it saw to `probe.txt`. */
@MainActor
final class ScrollProbeTests: XCTestCase {
    private var out: [String] = []

    func testProbe() async throws {
        ReaderProbe.on = true
        defer { ReaderProbe.on = false }
        // The reader itself: in the tabs, in a navigation stack, and alone.
        try await reader("tabs") { stage in
            stage.model.nav.tab = .bible
            stage.model.nav.open(.reader(book: "JHN", chapter: 3, verse: 16))
        }
        try await reader("tabs, left at 16") { stage in
            stage.model.nav.tab = .bible
            stage.model.nav.open(.reader(book: "JHN", chapter: 3, at: 16))
        }
        try await alone("in a stack") { NavigationStack { ReaderView(book: "JHN", chapter: 3, focusVerse: 16) } }
        try await alone("bare") { ReaderView(book: "JHN", chapter: 3, focusVerse: 16) }
        try await alone("bare, left at 16") { ReaderView(book: "JHN", chapter: 3, at: 16) }

        // A small page like the reader's, changed in one way at a time.
        try await probe("as the reader", ProbePage(way: .task, shift: 3000, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                .id(row.number)
        })
        try await probe("not animated", ProbePage(way: .still, shift: 3000, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                .id(row.number)
        })
        try await probe("again a second later", ProbePage(way: .twice, shift: 3000, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                .id(row.number)
        })
        try await probe("from onChange", ProbePage(way: .change, shift: 3000, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                .id(row.number)
        })
        try await probe("same ids in ForEach", ProbePage(way: .task, shift: 0, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                .id(row.number)
        })
        try await probe("only the ForEach ids", ProbePage(way: .task, shift: 0, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
        })
        try await probe("the ForEach id beside another", ProbePage(way: .forEachId, shift: 3000, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number).equatable()
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                .id(row.number)
        })
        try await probe("not equatable", ProbePage(way: .task, shift: 3000, outer: ProbeSpace()) { row, track in
            ProbeText(number: row.number)
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                .id(row.number)
        })
        try await probe("not measured", ProbePage(way: .task, shift: 3000, outer: ProbeSpace()) { row, _ in
            ProbeText(number: row.number).equatable().id(row.number)
        })
        try await probe("no coordinate space", ProbePage(way: .task, shift: 3000, outer: EmptyModifier()) { row, _ in
            ProbeText(number: row.number).equatable().id(row.number)
        })
        try await probe("plain", ProbePage(way: .task, shift: 0, outer: EmptyModifier()) { row, _ in
            ProbeText(number: row.number).id(row.number)
        })
        try await probe("position by id", ProbePosition(way: .id))
        try await probe("position by offset", ProbePosition(way: .y))
        try await probe("position by offset, animated", ProbePosition(way: .animatedY))

        // The pager: to B by itself, then swept back to A.
        try await pager()
        write()
    }

    private func note(_ line: String) {
        print("PROBE \(line)")
        out.append(line)
    }

    private func write() {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        try? out.joined(separator: "\n").write(to: URL(fileURLWithPath: folder).appendingPathComponent("probe.txt"), atomically: true, encoding: .utf8)
    }

    private func reader(_ name: String, open: (Stage) -> Void) async throws {
        let stage = try Stage()
        defer { stage.close() }
        ReaderProbe.lines = []
        open(stage)
        try await tell(name, stage)
    }

    private func alone<Page: View>(_ name: String, page: () -> Page) async throws {
        ReaderProbe.lines = []
        let stage = try Stage { _ in page() }
        defer { stage.close() }
        try await tell(name, stage)
    }

    private func tell(_ name: String, _ stage: Stage) async throws {
        for _ in 0..<120 where !ReaderProbe.lines.contains(where: { $0.contains("done") }) {
            try await Task.sleep(for: .milliseconds(100))
        }
        try await Task.sleep(for: .seconds(1))
        note("== the reader, \(name): offset \(stage.offsets)")
        await stage.scroll(to: 0.5)
        note("   moved half way by hand: offset \(stage.offsets)")
        ReaderProbe.lines.forEach { note("   \($0)") }
    }

    private func probe<Page: View>(_ name: String, _ page: Page) async throws {
        let stage = try Stage { _ in page }
        defer { stage.close() }
        try await Task.sleep(for: .seconds(2.5))
        note("\(name): offset \(stage.offsets)")
    }

    private func pager() async throws {
        let track = ProbeTrack()
        let stage = try Stage { _ in ProbePager(track: track) }
        defer { stage.close() }
        try await Task.sleep(for: .seconds(1))
        track.seen.append("set c")
        track.go?("c")
        try await Task.sleep(for: .seconds(1.5))
        track.seen.append("offset \(stage.offsets), sweep back to b")
        stage.sweep(by: -300)
        try await Task.sleep(for: .seconds(1.5))
        note("pager: \(track.seen.joined(separator: ", ")), offset \(stage.offsets)")
    }
}

private final class ProbeTrack {
    var tops: [Int: CGFloat] = [:]
    var seen: [String] = []
    var go: ((String) -> Void)?
}

private struct ProbeRow: Identifiable {
    let number: Int
    let id: Int
}

private struct ProbeText: View, Equatable {
    let number: Int
    var body: some View {
        Text("Row \(number) " + String(repeating: "word ", count: 24))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
    }
}

private struct ProbeSpace: ViewModifier {
    func body(content: Content) -> some View { content.coordinateSpace(.named("chapter")) }
}

private enum ProbeWay { case task, still, twice, change, forEachId }

private struct ProbePage<Item: View, Outer: ViewModifier>: View {
    let way: ProbeWay
    let shift: Int
    let outer: Outer
    @ViewBuilder let item: (ProbeRow, ProbeTrack) -> Item
    @State private var rows: [ProbeRow]?
    @State private var track = ProbeTrack()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    Color.gray.frame(height: 220).id("top")
                    if let rows {
                        ForEach(rows) { row in item(row, track) }
                        Color.gray.frame(height: 120)
                    } else {
                        Spacer().frame(height: 200)
                    }
                }
                .padding(.horizontal, 16)
                .modifier(outer)
            }
            .task(id: "chapter") { await run(proxy) }
            .onChange(of: rows?.count) { _, _ in
                if way == .change { proxy.scrollTo(16, anchor: .center) }
            }
        }
    }

    private func run(_ proxy: ScrollViewProxy) async {
        try? await Task.sleep(for: .milliseconds(50))
        rows = (1...40).map { ProbeRow(number: $0, id: $0 + shift) }
        try? await Task.sleep(for: .milliseconds(200))
        switch way {
        case .task: withAnimation { proxy.scrollTo(16, anchor: .center) }
        case .still: proxy.scrollTo(16, anchor: .top)
        case .twice:
            proxy.scrollTo(16, anchor: .top)
            try? await Task.sleep(for: .milliseconds(1000))
            proxy.scrollTo(16, anchor: .top)
        case .forEachId: proxy.scrollTo(16 + shift, anchor: .top)
        case .change: break
        }
    }
}

private struct ProbePosition: View {
    enum Way { case id, y, animatedY }
    let way: Way
    @State private var rows: [ProbeRow]?
    @State private var track = ProbeTrack()
    @State private var position = ScrollPosition()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                Color.gray.frame(height: 220)
                if let rows {
                    ForEach(rows) { row in
                        ProbeText(number: row.number).equatable()
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("chapter")).minY } action: { track.tops[row.number] = $0 }
                    }
                    Color.gray.frame(height: 120)
                } else {
                    Spacer().frame(height: 200)
                }
            }
            .scrollTargetLayout()
            .padding(.horizontal, 16)
            .coordinateSpace(.named("chapter"))
        }
        .scrollPosition($position)
        .task(id: "chapter") {
            try? await Task.sleep(for: .milliseconds(50))
            rows = (1...40).map { ProbeRow(number: $0, id: $0 + 3000) }
            try? await Task.sleep(for: .milliseconds(200))
            switch way {
            case .id: position.scrollTo(id: 3016, anchor: .top)
            case .y: position.scrollTo(y: track.tops[16] ?? -1)
            case .animatedY: withAnimation { position.scrollTo(y: track.tops[16] ?? -1) }
            }
        }
    }
}

private struct ProbePager: View {
    struct Card: Identifiable { let id: String }
    let track: ProbeTrack
    @State private var page: String? = "a"

    var body: some View {
        CardRow(items: ["a", "b", "c", "d"].map(Card.init), page: $page) { card in
            Text(card.id).frame(maxWidth: .infinity).frame(height: 200).background(Color.gray)
        }
        .onAppear { track.go = { id in withAnimation(.smooth(duration: 0.4)) { page = id } } }
        .onChange(of: page) { _, id in track.seen.append("page \(id ?? "nil")") }
    }
}
