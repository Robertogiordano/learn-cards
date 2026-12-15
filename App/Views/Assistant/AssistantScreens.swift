import LearnCore
import SwiftUI

/// Descriptions of the main screens for the floating assistant.
extension StudySession {
    /// The question on screen and, once answered, how it went.
    var assistantScreen: AssistantScreen {
        var lines: [String] = []
        let answered = feedback != nil
        var suggestions = answered
            ? ["Why is this the right answer?", "Give me a trick to remember it", "Use it in two example sentences"]
            : ["Give me a hint, not the answer", "What does this word mean?"]
        if isFinished {
            let right = results[.correct, default: 0] + results[.almost, default: 0]
            return AssistantScreen(title: "Session summary",
                                   details: "The learner finished a study session: \(right) right, \(results[.wrong, default: 0]) wrong.",
                                   suggestions: ["What should I study next?"])
        }
        if let exercise {
            lines.append("Word exercise, area \(exercise.area.title), kind \(exercise.kind.rawValue).")
            lines.append("Shown to the learner: \(exercise.prompt)")
            if !exercise.options.isEmpty { lines.append("Options: " + exercise.options.joined(separator: " | ")) }
            lines.append("Word: \(exercise.entry.fullGerman) = \(exercise.entry.englishDisplay)")
            lines.append("Expected answer: \(exercise.expectedAnswer)")
            if exercise.area == .article { suggestions.insert("How can I guess the gender of this noun?", at: 0) }
            if exercise.area == .plural { suggestions.insert("Is there a rule for this plural?", at: 0) }
        } else if let numberExercise {
            lines.append("Number exercise (\(numberExercise.kind.rawValue)), number \(numberExercise.number) = \(GermanNumbers.spell(numberExercise.number)).")
            suggestions = answered ? ["How do I build numbers like this?"] : ["Give me a hint", "How do German numbers work?"]
        } else if let phraseQuestion {
            let entry = phraseQuestion.entry
            lines.append("Phrase exercise (\(phraseQuestion.kind.rawValue)).")
            lines.append("Phrase: \(entry.german) = \(entry.english)")
            if let cloze = phraseQuestion.cloze { lines.append("Shown with a gap: \(cloze.shown) (missing: \(cloze.answer))") }
            suggestions.append("Explain the word order of this sentence")
        } else if let verbQuestion {
            let entry = verbQuestion.entry
            lines.append("Verb exercise (\(verbQuestion.kind.rawValue)), \(verbQuestion.tense.label), person \(verbQuestion.person.label).")
            lines.append("Verb: \(entry.infinitive) = \(entry.english); present: " + entry.forms.joined(separator: ", "))
            if !verbQuestion.options.isEmpty { lines.append("Options: " + verbQuestion.options.joined(separator: " | ")) }
            suggestions.insert("Why does this verb change like that?", at: 0)
        } else {
            lines.append("A compound-word question.")
        }
        if let feedback {
            lines.append("The learner answered \"\(feedback.given)\": \(feedback.verdict == .wrong ? "wrong" : "right").")
        } else {
            lines.append("Not answered yet.")
        }
        return AssistantScreen(title: "Exercise", details: lines.joined(separator: "\n"), suggestions: suggestions)
    }
}

extension Array where Element == Word {
    /// A compact list of the words for the assistant, up to `limit`.
    func assistantSummary(limit: Int = 80) -> String {
        let shown = prefix(limit).map { "\($0.entry.withArticle) = \($0.english.joined(separator: ", ")) [\($0.category)]" }
        let more = count > limit ? "\n… and \(count - limit) more." : ""
        return shown.joined(separator: "\n") + more
    }
}
