import LearnCore
import SwiftData
import SwiftUI

/// Settings → Statistics: the words you know best and the ones you get wrong most often.
struct StatsDashboardView: View {
    @Environment(\.modelContext) private var context
    @Query private var words: [Word]
    @State private var limit = 10
    @State private var editing: Word?

    var body: some View {
        let inputs = words.map(\.statsInput)
        let summary = WordStatistics.summary(inputs)
        let byID = Dictionary(words.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let strongest = WordStatistics.strongest(inputs, limit: limit).compactMap { byID[$0.id] }
        let weakest = WordStatistics.weakest(inputs, limit: limit).compactMap { byID[$0.id] }

        return List {
            Section {
                summaryTiles(summary)
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
            }
            Section {
                ForEach(WordMastery.Level.allCases.reversed(), id: \.self) { level in
                    LevelRow(level: level, count: summary.count(level), total: max(summary.words, 1))
                }
            } header: {
                Text("Words by level")
            } footer: {
                Text("Mastery weighs your right answers, how long the memory lasts between reviews and your current run of right answers. Struggling: wrong more than half the time, after at least \(WordStatistics.minimumAnswers) answers.")
            }
            Section {
                if weakest.isEmpty {
                    Text("No mistakes yet.").foregroundStyle(.secondary)
                }
                ForEach(weakest) { word in
                    Button { editing = word } label: { StatsWordRow(word: word, emphasis: .mistakes) }
                        .buttonStyle(.plain)
                }
            } header: {
                Label("Most missed", systemImage: "xmark.circle")
            } footer: {
                Text("Sorted by share of wrong answers, then by number of mistakes.")
            }
            Section {
                if strongest.isEmpty {
                    Text("Answer each word at least \(WordStatistics.minimumAnswers) times to rank it here.")
                        .foregroundStyle(.secondary)
                }
                ForEach(strongest) { word in
                    Button { editing = word } label: { StatsWordRow(word: word, emphasis: .mastery) }
                        .buttonStyle(.plain)
                }
            } header: {
                Label("Known best", systemImage: "checkmark.seal")
            }
        }
        .navigationTitle("Statistics")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Words per list", selection: $limit) {
                        ForEach([10, 25, 50], id: \.self) { Text("Top \($0)").tag($0) }
                    }
                } label: {
                    Label("Words per list", systemImage: "list.number")
                }
            }
        }
        .overlay {
            if words.isEmpty {
                ContentUnavailableView("No words yet", systemImage: "chart.bar",
                                       description: Text("Statistics appear once you study some words."))
            }
        }
        .sheet(item: $editing) { word in
            WordEditView(title: "Edit", entry: word.entry, themes: words.categories,
                         onDelete: { WordCleanup.delete([word], context: context) }) { updated in
                word.update(from: updated)
                try? context.save()
            }
        }
        .assistantContext(assistantScreen(summary: summary, weakest: weakest, strongest: strongest))
    }

    private func summaryTiles(_ summary: VocabularyStatsSummary) -> some View {
        HStack(spacing: 10) {
            StatTile(value: "\(summary.words)", label: "Words")
            StatTile(value: "\(summary.practised)", label: "Practised")
            StatTile(value: summary.accuracy.map { $0.formatted(.percent.precision(.fractionLength(0))) } ?? "–",
                     label: "Right answers")
            StatTile(value: "\(summary.answers)", label: "Answers")
        }
    }

    private func assistantScreen(summary: VocabularyStatsSummary, weakest: [Word], strongest: [Word]) -> AssistantScreen {
        func line(_ word: Word) -> String {
            "\(word.entry.withArticle) (\(word.english.joined(separator: ", "))): \(word.timesCorrect) right, \(word.timesWrong) wrong"
        }
        var details = "\(summary.words) words, \(summary.practised) practised, \(summary.correct) right and \(summary.wrong) wrong answers."
        if !weakest.isEmpty { details += "\nMost missed:\n" + weakest.prefix(10).map(line).joined(separator: "\n") }
        if !strongest.isEmpty { details += "\nKnown best:\n" + strongest.prefix(5).map(line).joined(separator: "\n") }
        return AssistantScreen(title: "Statistics dashboard", details: details,
                               suggestions: ["How can I remember my most missed words?", "Make up sentences with my most missed words"])
    }
}

private struct StatTile: View {
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

/// A level with its count and a thin bar of its share of the vocabulary.
private struct LevelRow: View {
    let level: WordMastery.Level
    let count: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(level.title)
                Spacer()
                Text("\(count)").monospacedDigit().foregroundStyle(.secondary)
            }
            ProgressView(value: Double(count), total: Double(total))
                .tint(.accentColor)
        }
        .accessibilityElement(children: .combine)
    }
}

/// A word in the dashboard lists, with the number that put it there.
struct StatsWordRow: View {
    enum Emphasis { case mistakes, mastery }

    let word: Word
    let emphasis: Emphasis

    var body: some View {
        HStack(spacing: 12) {
            Text(word.emoji).font(.title2)
            VStack(alignment: .leading, spacing: 2) {
                Text(word.entry.withArticle).font(.headline)
                Text(word.english.joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                switch emphasis {
                case .mistakes:
                    Text("\(word.timesWrong) wrong").font(.subheadline.monospacedDigit())
                case .mastery:
                    Text(word.mastery.score.formatted(.percent.precision(.fractionLength(0))))
                        .font(.subheadline.monospacedDigit())
                }
                Text("\(word.timesCorrect) ✓ · \(word.timesWrong) ✗")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}

/// A saved word's statistics, in its edit form.
struct WordStatsSection: View {
    let word: Word

    var body: some View {
        let stats = word.statsInput
        let mastery = word.mastery
        Section {
            LabeledContent("Level", value: mastery.level.title)
            if stats.answers > 0 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Mastery")
                        Spacer()
                        Text(mastery.score.formatted(.percent.precision(.fractionLength(0))))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    ProgressView(value: mastery.score)
                }
                LabeledContent("Right answers", value: "\(stats.correct)")
                LabeledContent("Wrong answers", value: "\(stats.wrong)")
                if let accuracy = stats.accuracy {
                    LabeledContent("Accuracy", value: accuracy.formatted(.percent.precision(.fractionLength(0))))
                }
                LabeledContent("Forgotten after learning", value: "\(stats.lapses)")
            }
            ForEach(StudyArea.allCases.filter { word.isApplicable(to: $0) }, id: \.self) { area in
                let srs = word.srs(for: area)
                LabeledContent(area.title) {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("\(word.streak(for: area)) in a row").monospacedDigit()
                        Text(srs.lastReviewed == nil ? "Not studied yet" : "Next review \(srs.dueDate.formatted(.relative(presentation: .named)))")
                            .font(.caption)
                    }
                }
            }
            LabeledContent("Added", value: word.createdAt.formatted(date: .abbreviated, time: .omitted))
        } header: {
            Text("Statistics")
        }
    }
}
