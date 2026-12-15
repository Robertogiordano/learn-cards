import Foundation

/// A table for quick reference: everything about a topic at a glance.
public struct GrammarReferenceTable: Codable, Hashable, Identifiable, Sendable {
    public var title: String
    public var table: GrammarTable
    /// One line under the table, e.g. the rule that ties it together.
    public var note: String

    public var id: String { title + "|" + (table.headers.first ?? "") + "|\(table.rows.count)" }

    public init(title: String, table: GrammarTable, note: String = "") {
        self.title = title
        self.table = table
        self.note = note
    }
}

extension GrammarLesson {
    /// The tables of the lesson's cards, titled after their card.
    public var tables: [GrammarReferenceTable] {
        cards.filter { !$0.table.isEmpty }.map { card in
            GrammarReferenceTable(title: card.title.isEmpty ? title : card.title, table: card.table, note: card.tip)
        }
    }
}

// MARK: - Ready-made exercises and reference tables

/// Exercises and reference tables written in advance for the A1 course and shipped with the app:
/// they work offline and need no model, with common words instead of the learner's own.
public enum GrammarPracticeLibrary {
    /// Chapters of the course that have a bundled file each (`practice-a1-<n>.json`).
    static let chapters = 1...9

    /// Ready-made exercises by topic title.
    public static let a1: [String: [GrammarTask]] = loadExercises()

    /// Quick-reference tables by topic title (`reference-a1.json`).
    public static let a1References: [String: [GrammarReferenceTable]] = loadReferences()

    public static func exercises(for topic: GrammarTopic) -> [GrammarTask] { a1[topic.title] ?? [] }

    public static func references(for topic: GrammarTopic) -> [GrammarReferenceTable] {
        a1References[topic.title] ?? []
    }

    /// Every table for a topic: the reference ones first, then the lesson's own.
    public static func allTables(for topic: GrammarTopic, lesson: GrammarLesson?) -> [GrammarReferenceTable] {
        var seen = Set<String>()
        let all = references(for: topic) + (lesson?.tables ?? [])
        return all.filter { seen.insert(GrammarChecker.key($0.title) + "\($0.table.rows)").inserted }
    }

    public static let roundSize = 10

    /// A round of ready-made exercises: first those like the recent mistakes, then ones not in the
    /// previous round, then the rest, each group shuffled. Every round gets fresh ids.
    public static func round<R: RandomNumberGenerator>(from pool: [GrammarTask], previous: [GrammarTask] = [],
                                                       mistakes: [GrammarMistake] = [], size: Int = roundSize,
                                                       using rng: inout R) -> [GrammarTask] {
        let missed = Set(mistakes.suffix(8).map { GrammarChecker.key($0.prompt) })
        let seen = Set(previous.map { GrammarChecker.key($0.prompt) })
        let key = { (task: GrammarTask) in GrammarChecker.key(task.prompt) + "|" + GrammarChecker.key(task.answers.first ?? "") }
        var used = Set<String>()
        var picked: [GrammarTask] = []
        let groups: [[GrammarTask]] = [
            pool.filter { missed.contains(GrammarChecker.key($0.prompt)) }.shuffled(using: &rng),
            pool.filter { !seen.contains(GrammarChecker.key($0.prompt)) }.shuffled(using: &rng),
            pool.shuffled(using: &rng),
        ]
        for group in groups {
            for task in group where picked.count < size && used.insert(key(task)).inserted {
                picked.append(task)
            }
        }
        return picked.map { task in
            var copy = task
            copy.id = UUID()
            return copy
        }
    }

    static func loadExercises(bundle: Bundle? = nil) -> [String: [GrammarTask]] {
        let bundle = bundle ?? .module
        var result: [String: [GrammarTask]] = [:]
        for chapter in chapters {
            guard let url = bundle.url(forResource: "practice-a1-\(chapter)", withExtension: "json"),
                  let data = try? Data(contentsOf: url),
                  let file = try? GrammarParser.parseBundledExercises(data, course: .a1) else { continue }
            result.merge(file) { first, second in first + second }
        }
        return result
    }

    static func loadReferences(bundle: Bundle? = nil) -> [String: [GrammarReferenceTable]] {
        let bundle = bundle ?? .module
        guard let url = bundle.url(forResource: "reference-a1", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let file = try? GrammarParser.parseBundledReferences(data, course: .a1) else { return [:] }
        return file
    }
}

extension GrammarParser {
    /// `{"topics": [{"topic": "<course topic title>", "exercises": [...]}]}`; unplayable items are dropped,
    /// an unknown topic is an error.
    public static func parseBundledExercises(_ data: Data, course: GrammarCourse) throws -> [String: [GrammarTask]] {
        struct Entry: Decodable {
            var topic: String
            var exercises: [RawPracticeTask]
        }
        struct File: Decodable { var topics: [Entry] }
        guard let file = try? JSONDecoder().decode(File.self, from: data) else { throw ExtractionParser.ParseError.invalidJSON }
        var result: [String: [GrammarTask]] = [:]
        for entry in file.topics {
            guard let topic = course.topics.first(where: { $0.title == entry.topic }) else {
                throw ExtractionParser.ParseError.invalidJSON
            }
            result[topic.title, default: []] += entry.exercises.compactMap(\.task)
        }
        return result
    }

    /// `{"topics": [{"topic": "<course topic title>", "tables": [{"title", "headers", "rows", "note"}]}]}`.
    public static func parseBundledReferences(_ data: Data, course: GrammarCourse) throws -> [String: [GrammarReferenceTable]] {
        struct RawTable: Decodable {
            var title: String
            var headers: [String]?
            var rows: [[String]]
            var note: String?
        }
        struct Entry: Decodable {
            var topic: String
            var tables: [RawTable]
        }
        struct File: Decodable { var topics: [Entry] }
        guard let file = try? JSONDecoder().decode(File.self, from: data) else { throw ExtractionParser.ParseError.invalidJSON }
        var result: [String: [GrammarReferenceTable]] = [:]
        for entry in file.topics {
            guard let topic = course.topics.first(where: { $0.title == entry.topic }) else {
                throw ExtractionParser.ParseError.invalidJSON
            }
            result[topic.title, default: []] += entry.tables.compactMap { raw in
                let width = max(raw.headers?.count ?? 0, raw.rows.map(\.count).max() ?? 0)
                guard width > 0, !raw.rows.isEmpty else { return nil }
                let fit = { (row: [String]) in Array((row + Array(repeating: "", count: width)).prefix(width)) }
                let headers = raw.headers.map(fit) ?? []
                return GrammarReferenceTable(title: raw.title, table: GrammarTable(headers: headers, rows: raw.rows.map(fit)),
                                             note: raw.note ?? "")
            }
        }
        return result
    }
}

/// An exercise as written in the bundled files.
struct RawPracticeTask: Decodable {
    var kind: String
    var prompt: String
    var english: String?
    var options: [String]?
    var answers: [String]?
    var pairs: [GrammarPair]?
    var explanation: String?

    var task: GrammarTask? {
        guard let kind = GrammarTaskKind(rawValue: kind) else { return nil }
        let task = GrammarTask(kind: kind, prompt: prompt, english: english ?? "", options: options ?? [],
                               answers: answers ?? [], pairs: pairs ?? [], explanation: explanation ?? "")
        return task.isPlayable ? task : nil
    }
}
