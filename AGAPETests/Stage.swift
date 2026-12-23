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

    convenience init(_ tradition: Tradition = .easternOrthodox, language: AppLanguage = .dutch, dark: Bool = false, glass: Bool = true) throws {
        try self.init(tradition, language: language, dark: dark, glass: glass) { _ in MainTabView() }
    }

    /** `page` may still change the settings it is shown with. */
    init<Page: View>(_ tradition: Tradition = .easternOrthodox, language: AppLanguage = .dutch, dark: Bool = false, glass: Bool = true,
                     page: (AppModel) -> Page) throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "stage-\(UUID().uuidString)"))
        let model = AppModel(defaults: defaults, progress: ProgressStore(file: nil))
        model.settings.tradition = tradition
        model.settings.language = language
        model.settings.prayerIntroSeen = true
        model.settings.tourSeen = Set(TourStop.allCases.map(\.rawValue))
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let theme = AgapeTheme(style: .navyCream, dark: dark, fontScale: 1, language: language, glass: glass)
        let window = UIWindow(windowScene: scene)
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        window.rootViewController = UIHostingController(rootView: page(model)
            .environment(model)
            .environment(model.nav)
            .environment(\.agape, theme)
            .environment(\.openingDone, true)
            .environment(\.scenePhase, .active)
            .environment(\.locale, language.locale)
            .tint(theme.colors.primary))
        window.makeKeyAndVisible()
        self.defaults = defaults
        self.model = model
        self.window = window
    }

    func close() {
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

    /** Scrolls the longest list on the page down, 0 to its top and 1 to its foot. */
    func scroll(to share: CGFloat) async {
        // Rows are measured as they come by, so a long list only knows its real length after a few times.
        for _ in 0..<5 {
            guard let list = Self.lists(in: window).max(by: { $0.contentSize.height < $1.contentSize.height }) else { return }
            let top = -list.adjustedContentInset.top
            let foot = max(list.contentSize.height + list.adjustedContentInset.bottom - list.bounds.height, top)
            list.setContentOffset(CGPoint(x: list.contentOffset.x, y: top + (foot - top) * share), animated: false)
            try? await Task.sleep(for: .milliseconds(150))
        }
    }

    /** Temporary, for the probe: how far every list in the window stands scrolled. */
    var offsets: String {
        Self.lists(in: window).map { list -> String in
            let x = Int(list.contentOffset.x + list.adjustedContentInset.left)
            let y = Int(list.contentOffset.y + list.adjustedContentInset.top)
            let size = list.contentSize
            return "\(x),\(y) of \(Int(size.width))x\(Int(size.height))"
        }.joined(separator: " | ")
    }

    /** Temporary, for the probe: moves the first list that is wider than the window sideways, as a finger would. */
    func sweep(by x: CGFloat) {
        guard let list = Self.lists(in: window).first(where: { $0.contentSize.width > window.bounds.width + 1 }) else { return }
        list.delegate?.scrollViewWillBeginDragging?(list)
        list.setContentOffset(CGPoint(x: list.contentOffset.x + x, y: list.contentOffset.y), animated: false)
        list.delegate?.scrollViewDidEndDragging?(list, willDecelerate: false)
        list.delegate?.scrollViewDidEndDecelerating?(list)
    }

    private static func lists(in view: UIView) -> [UIScrollView] {
        view.subviews.flatMap { lists(in: $0) } + [view as? UIScrollView].compactMap { $0 }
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
     * How much there is to see on the page, below its bar and above the tabs: the sharp edges of letters, lines and
     * pictures. An empty page has none, whatever its background.
     */
    func edges() -> Int {
        let width = 240, height = Int(240 * window.bounds.height / window.bounds.width)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let frame = CGRect(x: 0, y: 0, width: width, height: height)
        let picture = UIGraphicsImageRenderer(bounds: frame, format: format).image { _ in
            window.drawHierarchy(in: frame, afterScreenUpdates: false)
        }
        guard let image = picture.cgImage else { return 0 }
        var gray = [UInt8](repeating: 0, count: width * height)
        gray.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            context?.draw(image, in: frame)
        }
        var count = 0
        for y in (height * 16 / 100)..<(height * 86 / 100) {
            for x in 1..<width {
                let here = Int(gray[y * width + x]), before = Int(gray[y * width + x - 1])
                if abs(here - before) > 36 { count += 1 }
            }
        }
        return count
    }

    /** Fewer edges than this is an empty page. */
    static let something = 80
}
