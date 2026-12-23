import PhotosUI
import SwiftUI
import UIKit

// The verse of the day (HomeVerse.kt, VerseDayScreen.kt, VerseArchiveScreen.kt, VersePicture.kt): on Home it lies on
// the picture of the day on a flat, see-through dark panel, with a heart, share and a menu; a day can be made into a
// picture (the app's own backgrounds or the reader's own photo) to share or save, and "All days" lists the verse of
// every day of the past year.

/** The fixed colours on photographs, as on Android (Fixed in Tokens.kt). */
enum VerseInk {
    /** Cream on the dark veil. */
    static let onVeil = Color(red: 0xF4 / 255, green: 0xEE / 255, blue: 0xE3 / 255)
    static let paleGold = Color(red: 0xF3 / 255, green: 0xD9 / 255, blue: 0x8B / 255)
    static let inkOnCream = Color(red: 0x1A / 255, green: 0x15 / 255, blue: 0x12 / 255)
    static let backdropInk = Color(red: 0x0E / 255, green: 0x0B / 255, blue: 0x09 / 255)
    /** The flat panel under the verse: dark grey at 70 %, so the photo still shows and cream text keeps 6:1 on a white sky. */
    static let veil = Color(red: 0x11 / 255, green: 0x12 / 255, blue: 0x14 / 255)
    static let veilAlpha = 0.70
    /** The heart on the dark veil: a soft rose. */
    static let heartRose = Color(red: 0xF2 / 255, green: 0xA0 / 255, blue: 0xA0 / 255)
    /** The heart on a light page: a deep rose, 4.5:1 on the light backgrounds. */
    static let heartDeep = Color(red: 0xB8 / 255, green: 0x43 / 255, blue: 0x4A / 255)
}

/** What can be done with the verse of the day on Home. */
struct VerseActions {
    let onRead: () -> Void
    let onLike: () -> Void
    let onMakePicture: () -> Void
    let onOwnPhoto: () -> Void
    let onAllDays: () -> Void
}

/**
 * The verse of the day on the picture of the day: on a flat, see-through dark panel so it reads on any photo while the
 * photo still shows. Under it Read, and a heart, share and a menu (make a picture, own photo, all days).
 */
struct VerseOfDayPanel: View {
    @Environment(\.agape) private var theme
    let quoted: String?
    let label: String
    let liked: Bool
    /** The picture of the day with the verse on it, made when the panel appears; shared as an image with the text. */
    let picture: UIImage?
    let actions: VerseActions

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Kicker(theme.t("home_verse_of_day"), color: VerseInk.paleGold)
            Text(quoted ?? "…").textRole(theme.type.scripture).foregroundStyle(VerseInk.onVeil)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
                .animation(.easeInOut, value: quoted)
            Text(label).textRole(theme.type.titleSmall.weight(600)).foregroundStyle(VerseInk.paleGold).padding(.top, 8)
            HStack(spacing: 0) {
                Button(action: actions.onRead) {
                    Text(theme.t("home_read")).textRole(theme.type.labelLarge).foregroundStyle(VerseInk.inkOnCream)
                        .padding(.horizontal, 22).padding(.vertical, 10)
                        .background(VerseInk.paleGold, in: Capsule())
                }
                .buttonStyle(PressableStyle())
                Spacer()
                HeartButton(liked: liked, action: actions.onLike)
                shareButton
                Menu {
                    Button(action: actions.onMakePicture) { Label(theme.t("verse_make_picture"), systemImage: "photo") }
                    Button(action: actions.onOwnPhoto) { Label(theme.t("verse_own_photo"), systemImage: "photo.on.rectangle") }
                    Button(action: actions.onAllDays) { Label(theme.t("verse_all_days"), systemImage: "calendar") }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 18, weight: .semibold)).foregroundStyle(VerseInk.onVeil)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(theme.t("verse_more"))
            }
            .padding(.top, 8)
        }
        .padding(.leading, 20).padding(.trailing, 4).padding(.top, 20).padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(VerseInk.veil.opacity(VerseInk.veilAlpha), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder private var shareButton: some View {
        if let quoted {
            let text = VerseDays.shareText(quoted, label)
            Group {
                if let picture {
                    ShareLink(item: Image(uiImage: picture), subject: Text(theme.t("home_share_via")), message: Text(text),
                              preview: SharePreview(label, image: Image(uiImage: picture))) { shareIcon }
                } else {
                    ShareLink(item: text, subject: Text(theme.t("home_share_via"))) { shareIcon }
                }
            }
            .accessibilityLabel(theme.t("verse_share_picture"))
        }
    }

    private var shareIcon: some View {
        Image(systemName: "square.and.arrow.up").font(.system(size: 18, weight: .medium)).foregroundStyle(VerseInk.onVeil)
            .frame(width: 44, height: 44).contentShape(Rectangle())
    }
}

/** A heart that fills when tapped; a short beat when a heart is given, unless the phone asks for less motion. */
struct HeartButton: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let liked: Bool
    var tint: Color = VerseInk.onVeil
    var likedTint: Color = VerseInk.heartRose
    let action: () -> Void
    @State private var beat = false

    var body: some View {
        Button {
            let giving = !liked
            action()
            if giving {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 0.11)) { beat = true }
                Task {
                    try? await Task.sleep(for: .milliseconds(110))
                    withAnimation(.easeIn(duration: 0.16)) { beat = false }
                }
            }
        } label: {
            Image(systemName: liked ? "heart.fill" : "heart")
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(liked ? likedTint : tint)
                .scaleEffect(beat ? 1.25 : 1)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.t("verse_like"))
        .accessibilityValue(theme.t(liked ? "verse_liked" : "verse_not_liked"))
    }
}

// MARK: - The picture

/**
 * The verse as a picture to share or keep: the chosen photograph, a light even dimming, a flat see-through dark panel,
 * and the verse in cream with its reference in gold. 1080 × 1350 (4:5), the shape most apps show whole.
 */
enum VersePicture {
    static let width: CGFloat = 1080
    static let height: CGFloat = 1350

    @MainActor
    static func render(photo: UIImage?, quoted: String, label: String, credit: String?) -> UIImage? {
        let renderer = ImageRenderer(content: VersePictureView(photo: photo, quoted: quoted, label: label, credit: credit))
        renderer.scale = 1
        renderer.proposedSize = ProposedViewSize(width: width, height: height)
        return renderer.uiImage
    }

    /** The credit printed on a picture whose licence asks for it (CC BY, CC BY-SA); public domain and CC0 go without. */
    static func credit(_ b: BackgroundEntry?, _ lang: AppLanguage) -> String? {
        guard let b, b.licence.hasPrefix("CC BY") else { return nil }
        let who = (b.artist?.isEmpty == false ? b.artist : nil) ?? b.title
        return L("verse_picture_credit", lang, who, b.licence)
    }
}

/** The picture itself, drawn by SwiftUI at 1080 × 1350 points with scale 1. */
private struct VersePictureView: View {
    let photo: UIImage?
    let quoted: String
    let label: String
    let credit: String?

    private var verseSize: CGFloat {
        // Smaller type for a longer verse, so the whole verse fits the panel.
        switch quoted.count {
        case ..<120: 60
        case ..<220: 52
        case ..<340: 44
        case ..<480: 38
        default: 32
        }
    }

    var body: some View {
        ZStack {
            VerseInk.backdropInk
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
                    .frame(width: VersePicture.width, height: VersePicture.height).clipped()
            }
            Color.black.opacity(0.16)
            VStack(spacing: 0) {
                Text(quoted)
                    .font(AgapeFont.ebGaramond.font(size: verseSize, weight: 400))
                    .lineSpacing(verseSize * 0.22)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(VerseInk.onVeil)
                    .minimumScaleFactor(0.5)
                Rectangle().fill(VerseInk.paleGold).frame(width: 64, height: 3).padding(.top, 44)
                Text(label.uppercased())
                    .font(.system(size: 34, weight: .bold)).tracking(4)
                    .foregroundStyle(VerseInk.paleGold).padding(.top, 40)
                Text("A G A P E")
                    .font(AgapeFont.ebGaramond.font(size: 24, weight: 400)).tracking(8)
                    .foregroundStyle(VerseInk.onVeil.opacity(0.75)).padding(.top, 24)
            }
            .padding(64)
            .frame(width: VersePicture.width - 144)
            .background(VerseInk.veil.opacity(VerseInk.veilAlpha), in: RoundedRectangle(cornerRadius: 40, style: .continuous))
            .frame(maxHeight: VersePicture.height - 220)
            if let credit, !credit.isEmpty {
                VStack {
                    Spacer()
                    Text(credit).font(.system(size: 20)).foregroundStyle(VerseInk.onVeil).lineLimit(1)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(VerseInk.veil.opacity(VerseInk.veilAlpha), in: Capsule())
                        .padding(.bottom, 28).padding(.horizontal, 72)
                }
            }
        }
        .frame(width: VersePicture.width, height: VersePicture.height)
    }
}

/** A picture the app can share: the image and the verse as text, for apps that take no images. */
struct SharedVersePicture: Transferable {
    let image: UIImage
    let text: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .jpeg) { item in item.image.jpegData(compressionQuality: 0.92) ?? Data() }
        ProxyRepresentation { $0.text }
    }
}

/** Saves into Photos; asks only for adding (NSPhotoLibraryAddUsageDescription). */
private final class PhotoSaver: NSObject {
    private var done: ((Bool) -> Void)?

    func save(_ image: UIImage, done: @escaping (Bool) -> Void) {
        self.done = done
        UIImageWriteToSavedPhotosAlbum(image, self, #selector(finished(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func finished(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer) {
        done?(error == nil)
        done = nil
    }
}

// MARK: - One day as a picture

/**
 * The verse of one day as a picture (VerseDayScreen.kt): a preview, the backgrounds to choose from (the app's own, or a
 * photo from the phone through the system photo picker, which needs no permission), then share or save. The heart and
 * the way to the chapter are here too.
 */
struct VerseDayView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let date: String
    let pick: Bool

    private static let own = "own"

    @State private var verseText: String?
    @State private var choice: String?
    @State private var ownPhoto: UIImage?
    @State private var photoItem: PhotosPickerItem?
    /** Counts the photos picked, so that another one is drawn too. */
    @State private var photos = 0
    @State private var showPicker = false
    @State private var asked = false
    @State private var picture: UIImage?
    @State private var toast: String?
    @State private var saver = PhotoSaver()

    private var today: CivilDate { CivilDate() }
    private var day: CivilDate { VerseDays.parse(date, today: today) }
    private var lang: AppLanguage { model.language }
    private var refText: String? { model.content.verseOfDay(model.tradition, day.date) }
    private var ref: Passage? { refText.flatMap(Passage.parse) }
    private var label: String { ref.map { model.content.passageLabel($0, lang) } ?? "" }
    private var quoted: String? { verseText.map(VerseDays.quoted) }
    private var backgrounds: [BackgroundEntry] { model.content.homeBackgrounds }
    private var chosen: BackgroundEntry? { backgrounds.first { $0.file == choice } }

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // The preview is the picture itself, so what is shared is what is seen.
                ZStack {
                    VerseInk.backdropInk
                    if let picture {
                        Image(uiImage: picture).resizable().scaledToFit()
                            .accessibilityLabel(quoted.map { "\($0) \(label)" } ?? label)
                    } else {
                        ProgressView().tint(VerseInk.paleGold)
                    }
                }
                .aspectRatio(VersePicture.width / VersePicture.height, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                Kicker(theme.t("verse_picture_background"), color: c.inkMuted).padding(.top, 20)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ownTile
                        ForEach(backgrounds, id: \.file) { b in backgroundTile(b) }
                    }
                    .padding(.vertical, 4)
                }
                // On to the edge of the screen.
                .scrollClipDisabled()
                .padding(.top, 8)

                HStack(spacing: 12) {
                    if let picture, let quoted {
                        ShareLink(item: SharedVersePicture(image: picture, text: VerseDays.shareText(quoted, label)),
                                  preview: SharePreview(label, image: Image(uiImage: picture))) {
                            Text(theme.t("verse_picture_share")).textRole(theme.type.labelLarge).foregroundStyle(c.onPrimary)
                                .frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .agapeGlassButton(prominent: true)
                        Button { save(picture) } label: {
                            Text(theme.t("verse_picture_save")).textRole(theme.type.labelLarge)
                                .frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .agapeGlassButton()
                    }
                }
                .padding(.top, 20)
                if let r = ref {
                    Button {
                        nav.open(.reader(book: r.book, chapter: r.chapter, verse: r.startVerse ?? 0))
                    } label: {
                        Text(theme.t("verse_read_chapter", label)).textRole(theme.type.labelLarge).foregroundStyle(c.primary)
                            .padding(.vertical, 10).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 8)
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 32)
            .frame(maxWidth: 560).frame(maxWidth: .infinity)
        }
        .plainGround()
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast).textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .agapeGlass(.surface, in: Capsule())
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .navigationTitle(day == today ? theme.t("home_verse_of_day") : dateTitle)
        .navigationBarTitleDisplayMode(.inline)
        .hidesTabBar()
        .toolbar {
            if let key = refText {
                ToolbarItem(placement: .topBarTrailing) {
                    HeartButton(liked: model.verseLikes.contains(key), tint: c.ink, likedTint: c.isDark ? VerseInk.heartRose : VerseInk.heartDeep) {
                        model.verseLikes.toggle(key)
                    }
                }
            }
        }
        .photosPicker(isPresented: $showPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            // Emptied, so that the same photo can be picked again after one of the app's own pictures.
            photoItem = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    ownPhoto = downscaled(image)
                    photos += 1
                    choice = Self.own
                } else {
                    showToast(theme.t("verse_picture_photo_failed"))
                }
            }
        }
        .task(id: "\(day).\(lang.tag).\(model.tradition.rawValue)") {
            if choice == nil { choice = model.content.background(for: day.date, tradition: model.tradition)?.file }
            if let r = ref { verseText = await model.bible.passageText(r, lang) }
            // Opened from "Use your own photo": the picker comes up at once, only the first time.
            if pick && !asked { asked = true; showPicker = true }
        }
        .task(id: "\(choice ?? "").\(quoted ?? "").\(photos)") { await redraw() }
    }

    private var dateTitle: String {
        let f = DateFormatter()
        f.locale = lang.locale
        f.dateStyle = .full
        return f.string(from: day.date).capitalizedFirst
    }

    private func redraw() async {
        guard let quoted else { return }
        let photo: UIImage?
        if choice == Self.own { photo = ownPhoto } else if let file = choice { photo = await BundledImages.shared.load(file) } else { photo = nil }
        let credit = choice == Self.own ? nil : VersePicture.credit(chosen, lang)
        picture = VersePicture.render(photo: photo, quoted: quoted, label: label, credit: credit)
    }

    /** A 50-megapixel photo is drawn at most 2160 points on its long side. */
    private func downscaled(_ image: UIImage, maxSide: CGFloat = 2160) -> UIImage {
        let side = max(image.size.width, image.size.height)
        guard side > maxSide else { return image }
        let k = maxSide / side
        let size = CGSize(width: image.size.width * k, height: image.size.height * k)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
    }

    private func save(_ picture: UIImage) {
        saver.save(picture) { ok in
            Task { @MainActor in showToast(theme.t(ok ? "verse_picture_saved" : "verse_picture_save_failed")) }
        }
    }

    private func showToast(_ text: String) {
        withAnimation(.snappy) { toast = text }
        Task {
            try? await Task.sleep(for: .seconds(1.8))
            withAnimation(.easeOut) { toast = nil }
        }
    }

    private static let tileShape = RoundedRectangle(cornerRadius: 12, style: .continuous)

    /** "Your photo": opens the photo picker. */
    private var ownTile: some View {
        let c = theme.colors
        let selected = choice == Self.own
        return Button { showPicker = true } label: {
            VStack(spacing: 4) {
                Image(systemName: "photo.on.rectangle").font(.system(size: 20)).foregroundStyle(c.primary)
                Text(theme.t("verse_picture_own")).textRole(theme.type.labelSmall).foregroundStyle(c.ink)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
            }
            .padding(4)
            .frame(width: theme.room(64), height: 80)
            .background(c.surfaceSunken, in: Self.tileShape)
            .overlay(Self.tileShape.strokeBorder(selected ? c.primary : c.line, lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /** One of the app's own backgrounds, small. */
    private func backgroundTile(_ b: BackgroundEntry) -> some View {
        let selected = choice == b.file
        return Button { choice = b.file } label: {
            BundledImage(path: b.file)
                .frame(width: 64, height: 80)
                .background(VerseInk.backdropInk)
                .clipShape(Self.tileShape)
                .overlay(Self.tileShape.strokeBorder(selected ? theme.colors.primary : .clear, lineWidth: 2))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(b.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - All days

/**
 * "All days" (VerseArchiveScreen.kt): the verse of every day of the past year, newest first and grouped by month, with
 * the hearts. A filter shows only the verses with a heart. A day opens as a picture with the way to the chapter.
 */
struct VerseArchiveView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    private struct Entry: Identifiable {
        let day: CivilDate
        let ref: String
        var id: String { day.description }
    }

    @State private var entries: [Entry] = []
    @State private var onlyLiked = false

    var body: some View {
        let c = theme.colors
        let liked = model.verseLikes.liked
        // With the filter, each verse once, on the last day it was the verse of the day.
        let shown: [Entry] = {
            guard onlyLiked else { return entries }
            var seen = Set<String>()
            return entries.filter { liked.contains($0.ref) && seen.insert($0.ref).inserted }
        }()
        let months = Dictionary(grouping: shown) { $0.day.year * 100 + $0.day.month }
        let order = months.keys.sorted(by: >)
        List {
            Section {
                Picker("", selection: $onlyLiked) {
                    Text(theme.t("verse_archive_all")).tag(false)
                    Text(theme.t("verse_archive_liked")).tag(true)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            }
            if onlyLiked && shown.isEmpty {
                Section {
                    VStack(spacing: 6) {
                        Text(theme.t("verse_archive_empty_title")).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                        Text(theme.t("verse_archive_empty_text")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 24)
                    .listRowBackground(Color.clear)
                }
            }
            ForEach(order, id: \.self) { key in
                Section {
                    ForEach(months[key] ?? []) { e in
                        ArchiveRow(day: e.day, ref: e.ref, liked: liked.contains(e.ref)) {
                            model.verseLikes.toggle(e.ref)
                        } onOpen: {
                            nav.open(.verseDay(date: e.day.description, pick: false))
                        }
                        .listRowBackground(c.surface)
                    }
                } header: {
                    Text(monthTitle(key)).textRole(theme.type.labelLarge).foregroundStyle(c.inkMuted)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .plainGround()
        .navigationTitle(theme.t("verse_archive_title"))
        .navigationBarTitleDisplayMode(.inline)
        .hidesTabBar()
        .task(id: "\(model.tradition.rawValue)") {
            let content = model.content, tradition = model.tradition
            let today = CivilDate()
            entries = VerseDays.pastDays(today).compactMap { d in
                content.verseOfDay(tradition, d.date).map { Entry(day: d, ref: $0) }
            }
        }
    }

    private func monthTitle(_ key: Int) -> String {
        let f = DateFormatter()
        f.locale = model.language.locale
        f.setLocalizedDateFormatFromTemplate("LLLL yyyy")
        return f.string(from: CivilDate(key / 100, key % 100, 1).date).capitalizedFirst
    }
}

private struct ArchiveRow: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let day: CivilDate
    let ref: String
    let liked: Bool
    let onLike: () -> Void
    let onOpen: () -> Void
    @State private var text: String?

    var body: some View {
        let c = theme.colors
        let lang = model.language
        let passage = Passage.parse(ref)
        HStack(alignment: .top, spacing: 4) {
            Button(action: onOpen) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(dayLabel).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                    Text(text.map(VerseDays.quoted) ?? "…").textRole(theme.type.scripture).foregroundStyle(c.ink).lineLimit(3)
                    Text(passage.map { model.content.passageLabel($0, lang) } ?? ref).textRole(theme.type.titleSmall).foregroundStyle(c.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            HeartButton(liked: liked, tint: c.inkMuted, likedTint: c.isDark ? VerseInk.heartRose : VerseInk.heartDeep, action: onLike)
        }
        .padding(.vertical, 6)
        .task(id: "\(ref).\(lang.tag)") {
            if let passage { text = await model.bible.passageText(passage, lang) }
        }
    }

    private var dayLabel: String {
        if day == CivilDate() { return theme.t("home_today") }
        let f = DateFormatter()
        f.locale = model.language.locale
        f.setLocalizedDateFormatFromTemplate("EEEE d MMMM")
        return f.string(from: day.date).capitalizedFirst
    }
}

extension String {
    /** The first letter in capitals ("maandag 21 december" -> "Maandag 21 december"). */
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
