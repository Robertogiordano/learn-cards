import XCTest
@testable import LearnCore

final class GrammarPracticeTests: XCTestCase {
    func testEveryCourseTopicHasReadyMadeExercisesAndTables() {
        for topic in GrammarCourse.a1.topics {
            let exercises = GrammarPracticeLibrary.exercises(for: topic)
            // Unplayable items are dropped while loading: all 12 written must survive.
            XCTAssertEqual(exercises.count, 12, topic.title)
            XCTAssertTrue(exercises.allSatisfy(\.isPlayable), topic.title)
            XCTAssertFalse(GrammarPracticeLibrary.references(for: topic).isEmpty, topic.title)
            XCTAssertTrue(GrammarPracticeLibrary.references(for: topic).allSatisfy { !$0.table.isEmpty }, topic.title)
        }
    }

    func testChoiceAnswersAreAmongTheOptions() {
        for topic in GrammarCourse.a1.topics {
            for task in GrammarPracticeLibrary.exercises(for: topic) where task.kind == .choice {
                XCTAssertNotNil(task.correctIndex, task.prompt)
            }
        }
    }

    func testRoundPrefersMistakesThenUnseen() {
        let pool = (1...20).map { GrammarTask(kind: .gap, prompt: "Satz \($0) ___", answers: ["x"]) }
        var rng = SystemRandomNumberGenerator()
        let previous = Array(pool.prefix(10))
        let mistakes = [GrammarMistake(prompt: "Satz 3 ___", given: "y", expected: "x")]
        let round = GrammarPracticeLibrary.round(from: pool, previous: previous, mistakes: mistakes, size: 10, using: &rng)
        XCTAssertEqual(round.count, 10)
        XCTAssertEqual(round.first?.prompt, "Satz 3 ___")
        XCTAssertEqual(Set(round.map(\.prompt)).count, 10)
        // Apart from the mistake, everything comes from the part not seen last time.
        let unseen = Set(pool.suffix(10).map(\.prompt))
        XCTAssertEqual(round.dropFirst().filter { unseen.contains($0.prompt) }.count, 9)
        // Fresh ids each round.
        XCTAssertTrue(Set(round.map(\.id)).isDisjoint(with: Set(pool.map(\.id))))
        XCTAssertEqual(GrammarPracticeLibrary.round(from: Array(pool.prefix(4)), size: 10, using: &rng).count, 4)
    }

    func testAllTablesPutReferencesFirstWithoutRepeats() {
        let topic = GrammarCourse.a1.topics[0]
        let table = GrammarTable(headers: ["a"], rows: [["b"]])
        let lesson = GrammarLesson(title: "T", emoji: "", level: "A1", summary: "",
                                   cards: [GrammarCard(title: "Card", body: "x", table: table),
                                           GrammarCard(title: "No table", body: "y")],
                                   games: [])
        let all = GrammarPracticeLibrary.allTables(for: topic, lesson: lesson)
        XCTAssertEqual(all.last?.title, "Card")
        XCTAssertEqual(all.count, GrammarPracticeLibrary.references(for: topic).count + 1)
        XCTAssertEqual(lesson.tables.count, 1)
    }

    func testUnknownTopicIsAnError() {
        let data = Data(#"{"topics":[{"topic":"Nope","exercises":[]}]}"#.utf8)
        XCTAssertThrowsError(try GrammarParser.parseBundledExercises(data, course: .a1))
    }
}
