import Foundation

/// What the duplicate finder needs to know about a saved word.
public struct DuplicateCandidate: Hashable, Sendable {
    public var id: UUID
    public var german: String
    public var article: Article?
    /// Answers given so far: the copy with the most history is the one kept.
    public var answers: Int
    public var createdAt: Date

    public init(id: UUID, german: String, article: Article?, answers: Int = 0, createdAt: Date = Date()) {
        self.id = id
        self.german = german
        self.article = article
        self.answers = answers
        self.createdAt = createdAt
    }
}

/// Copies of the same word: one is kept, the others are merged into it and removed.
public struct DuplicateGroup: Hashable, Identifiable, Sendable {
    public var keep: UUID
    public var remove: [UUID]

    public var id: UUID { keep }

    /// Every copy, the kept one first.
    public var all: [UUID] { [keep] + remove }

    public init(keep: UUID, remove: [UUID]) {
        self.keep = keep
        self.remove = remove
    }
}

/// Finds words saved more than once. Case, punctuation, ä/ae and an article typed into the
/// word itself do not matter; "der See" and "die See" stay two words, while a copy saved
/// without an article joins the one that has it.
public enum DuplicateFinder {
    /// Spelling key of a word without its article: "der Tisch", "tisch" and "Tisch!" agree.
    public static func wordKey(_ german: String) -> String {
        AnswerChecker.foldGerman(AnswerChecker.normalize(strippingArticle(german)))
    }

    /// "der Tisch" → "Tisch"; a bare "die" stays as it is.
    public static func strippingArticle(_ german: String) -> String {
        let trimmed = german.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2, Article(rawValue: parts[0].lowercased()) != nil else { return trimmed }
        return parts[1].trimmingCharacters(in: .whitespaces)
    }

    /// Groups of copies of the same word, biggest vocabulary history kept.
    public static func groups(in words: [DuplicateCandidate]) -> [DuplicateGroup] {
        let bySpelling = Dictionary(grouping: words) { wordKey($0.german) }
        var result: [DuplicateGroup] = []
        for (key, copies) in bySpelling where copies.count > 1 && !key.isEmpty {
            let articles = Set(copies.compactMap(\.article))
            let clusters: [[DuplicateCandidate]]
            if articles.count <= 1 {
                clusters = [copies]
            } else {
                // Different genders are different words; a copy without article is ambiguous: left alone.
                clusters = articles.map { article in copies.filter { $0.article == article } }
            }
            for cluster in clusters where cluster.count > 1 {
                let ordered = cluster.sorted(by: isBetterKeeper)
                result.append(DuplicateGroup(keep: ordered[0].id, remove: ordered.dropFirst().map(\.id)))
            }
        }
        let order = Dictionary(words.enumerated().map { ($0.element.id, $0.offset) }, uniquingKeysWith: { first, _ in first })
        return result.sorted { (order[$0.keep] ?? 0) < (order[$1.keep] ?? 0) }
    }

    /// Saved words a new one would duplicate: same spelling and the same article, or one of
    /// the two without article. `excluding` is the word being edited.
    public static func matches(german: String, article: Article?, in words: [DuplicateCandidate],
                               excluding: UUID? = nil) -> [DuplicateCandidate] {
        let key = wordKey(german)
        guard !key.isEmpty else { return [] }
        return words.filter { word in
            word.id != excluding && wordKey(word.german) == key
                && (article == nil || word.article == nil || word.article == article)
        }
    }

    /// Translations of both copies, without repeats (case does not matter), the kept ones first.
    public static func mergedEnglish(_ kept: [String], _ other: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for item in kept + other {
            let trimmed = item.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed.lowercased()).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }

    /// More answers first, then the older copy; the id settles ties so the choice is stable.
    private static func isBetterKeeper(_ lhs: DuplicateCandidate, _ rhs: DuplicateCandidate) -> Bool {
        if lhs.answers != rhs.answers { return lhs.answers > rhs.answers }
        if lhs.article != rhs.article { return lhs.article != nil }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}

extension WordSet {
    /// The set after duplicates were merged: removed ids point to the kept word, once.
    public func remapping(_ replacements: [UUID: UUID]) -> WordSet {
        var copy = self
        var seen = Set<UUID>()
        copy.wordIDs = wordIDs.map { replacements[$0] ?? $0 }.filter { seen.insert($0).inserted }
        return copy
    }
}
