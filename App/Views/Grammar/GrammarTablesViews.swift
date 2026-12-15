import LearnCore
import SwiftUI

/// Every table of one topic on a single screen: the reference tables, then the lesson's own.
struct GrammarTopicTablesView: View {
    let topic: GrammarTopic
    let lesson: GrammarLesson?

    var body: some View {
        let tables = GrammarPracticeLibrary.allTables(for: topic, lesson: lesson)
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ForEach(tables) { table in
                    ReferenceTableBlock(table: table)
                }
            }
            .padding()
        }
        .overlay {
            if tables.isEmpty {
                ContentUnavailableView("No tables", systemImage: "tablecells",
                                       description: Text("This topic has no tables: see the lesson and the cheat sheet."))
            }
        }
        .navigationTitle(lesson?.title ?? topic.title)
        .navigationBarTitleDisplayMode(.inline)
        .assistantContext("Grammar tables: \(topic.title)",
                          details: tables.map { $0.title + ": " + $0.table.rows.map { $0.joined(separator: " | ") }.joined(separator: "; ") }
                              .joined(separator: "\n"),
                          suggestions: ["Quiz me on these tables", "Which part do learners mix up most?"])
    }
}

/// The tables of the whole A1 course, chapter by chapter, for a quick look at everything.
struct GrammarCourseTablesView: View {
    let course: GrammarCourse
    /// Lessons written for topics that have a pill (also the course's, bundled).
    let lessons: [String: GrammarLesson]

    @State private var search = ""

    var body: some View {
        List {
            ForEach(course.chapters) { chapter in
                let topics = chapter.topics.filter(matches)
                if !topics.isEmpty {
                    Section("Chapter \(chapter.number) · \(chapter.title)") {
                        ForEach(topics) { topic in
                            NavigationLink {
                                GrammarTopicTablesView(topic: topic, lesson: lesson(for: topic))
                            } label: {
                                HStack(spacing: 12) {
                                    Text(topic.emoji).font(.title2)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(shortTitle(topic)).font(.headline)
                                        Text(GrammarPracticeLibrary.allTables(for: topic, lesson: lesson(for: topic))
                                            .map(\.title).joined(separator: " · "))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Search tables (e.g. dativ, mich, zum)")
        .navigationTitle("All tables")
        .navigationBarTitleDisplayMode(.inline)
        .assistantContext("Grammar tables of the A1 course",
                          suggestions: ["Which tables should I learn first?", "Explain the cases with these tables"])
    }

    private func lesson(for topic: GrammarTopic) -> GrammarLesson? {
        lessons[topic.title.lowercased()] ?? GrammarLibrary.lesson(for: topic)
    }

    /// "Personal pronouns (Personalpronomen)" → "Personal pronouns".
    private func shortTitle(_ topic: GrammarTopic) -> String {
        topic.title.components(separatedBy: " (").first ?? topic.title
    }

    /// The topic's title or anything in its tables.
    private func matches(_ topic: GrammarTopic) -> Bool {
        guard !search.trimmed.isEmpty else { return true }
        let tables = GrammarPracticeLibrary.allTables(for: topic, lesson: lesson(for: topic))
        let fields = [topic.title, topic.detail] + tables.flatMap { [$0.title, $0.note] + $0.table.headers + $0.table.rows.flatMap { $0 } }
        return VocabularySearch.matches(search, in: fields)
    }
}

private struct ReferenceTableBlock: View {
    let table: GrammarReferenceTable

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(table.title).font(.headline)
            GrammarTableView(table: table.table)
            if !table.note.isEmpty {
                Label {
                    markdownText(table.note)
                } icon: {
                    Image(systemName: "lightbulb")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
        }
    }
}
