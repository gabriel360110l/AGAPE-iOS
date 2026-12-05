import Foundation

/** The steps of a level: read first, the questions, practising missed ones, out of hearts, and the result. */
enum LevelPhase: String, Codable {
    case intro, play, practice, out, result
}

/**
 * Where a level stands, as one value: which step, which question, what the player has chosen, and what went wrong.
 * It only says what comes next; saving, hearts and haptics stay with the screen. Kept pure so the order of a level is
 * tested without a screen (see LevelFlowTests). (LevelFlow.kt)
 */
struct LevelFlow: Equatable, Codable {
    var phase: LevelPhase
    var index = 0
    var response: [Int] = []
    var checked = false
    var mistakes = 0
    var wrongIds: [String] = []
    var practiceIds: [String] = []
    var practiceIndex = 0

    /** Whether the player is practising missed questions now; `practiceFound` is how many of them can still be shown. */
    func inPractice(_ practiceFound: Int) -> Bool { phase == .practice && practiceFound > 0 }

    /** A choice, ignored once the answer is checked. */
    func respond(_ next: [Int]) -> LevelFlow {
        if checked { return self }
        var f = self
        f.response = next
        return f
    }

    /**
     * The answer checked. A wrong answer in the level itself (not in the review, not while practising) is a mistake
     * and is kept for the review box; the screen takes the heart.
     */
    func check(_ questionId: String, right: Bool, review: Bool, practising: Bool) -> LevelFlow {
        let counts = !review && !practising && !right
        var f = self
        f.checked = true
        if counts {
            f.mistakes += 1
            f.wrongIds.append(questionId)
        }
        return f
    }

    /**
     * On to the next question. While practising, a question missed again comes round once more, and when all are
     * answered the level goes on (or rests while hearts are out). In the level, the last question leads to the
     * result; otherwise the next question, or the rest page when the hearts ran out. `heartsNow` is read after the
     * answer was counted.
     */
    func next(_ questionId: String, wasRight: Bool, practising: Bool, total: Int, review: Bool, heartsNow: Int) -> LevelFlow {
        var f = self
        f.response = []
        f.checked = false
        if practising {
            let ids = wasRight ? practiceIds : practiceIds + [questionId]
            f.practiceIds = ids
            if practiceIndex + 1 < ids.count {
                f.practiceIndex = practiceIndex + 1
            } else {
                f.phase = !review && heartsNow <= 0 ? .out : .play
            }
            return f
        }
        if index + 1 >= total {
            f.phase = .result
            return f
        }
        f.index = index + 1
        if !review && heartsNow <= 0 { f.phase = .out }
        return f
    }

    /** From the rest page: practise the questions missed so far. */
    func practise() -> LevelFlow {
        var f = self
        var seen = Set<String>()
        f.practiceIds = wrongIds.filter { seen.insert($0).inserted }
        f.practiceIndex = 0
        f.phase = .practice
        return f
    }

    /** From the rest page or the read-first page: to the questions. */
    func play() -> LevelFlow {
        var f = self
        f.phase = .play
        return f
    }

    /** How a level opens: the review straight at its questions; without hearts at the rest page; a chapter with "read first". */
    static func start(review: Bool, hearts: Int, milestone: Bool, chapter: Int) -> LevelFlow {
        if review { return LevelFlow(phase: .play) }
        if hearts <= 0 { return LevelFlow(phase: .out) }
        if !milestone && chapter > 0 { return LevelFlow(phase: .intro) }
        return LevelFlow(phase: .play)
    }
}
