import LearnCore
import SwiftData
import SwiftUI

enum VocabularySort: String, CaseIterable, Identifiable {
    case recent, alphabetical, hardest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .recent: return "Most recent"
        case .alphabetical: return "Alphabetical"
        case .hardest: return "Most missed"
        }
    }
}

/// What the Vocabulary tab shows; raw values match `ImportKind`, so the saved choice carries over.
enum VocabularySection: String, CaseIterable, Identifiable {
    case words, phrases, verbs, notes

    var id: String { rawValue }

    var title: String {
        switch self {
        case .words: return "Words"
        case .phrases: return "Phrases"
        case .verbs: return "Verbs"
        case .notes: return "Notes"
        }
    }
}

/// The Vocabulary tab: words, phrases, verbs or notes, with one search across all of them.
struct VocabularyView: View {
    @AppStorage(SettingsKey.vocabularyKind) private var kindRaw = VocabularySection.words.rawValue
    @State private var search = ""

    private var isSearching: Bool { !search.trimmed.isEmpty }

    var body: some View {
        NavigationStack {
            Group {
                if isSearching {
                    VocabularySearchResults(query: search)
                } else {
                    switch VocabularySection(rawValue: kindRaw) ?? .words {
                    case .words: WordsListView()
                    case .phrases: PhrasesListView()
                    case .verbs: VerbsListView()
                    case .notes: NotesListView()
                    }
                }
            }
            // Four sections do not fit between the toolbar buttons: the picker gets its own row.
            .safeAreaInset(edge: .top, spacing: 0) {
                if !isSearching {
                    Picker("Show", selection: $kindRaw) {
                        ForEach(VocabularySection.allCases) { section in
                            Text(section.title).tag(section.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    .background(.bar)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, prompt: "Search words, phrases, verbs and notes")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if isSearching {
                        Text("Search").font(.headline)
                    }
                }
            }
        }
    }
}

/// Matches from words, phrases, verbs and notes together, one section each.
struct VocabularySearchResults: View {
    let query: String

    @Environment(\.modelContext) private var context
    @Query(sort: \Word.createdAt, order: .reverse) private var words: [Word]
    @Query(sort: \Phrase.createdAt, order: .reverse) private var phrases: [Phrase]
    @Query(sort: \Verb.infinitive) private var verbs: [Verb]
    @State private var editingWord: Word?
    @State private var editingPhrase: Phrase?
    @State private var editingVerb: Verb?
    @State private var editingNote: StudyNote?
    @ObservedObject private var noteStore = NoteStore.shared

    var body: some View {
        let foundWords = words.filter { word in
            VocabularySearch.matches(query, in: [word.german, word.entry.fullGerman, word.category]
                                     + word.english + word.compoundParts)
        }
        let foundPhrases = phrases.filter { phrase in
            VocabularySearch.matches(query, in: [phrase.german, phrase.english, phrase.category,
                                                 phrase.response ?? "", phrase.note ?? ""] + phrase.variants)
        }
        let foundVerbs = verbs.filter { verb in
            VocabularySearch.matches(query, in: [verb.infinitive, verb.english, verb.group.label] + verb.forms)
        }
        let foundNotes = noteStore.notes.filter { note in
            VocabularySearch.matches(query, in: [note.title, note.text])
        }

        return List {
            if !foundWords.isEmpty {
                Section("Words · \(foundWords.count)") {
                    ForEach(foundWords) { word in
                        Button { editingWord = word } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                WordRow(word: word)
                                Text(word.category)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .swipeActions {
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                WordCleanup.delete([word], context: context)
                            }
                        }
                    }
                }
            }
            if !foundPhrases.isEmpty {
                Section("Phrases · \(foundPhrases.count)") {
                    ForEach(foundPhrases) { phrase in
                        Button { editingPhrase = phrase } label: {
                            PhraseSummary(entry: phrase.entry)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !foundVerbs.isEmpty {
                Section("Verbs · \(foundVerbs.count)") {
                    ForEach(foundVerbs) { verb in
                        Button { editingVerb = verb } label: {
                            VerbSummary(verb: verb.entry)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            if !foundNotes.isEmpty {
                Section("Notes · \(foundNotes.count)") {
                    ForEach(foundNotes) { note in
                        Button { editingNote = note } label: {
                            NoteRow(note: note)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .overlay {
            if foundWords.isEmpty && foundPhrases.isEmpty && foundVerbs.isEmpty && foundNotes.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .assistantContext("Vocabulary search", details: "Search: \(query)\nWords found:\n" + foundWords.assistantSummary(limit: 30))
        .sheet(item: $editingWord) { word in
            WordEditView(title: "Edit", entry: word.entry, themes: words.categories,
                         onDelete: { WordCleanup.delete([word], context: context) }) { updated in
                word.update(from: updated)
                try? context.save()
            }
        }
        .sheet(item: $editingPhrase) { phrase in
            PhraseEditView(title: "Edit phrase", entry: phrase.entry, categories: phrases.categories) { updated in
                phrase.update(from: updated)
                try? context.save()
            }
        }
        .sheet(item: $editingVerb) { verb in
            VerbEditView(title: "Edit verb", entry: verb.entry) { updated in
                verb.update(from: updated)
                try? context.save()
            }
        }
        .sheet(item: $editingNote) { note in
            NoteEditView(note: note, isNew: false)
        }
    }
}

struct WordsListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Word.createdAt, order: .reverse) private var words: [Word]
    @State private var sort = VocabularySort.recent
    @State private var editing: Word?
    @State private var isAdding = false
    @State private var themeFilter: String?
    @AppStorage(SettingsKey.themeSort) private var themeSortRaw = ThemeSort.standard.rawValue
    @Query private var verbs: [Verb]
    @State private var moveProgress: Int?
    @State private var moveMessage: String?
    @State private var editMode = EditMode.inactive
    @State private var selection = Set<UUID>()
    @State private var confirmsDeleteSelection = false
    @State private var showsDuplicates = false

    private var isSelecting: Bool { editMode.isEditing }

    /// Words marked as verbs: they belong to the verb section, with their tables.
    private var verbWords: [Word] { words.filter { $0.partOfSpeech == .verb } }

    private var visibleWords: [Word] {
        let filtered = themeFilter.map { theme in words.filter { $0.category == theme } } ?? words
        switch sort {
        case .recent:
            return filtered
        case .alphabetical:
            return filtered.sorted { $0.german.localizedCaseInsensitiveCompare($1.german) == .orderedAscending }
        case .hardest:
            return filtered.sorted { ($0.lapses, $0.timesWrong) > ($1.lapses, $1.timesWrong) }
        }
    }

    private var dueCount: Int { words.filter(\.isDueAnywhere).count }

    /// Visible words grouped by theme, themes in the order chosen with "Sort themes".
    private var sections: [ThemeSection] {
        let visible = visibleWords
        let grouped = Dictionary(grouping: visible, by: { $0.category })
        let order = words.categories(sortedBy: ThemeSort(rawValue: themeSortRaw) ?? .standard)
        return order.compactMap { theme in grouped[theme].map { ThemeSection(theme: theme, words: $0) } }
    }

    var body: some View {
        let duplicateGroups = words.duplicateGroups
        return Group {
            List(selection: $selection) {
                if !words.isEmpty {
                    Text("\(words.count) words in \(words.categories.count) themes · \(dueCount) to review")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                }
                if !duplicateGroups.isEmpty && !isSelecting {
                    duplicatesSection(duplicateGroups)
                }
                if !verbWords.isEmpty && !isSelecting {
                    moveVerbsSection
                }
                ForEach(sections) { section in
                    Section {
                        ForEach(section.words) { word in
                            Group {
                                if isSelecting {
                                    WordRow(word: word)
                                } else {
                                    Button { editing = word } label: { WordRow(word: word) }
                                        .buttonStyle(.plain)
                                }
                            }
                            .tag(word.id)
                            .contextMenu {
                                Button("Edit", systemImage: "pencil") { editing = word }
                                Button("Delete", systemImage: "trash", role: .destructive) { delete([word]) }
                            }
                        }
                        .onDelete { offsets in delete(offsets.map { section.words[$0] }) }
                    } header: {
                        Text("\(section.theme) · \(section.words.count)")
                    }
                }
            }
            .overlay {
                if words.isEmpty {
                    ContentUnavailableView(
                        "No words",
                        systemImage: "books.vertical",
                        description: Text("Take a photo of a page from the Add tab, or enter a word by hand with +.")
                    )
                }
            }
            .environment(\.editMode, $editMode)
            .navigationTitle(isSelecting ? (selection.isEmpty ? "Select words" : "\(selection.count) selected") : "Vocabulary")
            .assistantContext("Vocabulary · Words",
                              details: "\(words.count) words in \(words.categories.count) themes, \(dueCount) to review, \(duplicateGroups.count) duplicated.\n" + visibleWords.assistantSummary(),
                              suggestions: ["Which of my words are easy to confuse?", "Quiz me on five of these words"])
            .toolbar {
                if isSelecting {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(selection.count == visibleWords.count ? "Deselect all" : "Select all") {
                            selection = selection.count == visibleWords.count ? [] : Set(visibleWords.map(\.id))
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { stopSelecting() }
                            .fontWeight(.semibold)
                    }
                    ToolbarItem(placement: .bottomBar) {
                        Button(role: .destructive) {
                            confirmsDeleteSelection = true
                        } label: {
                            Label(selection.isEmpty ? "Delete" : "Delete \(selection.count)", systemImage: "trash")
                                .labelStyle(.titleAndIcon)
                        }
                        .tint(.red)
                        .disabled(selection.isEmpty)
                    }
                } else {
                    ToolbarItem(placement: .topBarLeading) {
                        Menu {
                            Picker("Sort themes", selection: $themeSortRaw) {
                                ForEach(ThemeSort.allCases) { sort in
                                    Label(sort.title, systemImage: sort.systemImage).tag(sort.rawValue)
                                }
                            }
                            .pickerStyle(.menu)
                            Picker("Sort words", selection: $sort) {
                                ForEach(VocabularySort.allCases) { Text($0.title).tag($0) }
                            }
                            .pickerStyle(.menu)
                            Picker("Theme", selection: $themeFilter) {
                                Text("All themes").tag(String?.none)
                                ForEach(words.categories, id: \.self) { theme in
                                    Text(theme).tag(String?.some(theme))
                                }
                            }
                            Section {
                                Button("Select words to delete", systemImage: "checkmark.circle") {
                                    selection = []
                                    withAnimation { editMode = .active }
                                }
                                .disabled(words.isEmpty)
                                Button("Remove duplicates", systemImage: "square.on.square") { showsDuplicates = true }
                                    .disabled(duplicateGroups.isEmpty)
                            }
                        } label: {
                            Label("Sort and filter", systemImage: "line.3.horizontal.decrease.circle")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { isAdding = true } label: { Label("Add", systemImage: "plus") }
                    }
                }
            }
            .confirmationDialog(selection.count == 1 ? "Delete 1 word?" : "Delete \(selection.count) words?",
                                isPresented: $confirmsDeleteSelection, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    delete(words.filter { selection.contains($0.id) })
                    stopSelecting()
                }
            } message: {
                Text("Their progress and statistics are lost.")
            }
            .sheet(isPresented: $showsDuplicates) {
                DuplicatesView()
            }
            .sheet(item: $editing) { word in
                WordEditView(title: "Edit", entry: word.entry, themes: words.categories,
                             onDelete: { delete([word]) }) { updated in
                    word.update(from: updated)
                    try? context.save()
                }
            }
            .sheet(isPresented: $isAdding) {
                WordEditView(title: "New word", entry: VocabEntry(german: "", english: []), themes: words.categories,
                             checksDuplicates: true) { entry in
                    context.insert(Word(entry: entry))
                    try? context.save()
                }
            }
        }
    }

    private func stopSelecting() {
        withAnimation {
            editMode = .inactive
            selection = []
        }
    }

    private func duplicatesSection(_ groups: [DuplicateGroup]) -> some View {
        let copies = groups.reduce(0) { $0 + $1.remove.count }
        return Section {
            Button {
                showsDuplicates = true
            } label: {
                Label(groups.count == 1 ? "1 word is saved more than once" : "\(groups.count) words are saved more than once",
                      systemImage: "square.on.square")
            }
        } footer: {
            Text(copies == 1 ? "Review and merge the extra copy: progress and translations are kept." : "Review and merge the \(copies) extra copies: progress and translations are kept.")
        }
    }

    private var moveVerbsSection: some View {
        let count = verbWords.count
        return Section {
            if let done = moveProgress {
                ProgressView(value: Double(done), total: Double(max(count, 1))) {
                    Text("Moving verbs and conjugating them…")
                }
            } else {
                Button {
                    moveVerbs()
                } label: {
                    Label(count == 1 ? "Move 1 verb to Verbs" : "Move \(count) verbs to Verbs",
                          systemImage: "arrow.right.doc.on.clipboard")
                }
            }
        } footer: {
            Text("Verbs are trained in their own section, with present tense and preterite. Each verb gets its tables with AI and keeps its emoji, meaning and review schedule; verbs already in the section just replace the word.")
        }
        .alert("Verbs moved", isPresented: Binding(isPresent: $moveMessage)) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(moveMessage ?? "")
        }
    }

    private func moveVerbs() {
        moveProgress = 0
        Task { @MainActor in
            defer { moveProgress = nil }
            do {
                let result = try await VerbMaintenance.moveVerbWords(words, verbs: verbs, context: context) { done in
                    moveProgress = done
                }
                var parts: [String] = []
                if result.created > 0 { parts.append("\(result.created) added to Verbs") }
                if result.merged > 0 { parts.append("\(result.merged) were already there") }
                if !result.left.isEmpty { parts.append("not conjugated, still here: " + result.left.joined(separator: ", ")) }
                moveMessage = parts.joined(separator: "; ") + "."
            } catch {
                moveMessage = error.localizedDescription
            }
        }
    }

    private func delete(_ targets: [Word]) {
        selection.subtract(targets.map(\.id))
        WordCleanup.delete(targets, context: context)
    }
}

struct ThemeSection: Identifiable {
    let theme: String
    let words: [Word]

    var id: String { theme }
}

struct WordRow: View {
    let word: Word

    var body: some View {
        HStack(spacing: 12) {
            Text(word.emoji)
                .font(.largeTitle)
            VStack(alignment: .leading, spacing: 2) {
                Text(word.entry.fullGerman)
                    .font(.headline)
                Text(word.english.joined(separator: ", "))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if word.isCompound {
                    Label(word.compoundParts.joined(separator: " + "), systemImage: "puzzlepiece")
                        .font(.caption)
                        .foregroundStyle(Color.compounds)
                }
            }
            Spacer()
            if word.isDueAnywhere {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 8, height: 8)
                    .accessibilityLabel("Due for review")
            }
        }
        .contentShape(Rectangle())
    }
}
