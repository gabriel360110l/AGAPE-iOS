import SwiftUI
import UIKit
import XCTest
@testable import AGAPE

/**
 * The app in a window of its own, with nothing kept from before, so a test can open a page as a reader does and look at
 * what stands on it: the tabs with their pages, or one page or sheet by itself.
 */
@MainActor
final class Stage {
    let model: AppModel
    private let defaults: UserDefaults
    private let window: UIWindow

    /** The room an iPhone SE has below its clock, the smallest phone the app runs on, under the higher clock of this one. */
    nonisolated static let smallPhone = CGSize(width: 375, height: 709)

    convenience init(_ tradition: Tradition = .easternOrthodox, language: AppLanguage = .dutch, dark: Bool = false, glass: Bool = true,
                     size: CGSize? = nil, letters: UIContentSizeCategory? = nil, used: Bool = false) throws {
        try self.init(tradition, language: language, dark: dark, glass: glass, size: size, letters: letters) { model in
            if used { Stage.use(model) }
            return MainTabView()
        }
    }

    /** Some weeks of reading and praying: a book read, one begun, a plan under way, and something of all that is kept. */
    static func use(_ model: AppModel) {
        let kept = model.progress
        for chapter in 1...50 { kept.markChapterRead("GEN", chapter, title: "Genesis \(chapter)") }
        for chapter in 1...9 { kept.markChapterRead("EXO", chapter, title: "Exodus \(chapter)") }
        kept.saveQuizResult("chapter:GEN.1", score: 5, total: 5, passed: true, title: "Genesis 1")
        if let plan = model.content.plans.first {
            let title = plan.title[model.language], days = model.content.planDays(plan, model.tradition, model.language).count
            kept.startPlan(plan.id)
            for day in 1...9 { kept.completePlanDay(plan.id, day, totalDays: days, title: "\(title) · \(day)") }
            kept.savePlanNote(plan.id, 9, "Volg Mij.", title: "\(title) · 9")
        }
        for (i, verse) in [16, 17, 21].enumerated() {
            let ref = VerseRef(book: "JHN", chapter: 3, verse: verse), title = "Johannes 3:\(verse)"
            kept.setBookmark(ref, true, title: title)
            kept.setHighlight(ref, i, title: title)
        }
        kept.saveNote(VerseRef(book: "JHN", chapter: 3, verse: 16), "Gelezen op de eerste dag van het jaar.", title: "Johannes 3:16")
        if let hour = model.content.prayerBook(model.tradition)?.hours.last {
            kept.markPrayed("hour:\(hour.id)", title: hour.name[model.language])
            kept.setFavorite("hour:\(hour.id)", true)
        }
    }

    /** `page` may still change the settings it is shown with; `letters` is the text size the phone itself is set to. */
    init<Page: View>(_ tradition: Tradition = .easternOrthodox, language: AppLanguage = .dutch, dark: Bool = false, glass: Bool = true,
                     size: CGSize? = nil, letters: UIContentSizeCategory? = nil, auth: AuthStore? = nil, page: (AppModel) -> Page) throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "stage-\(UUID().uuidString)"))
        let model = AppModel(defaults: defaults, progress: ProgressStore(file: nil), auth: auth)
        model.settings.tradition = tradition
        model.settings.language = language
        model.settings.prayerIntroSeen = true
        model.settings.tourSeen = Set(TourStop.allCases.map(\.rawValue))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        if let size { window.frame = CGRect(origin: .zero, size: size) }
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        if let letters { window.traitOverrides.preferredContentSizeCategory = letters }
        window.rootViewController = UIHostingController(rootView: Dressed(dark: dark, glass: glass, page: page(model))
            .environment(model)
            .environment(model.nav)
            .environment(\.openingDone, true)
            .environment(\.scenePhase, .active)
            .environment(\.locale, language.locale))
        window.makeKeyAndVisible()
        self.defaults = defaults
        self.model = model
        self.window = window
    }

    func close() {
        window.rootViewController?.dismiss(animated: false)
        window.isHidden = true
        window.rootViewController = nil
    }

    /** Asks again every tenth of a second until the answer is right, ten seconds at most, and gives the last answer. */
    func wait<Answer>(_ answer: () -> Answer, until right: (Answer) -> Bool) async -> Answer {
        var last = answer()
        for _ in 0..<100 where !right(last) {
            try? await Task.sleep(for: .milliseconds(100))
            last = answer()
        }
        return last
    }

    /** Where the app wrote down that the reader is in the Bible. */
    var reading: ReaderPlace? {
        defaults.data(forKey: "last_reading").flatMap { try? JSONDecoder().decode([ReaderPlace].self, from: $0) }?.first
    }

    /** The colour of the clock at the top of the screen: light, or dark by default. */
    var clock: UIStatusBarStyle? { window.windowScene?.statusBarManager?.statusBarStyle }

    /** The longest list on the page. */
    private var list: UIScrollView? { Self.all(UIScrollView.self, in: window).max { $0.contentSize.height < $1.contentSize.height } }

    /** How far that list stands from its top. */
    var scrolled: CGFloat { list.map { $0.contentOffset.y + $0.adjustedContentInset.top } ?? 0 }

    /** Scrolls the longest list on the page down, 0 to its top and 1 to its foot. */
    func scroll(to share: CGFloat) async {
        // Rows are measured as they come by, so a long list only knows its real length after a few times.
        for _ in 0..<5 {
            guard let list else { return }
            let top = -list.adjustedContentInset.top
            let foot = max(list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height, top)
            list.setContentOffset(CGPoint(x: list.contentOffset.x, y: top + (foot - top) * share), animated: false)
            try? await Task.sleep(for: .milliseconds(150))
        }
    }

    /** Chooses that part of the page's first row of parts, as a tap does. */
    func choose(part: Int) throws {
        let parts = try XCTUnwrap(Self.all(UISegmentedControl.self, in: window).first)
        parts.selectedSegmentIndex = part
        parts.sendActions(for: .valueChanged)
    }

    private static func all<Kind: UIView>(_ kind: Kind.Type, in view: UIView) -> [Kind] {
        view.subviews.flatMap { all(kind, in: $0) } + [view as? Kind].compactMap { $0 }
    }

    /** Keeps a picture of the window to look at, in the folder the CI run asks for them in (`TEST_RUNNER_SHOTS`). */
    func picture(_ name: String) {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        do {
            try image.pngData()?.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name).png"))
        } catch {
            print("no picture of \(name): \(error)")
        }
    }

    /**
     * Until the page has come to rest: what slides or fades in is there, and so are the texts and pictures read in the
     * meantime. Five seconds at most, as some things never stand still (the bead being prayed on the Rosary).
     */
    func rest() async {
        let end = Date().addingTimeInterval(5)
        var before = glance(), still = 0
        while still < 8, Date() < end {
            try? await Task.sleep(for: .milliseconds(100))
            let now = glance()
            still = now == before ? still + 1 : 0
            before = now
        }
    }

    /** The page below its bar and above the tabs, and in the bar the place of its title, as parts of the window. */
    nonisolated static let page = CGRect(x: 0, y: 0.16, width: 1, height: 0.70)
    nonisolated static let barTitle = CGRect(x: 0.25, y: 0.075, width: 0.5, height: 0.035)
    /** The tab bar, and what is to be seen through its glass. */
    nonisolated static let tabs = CGRect(x: 0.07, y: 0.905, width: 0.66, height: 0.07)
    /** The same strip on a page without tabs, where its text runs on. */
    nonisolated static let foot = CGRect(x: 0, y: 0.91, width: 1, height: 0.055)

    /**
     * How much there is to see in that part of the window: the sharp edges of letters, lines and pictures. An empty page
     * has none, whatever its background.
     */
    func edges(in part: CGRect = Stage.page) -> Int {
        let gray = glance(), width = Self.glanceWidth, height = gray.count / width
        let rows = Int(part.minY * CGFloat(height))..<Int(part.maxY * CGFloat(height))
        let columns = max(Int(part.minX * CGFloat(width)), 1)..<Int(part.maxX * CGFloat(width))
        var count = 0
        for y in rows {
            for x in columns {
                let here = Int(gray[y * width + x]), before = Int(gray[y * width + x - 1])
                if abs(here - before) > 36 { count += 1 }
            }
        }
        return count
    }

    /** How light that part of the window is as a whole, 0 (black) to 1 (white). */
    func light(in part: CGRect) -> CGFloat {
        let gray = glance(), width = Self.glanceWidth, height = gray.count / width
        var sum = 0, count = 0
        for y in Int(part.minY * CGFloat(height))..<Int(part.maxY * CGFloat(height)) {
            for x in Int(part.minX * CGFloat(width))..<Int(part.maxX * CGFloat(width)) {
                sum += Int(gray[y * width + x])
                count += 1
            }
        }
        return CGFloat(sum) / CGFloat(max(count, 1)) / 255
    }

    /** How light the page is there, 0 (black) to 1 (white): beside its middle, that many points from its top or from its foot. */
    func light(fromTop down: CGFloat) -> CGFloat {
        let gray = glance(), width = Self.glanceWidth, height = gray.count / width
        let row = Int(down / window.bounds.height * CGFloat(height))
        return CGFloat(gray[min(max(row, 0), height - 1) * width + width / 4]) / 255
    }
    func light(fromFoot up: CGFloat) -> CGFloat { light(fromTop: window.bounds.height - up) }

    /** The room the phone itself keeps free at the edges: for the clock, and for the line at the foot. */
    var edge: UIEdgeInsets { window.safeAreaInsets }

    private static let glanceWidth = 240

    /** The window as it stands now, small and in shades of grey. */
    private func glance() -> [UInt8] {
        let width = Self.glanceWidth, height = Int(CGFloat(width) * window.bounds.height / window.bounds.width)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        let picture = UIGraphicsImageRenderer(bounds: frame, format: format).image { _ in
            window.drawHierarchy(in: frame, afterScreenUpdates: false)
        }
        var gray = [UInt8](repeating: 0, count: width * height)
        guard let image = picture.cgImage else { return gray }
        gray.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            context?.draw(image, in: frame)
        }
        return gray
    }

    /** Fewer edges than this is an empty page. */
    static let something = 80
}

/** The page in the colours, the letters and the language of the app, as RootView gives them. */
private struct Dressed<Page: View>: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var phoneTextSize
    let dark: Bool
    let glass: Bool
    let page: Page

    var body: some View {
        let s = model.settings
        let theme = AgapeTheme(style: .navyCream, dark: dark, fontScale: AgapeTheme.fontScale(chosen: s.fontScale, phone: phoneTextSize),
                               phoneScale: AgapeTheme.phoneScale(phoneTextSize), language: s.language, glass: glass)
        page.environment(\.agape, theme).tint(theme.colors.primary)
    }
}

/** Any page as the first of five tabs, with the bar as the app has it. */
struct FiveTabs<Page: View>: View {
    @State private var tab = AppTab.home
    @ViewBuilder let page: Page

    var body: some View {
        TabView(selection: $tab) {
            Tab("Home", systemImage: "house", value: AppTab.home) { NavigationStack { page } }
            Tab("Bijbel", systemImage: "book", value: AppTab.bible) { Color.clear }
            Tab("Gebed", systemImage: "flame", value: AppTab.prayer) { Color.clear }
            Tab("Kalender", systemImage: "calendar", value: AppTab.calendar) { Color.clear }
            Tab(value: AppTab.search, role: .search) { Color.clear }
        }
    }
}
