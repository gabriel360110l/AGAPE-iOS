import SwiftUI

/**
 * A level of the Bible Journey (one chapter or a milestone), or the review of earlier mistakes when `review` is set.
 * A wrong answer costs a heart (never in the review or the practice); without hearts the player can buy one with
 * talents, or wait for the next. Reading the chapter and practising the questions just missed stay, but give no hearts.
 *
 * A chapter level opens with a short "read first" step; a level still locked on the Journey (opened from the reader's
 * "Play as a level", say) is not played but points to the player's current stop. The order of a level is `LevelFlow`;
 * its pages are in LevelPages, LevelQuestion, LevelPuzzles and LevelResult. (LevelScreen.kt)
 */
struct LevelView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss

    let levelId: String
    let review: Bool

    @State private var questions: [GameQuestion]?
    @State private var flow = LevelFlow(phase: .intro)
    @State private var started = false
    @State private var oldStars = 0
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

    /** The chapter's story (see `Scenes`), shown before the questions and, in its new colours, at the end. */
    private var scene: JourneyScene? { chapter > 0 ? Scenes.of(model.game.scenes, book, chapter) : nil }

    /** Whether the player can lose answers by leaving now: a level under way. */
    private var underWay: Bool { started && (flow.phase == .play || flow.phase == .practice || flow.phase == .out) }

    var body: some View {
        let ink = theme.gameInk
        // The lock holds wherever the level is opened from: the path, the reader, or a link.
        let locked = !review && !started && !GamePath.isOpen(worlds, levelId, model.game.state.stars)
        Group {
            if locked {
                let stop = GamePath.currentStop(worlds, model.game.state.stars)
                LockedLevel(chapterTitle: title, stopTitle: stop.map { journey.title($0, theme.language) },
                            goCurrent: { if let stop { nav.replaceTop(with: .journeyLevel(id: stop.id)) } },
                            leave: { dismiss() })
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
        .background(ink.ground.ignoresSafeArea())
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
        flow = LevelFlow.start(review: review, hearts: game.heartsNow(), milestone: milestone, chapter: chapter)
        started = flow.phase != .intro
        questions = built
    }

    // MARK: The level

    @ViewBuilder
    private func playing(_ all: [GameQuestion]) -> some View {
        let practice = flow.practiceIds.compactMap { id in all.first { $0.id == id } }
        let phase = flow.phase
        VStack(spacing: 0) {
            if phase != .result && phase != .intro {
                JourneyClock { hud in
                    HStack(spacing: 12) {
                        ProgressLine(value: phase == .practice ? Double(flow.practiceIndex) / Double(max(practice.count, 1))
                                     : Double(flow.index) / Double(all.count))
                        if !review { HeartsRow(hearts: hud.hearts) }
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
            }
            // The chapter stays one tap away while the questions are asked.
            if (phase == .play || phase == .practice) && !review && !milestone && chapter > 0 {
                Button { nav.open(.reader(book: book, chapter: chapter)) } label: {
                    Label(theme.t("journey_read_chapter", title), systemImage: "book")
                        .gameText(GameType.body.weight(600)).foregroundStyle(theme.gameInk.rubric)
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20).padding(.bottom, 4)
            }
            switch phase {
            case .intro:
                ReadFirst(chapterTitle: title, readIt: model.progress.isRead(book, chapter),
                          read: { nav.open(.reader(book: book, chapter: chapter)) },
                          start: { withAnimation(.snappy) { flow = flow.play(); started = true } },
                          scene: scene, sceneTone: scene.map { Scenes.tone($0, model.game.state.stars) } ?? .sepia,
                          sceneVerse: scene.map { s in model.content.passageLabel(Passage(s.verse.book, s.verse.chapter, s.verse.verse), theme.language) })
            case .play, .practice:
                let inPractice = flow.inPractice(practice.count)
                let q = inPractice ? practice[min(flow.practiceIndex, practice.count - 1)] : all[min(flow.index, all.count - 1)]
                let count = inPractice ? practice.count : all.count
                let at = inPractice ? flow.practiceIndex : flow.index
                let kicker = inPractice ? theme.t("journey_practice_kicker", at + 1, count)
                    : theme.t("journey_question_of", milestone ? theme.t("journey_milestone") : theme.t(q.kind.labelKey), at + 1, count)
                QuestionView(q: q, kicker: kicker,
                             response: Binding(get: { flow.response }, set: { flow = flow.respond($0) }),
                             checked: flow.checked, isLast: at + 1 >= count,
                             onCheck: { check(q, inPractice: inPractice) },
                             onNext: { next(q, all, inPractice: inPractice) })
                    .id(q.id + (inPractice ? "#practice" : ""))
            case .out:
                JourneyClock { hud in
                    OutOfHearts(hud: hud, chapterTitle: title, canRead: !review && chapter > 0, missed: flow.wrongIds.count,
                                read: { nav.open(.reader(book: book, chapter: chapter)) },
                                practise: { withAnimation(.snappy) { flow = flow.practise() } },
                                goOn: { withAnimation(.snappy) { flow = flow.play() } },
                                leave: leave)
                }
            case .result:
                result(all)
            }
        }
    }

    private func check(_ q: GameQuestion, inPractice: Bool) {
        guard q.isComplete(flow.response) else { return }
        let right = q.isRight(flow.response)
        withAnimation(.snappy) { flow = flow.check(q.id, right: right, review: review, practising: inPractice) }
        if !right { misses += 1 }
        if review {
            model.game.reviewAnswer(q.id, right: right)
        } else if !inPractice && !right {
            model.game.loseHeart()
        }
    }

    private func next(_ q: GameQuestion, _ all: [GameQuestion], inPractice: Bool) {
        let wasRight = q.isRight(flow.response)
        // Practice gives no hearts; it is for learning, and the answers were just shown.
        let after = flow.next(q.id, wasRight: wasRight, practising: inPractice, total: all.count, review: review,
                              heartsNow: model.game.heartsNow())
        withAnimation(.snappy) { flow = after }
        if after.phase == .result && !inPractice { complete(all) }
    }

    private func complete(_ all: [GameQuestion]) {
        if review {
            model.game.finishReview()
            return
        }
        let mistakes = flow.mistakes
        model.game.finishLevel(levelId, mistakes: mistakes, wrongIds: flow.wrongIds)
        // The chapter quiz is the same chapter: its result is kept in step, so nothing has to be done twice.
        if let r = ChapterQuizSync.of(levelId, mistakes: mistakes, total: all.count, stars: Stars.of(levelId, mistakes)) {
            model.progress.syncChapterQuiz(r, title: title)
        }
        summary = journey.summary(levelId, theme.language)
        // With the day's goal reached, today's Journey invitation is taken back.
        Reminders.scheduleInvitations(settings: model.settings, content: model.content)
    }

    private func leave() {
        if !review && flow.phase != .result && !flow.wrongIds.isEmpty { model.game.keepMistakes(flow.wrongIds) }
        dismiss()
    }

    @ViewBuilder
    private func result(_ all: [GameQuestion]) -> some View {
        let mistakes = flow.mistakes
        let stars = Stars.of(levelId, mistakes)
        let next = review ? nil : model.game.next(levelId, worlds: worlds)
        let shownScene = review ? nil : scene
        JourneyClock { hud in
            ResultView(review: review, milestone: milestone && oldStars == 0, summary: summary, stars: stars,
                       talents: review ? 0 : Talents.earned(oldStars, stars), lampDays: hud.lamp.days,
                       right: all.count - mistakes, total: all.count, chapterTitle: title, canRead: !review && chapter > 0,
                       nextTitle: next.map { journey.title($0, theme.language) },
                       read: { nav.open(.reader(book: book, chapter: chapter)) },
                       playNext: { if let next { nav.replaceTop(with: .journeyLevel(id: next.id)) } },
                       done: { dismiss() },
                       scene: shownScene, sceneTone: shownScene.map { Scenes.tone($0, model.game.state.stars) } ?? .colour)
        }
    }

    // MARK: Other states

    private var empty: some View {
        let ink = theme.gameInk
        return VStack(alignment: .leading, spacing: 20) {
            Text(theme.t(review ? "journey_review_empty" : "quiz_none")).gameText(GameType.title).foregroundStyle(ink.ink)
            GameButton(theme.t("journey_back_to_path")) { dismiss() }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
