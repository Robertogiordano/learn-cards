import LearnCore
import SwiftData
import SwiftUI

@main
struct LearnCardsApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Word.self, Phrase.self, Verb.self])
    }
}

struct RootView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context
    @ObservedObject private var extractions = ExtractionCenter.shared

    var body: some View {
        TabView {
            PathView()
                .assistantContext("Study tab", details: "The study home: daily goal and lesson, the path of themes with stars, free practice, word sets and more practice (numbers, time, compounds, phrases, verbs).",
                                  suggestions: ["What should I study today?", "How do the stars work?"])
                .tabItem { Label("Study", systemImage: "graduationcap") }
            GrammarView()
                .assistantContext("Grammar tab", details: "The list of grammar pills: the A1 course in book order and topics beyond the course.",
                                  suggestions: ["Which grammar topic should I start with?", "Explain the German cases simply"])
                .tabItem { Label("Grammar", systemImage: "pills") }
            VocabularyView()
                .tabItem { Label("Vocabulary", systemImage: "books.vertical") }
            ImportView()
                .assistantContext("Add tab", details: "Take or choose a photo of a book page to extract words, phrases or verbs with AI.",
                                  suggestions: ["How do I import a page?", "Words, Phrases or Verbs: which should I pick?"])
                .tabItem { Label("Add", systemImage: "camera") }
                .badge(extractions.pendingCount)
            SettingsView()
                .assistantContext("Settings tab", details: "Daily goal and reminder, OpenRouter key, extraction and grammar models, study options, statistics dashboard, assistant button, phrase import and backup.",
                                  suggestions: ["Which model should I choose?", "How do I back up my words?"])
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        // Reminders are planned a week ahead: refresh them whenever the app comes back.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                ReminderScheduler.reschedule()
                AssistantOverlay.shared.install()
            }
        }
        .task {
            AssistantOverlay.shared.install()
            renameLegacyDefaults()
            migrateSeparableVerbs()
        }
    }

    /// Separable used to be a group: make it a prefix of its own, read off the table, once.
    /// Verbs whose table does not show a prefix keep none until edited or filled with AI.
    private func migrateSeparableVerbs() {
        let key = "migratedSeparableVerbs"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let verbs = (try? context.fetch(FetchDescriptor<Verb>())) ?? []
        for verb in verbs where verb.separablePrefix == nil {
            verb.separablePrefix = SeparableVerbs.inferPrefix(infinitive: verb.infinitive, forms: verb.forms)
            if verb.group == .separable, verb.separablePrefix != nil { verb.group = .regular }
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: key)
    }

    /// The default theme and phrase category used to be Italian: rename them once.
    private func renameLegacyDefaults() {
        let key = "renamedLegacyDefaults"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let oldTheme = VocabEntry.legacyDefaultCategory
        let oldCategory = PhraseEntry.legacyDefaultCategory
        let words = (try? context.fetch(FetchDescriptor<Word>(predicate: #Predicate { $0.category == oldTheme }))) ?? []
        for word in words {
            word.category = VocabEntry.defaultCategory
        }
        let phrases = (try? context.fetch(FetchDescriptor<Phrase>(predicate: #Predicate { $0.category == oldCategory }))) ?? []
        for phrase in phrases {
            phrase.category = PhraseEntry.defaultCategory
        }
        try? context.save()
        UserDefaults.standard.set(true, forKey: key)
    }
}
