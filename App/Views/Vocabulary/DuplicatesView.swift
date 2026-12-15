import LearnCore
import SwiftData
import SwiftUI

/// Words saved more than once, each group with the copy that is kept on top.
/// Merging keeps that copy's schedule, joins the translations, adds up the answers
/// and points word sets to it; the other copies are deleted.
struct DuplicatesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Word.createdAt) private var words: [Word]
    @State private var confirmsMergeAll = false
    @State private var mergedCount = 0

    var body: some View {
        let groups = words.duplicateGroups
        let byID = Dictionary(words.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return NavigationStack {
            List {
                if mergedCount > 0 {
                    Label(mergedCount == 1 ? "1 copy merged." : "\(mergedCount) copies merged.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                ForEach(groups) { group in
                    Section {
                        ForEach(Array(group.all.enumerated()), id: \.element) { index, id in
                            if let word = byID[id] {
                                copyRow(word, isKept: index == 0)
                            }
                        }
                        Button("Merge into the first", systemImage: "arrow.triangle.merge") {
                            merge([group])
                        }
                    } header: {
                        Text(byID[group.keep]?.entry.withArticle ?? "")
                    }
                }
            }
            .overlay {
                if groups.isEmpty {
                    ContentUnavailableView("No duplicates", systemImage: "checkmark.seal",
                                           description: Text("Every word is saved once."))
                }
            }
            .navigationTitle("Duplicates")
            .navigationBarTitleDisplayMode(.inline)
            .assistantContext("Duplicate words", details: groups.compactMap { byID[$0.keep] }.assistantSummary(limit: 30),
                              suggestions: ["Which copy should I keep?"])
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Merge all") { confirmsMergeAll = true }
                        .disabled(groups.isEmpty)
                }
            }
            .confirmationDialog("Merge all duplicates?", isPresented: $confirmsMergeAll, titleVisibility: .visible) {
                Button("Merge \(groups.reduce(0) { $0 + $1.remove.count }) copies") { merge(groups) }
            } message: {
                Text("For each word the copy with the most answers is kept; translations are joined and answers added up.")
            }
        }
    }

    private func copyRow(_ word: Word, isKept: Bool) -> some View {
        HStack(spacing: 12) {
            Text(word.emoji).font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text(word.entry.fullGerman).font(.headline)
                Text(word.english.joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(word.category) · \(word.timesCorrect) ✓ \(word.timesWrong) ✗ · added \(word.createdAt.formatted(date: .abbreviated, time: .omitted))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(isKept ? "Keep" : "Merge")
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((isKept ? Color.green : Color.orange).opacity(0.15), in: Capsule())
        }
    }

    private func merge(_ groups: [DuplicateGroup]) {
        withAnimation {
            mergedCount += WordCleanup.merge(groups, words: words, context: context)
        }
    }
}
