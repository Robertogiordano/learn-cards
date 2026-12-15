import Foundation
import LearnCore
import SwiftData

/// Deleting words and merging the ones saved more than once.
@MainActor
enum WordCleanup {
    static func delete(_ targets: [Word], context: ModelContext) {
        for word in targets {
            context.delete(word)
        }
        try? context.save()
    }

    /// Merges each group into its kept word and deletes the copies; word sets follow.
    /// Returns how many copies were removed.
    @discardableResult
    static func merge(_ groups: [DuplicateGroup], words: [Word], context: ModelContext) -> Int {
        let byID = Dictionary(words.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var replacements: [UUID: UUID] = [:]
        for group in groups {
            guard let keeper = byID[group.keep] else { continue }
            for id in group.remove {
                guard let copy = byID[id] else { continue }
                keeper.absorb(copy)
                replacements[id] = keeper.id
                context.delete(copy)
            }
        }
        try? context.save()
        WordSetStore.shared.remapWords(replacements)
        return replacements.count
    }
}
