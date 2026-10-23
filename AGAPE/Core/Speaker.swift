import AVFoundation
import SwiftUI

/**
 * Reads a text aloud, calmly, in the app language, sentence by sentence (AgapeSpeaker.kt). Each screen keeps its own,
 * so leaving the screen stops the voice.
 */
@MainActor
@Observable
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    private(set) var isSpeaking = false
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var remaining = 0

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    func toggle(_ text: String, _ language: AppLanguage) {
        if isSpeaking { stop() } else { speak(text, language) }
    }

    func speak(_ text: String, _ language: AppLanguage) {
        let chunks = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isNewline)
            .flatMap { line in Self.sentences(String(line)) }
            .filter { !$0.isEmpty }
        guard !chunks.isEmpty else { return }
        synthesizer.stopSpeaking(at: .immediate)
        // Spoken prayer should still sound when the ringer switch is off.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        let voice = AVSpeechSynthesisVoice(language: language == .dutch ? "nl-NL" : "en-GB")
        remaining = chunks.count
        isSpeaking = true
        for chunk in chunks {
            let u = AVSpeechUtterance(string: chunk)
            u.voice = voice
            u.rate = AVSpeechUtteranceDefaultSpeechRate * 0.94
            u.postUtteranceDelay = 0.12
            synthesizer.speak(u)
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        remaining = 0
        isSpeaking = false
    }

    private static func sentences(_ line: String) -> [String] {
        var out: [String] = []
        line.enumerateSubstrings(in: line.startIndex..., options: .bySentences) { s, _, _, _ in
            if let s = s?.trimmingCharacters(in: .whitespaces), !s.isEmpty { out.append(s) }
        }
        return out.isEmpty ? [line.trimmingCharacters(in: .whitespaces)] : out
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            remaining -= 1
            if remaining <= 0 { isSpeaking = false }
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if !self.synthesizer.isSpeaking { isSpeaking = false }
        }
    }
}

/** "Listen" / "Stop audio" as a small pill, for hours, prayers and the saint of the day (SpeakerPill). */
struct SpeakerPill: View {
    @Environment(\.agape) private var theme
    @State private var speaker = Speaker()
    let text: String

    var body: some View {
        let c = theme.colors
        let active = speaker.isSpeaking
        let dutch = theme.language == .dutch
        Button { speaker.toggle(text, theme.language) } label: {
            HStack(spacing: 6) {
                Image(systemName: active ? "stop.circle" : "speaker.wave.2").font(.system(size: 13, weight: .semibold))
                Text(active ? "Stop audio" : (dutch ? "Luister" : "Listen")).textRole(theme.type.labelMedium)
            }
            .foregroundStyle(active ? c.primary : c.inkMuted)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(active ? c.primary.opacity(0.16) : c.surfaceSunken, in: Capsule())
            .overlay(Capsule().strokeBorder(active ? c.primary : c.line, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(active ? (dutch ? "Stop voorlezen" : "Stop reading aloud") : (dutch ? "Voorlezen" : "Read aloud"))
        .onDisappear { speaker.stop() }
    }
}
