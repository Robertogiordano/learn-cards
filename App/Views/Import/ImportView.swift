import LearnCore
import PhotosUI
import SwiftData
import SwiftUI

struct ExtractedBatch: Identifiable {
    let id = UUID()
    let entries: [VocabEntry]
}

struct ExtractedPhrases: Identifiable {
    let id = UUID()
    let phrases: [PhraseEntry]
}

struct ExtractedVerbs: Identifiable {
    let id = UUID()
    let verbs: [VerbEntry]
    /// Verbs on the photo that were already saved, so they were not conjugated again.
    var skipped: [String] = []
}

/// One review sheet; a phrase import can queue up to three, shown one after the other.
enum PendingReview: Identifiable {
    case phrases(ExtractedPhrases)
    case words(ExtractedBatch)
    case verbs(ExtractedVerbs)

    var id: UUID {
        switch self {
        case .phrases(let batch): return batch.id
        case .words(let batch): return batch.id
        case .verbs(let batch): return batch.id
        }
    }
}

/// What a photo is uploaded for: each use case has its own specialised prompt.
enum ImportKind: String, CaseIterable, Identifiable {
    case words, phrases, verbs

    var id: String { rawValue }

    var title: String {
        switch self {
        case .words: return "Words"
        case .phrases: return "Phrases"
        case .verbs: return "Verbs"
        }
    }
}

struct ImportView: View {
    @AppStorage(SettingsKey.model) private var model = OpenRouterModels.defaultModel
    @Query private var words: [Word]
    @Query private var phrases: [Phrase]
    @Query private var verbs: [Verb]
    @AppStorage(SettingsKey.importKind) private var kindRaw = ImportKind.words.rawValue
    @AppStorage(SettingsKey.phraseImportWords) private var phraseImportWords = true
    @AppStorage(SettingsKey.phraseImportVerbs) private var phraseImportVerbs = true
    @ObservedObject private var center = ExtractionCenter.shared
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false
    /// Problems before an extraction starts (unreadable image, no key).
    @State private var errorMessage: String?
    @State private var hasAPIKey = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Picker("What you upload", selection: $kindRaw) {
                        ForEach(ImportKind.allCases) { kind in
                            Text(kind.title).tag(kind.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    if importKind == .phrases, let extras = phraseExtrasLabel {
                        Text("\(extras) · change in Settings")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if center.jobs.isEmpty {
                        placeholder
                    }

                    if !hasAPIKey {
                        Label("Set your OpenRouter API key in Settings.", systemImage: "key")
                            .foregroundStyle(.orange)
                    }

                    Button { showCamera = true } label: {
                        Label("Take a photo", systemImage: "camera")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(!hasAPIKey || !UIImagePickerController.isSourceTypeAvailable(.camera))

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Choose from library", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(!hasAPIKey)

                    if let errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }

                    if !center.jobs.isEmpty {
                        jobsList
                    }
                }
                .padding()
            }
            .navigationTitle("Add")
            .onAppear {
                hasAPIKey = Secrets.openRouterKey != nil
                center.isPresentationBlocked = showCamera
            }
            // Reviews of extractions that finish while on another tab wait for this one.
            .onDisappear { center.isPresentationBlocked = true }
            .onChange(of: showCamera) { _, isOpen in
                if isOpen {
                    center.isPresentationBlocked = true
                } else {
                    // Let the camera finish closing before a review sheet slides up.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        if !showCamera { center.isPresentationBlocked = false }
                    }
                }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task { await load(item) }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraPicker(isPresented: $showCamera) { image in extract(image) }
                    .ignoresSafeArea()
            }
            // One sheet at a time: the next review opens once the previous one has closed.
            .sheet(item: $center.currentReview, onDismiss: { center.showNextReview() }) { queued in
                review(queued)
            }
        }
    }

    @ViewBuilder
    private func review(_ queued: QueuedReview) -> some View {
        let jobID = queued.jobID
        switch queued.review {
        case .phrases(let batch):
            ReviewPhrasesView(phrases: batch.phrases) { count in
                center.recordSaved(count == 1 ? "1 phrase saved" : "\(count) phrases saved", for: jobID)
            }
        case .words(let batch):
            ReviewExtractedView(entries: batch.entries) { count, set in
                if count > 0 {
                    center.recordSaved(count == 1 ? "1 word saved" : "\(count) words saved", for: jobID)
                }
                if let set {
                    center.recordSaved("set “\(set.name)” with \(set.wordIDs.count) words", for: jobID)
                }
            }
        case .verbs(let batch):
            ReviewVerbsView(verbs: batch.verbs, skipped: batch.skipped) { count, set in
                if count > 0 {
                    center.recordSaved(count == 1 ? "1 verb saved" : "\(count) verbs saved", for: jobID)
                }
                if let set {
                    center.recordSaved("set “\(set.name)” with \(set.verbIDs.count) verbs", for: jobID)
                }
            }
        }
    }

    private var jobsList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Extractions")
                    .font(.headline)
                Spacer()
                if center.jobs.contains(where: { !$0.isRunning }) {
                    Button("Clear finished") { withAnimation { center.clearFinished() } }
                        .font(.subheadline)
                }
            }
            ForEach(center.jobs) { job in
                ExtractionJobRow(
                    job: job,
                    onRetry: { retry(job.id) },
                    onStop: { center.cancel(job.id) },
                    onRemove: { withAnimation { center.remove(job.id) } }
                )
            }
        }
        .animation(.default, value: center.jobs.map(\.id))
    }

    @ViewBuilder
    private var placeholder: some View {
        Image(systemName: "doc.text.viewfinder")
            .font(.system(size: 80))
            .foregroundStyle(.secondary)
            .padding(.top, 40)
        Text(importHint)
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
    }

    private var importKind: ImportKind { ImportKind(rawValue: kindRaw) ?? .words }

    /// The extra extractions a phrase import runs, nil when both are off.
    private var phraseExtrasLabel: String? {
        switch (phraseImportWords, phraseImportVerbs) {
        case (true, true): return "+ words and verbs"
        case (true, false): return "+ words"
        case (false, true): return "+ verbs"
        case (false, false): return nil
        }
    }

    private var importHint: String {
        switch importKind {
        case .words:
            return "Take a photo of an exercise page: I extract the words to learn, each with its emoji."
        case .phrases:
            return "Take a photo of phrases, idioms or exercises like \"Wie heißt die Frage?\": I extract the phrases, fill in the missing parts and group them by category."
        case .verbs:
            return "Take a photo of a page with verbs (lists, tables, texts): I extract each verb with its present tense and preterite."
        }
    }

    /// The extractions a photo starts for the chosen kind; with Phrases they run in parallel,
    /// each on its own, so one failing does not stop the others.
    private var tasksForPhoto: [ExtractionTask] {
        switch importKind {
        case .words: return [.words(conjugatesVerbs: true)]
        case .verbs: return [.verbs]
        case .phrases:
            // Verbs never go among the words there: they have their own extraction.
            return [.phrases] + (phraseImportWords ? [.words(conjugatesVerbs: false)] : [])
                + (phraseImportVerbs ? [.verbs] : [])
        }
    }

    /// Built when an extraction starts or is retried, so it sees the latest vocabulary.
    private func makeContext() -> ExtractionContext? {
        guard let key = Secrets.openRouterKey else {
            errorMessage = OpenRouterClient.ClientError.missingAPIKey.localizedDescription
            return nil
        }
        return ExtractionContext(
            apiKey: key,
            model: model.trimmed.isEmpty ? OpenRouterModels.defaultModel : model.trimmed,
            wordThemes: words.categories,
            phraseCategories: phrases.categories,
            savedVerbKeys: Set(verbs.map(\.dedupeKey))
        )
    }

    @MainActor
    private func load(_ item: PhotosPickerItem) async {
        defer { pickerItem = nil }
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                errorMessage = "Could not read the image."
                return
            }
            extract(image)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func extract(_ image: UIImage) {
        errorMessage = nil
        guard let context = makeContext() else { return }
        if !center.start(tasksForPhoto, image: image, context: context) {
            errorMessage = "Could not prepare the image."
        }
    }

    private func retry(_ id: UUID) {
        errorMessage = nil
        guard let context = makeContext() else { return }
        center.retry(id, context: context)
    }
}

/// One extraction: photo, what it looks for, an estimated progress bar while it runs,
/// then what it found and saved, or the error with Try again.
struct ExtractionJobRow: View {
    let job: ExtractionJob
    let onRetry: () -> Void
    let onStop: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            thumbnail
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label(job.task.title, systemImage: job.task.systemImage)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    statusIcon
                }
                switch job.status {
                case .running:
                    TimelineView(.periodic(from: job.stepStarted, by: 0.25)) { context in
                        let value = ExtractionProgress.value(step: job.step, of: job.steps,
                                                             elapsed: context.date.timeIntervalSince(job.stepStarted),
                                                             expected: job.stepExpected)
                        VStack(alignment: .leading, spacing: 4) {
                            ProgressView(value: value)
                                .animation(.linear(duration: 0.25), value: value)
                            HStack {
                                Text(job.stepTitle.isEmpty ? "Starting…" : job.stepTitle)
                                Spacer()
                                Text("\(Int(context.date.timeIntervalSince(job.started))) s").monospacedDigit()
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                    }
                    Button("Stop", role: .destructive, action: onStop)
                        .font(.caption)
                        .buttonStyle(.borderless)
                case .failed(let message):
                    ProgressView(value: 1).tint(.red)
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.red)
                    HStack(spacing: 16) {
                        Button("Try again", systemImage: "arrow.clockwise", action: onRetry)
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        Button("Remove", role: .destructive, action: onRemove)
                            .font(.caption)
                            .buttonStyle(.borderless)
                    }
                case .finished:
                    ProgressView(value: 1).tint(.green)
                    if let found = job.found {
                        Text(found + duration).font(.caption).foregroundStyle(.secondary)
                    }
                    if !job.saved.isEmpty {
                        Label(job.saved.joined(separator: " · "), systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }
                ForEach(job.notes, id: \.self) { note in
                    Label(note, systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .contextMenu {
            if job.isRunning {
                Button("Stop", systemImage: "stop.circle", role: .destructive, action: onStop)
            } else {
                Button("Try again", systemImage: "arrow.clockwise", action: onRetry)
                Button("Remove", systemImage: "trash", role: .destructive, action: onRemove)
            }
        }
    }

    private var duration: String {
        guard let end = job.finishedAt else { return "" }
        return " · \(Int(end.timeIntervalSince(job.started))) s"
    }

    @ViewBuilder
    private var thumbnail: some View {
        if let image = job.thumbnail {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            Image(systemName: "photo")
                .frame(width: 52, height: 52)
                .background(Color(uiColor: .tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    @ViewBuilder
    private var statusIcon: some View {
        switch job.status {
        case .running: ProgressView().controlSize(.small)
        case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
        case .finished: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        }
    }
}
