import LearnCore
import SwiftData
import SwiftUI

/// Edits a vocabulary entry; used for manual words, existing words and extracted words under review.
struct WordEditView: View {
    let title: String
    /// Existing themes offered as shortcuts.
    let themes: [String]
    let onSave: (VocabEntry) -> Void
    /// A word typed by hand: warns when it is already saved and offers to add to that one.
    var checksDuplicates = false
    /// Shows "Delete word" for a saved word.
    var onDelete: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var confirmsDuplicate = false
    @State private var confirmsDelete = false
    @State private var draft: VocabEntry
    @State private var englishText: String
    @State private var pluralText: String
    /// Parts of a compound noun, in order.
    @State private var parts: [String]
    @State private var partInput = ""
    @State private var isSuggesting = false
    @State private var suggestMessage: String?
    @State private var isFilling = false
    @State private var fillMessage: String?
    @Query private var vocabulary: [Word]
    @AppStorage(SettingsKey.model) private var model = OpenRouterModels.defaultModel

    init(title: String, entry: VocabEntry, themes: [String] = [], checksDuplicates: Bool = false,
         onDelete: (() -> Void)? = nil, onSave: @escaping (VocabEntry) -> Void) {
        self.title = title
        self.themes = themes
        self.checksDuplicates = checksDuplicates
        self.onDelete = onDelete
        self.onSave = onSave
        _draft = State(initialValue: entry)
        _englishText = State(initialValue: entry.english.joined(separator: " / "))
        _pluralText = State(initialValue: entry.plural ?? "")
        _parts = State(initialValue: entry.parts)
    }

    private var englishList: [String] {
        englishText.split(separator: "/").map { String($0).trimmed }.filter { !$0.isEmpty }
    }

    private var isValid: Bool { !draft.german.trimmed.isEmpty && !englishList.isEmpty }

    /// The saved word being edited, if any: its statistics are shown.
    private var savedWord: Word? { vocabulary.first { $0.id == draft.id } }

    /// The form as the assistant sees it, with the saved word's history.
    private var assistantScreen: AssistantScreen {
        var lines = ["German: \(draft.article.map { $0.rawValue + " " } ?? "")\(draft.german)",
                     "Plural: \(pluralText.isEmpty ? "–" : pluralText)",
                     "English: \(englishText)",
                     "Theme: \(draft.category)"]
        if !parts.isEmpty { lines.append("Parts: " + parts.joined(separator: " + ")) }
        if let savedWord {
            lines.append("History: \(savedWord.timesCorrect) right, \(savedWord.timesWrong) wrong, level \(savedWord.mastery.level.title).")
        }
        if !duplicates.isEmpty { lines.append("Already saved: " + duplicates.map(\.entry.fullGerman).joined(separator: ", ")) }
        return AssistantScreen(title: title + " (word form)", details: lines.joined(separator: "\n"),
                               suggestions: ["Is this word correct?", "Give me example sentences with this word",
                                             "How do I remember the gender?"])
    }

    /// Saved words the one being typed would duplicate.
    private var duplicates: [Word] {
        guard checksDuplicates else { return [] }
        let matches = DuplicateFinder.matches(german: draft.german, article: draft.article,
                                              in: vocabulary.map(\.duplicateCandidate), excluding: draft.id)
        let ids = Set(matches.map(\.id))
        return vocabulary.filter { ids.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Word, without article", text: $draft.german)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .onSubmit {
                            // A new word: Return fills the rest, like the button.
                            if englishList.isEmpty, !draft.german.trimmed.isEmpty { fillWithAI() }
                        }
                    if !duplicates.isEmpty {
                        DuplicateWarning(words: duplicates)
                    }
                    AIFillButton(isFilling: isFilling, message: fillMessage, action: fillWithAI)
                        .disabled(draft.german.trimmed.isEmpty || isFilling)
                    Picker("Article", selection: $draft.article) {
                        Text("—").tag(Article?.none)
                        ForEach(Article.allCases, id: \.self) { article in
                            Text(article.rawValue).tag(Article?.some(article))
                        }
                    }
                    .pickerStyle(.segmented)
                    if draft.article != nil {
                        TextField("Plural, without article", text: $pluralText)
                            .autocorrectionDisabled()
                    }
                } header: {
                    Text("German")
                } footer: {
                    Text("Type the German word, then “Fill in with AI” adds article, plural, translations, theme and emoji. Check them before saving.")
                }
                if draft.article != nil {
                    partsSection
                }
                Section {
                    TextField("table / desk", text: $englishText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("English")
                } footer: {
                    Text("Separate several translations with /")
                }
                Section("Theme") {
                    HStack {
                        TextField("Theme", text: $draft.category)
                        if !themes.isEmpty {
                            Menu {
                                ForEach(themes, id: \.self) { theme in
                                    Button(theme) { draft.category = theme }
                                }
                            } label: {
                                Image(systemName: "list.bullet")
                            }
                        }
                    }
                }
                Section("Other") {
                    Picker("Type", selection: $draft.partOfSpeech) {
                        ForEach(PartOfSpeech.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    TextField("Emoji", text: $draft.emoji)
                }
                if let savedWord {
                    WordStatsSection(word: savedWord)
                }
                if onDelete != nil {
                    Section {
                        Button("Delete word", systemImage: "trash", role: .destructive) { confirmsDelete = true }
                    } footer: {
                        Text("Removes the word with its progress. Word sets that hold it simply skip it.")
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .assistantContext(assistantScreen)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!isValid)
                }
            }
            .confirmationDialog("Already in your vocabulary", isPresented: $confirmsDuplicate, titleVisibility: .visible) {
                if let existing = duplicates.first {
                    Button("Add to “\(existing.entry.withArticle)”") { mergeIntoExisting(existing) }
                }
                Button("Save as a separate word") { commit(finalEntry()) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("“\(duplicates.first?.entry.fullGerman ?? draft.german)” is already saved. Adding to it keeps its progress and joins the translations.")
            }
            .confirmationDialog("Delete “\(draft.german)”?", isPresented: $confirmsDelete, titleVisibility: .visible) {
                Button("Delete word", role: .destructive) {
                    // Close the form first, so nothing on screen reads the deleted word.
                    let delete = onDelete
                    dismiss()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { delete?() }
                }
            } message: {
                Text("Its progress and statistics are lost.")
            }
        }
    }

    // MARK: - Parts

    /// Words of the vocabulary matching what is being typed, those starting with it first.
    private var suggestions: [Word] {
        let query = partInput.trimmed
        guard !query.isEmpty else { return [] }
        let chosen = Set(parts.map(PhraseChecker.key))
        let prefix = PhraseChecker.key(query)
        let matches = vocabulary.filter { word in
            word.id != draft.id && !chosen.contains(PhraseChecker.key(word.german))
                && VocabularySearch.matches(query, in: [word.german])
        }
        return Array(matches.sorted { lhs, rhs in
            let lhsStarts = PhraseChecker.key(lhs.german).hasPrefix(prefix)
            let rhsStarts = PhraseChecker.key(rhs.german).hasPrefix(prefix)
            if lhsStarts != rhsStarts { return lhsStarts }
            return lhs.german.count < rhs.german.count
        }.prefix(6))
    }

    private var partsSection: some View {
        Section {
            if !parts.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                        Button {
                            parts.remove(at: index)
                        } label: {
                            HStack(spacing: 4) {
                                Text(part)
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.compounds.opacity(0.15), in: Capsule())
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Remove \(part)")
                    }
                }
                .padding(.vertical, 4)
            }
            TextField(parts.isEmpty ? "Add a part, e.g. Küche" : "Add another part", text: $partInput)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.done)
                .onSubmit(addTypedPart)
            ForEach(suggestions) { word in
                Button {
                    addPart(word.german)
                } label: {
                    HStack(spacing: 10) {
                        Text(word.emoji)
                        Text(word.entry.withArticle)
                            .foregroundStyle(.primary)
                        Spacer()
                        Image(systemName: "plus.circle")
                    }
                }
                .buttonStyle(.borderless)
            }
            Button(action: suggestParts) {
                HStack {
                    Label("Suggest parts", systemImage: "wand.and.stars")
                    if isSuggesting {
                        Spacer()
                        ProgressView()
                    }
                }
            }
            .buttonStyle(.borderless)
            .disabled(draft.german.trimmed.isEmpty || isSuggesting)
            if let suggestMessage {
                Text(suggestMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Parts")
        } footer: {
            Text("For a compound noun, the words it is made of, in order (Küche + Tür). Pick them from your words as you type, or let “Suggest parts” find them. With two or more parts it plays in Compound words.")
        }
    }

    private func addTypedPart() {
        let text = partInput.trimmed
        guard !text.isEmpty else { return }
        // A typed word that is in the vocabulary takes its spelling.
        let match = vocabulary.first { PhraseChecker.key($0.german) == PhraseChecker.key(text) }
        addPart(match?.german ?? text)
    }

    private func addPart(_ part: String) {
        parts.append(part)
        partInput = ""
        suggestMessage = nil
    }

    /// From the vocabulary first; the model only when no split is found there.
    private func suggestParts() {
        let word = draft.german.trimmed
        let known = vocabulary.filter { $0.id != draft.id }.map(\.german)
        if let local = CompoundSplitter.suggest(word, vocabulary: known) {
            parts = local
            partInput = ""
            suggestMessage = nil
            return
        }
        guard let key = Secrets.openRouterKey else {
            suggestMessage = "No split found among your words. Add an OpenRouter API key in Settings to ask the model."
            return
        }
        let modelID = model.trimmed.isEmpty ? OpenRouterModels.defaultModel : model.trimmed
        isSuggesting = true
        suggestMessage = nil
        Task { @MainActor in
            defer { isSuggesting = false }
            do {
                let found = try await OpenRouterClient(apiKey: key, model: modelID).splitCompound(word)
                guard !found.isEmpty else {
                    suggestMessage = "\(word) does not look like a compound."
                    return
                }
                // Parts already in the vocabulary keep its spelling.
                parts = found.map { part in
                    vocabulary.first { PhraseChecker.key($0.german) == PhraseChecker.key(part) }?.german ?? part
                }
                partInput = ""
            } catch {
                suggestMessage = error.localizedDescription
            }
        }
    }

    // MARK: - AI fill

    /// Asks the model for everything else about the typed German word and fills the form.
    private func fillWithAI() {
        let word = draft.german.trimmed
        guard !word.isEmpty, !isFilling else { return }
        guard let key = Secrets.openRouterKey else {
            fillMessage = "Add an OpenRouter API key in Settings to fill in words with AI."
            return
        }
        let modelID = model.trimmed.isEmpty ? OpenRouterModels.defaultModel : model.trimmed
        isFilling = true
        fillMessage = nil
        Task { @MainActor in
            defer { isFilling = false }
            do {
                var client = OpenRouterClient(apiKey: key, model: modelID)
                client.existingCategories = themes
                let found = try await client.lookUpWord(word)
                draft.german = found.german
                draft.article = found.article
                draft.partOfSpeech = found.partOfSpeech
                draft.emoji = found.emoji
                draft.category = found.category
                pluralText = found.plural ?? ""
                englishText = found.english.joined(separator: " / ")
                // Parts already in the vocabulary keep its spelling.
                parts = found.parts.map { part in
                    vocabulary.first { PhraseChecker.key($0.german) == PhraseChecker.key(part) }?.german ?? part
                }
                partInput = ""
                suggestMessage = nil
            } catch {
                fillMessage = error.localizedDescription
            }
        }
    }

    private func save() {
        if !duplicates.isEmpty {
            confirmsDuplicate = true
            return
        }
        commit(finalEntry())
    }

    private func commit(_ entry: VocabEntry) {
        onSave(entry)
        dismiss()
    }

    /// The typed word joins the saved copy instead of becoming a second one.
    private func mergeIntoExisting(_ existing: Word) {
        existing.absorb(finalEntry())
        try? context.save()
        dismiss()
    }

    /// The form as an entry, tidied up.
    private func finalEntry() -> VocabEntry {
        var entry = draft
        entry.german = draft.german.trimmed
        entry.english = englishList
        let plural = pluralText.trimmed
        entry.plural = entry.article == nil || plural.isEmpty ? nil : plural
        if entry.article != nil { entry.partOfSpeech = .noun }
        entry.emoji = entry.emoji.trimmed.first.map(String.init) ?? "📝"
        var parts = self.parts
        if !partInput.trimmed.isEmpty { parts.append(partInput.trimmed) }
        entry.parts = entry.article != nil && parts.count >= 2 ? parts : []
        let category = entry.category.trimmed
        entry.category = category.isEmpty
            ? (entry.isCompound ? VocabEntry.compoundCategory : VocabEntry.defaultCategory)
            : category
        return entry
    }
}

/// Shown while typing a word that is already saved.
struct DuplicateWarning: View {
    let words: [Word]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Already in your vocabulary", systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.orange)
            ForEach(words) { word in
                HStack(spacing: 8) {
                    Text(word.emoji)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(word.entry.fullGerman).font(.subheadline)
                        Text("\(word.english.joined(separator: ", ")) · \(word.category)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}

/// “Fill in with AI” with its spinner and, below, the last error.
struct AIFillButton: View {
    var title = "Fill in with AI"
    let isFilling: Bool
    let message: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: "sparkles")
                if isFilling {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .buttonStyle(.borderless)
        if let message {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
