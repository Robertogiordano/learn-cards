import LearnCore
import SwiftUI

/// What is on screen right now, for the floating assistant. Each screen publishes a short
/// description with `.assistantContext(_:)`; the most recently shown one wins, and when it
/// goes away the screen below it takes over again.
@MainActor
final class AssistantContextStore: ObservableObject {
    static let shared = AssistantContextStore()

    @Published private var stack: [(id: UUID, screen: AssistantScreen)] = []
    /// The conversation goes on across screens until cleared (memory only).
    @Published var messages: [GrammarChatMessage] = []

    var current: AssistantScreen { stack.last?.screen ?? .app }

    func push(_ id: UUID, _ screen: AssistantScreen) {
        if let index = stack.firstIndex(where: { $0.id == id }) {
            stack[index].screen = screen
        } else {
            stack.append((id, screen))
        }
    }

    func remove(_ id: UUID) {
        stack.removeAll { $0.id == id }
    }
}

private struct AssistantContextModifier: ViewModifier {
    let screen: AssistantScreen
    @State private var id = UUID()

    func body(content: Content) -> some View {
        content
            .onAppear { AssistantContextStore.shared.push(id, screen) }
            .onChange(of: screen) { _, updated in AssistantContextStore.shared.push(id, updated) }
            .onDisappear { AssistantContextStore.shared.remove(id) }
    }
}

extension View {
    /// Tells the floating assistant what this screen shows.
    func assistantContext(_ screen: AssistantScreen) -> some View {
        modifier(AssistantContextModifier(screen: screen))
    }

    func assistantContext(_ title: String, details: String = "", suggestions: [String] = []) -> some View {
        assistantContext(AssistantScreen(title: title, details: details, suggestions: suggestions))
    }
}
