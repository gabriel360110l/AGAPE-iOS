import AVFoundation
import SwiftUI

/**
 * Reads a chapter aloud verse by verse, calmly, in the app language: play and pause, the previous or next verse, stop.
 * The reader follows the verse being read (ChapterAudioController in ReaderExtras.kt).
 */
@MainActor
@Observable
final class ChapterAudio: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isPlaying = false
    /** The index of the verse being read, or nil when the reader is off. */
    private(set) var index: Int?

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var verses: [Verse] = []
    @ObservationIgnored private var title = ""
    @ObservationIgnored private var language = AppLanguage.english
    @ObservationIgnored private var current: ObjectIdentifier?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    var isActive: Bool { index != nil }
    var currentVerse: Verse? { index.flatMap { verses.indices.contains($0) ? verses[$0] : nil } }

    /** Starts at the given verse (or the first) when off, otherwise pauses or carries on. */
    func togglePlayPause(_ verses: [Verse], title: String, language: AppLanguage, startAt verse: Int? = nil) {
        if index == nil {
            guard !verses.isEmpty else { return }
            self.verses = verses
            self.title = title
            self.language = language
            index = verse.flatMap { v in verses.firstIndex { $0.verse == v } } ?? 0
            speakCurrent()
        } else if isPlaying {
            pause()
        } else {
            speakCurrent()
        }
    }

    func togglePlayPause() {
        guard index != nil else { return }
        if isPlaying { pause() } else { speakCurrent() }
    }

    func pause() {
        current = nil
        synthesizer.stopSpeaking(at: .immediate)
        isPlaying = false
    }

    func previous() {
        guard let i = index else { return }
        index = max(0, i - 1)
        speakCurrent()
    }

    func next() {
        guard let i = index else { return }
        if i + 1 < verses.count { index = i + 1; speakCurrent() } else { stop() }
    }

    func stop() {
        current = nil
        synthesizer.stopSpeaking(at: .immediate)
        isPlaying = false
        index = nil
    }

    private func speakCurrent() {
        guard let i = index, verses.indices.contains(i) else { stop(); return }
        current = nil
        synthesizer.stopSpeaking(at: .immediate)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        let text = i == 0 ? "\(title). \(verses[i].text)" : verses[i].text
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: language == .dutch ? "nl-NL" : "en-GB")
        u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.94
        u.postUtteranceDelay = 0.25
        current = ObjectIdentifier(u)
        isPlaying = true
        synthesizer.speak(u)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let finished = ObjectIdentifier(utterance)
        Task { @MainActor in
            guard finished == self.current else { return }
            self.next()
        }
    }
}

/** Under the reader's title while reading aloud: which verse, a line of it, and the controls. */
struct ChapterAudioBar: View {
    @Environment(\.agape) private var theme
    let audio: ChapterAudio
    let title: String

    var body: some View {
        let c = theme.colors
        let dutch = theme.language == .dutch
        let verse = audio.currentVerse
        HStack(spacing: 4) {
            VStack(alignment: .leading, spacing: 2) {
                Text(dutch ? "AUDIO VOORLEZEN · \(title):\(verse?.verse ?? 1)" : "AUDIO READER · \(title):\(verse?.verse ?? 1)")
                    .textRole(theme.type.labelSmall).tracking(1.2).foregroundStyle(c.accentText)
                if let verse {
                    Text(verse.text).textRole(theme.type.bodySmall).foregroundStyle(c.ink).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 6)
            button("backward.end.fill", dutch ? "Vorig vers" : "Previous verse") { audio.previous() }
            Button { audio.togglePlayPause() } label: {
                Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(c.onPrimary)
                    .frame(width: 38, height: 38)
                    .background(c.primary, in: Circle())
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(audio.isPlaying ? (dutch ? "Pauze" : "Pause") : (dutch ? "Afspelen" : "Play"))
            button("forward.end.fill", dutch ? "Volgend vers" : "Next verse") { audio.next() }
            button("stop.fill", dutch ? "Stop voorlezen" : "Stop audio") { audio.stop() }
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .agapeGlass(.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal, 12)
    }

    private func button(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(theme.colors.ink)
                .frame(width: 36, height: 36).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
