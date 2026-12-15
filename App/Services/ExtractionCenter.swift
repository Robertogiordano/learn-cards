import LearnCore
import SwiftUI
import UIKit

/// What one extraction asks the model for. A phrase photo starts up to three of them.
enum ExtractionTask: Equatable {
    /// Words; with `conjugatesVerbs` the verbs found among them are conjugated into Verbs.
    case words(conjugatesVerbs: Bool)
    case phrases
    case verbs

    var title: String {
        switch self {
        case .words: return "Words"
        case .phrases: return "Phrases"
        case .verbs: return "Verbs"
        }
    }

    var systemImage: String {
        switch self {
        case .words: return "textformat.abc"
        case .phrases: return "text.bubble"
        case .verbs: return "text.word.spacing"
        }
    }
}

/// Everything an extraction needs from the app at the moment it starts (or is retried).
struct ExtractionContext {
    let apiKey: String
    let model: String
    let wordThemes: [String]
    let phraseCategories: [String]
    let savedVerbKeys: Set<String>

    var wordClient: OpenRouterClient { OpenRouterClient(apiKey: apiKey, model: model, existingCategories: wordThemes) }
    var phraseClient: OpenRouterClient { OpenRouterClient(apiKey: apiKey, model: model, existingCategories: phraseCategories) }
}

/// One extraction from one photo, with its own progress, outcome and retry.
struct ExtractionJob: Identifiable {
    enum Status: Equatable {
        case running
        case failed(String)
        case finished
    }

    let id = UUID()
    let task: ExtractionTask
    /// The photo it reads, kept so a failed extraction can run again.
    let jpeg: Data
    let thumbnail: UIImage?
    /// Jobs started from the same photo share it.
    let photoID: UUID
    var status = Status.running
    var stepTitle = ""
    var step = 0
    var steps = 1
    var stepStarted = Date()
    /// Usual length of the current step, for the estimated bar.
    var stepExpected: TimeInterval = 15
    var started = Date()
    var finishedAt: Date?
    /// What was found and what was saved from the reviews.
    var found: String?
    var saved: [String] = []
    var notes: [String] = []

    var isRunning: Bool { status == .running }
}

/// A review waiting to be shown, with the job it came from.
struct QueuedReview: Identifiable {
    let jobID: UUID
    let review: PendingReview

    var id: UUID { review.id }
}

/// Runs the extractions of the Add tab, any number at the same time, and queues their reviews.
/// It lives as long as the app, so extractions go on while the learner is on another tab.
@MainActor
final class ExtractionCenter: ObservableObject {
    static let shared = ExtractionCenter()

    @Published private(set) var jobs: [ExtractionJob] = []
    /// The review on screen; the next one opens when it closes.
    @Published var currentReview: QueuedReview?
    @Published private(set) var waitingReviews: [QueuedReview] = []

    /// While the camera is open or the Add tab is not on screen, reviews wait.
    var isPresentationBlocked = true {
        didSet { if !isPresentationBlocked { showNextReview() } }
    }

    private var tasks: [UUID: Task<Void, Never>] = [:]

    /// Running extractions and reviews still to look at: the Add tab's badge.
    var pendingCount: Int {
        jobs.filter(\.isRunning).count + waitingReviews.count + (currentReview == nil ? 0 : 1)
    }

    // MARK: - Starting

    /// Starts the extractions for a new photo; returns false if the image could not be prepared.
    @discardableResult
    func start(_ tasks: [ExtractionTask], image: UIImage, context: ExtractionContext) -> Bool {
        guard let jpeg = ImagePreprocessor.jpegData(from: image) else { return false }
        let thumbnail = image.preparingThumbnail(of: CGSize(width: 160, height: 160))
        let photoID = UUID()
        // Newest photo on top.
        let new = tasks.map { ExtractionJob(task: $0, jpeg: jpeg, thumbnail: thumbnail, photoID: photoID) }
        jobs.insert(contentsOf: new, at: 0)
        for job in new { run(job.id, context: context) }
        return true
    }

    func retry(_ id: UUID, context: ExtractionContext) {
        guard let index = jobs.firstIndex(where: { $0.id == id }), !jobs[index].isRunning else { return }
        jobs[index].status = .running
        jobs[index].notes = []
        jobs[index].found = nil
        jobs[index].finishedAt = nil
        jobs[index].started = .now
        run(id, context: context)
    }

    func cancel(_ id: UUID) {
        tasks[id]?.cancel()
        tasks[id] = nil
        update(id) { job in
            job.status = .failed("Stopped.")
            job.finishedAt = .now
        }
    }

    func remove(_ id: UUID) {
        tasks[id]?.cancel()
        tasks[id] = nil
        jobs.removeAll { $0.id == id }
        waitingReviews.removeAll { $0.jobID == id }
    }

    /// Removes finished and failed extractions whose reviews are done.
    func clearFinished() {
        let busy = Set(waitingReviews.map(\.jobID) + [currentReview?.jobID].compactMap { $0 })
        jobs.removeAll { !$0.isRunning && !busy.contains($0.id) }
    }

    func recordSaved(_ part: String, for jobID: UUID) {
        update(jobID) { $0.saved.append(part) }
    }

    // MARK: - Reviews

    func showNextReview() {
        guard !isPresentationBlocked, currentReview == nil, !waitingReviews.isEmpty else { return }
        currentReview = waitingReviews.removeFirst()
    }

    private func queue(_ reviews: [PendingReview], for jobID: UUID) {
        waitingReviews += reviews.map { QueuedReview(jobID: jobID, review: $0) }
        showNextReview()
    }

    // MARK: - Running

    private func update(_ id: UUID, _ change: (inout ExtractionJob) -> Void) {
        guard let index = jobs.firstIndex(where: { $0.id == id }) else { return }
        change(&jobs[index])
    }

    private func setStep(_ id: UUID, _ title: String, step: Int, of steps: Int, expected: TimeInterval) {
        update(id) { job in
            job.stepTitle = title
            job.step = step
            job.steps = steps
            job.stepStarted = .now
            job.stepExpected = expected
        }
    }

    private func run(_ id: UUID, context: ExtractionContext) {
        guard let job = jobs.first(where: { $0.id == id }) else { return }
        let jpeg = job.jpeg
        let task = job.task
        tasks[id] = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let reviews: [PendingReview]
                switch task {
                case .words(let conjugatesVerbs):
                    reviews = try await self.extractWords(id, jpeg: jpeg, conjugatesVerbs: conjugatesVerbs, context: context)
                case .phrases:
                    self.setStep(id, "Extracting phrases…", step: 0, of: 1, expected: 25)
                    let phrases = try await context.phraseClient.extractPhrases(fromJPEG: jpeg)
                    self.update(id) { $0.found = phrases.count == 1 ? "1 phrase" : "\(phrases.count) phrases" }
                    reviews = [.phrases(ExtractedPhrases(phrases: phrases))]
                case .verbs:
                    reviews = try await self.extractVerbs(id, jpeg: jpeg, context: context)
                }
                try Task.checkCancellation()
                self.update(id) { job in
                    job.status = .finished
                    job.finishedAt = .now
                }
                self.queue(reviews, for: id)
            } catch is CancellationError {
                // Stopped by the learner: cancel(_:) already marked it.
            } catch {
                guard !Task.isCancelled else { return }
                self.update(id) { job in
                    job.status = .failed(error.localizedDescription)
                    job.finishedAt = .now
                }
            }
            // A stopped run must not forget the task of a retry started meanwhile.
            if !Task.isCancelled { self.tasks[id] = nil }
        }
    }

    private func extractWords(_ id: UUID, jpeg: Data, conjugatesVerbs: Bool,
                              context: ExtractionContext) async throws -> [PendingReview] {
        setStep(id, "Extracting words…", step: 0, of: conjugatesVerbs ? 2 : 1, expected: 15)
        let entries = try await context.wordClient.extractVocabulary(fromJPEG: jpeg)
        try Task.checkCancellation()
        // Verbs belong to the verb section, with their tables: only the new ones get conjugated.
        let verbEntries = entries.filter { $0.partOfSpeech == .verb }
        let kept = entries.filter { $0.partOfSpeech != .verb }
        var reviews: [PendingReview] = kept.isEmpty ? [] : [.words(ExtractedBatch(entries: kept))]
        var found = kept.isEmpty ? [] : [kept.count == 1 ? "1 word" : "\(kept.count) words"]
        if conjugatesVerbs, !verbEntries.isEmpty {
            let infinitives = verbEntries.map(\.german)
            let missing = VerbExtractionPlan.missing(infinitives, existingKeys: context.savedVerbKeys)
            if missing.isEmpty {
                update(id) { $0.notes.append(infinitives.count == 1
                    ? "The verb on the photo is already in your verbs"
                    : "The \(infinitives.count) verbs on the photo are already in your verbs") }
            } else {
                setStep(id, missing.count == 1 ? "Conjugating 1 new verb…" : "Conjugating \(missing.count) new verbs…",
                        step: 1, of: 2, expected: 12)
                do {
                    let skipped = infinitives.filter { context.savedVerbKeys.contains(PhraseChecker.key($0)) }
                    let verbs = try await context.wordClient.conjugateVerbs(missing)
                    reviews.append(.verbs(ExtractedVerbs(verbs: verbs, skipped: skipped)))
                    found.append(verbs.count == 1 ? "1 verb" : "\(verbs.count) verbs")
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    // The words still go to review; the verbs can be added later.
                    update(id) { $0.notes.append("Verbs not conjugated: \(error.localizedDescription)") }
                }
            }
        }
        update(id) { $0.found = found.isEmpty ? "No new words on this photo" : found.joined(separator: " · ") }
        return reviews
    }

    /// Infinitives first: only the verbs not yet saved get conjugated.
    private func extractVerbs(_ id: UUID, jpeg: Data, context: ExtractionContext) async throws -> [PendingReview] {
        setStep(id, "Looking for verbs…", step: 0, of: 2, expected: 12)
        let infinitives = try await context.wordClient.extractVerbInfinitives(fromJPEG: jpeg)
        try Task.checkCancellation()
        let missing = VerbExtractionPlan.missing(infinitives, existingKeys: context.savedVerbKeys)
        guard !missing.isEmpty else {
            update(id) { $0.found = infinitives.count == 1
                ? "The verb on the photo is already saved"
                : "All \(infinitives.count) verbs on the photo are already saved" }
            // Nothing to conjugate, but the review still lets the learner make a set of them.
            if UserDefaults.standard.bool(forKey: SettingsKey.reviewCreatesVerbSet), !infinitives.isEmpty {
                return [.verbs(ExtractedVerbs(verbs: [], skipped: infinitives))]
            }
            return []
        }
        setStep(id, missing.count == 1 ? "Conjugating 1 new verb…" : "Conjugating \(missing.count) new verbs…",
                step: 1, of: 2, expected: 15)
        let skipped = infinitives.filter { !missing.contains($0) }
        let verbs = try await context.wordClient.conjugateVerbs(missing)
        update(id) { $0.found = verbs.count == 1 ? "1 new verb" : "\(verbs.count) new verbs" }
        return [.verbs(ExtractedVerbs(verbs: verbs, skipped: skipped))]
    }
}
