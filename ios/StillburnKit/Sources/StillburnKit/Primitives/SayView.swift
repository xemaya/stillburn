// SayView (D; architecture.md 3.12, map-look 3.4): ui.js say(): `p.voice` and its sentences, balanced. Each sentence
// arrives at its own time (`revealAt`), going from opacity 0 and blur 7 to clear over 1.2 s on CSS `ease`, as
// `.voice .s` -> `.s.on` does. The paragraph is drawn once per sentence, each copy showing only its own sentence in
// place, so every sentence keeps the position it has in the whole paragraph while it fades and sharpens on its own.

import SwiftUI
import StillburnRules
import StillburnFlow

struct SayView: View {
    let stage: Stage
    let item: Item
    let t: StageMS

    @Environment(\.metrics) private var m
    @Environment(\.place) private var place
    @Environment(\.access) private var access

    var body: some View {
        if case .voice(let style, let sentences) = item.content {
            let role = Self.role(style, place, m)
            FitContent(max: role.maxWidth) {
                BalancedText {
                    ZStack {
                        ForEach(sentences.indices, id: \.self) { i in
                            let k = Transition.rise(from: item.revealAt.indices.contains(i) ? item.revealAt[i] : item.at, t: t,
                                                    ms: Tempo.sentence)
                            Text(Self.copy(sentences, showing: i))
                                .role(role)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                                .opacity(k)
                                .blur(radius: Tempo.sentenceBlur * (1 - k))
                        }
                    }
                }
            }
            .opacity(dimming(style))
            .privacySensitive(style == .matter)   // her matter, in her words (E3)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: shown(sentences)))
        }
    }

    /// The role of each voice: `.matter` for the matter line, the lamp room's slot (`.slot.talk .voice`, whatever its
    /// class), `.voice.small`, the main screen's line, else `.voice` (23 on a short screen).
    static func role(_ style: Voice, _ place: Place, _ m: Metrics) -> TextRole {
        if style == .matter { return .matter(m) }
        if place.talk { return .voiceTalk(m) }
        if style == .small { return .voiceSmall(m) }
        // `.home-words .voice.line`: clamp(20, 5.2vw, 24), at most 15.5em.
        if style == .line { let size = m.clamp(20, vw: 5.2, 24); return TextRole.voice(m).sized(size).with(maxWidth: 15.5 * size) }
        return .voice(m)
    }

    /// The paragraph with only sentence `i` coloured: the others are there, clear, so the lines break as the whole.
    static func copy(_ sentences: [String], showing i: Int) -> AttributedString {
        var out = AttributedString()
        for (j, s) in sentences.enumerated() {
            var run = AttributedString(j < sentences.count - 1 ? s + " " : s)
            run.foregroundColor = j == i ? Palette.pearl : Color.clear
            out.append(run)
        }
        return out
    }

    /// `.voice.dim` (.28) and the `dim` flag (the breath's prompt while she holds), over .6 s.
    private func dimming(_ style: Voice) -> Double {
        if style == .dim { return 0.28 }
        guard let at = item.flags[.dim] else { return 1 }
        return Transition.mix(1, 0.28, Transition.rise(from: at, t: t, ms: Tempo.dim))
    }

    /// What VoiceOver reads: the sentences that have begun to arrive.
    private func shown(_ sentences: [String]) -> String {
        sentences.indices.filter { i in (item.revealAt.indices.contains(i) ? item.revealAt[i] : item.at) <= t }
            .map { sentences[$0] }.joined(separator: " ")
    }
}
