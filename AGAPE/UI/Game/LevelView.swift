import SwiftUI

/**
 * A level of the Bible Journey (one chapter or a milestone), or the review of earlier mistakes when `review` is set.
 * A wrong answer costs a heart (never in the review or the practice); without hearts the player can buy one with
 * talents, or wait for the next. Reading the chapter and practising the questions just missed stay, but give no hearts.
 *
 * A chapter level opens with a short "read first" step; a level still locked on the Journey (opened from the reader's
 * "Play as a level", say) is not played but points to the player's current stop. (LevelScreen.kt)
 */
struct LevelView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss

    let levelId: String
    let review: Bool

    private enum Phase { case intro, play, practice, out, result }

    @State private var questions: [GameQuestion]?
    @State private var phase: Phase = .intro
    @State private var started = false
    @State private var oldStars = 0
    @State private var index = 0
    @State private var response: [Int] = []
    @State private var checked = false
    @State private var mistakes = 0
    @State private var wrongIds: [String] = []
    @State private var practiceIds: [String] = []
    @State private var practiceIndex = 0
    @State private var summary: String?
    @State private var misses = 0

    private var book: String { Milestones.isMilestone(levelId) ? "" : String(levelId.prefix { $0 != "." }) }
    private var chapter: Int {
        guard !Milestones.isMilestone(levelId), let dot = levelId.firstIndex(of: ".") else { return 0 }
        return Int(levelId[levelId.index(after: dot)...]) ?? 0
    }
    private var milestone: Bool { Milestones.isMilestone(levelId) }
    private var journey: JourneyContent { JourneyContent(content: model.content, bible: model.bible) }

    private var title: String {
        if review { return theme.t("journey_review") }
        if milestone { return theme.t("journey_milestone") }
        return journey.chapterLabel(book, chapter, theme.language)
    }

    private var worlds: [World] { model.game.worlds(model.content, model.tradition, theme.language) }

    /** Whether the player can lose answers by leaving now: a level under way. */
    private var underWay: Bool { started && (phase == .play || phase == .practice || phase == .out) }

    var body: some View {
        let c = theme.colors
        // The lock holds wherever the level is opened from: the path, the reader, or a link.
        let locked = !review && !started && !GamePath.isOpen(worlds, levelId, model.game.state.stars)
        Group {
            if locked {
                lockedLevel
            } else if let questions {
                if questions.isEmpty {
                    empty
                } else {
                    playing(questions)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(c.background.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(underWay)
        .toolbar {
            if underWay {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: leave) { Image(systemName: "xmark") }
                        .accessibilityLabel(theme.t("journey_quit"))
                }
            }
        }
        .sensoryFeedback(.error, trigger: misses)
        .task(id: "\(levelId)|\(review)|\(theme.language.tag)") { await load() }
    }

    // MARK: Loading

    private func load() async {
        guard questions == nil else { return }
        let lang = theme.language, worlds = self.worlds, journey = self.journey, levelId = self.levelId
        let game = model.game
        let built: [GameQuestion]
        if review {
            let mistakes = game.state.mistakes, today = game.today()
            let result = await Task.detached(priority: .userInitiated) {
                await journey.review(mistakes, today: today, worlds: worlds, lang)
            }.value
            game.dropMistakes(result.gone)
            built = result.questions
        } else {
            built = await Task.detached(priority: .userInitiated) { await journey.level(levelId, worlds: worlds, lang) }.value
        }
        guard !Task.isCancelled else { return }
        oldStars = game.state.stars[levelId] ?? 0
        if review {
            phase = .play
        } else if game.heartsNow() <= 0 {
            phase = .out
        } else if !milestone && chapter > 0 {
            phase = .intro
        } else {
            phase = .play
        }
        started = phase != .intro
        questions = built
    }

    // MARK: The level

    @ViewBuilder
    private func playing(_ all: [GameQuestion]) -> some View {
        let practice = practiceIds.compactMap { id in all.first { $0.id == id } }
        VStack(spacing: 0) {
            if phase != .result && phase != .intro {
                JourneyClock { hud in
                    HStack(spacing: 12) {
                        ProgressLine(value: phase == .practice ? Double(practiceIndex) / Double(max(practice.count, 1))
                                     : Double(index) / Double(all.count))
                        if !review { HeartsRow(hearts: hud.hearts) }
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
            // The chapter stays one tap away while the questions are asked.
            if (phase == .play || phase == .practice) && !review && !milestone && chapter > 0 {
                Button { nav.open(.reader(book: book, chapter: chapter)) } label: {
                    Label(theme.t("journey_read_chapter", title), systemImage: "book")
                        .textRole(theme.type.labelLarge).foregroundStyle(theme.colors.primary)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.bottom, 4)
            }
            switch phase {
            case .intro:
                ReadFirst(chapterTitle: title, readIt: model.progress.isRead(book, chapter),
                          read: { nav.open(.reader(book: book, chapter: chapter)) },
                          start: { withAnimation(.snappy) { phase = .play; started = true } })
            case .play, .practice:
                let inPractice = phase == .practice && !practice.isEmpty
                let q = inPractice ? practice[min(practiceIndex, practice.count - 1)] : all[min(index, all.count - 1)]
                let count = inPractice ? practice.count : all.count
                let at = inPractice ? practiceIndex : index
                let kicker = inPractice ? theme.t("journey_practice_kicker", at + 1, count)
                    : theme.t("journey_question_of", milestone ? theme.t("journey_milestone") : theme.t(q.kind.labelKey), at + 1, count)
                QuestionView(q: q, kicker: kicker, response: $response, checked: checked, isLast: at + 1 >= count,
                             onCheck: { check(q, inPractice: inPractice) },
                             onNext: { next(q, all, inPractice: inPractice) })
                    .id(q.id + (inPractice ? "#practice" : ""))
            case .out:
                JourneyClock { hud in
                    OutOfHearts(hud: hud, chapterTitle: title, canRead: !review && chapter > 0, missed: wrongIds.count,
                                read: { nav.open(.reader(book: book, chapter: chapter)) },
                                practise: {
                                    var seen = Set<String>()
                                    practiceIds = wrongIds.filter { seen.insert($0).inserted }
                                    practiceIndex = 0
                                    withAnimation(.snappy) { phase = .practice }
                                },
                                goOn: { withAnimation(.snappy) { phase = .play } },
                                leave: leave)
                }
            case .result:
                result(all)
            }
        }
    }

    private func check(_ q: GameQuestion, inPractice: Bool) {
        guard q.isComplete(response) else { return }
        withAnimation(.snappy) { checked = true }
        let right = q.isRight(response)
        if !right { misses += 1 }
        if review {
            model.game.reviewAnswer(q.id, right: right)
        } else if !inPractice && !right {
            mistakes += 1
            wrongIds.append(q.id)
            model.game.loseHeart()
        }
    }

    private func next(_ q: GameQuestion, _ all: [GameQuestion], inPractice: Bool) {
        let wasRight = q.isRight(response)
        withAnimation(.snappy) {
            response = []
            checked = false
            if inPractice {
                if !wasRight { practiceIds.append(q.id) }
                if practiceIndex + 1 < practiceIds.count {
                    practiceIndex += 1
                } else {
                    // Every missed question answered: the level goes on (practice gives no hearts; it is for learning,
                    // and the answers were just shown).
                    phase = !review && model.game.heartsNow() <= 0 ? .out : .play
                }
            } else if index + 1 >= all.count {
                complete(all)
            } else {
                index += 1
                if !review && model.game.heartsNow() <= 0 { phase = .out }
            }
        }
    }

    private func complete(_ all: [GameQuestion]) {
        phase = .result
        if review {
            model.game.finishReview()
            return
        }
        model.game.finishLevel(levelId, mistakes: mistakes, wrongIds: wrongIds)
        // The chapter quiz is the same chapter: its result is kept in step, so nothing has to be done twice.
        if let r = ChapterQuizSync.of(levelId, mistakes: mistakes, total: all.count, stars: Stars.of(levelId, mistakes)) {
            model.progress.syncChapterQuiz(r, title: title)
        }
        summary = journey.summary(levelId, theme.language)
    }

    private func leave() {
        if !review && phase != .result && !wrongIds.isEmpty { model.game.keepMistakes(wrongIds) }
        dismiss()
    }

    @ViewBuilder
    private func result(_ all: [GameQuestion]) -> some View {
        let stars = Stars.of(levelId, mistakes)
        let next = review ? nil : model.game.next(levelId, worlds: worlds)
        JourneyClock { hud in
            ResultView(review: review, milestone: milestone && oldStars == 0, summary: summary, stars: stars,
                       talents: review ? 0 : Talents.earned(oldStars, stars), lampDays: hud.lamp.days,
                       right: all.count - mistakes, total: all.count, chapterTitle: title, canRead: !review && chapter > 0,
                       nextTitle: next.map { journey.title($0, theme.language) },
                       read: { nav.open(.reader(book: book, chapter: chapter)) },
                       playNext: { if let next { nav.replaceTop(with: .journeyLevel(id: next.id)) } },
                       done: { dismiss() })
        }
    }

    // MARK: Other states

    private var empty: some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 20) {
            Text(theme.t(review ? "journey_review_empty" : "quiz_none")).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
            PrimaryButton(title: theme.t("journey_back_to_path")) { dismiss() }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    /** A level the Journey has not reached yet: no way round the lock, but a way to the current stop. */
    private var lockedLevel: some View {
        let c = theme.colors
        let stop = GamePath.currentStop(worlds, model.game.state.stars)
        return ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "lock").font(.system(size: 36)).foregroundStyle(c.inkMuted).padding(.top, 24)
                Text(theme.t("journey_level_locked_title")).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                Text(theme.t("journey_level_locked_text", title)).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Color.clear.frame(height: 4)
                if let stop {
                    PrimaryButton(title: theme.t("journey_go_current", journey.title(stop, theme.language))) {
                        nav.replaceTop(with: .journeyLevel(id: stop.id))
                    }
                }
                SecondaryButton(title: theme.t("journey_back_to_path")) { dismiss() }
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

/** The second action of a screen: a wide glass button. */
struct SecondaryButton: View {
    @Environment(\.agape) private var theme
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).textRole(theme.type.labelLarge).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .agapeGlassButton()
        .controlSize(.large)
        .tint(theme.colors.primary)
    }
}

private struct HeartsRow: View {
    @Environment(\.agape) private var theme
    let hearts: Int

    var body: some View {
        let c = theme.colors
        HStack(spacing: 2) {
            ForEach(0..<Hearts.max, id: \.self) { i in
                // A heart that is lost shrinks away; one that comes back grows in.
                Image(systemName: i < hearts ? "heart.fill" : "heart")
                    .font(.system(size: 19))
                    .foregroundStyle(i < hearts ? c.danger : c.danger.opacity(0.45))
                    .scaleEffect(i < hearts ? 1 : 0.8)
                    .animation(.spring(response: 0.35, dampingFraction: 0.4), value: hearts)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.t("journey_hearts_label", hearts, Hearts.max))
    }
}

/**
 * Before the questions: read the chapter first. Not read yet, reading is the main way on; read (today or before), the
 * questions are, with the chapter still a tap away.
 */
private struct ReadFirst: View {
    @Environment(\.agape) private var theme
    let chapterTitle: String
    let readIt: Bool
    let read: () -> Void
    let start: () -> Void

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 14) {
                Tobias(size: 96).padding(.top, 12)
                Text(theme.t("journey_read_first_title", chapterTitle)).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                Text(theme.t(readIt ? "journey_read_done_text" : "journey_read_first_text", chapterTitle))
                    .textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Color.clear.frame(height: 4)
                if readIt {
                    PrimaryButton(title: theme.t("journey_start"), action: start)
                    SecondaryButton(title: theme.t("journey_reread", chapterTitle), action: read)
                } else {
                    PrimaryButton(title: theme.t("journey_read_chapter_btn"), action: read)
                    SecondaryButton(title: theme.t("journey_already_read"), action: start)
                }
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct OutOfHearts: View {
    @Environment(\.agape) private var theme
    let hud: JourneyHud
    let chapterTitle: String
    let canRead: Bool
    let missed: Int
    let read: () -> Void
    let practise: () -> Void
    let goOn: () -> Void
    let leave: () -> Void

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 14) {
                Tobias(size: 96, sad: hud.hearts == 0).padding(.top, 12)
                Text(theme.t("journey_out_title")).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                if hud.hearts > 0 {
                    Text(theme.t("journey_out_back")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                    PrimaryButton(title: theme.t("journey_continue"), action: goOn)
                } else {
                    Text(theme.t("journey_out_text")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(formatWait(hud.nextHeartMs)).textRole(theme.type.displaySmall).foregroundStyle(c.primary).monospacedDigit()
                    Text(theme.t("journey_out_wait")).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                    Color.clear.frame(height: 4)
                    // A heart for talents, the one way to go on at once; reading and practising stay, without hearts.
                    BuyHeart(hud: hud)
                    if canRead { SecondaryButton(title: theme.t("journey_read_chapter", chapterTitle), action: read) }
                    if missed > 0 { SecondaryButton(title: theme.plural("journey_out_practise", missed), action: practise) }
                }
                SecondaryButton(title: theme.t("journey_back_to_path"), action: leave)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct ResultView: View {
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let review: Bool
    let milestone: Bool
    let summary: String?
    let stars: Int
    let talents: Int
    let lampDays: Int
    let right: Int
    let total: Int
    let chapterTitle: String
    let canRead: Bool
    let nextTitle: String?
    let read: () -> Void
    let playNext: () -> Void
    let done: () -> Void

    @State private var shown = 0

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 14) {
                Group {
                    if milestone { MilestoneSeal(size: 112, done: true) } else { Tobias(size: 96) }
                }
                .padding(.top, 12)
                Text(theme.t(review ? "journey_review_done" : milestone ? "journey_milestone_done" : "journey_level_done"))
                    .textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                if milestone {
                    Text(theme.t("journey_milestone_reward", Milestones.bonusTalents)).textRole(theme.type.bodyLarge)
                        .foregroundStyle(c.accentText).fixedSize(horizontal: false, vertical: true)
                }
                if !review {
                    HStack(spacing: 8) {
                        ForEach(0..<3, id: \.self) { i in
                            // With reduced motion the stars are simply there.
                            Image(systemName: "star.fill").font(.system(size: 44))
                                .foregroundStyle(i < stars ? c.accent : c.surfaceSunken)
                                .scaleEffect(reduceMotion || i < shown ? 1 : 0.01)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(theme.plural("journey_stars", stars))
                    Text(theme.t(stars == 3 ? "journey_result_3" : stars == 2 ? "journey_result_2" : "journey_result_1"))
                        .textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted).fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    if !review { stat("+\(talents + (milestone ? Milestones.bonusTalents : 0))", theme.t("journey_stat_talents")) }
                    stat("\(lampDays)", theme.t("journey_stat_oil"))
                    stat("\(right)/\(total)", theme.t("journey_stat_right"))
                }
                // What the chapter was about, in a sentence or two: the level ends with the Scripture, not with the score.
                if let summary {
                    VStack(alignment: .leading, spacing: 4) {
                        Kicker(theme.t("journey_in_short", chapterTitle))
                        Text(summary).textRole(theme.type.bodyLarge).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(c.surfaceSunken, in: theme.cardShape)
                }
                Color.clear.frame(height: 4)
                if let nextTitle { PrimaryButton(title: theme.t("journey_next_level", nextTitle), action: playNext) }
                if canRead { SecondaryButton(title: theme.t("journey_read_chapter", chapterTitle), action: read) }
                SecondaryButton(title: theme.t("journey_back_to_path"), action: done)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .task {
            guard !reduceMotion, !review else { shown = 3; return }
            for i in 1...3 {
                try? await Task.sleep(for: .milliseconds(i == 1 ? 120 : 180))
                withAnimation(.spring(response: 0.45, dampingFraction: 0.45)) { shown = i }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        let c = theme.colors
        return VStack(spacing: 2) {
            Text(value).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
            Text(label).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(c.surface, in: theme.cardShape)
        .overlay(theme.cardShape.stroke(c.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Questions

private struct QuestionView: View {
    @Environment(\.agape) private var theme
    let q: GameQuestion
    let kicker: String
    @Binding var response: [Int]
    let checked: Bool
    let isLast: Bool
    let onCheck: () -> Void
    let onNext: () -> Void

    var body: some View {
        let c = theme.colors
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Kicker(kicker)
                    Text(q.prompt).textRole(theme.type.headlineSmall).foregroundStyle(c.ink).fixedSize(horizontal: false, vertical: true)
                    if let claim = q.claim {
                        Text("“\(claim)”").textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .background(c.surfaceSunken, in: theme.cardShape)
                    }
                    answers.padding(.top, 4)
                }
                .padding(.horizontal, 24).padding(.vertical, 8)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            footer
        }
    }

    @ViewBuilder
    private var answers: some View {
        switch q.kind {
        case .fillIn:
            FlowLayout(spacing: 8) { ForEach(Array(q.options.enumerated()), id: \.offset) { i, o in option(i, o, wide: false) } }
        case .trueFalse:
            HStack(spacing: 12) { ForEach(Array(q.options.enumerated()), id: \.offset) { i, o in option(i, o, wide: true) } }
        case .choice, .link:
            ForEach(Array(q.options.enumerated()), id: \.offset) { i, o in option(i, o, wide: true) }
        case .order:
            OrderPuzzle(q: q, response: $response, checked: checked)
        case .pairs:
            PairsPuzzle(q: q, response: $response, checked: checked)
        }
    }

    private func option(_ i: Int, _ text: String, wide: Bool) -> some View {
        let c = theme.colors
        let chosen = response.count == 1 ? response[0] : nil
        let isAnswer = i == q.answer
        let border: Color = checked && isAnswer ? c.accent : checked && chosen == i ? c.danger : chosen == i ? c.primary : c.line
        let fill: Color = checked && isAnswer ? c.accent.opacity(0.16) : checked && chosen == i ? c.danger.opacity(0.08)
            : chosen == i ? c.primary.opacity(0.08) : c.surface
        let mark = checked && isAnswer ? "✓ " : checked && chosen == i ? "✕ " : ""
        return Button {
            if !checked { response = [i] }
        } label: {
            Text(mark + text).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background(fill, in: theme.cardShape)
                .overlay(theme.cardShape.stroke(border, lineWidth: chosen == i || (checked && isAnswer) ? 2 : 1))
                .contentShape(theme.cardShape)
        }
        .buttonStyle(PressableStyle())
        .disabled(checked)
        .accessibilityAddTraits(chosen == i ? [.isSelected] : [])
    }

    private var footer: some View {
        let c = theme.colors
        return VStack(spacing: 12) {
            if checked {
                let right = q.isRight(response)
                VStack(alignment: .leading, spacing: 4) {
                    Text(theme.t(right ? "journey_right" : "journey_wrong")).textRole(theme.type.titleMedium)
                        .foregroundStyle(right ? c.accentText : c.danger)
                    if !right && q.kind != .trueFalse {
                        Text(theme.t("journey_answer_was", q.solution())).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let explanation = q.explanation, !explanation.isEmpty {
                        Text(explanation).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(right ? c.accent.opacity(0.16) : c.danger.opacity(0.10), in: theme.cardShape)
                .accessibilityElement(children: .combine)
                PrimaryButton(title: theme.t(isLast ? "journey_finish" : "journey_continue"), action: onNext)
            } else {
                PrimaryButton(title: theme.t("journey_check"), enabled: q.isComplete(response), action: onCheck)
            }
        }
        .padding(16)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(c.background)
    }
}

/**
 * Put in order: the pieces lie below; tapping one lays it on the line above, tapping a laid piece takes it back.
 * After checking, each place shows whether the right piece lies there.
 */
private struct OrderPuzzle: View {
    @Environment(\.agape) private var theme
    let q: GameQuestion
    @Binding var response: [Int]
    let checked: Bool

    var body: some View {
        let c = theme.colors
        VStack(alignment: .leading, spacing: 12) {
            Text(theme.t("journey_order_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
            VStack(spacing: 8) {
                if response.isEmpty {
                    Text(theme.t("journey_order_empty")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkFaint)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                ForEach(Array(response.enumerated()), id: \.offset) { place, i in
                    let good = checked && q.order.indices.contains(place) && q.options[i] == q.options[q.order[place]]
                    let bad = checked && !good
                    Button {
                        var r = response
                        r.remove(at: place)
                        response = r
                    } label: {
                        HStack(spacing: 12) {
                            Text("\(place + 1)").textRole(theme.type.labelLarge).foregroundStyle(c.onPrimary)
                                .frame(width: 26, height: 26).background(bad ? c.danger : c.primary, in: Circle())
                            Text(q.options[i]).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 12)
                        .background(good ? c.accent.opacity(0.18) : bad ? c.danger.opacity(0.10) : c.surface, in: theme.cardShape)
                        .overlay(theme.cardShape.stroke(good ? c.accent : bad ? c.danger : c.primary.opacity(0.5), lineWidth: checked ? 2 : 1))
                        .contentShape(theme.cardShape)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(checked)
                }
            }
            .padding(12)
            .background(c.surfaceSunken, in: theme.cardShape)
            FlowLayout(spacing: 8) {
                ForEach(Array(q.options.enumerated()), id: \.offset) { i, text in
                    if !response.contains(i) {
                        Button { response = response + [i] } label: {
                            Text(text).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .background(c.surface, in: theme.cardShape)
                                .overlay(theme.cardShape.stroke(c.line, lineWidth: 1))
                                .contentShape(theme.cardShape)
                        }
                        .buttonStyle(PressableStyle())
                        .disabled(checked)
                    }
                }
            }
        }
    }
}

/**
 * Match the pairs: tap an item on the left (a question, or a chapter), then its match among the tiles below. A
 * match can be moved by choosing another; tapping a matched item again clears it.
 */
private struct PairsPuzzle: View {
    @Environment(\.agape) private var theme
    let q: GameQuestion
    @Binding var response: [Int]
    let checked: Bool
    @State private var picked = -1

    var body: some View {
        let c = theme.colors
        let links = response.count == q.options.count ? response : Array(repeating: -1, count: q.options.count)
        let active = picked >= 0 ? picked : (links.firstIndex { $0 < 0 } ?? -1)
        VStack(alignment: .leading, spacing: 12) {
            Text(theme.t("journey_pairs_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
            ForEach(Array(q.options.enumerated()), id: \.offset) { i, text in
                let matched = links[i]
                let good = checked && matched >= 0 && q.matches[matched] == q.matches[q.pairs[i]]
                let bad = checked && !good
                let selected = !checked && i == active
                Button {
                    if matched >= 0 && picked == i {
                        var next = links
                        next[i] = -1
                        response = next
                    } else {
                        picked = i
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(text).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Text(matched >= 0 ? "→  \(q.matches[matched])" : "→  …").textRole(theme.type.titleSmall)
                            .foregroundStyle(bad ? c.danger : matched >= 0 ? c.accentText : c.inkFaint)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(good ? c.accent.opacity(0.18) : bad ? c.danger.opacity(0.10) : selected ? c.primary.opacity(0.08) : c.surface,
                                in: theme.cardShape)
                    .overlay(theme.cardShape.stroke(good ? c.accent : bad ? c.danger : selected ? c.primary : c.line,
                                                    lineWidth: selected || checked ? 2 : 1))
                    .contentShape(theme.cardShape)
                }
                .buttonStyle(PressableStyle())
                .disabled(checked)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
            FlowLayout(spacing: 8) {
                ForEach(Array(q.matches.enumerated()), id: \.offset) { m, text in
                    let used = links.contains(m)
                    Button {
                        guard active >= 0 else { return }
                        var next = links.map { $0 == m ? -1 : $0 }
                        next[active] = m
                        response = next
                        picked = next.firstIndex { $0 < 0 } ?? -1
                    } label: {
                        Text(text).textRole(theme.type.bodyLarge).foregroundStyle(used ? c.inkFaint : c.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .background(used ? c.surfaceSunken : c.surface, in: theme.cardShape)
                            .overlay(theme.cardShape.stroke(used ? c.line.opacity(0.5) : c.accent, lineWidth: 1))
                            .contentShape(theme.cardShape)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(checked || active < 0)
                    .accessibilityAddTraits(used ? [.isSelected] : [])
                }
            }
        }
    }
}
