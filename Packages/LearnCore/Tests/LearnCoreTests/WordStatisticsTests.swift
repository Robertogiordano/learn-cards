import XCTest
@testable import LearnCore

final class WordStatisticsTests: XCTestCase {
    private func stats(_ correct: Int, _ wrong: Int, lapses: Int = 0, streak: Int = 0,
                       interval: Double = 0) -> WordStatsInput {
        WordStatsInput(id: UUID(), correct: correct, wrong: wrong, lapses: lapses, streak: streak, intervalDays: interval)
    }

    func testLevels() {
        XCTAssertEqual(WordStatistics.mastery(of: stats(0, 0)).level, .new)
        XCTAssertEqual(WordStatistics.mastery(of: stats(1, 3)).level, .struggling)
        XCTAssertEqual(WordStatistics.mastery(of: stats(1, 0, streak: 1)).level, .learning)
        XCTAssertEqual(WordStatistics.mastery(of: stats(12, 1, streak: 6, interval: 30)).level, .mastered)
        // One lucky answer is not 100%.
        XCTAssertLessThan(WordStatistics.mastery(of: stats(1, 0)).score, 0.6)
    }

    func testStrongestNeedsEnoughAnswers() {
        let solid = stats(10, 1, streak: 5, interval: 25)
        let lucky = stats(2, 0, streak: 2)
        let weak = stats(2, 4)
        let ranked = WordStatistics.strongest([lucky, weak, solid])
        XCTAssertEqual(ranked.map(\.id), [solid.id])
    }

    func testWeakestSortsByErrorShareThenCount() {
        let often = stats(2, 6)
        let once = stats(9, 1)
        let never = stats(5, 0)
        let half = stats(3, 3, lapses: 2)
        let ranked = WordStatistics.weakest([once, never, half, often])
        XCTAssertEqual(ranked.map(\.id), [often.id, half.id, once.id])
        XCTAssertEqual(WordStatistics.weakest([once, often], limit: 1).map(\.id), [often.id])
    }

    func testSummary() {
        let summary = WordStatistics.summary([stats(0, 0), stats(3, 1), stats(1, 4)])
        XCTAssertEqual(summary.words, 3)
        XCTAssertEqual(summary.practised, 2)
        XCTAssertEqual(summary.answers, 9)
        XCTAssertEqual(summary.accuracy ?? 0, 4.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual(summary.count(.new), 1)
        XCTAssertEqual(summary.count(.struggling), 1)
    }
}

final class AssistantPromptTests: XCTestCase {
    func testScreenGoesIntoThePrompt() {
        let screen = AssistantScreen(title: "Exercise", details: "Question: table → ?", suggestions: ["Give me a hint"])
        let prompt = AssistantPrompt.system(screen: screen)
        XCTAssertTrue(prompt.contains("this screen: Exercise"))
        XCTAssertTrue(prompt.contains("Question: table → ?"))
        XCTAssertEqual(AssistantPrompt.suggestions(for: screen).first, "Give me a hint")
    }

    func testLongDetailsAreCut() {
        let screen = AssistantScreen(title: "Vocabulary", details: String(repeating: "x", count: 10_000))
        XCTAssertLessThan(AssistantPrompt.system(screen: screen).count, 5_000)
        XCTAssertEqual(AssistantPrompt.suggestions(for: AssistantScreen.app).count, 2)
    }
}
