import Foundation

/// What the floating assistant knows about the screen the learner is looking at.
public struct AssistantScreen: Hashable, Sendable {
    /// Short name of the screen ("Vocabulary", "Exercise", "Edit word").
    public var title: String
    /// Plain-text facts about what is on screen: the question, the word, counts.
    public var details: String
    /// Ready-made questions that fit the screen.
    public var suggestions: [String]

    public init(title: String, details: String = "", suggestions: [String] = []) {
        self.title = title
        self.details = details
        self.suggestions = suggestions
    }

    public static let app = AssistantScreen(title: "LearnCards")
}

/// The assistant behind the floating button: a German tutor that also knows the app and
/// sees a short description of the current screen. Kept small so each question stays cheap.
public enum AssistantPrompt {
    /// Longest screen description sent with a question.
    public static let maxDetailCharacters = 2500

    public static func system(screen: AssistantScreen) -> String {
        var details = screen.details.trimmingCharacters(in: .whitespacesAndNewlines)
        if details.count > maxDetailCharacters {
            details = String(details.prefix(maxDetailCharacters)) + "…"
        }
        var text = """
        You are the assistant inside LearnCards, an iPhone app for learning German (level A1–B1). \
        The learner's native language is probably Italian; the app is in English.

        The app has these tabs: Study (daily lesson, path by theme with stars, free practice, word sets, \
        numbers, time, compound words, phrases, verbs), Grammar (A1 course pills with a tutor), \
        Vocabulary (words, phrases, verbs, notes; search, edit, delete, merge duplicates), \
        Add (photo of a page → words, phrases or verbs extracted with AI; or type one by hand) \
        and Settings (goal, OpenRouter key and models, study options, statistics dashboard, backup).

        The learner opened you from this screen: \(screen.title).
        """
        if !details.isEmpty {
            text += "\n\nWhat is on the screen now:\n" + details
        }
        text += """


        How to answer:
        - Reply in the language of the question (Italian or English); German examples stay in German.
        - Use what is on the screen: "this word", "this exercise" or "these" mean what is described above.
        - During an exercise that has not been answered yet, give a hint first and the solution only if asked.
        - Be short and concrete: usually 2-6 sentences or a few bullet points. Use **bold** for key forms. \
        No headings, no tables.
        - For questions about the app, explain where to tap using the names above; do not invent features.
        - Every German sentence must be correct. If you are not sure, say so.
        """
        return text
    }

    /// The screen's own questions first, then general ones, without repeats.
    public static func suggestions(for screen: AssistantScreen) -> [String] {
        var seen = Set<String>()
        let general = ["What can I do on this screen?", "Give me a tip to remember German words"]
        return (screen.suggestions + general).filter { seen.insert($0).inserted }.prefix(4).map { $0 }
    }
}
