import Foundation

/// A word's answer history, as the statistics see it.
public struct WordStatsInput: Hashable, Identifiable, Sendable {
    public var id: UUID
    public var correct: Int
    public var wrong: Int
    /// Times the word was forgotten after being learned, across areas.
    public var lapses: Int
    /// Best run of right answers in a row in any area.
    public var streak: Int
    /// Longest review interval in any area: how long the memory is trusted to last.
    public var intervalDays: Double

    public init(id: UUID, correct: Int, wrong: Int, lapses: Int = 0, streak: Int = 0, intervalDays: Double = 0) {
        self.id = id
        self.correct = max(correct, 0)
        self.wrong = max(wrong, 0)
        self.lapses = max(lapses, 0)
        self.streak = max(streak, 0)
        self.intervalDays = max(intervalDays, 0)
    }

    public var answers: Int { correct + wrong }

    /// Share of right answers; nil before the first answer.
    public var accuracy: Double? { answers == 0 ? nil : Double(correct) / Double(answers) }
}

/// How well a word is known, from 0 to 1, and the level it puts the word at.
public struct WordMastery: Hashable, Sendable {
    public enum Level: String, CaseIterable, Sendable {
        case new, struggling, learning, known, mastered

        public var title: String {
            switch self {
            case .new: return "New"
            case .struggling: return "Struggling"
            case .learning: return "Learning"
            case .known: return "Known"
            case .mastered: return "Mastered"
            }
        }
    }

    public var score: Double
    public var level: Level
}

/// The whole vocabulary at a glance.
public struct VocabularyStatsSummary: Hashable, Sendable {
    public var words: Int
    public var practised: Int
    public var correct: Int
    public var wrong: Int
    public var levels: [WordMastery.Level: Int]

    public var answers: Int { correct + wrong }
    public var accuracy: Double? { answers == 0 ? nil : Double(correct) / Double(answers) }

    public func count(_ level: WordMastery.Level) -> Int { levels[level] ?? 0 }
}

/// Per-word statistics: what you know best and what you get wrong most often.
public enum WordStatistics {
    /// Words with fewer answers are not ranked yet: one lucky answer is not knowledge.
    public static let minimumAnswers = 3
    /// A review interval this long counts as a memory that lasts.
    public static let solidIntervalDays = 21.0

    /// Accuracy smoothed towards 50% (so 1/1 is not 100%), weighed with how long the
    /// memory lasts and the current run of right answers.
    public static func mastery(of word: WordStatsInput) -> WordMastery {
        guard word.answers > 0 else { return WordMastery(score: 0, level: .new) }
        let smoothed = (Double(word.correct) + 1) / (Double(word.answers) + 2)
        let memory = min(word.intervalDays / solidIntervalDays, 1)
        let run = min(Double(word.streak) / 4, 1)
        let score = min(max(0.55 * smoothed + 0.25 * memory + 0.2 * run, 0), 1)
        let level: WordMastery.Level
        if word.answers >= minimumAnswers, (word.accuracy ?? 1) < 0.5 {
            level = .struggling
        } else if score >= 0.8 {
            level = .mastered
        } else if score >= 0.6 {
            level = .known
        } else {
            level = .learning
        }
        return WordMastery(score: score, level: level)
    }

    /// Share of wrong answers, smoothed the same way: what the "most missed" list sorts by.
    public static func errorScore(of word: WordStatsInput) -> Double {
        (Double(word.wrong) + 1) / (Double(word.answers) + 2)
    }

    /// The words known best: enough answers, highest mastery first.
    public static func strongest(_ words: [WordStatsInput], limit: Int = 10) -> [WordStatsInput] {
        let ranked = words.filter { $0.answers >= minimumAnswers && $0.correct > $0.wrong }
            .map { ($0, mastery(of: $0).score) }
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                if lhs.0.correct != rhs.0.correct { return lhs.0.correct > rhs.0.correct }
                return lhs.0.id.uuidString < rhs.0.id.uuidString
            }
        return Array(ranked.prefix(max(limit, 0)).map(\.0))
    }

    /// The words missed most often: at least one mistake, highest error share first, then most mistakes.
    public static func weakest(_ words: [WordStatsInput], limit: Int = 10) -> [WordStatsInput] {
        let ranked = words.filter { $0.wrong > 0 }
            .map { ($0, errorScore(of: $0)) }
            .sorted { lhs, rhs in
                if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
                if lhs.0.wrong != rhs.0.wrong { return lhs.0.wrong > rhs.0.wrong }
                if lhs.0.lapses != rhs.0.lapses { return lhs.0.lapses > rhs.0.lapses }
                return lhs.0.id.uuidString < rhs.0.id.uuidString
            }
        return Array(ranked.prefix(max(limit, 0)).map(\.0))
    }

    public static func summary(_ words: [WordStatsInput]) -> VocabularyStatsSummary {
        var levels: [WordMastery.Level: Int] = [:]
        for word in words {
            levels[mastery(of: word).level, default: 0] += 1
        }
        return VocabularyStatsSummary(
            words: words.count,
            practised: words.filter { $0.answers > 0 }.count,
            correct: words.reduce(0) { $0 + $1.correct },
            wrong: words.reduce(0) { $0 + $1.wrong },
            levels: levels
        )
    }
}
