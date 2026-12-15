import LearnCore
import SwiftUI
import UIKit

/// The floating assistant button. It lives in a window of its own above the app, so it stays
/// visible over sheets and full-screen exercises, and touches outside it reach the app below.
@MainActor
final class AssistantOverlay {
    static let shared = AssistantOverlay()

    private var window: UIWindow?

    /// Called once the app's scene is on screen.
    func install() {
        guard window == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        let window = PassThroughWindow(windowScene: scene)
        // Above the app and its sheets, below system alerts.
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        window.backgroundColor = .clear
        window.rootViewController = AssistantOverlayController()
        window.isHidden = false
        self.window = window
    }
}

/// Lets touches through wherever nothing of the overlay is hit.
private final class PassThroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        return hit === rootViewController?.view ? nil : hit
    }
}

private final class PassThroughView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }
}

/// Holds the button, lets it be dragged and snaps it to the nearest side; opens the chat.
private final class AssistantOverlayController: UIViewController {
    private static let size: CGFloat = 58
    private static let margin: CGFloat = 12
    private static let sideKey = "assistantButtonOnLeft"
    private static let heightKey = "assistantButtonHeight"

    private var button: UIHostingController<AssistantButton>!
    private var keyboardTop: CGFloat?
    private var hasPlaced = false

    override func loadView() {
        view = PassThroughView()
        view.backgroundColor = .clear
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        button = UIHostingController(rootView: AssistantButton { [weak self] in self?.openChat() })
        button.view.backgroundColor = .clear
        button.safeAreaRegions = []
        button.view.frame = CGRect(x: 0, y: 0, width: Self.size, height: Self.size)
        addChild(button)
        view.addSubview(button.view)
        button.didMove(toParent: self)
        button.view.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(drag(_:))))

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(keyboardChanged(_:)),
                           name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        center.addObserver(self, selector: #selector(keyboardHidden(_:)),
                           name: UIResponder.keyboardWillHideNotification, object: nil)
        center.addObserver(self, selector: #selector(defaultsChanged),
                           name: UserDefaults.didChangeNotification, object: nil)
        settingsChanged()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if !hasPlaced, view.bounds.height > 0 {
            hasPlaced = true
            place(animated: false)
        }
    }

    override func viewSafeAreaInsetsDidChange() {
        super.viewSafeAreaInsetsDidChange()
        if hasPlaced { place(animated: false) }
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .default }

    // MARK: - Position

    private var isOnLeft: Bool {
        get { UserDefaults.standard.bool(forKey: Self.sideKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.sideKey) }
    }

    /// The button's centre, as a share of the height; above the tab bar by default.
    private var heightShare: CGFloat {
        get {
            let stored = UserDefaults.standard.double(forKey: Self.heightKey)
            return stored > 0 ? CGFloat(stored) : 0.78
        }
        set { UserDefaults.standard.set(Double(newValue), forKey: Self.heightKey) }
    }

    private var allowedY: ClosedRange<CGFloat> {
        let insets = view.safeAreaInsets
        let top = insets.top + Self.margin + Self.size / 2
        var bottom = view.bounds.height - insets.bottom - 56 - Self.size / 2
        if let keyboardTop { bottom = min(bottom, keyboardTop - Self.margin - Self.size / 2) }
        return top...max(top, bottom)
    }

    private func place(animated: Bool) {
        let insets = view.safeAreaInsets
        let x = isOnLeft
            ? insets.left + Self.margin + Self.size / 2
            : view.bounds.width - insets.right - Self.margin - Self.size / 2
        let range = allowedY
        let y = min(max(view.bounds.height * heightShare, range.lowerBound), range.upperBound)
        let move = { self.button.view.center = CGPoint(x: x, y: y) }
        if animated {
            UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.4,
                           options: [.allowUserInteraction], animations: move)
        } else {
            move()
        }
    }

    @objc private func drag(_ gesture: UIPanGestureRecognizer) {
        guard let moving = gesture.view else { return }
        switch gesture.state {
        case .began:
            UIView.animate(withDuration: 0.15) { moving.transform = CGAffineTransform(scaleX: 1.12, y: 1.12) }
        case .changed:
            let translation = gesture.translation(in: view)
            moving.center = CGPoint(x: moving.center.x + translation.x, y: moving.center.y + translation.y)
            gesture.setTranslation(.zero, in: view)
        case .ended, .cancelled, .failed:
            // A flick carries the button to the side it was thrown towards.
            let velocity = gesture.velocity(in: view)
            let projectedX = moving.center.x + velocity.x * 0.15
            isOnLeft = projectedX < view.bounds.width / 2
            heightShare = min(max((moving.center.y + velocity.y * 0.1) / max(view.bounds.height, 1), 0), 1)
            UIView.animate(withDuration: 0.15) { moving.transform = .identity }
            place(animated: true)
        default:
            break
        }
    }

    @objc private func keyboardChanged(_ note: Notification) {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        let local = view.convert(frame, from: nil)
        keyboardTop = local.minY < view.bounds.height ? local.minY : nil
        place(animated: true)
    }

    @objc private func keyboardHidden(_ note: Notification) {
        keyboardTop = nil
        place(animated: true)
    }

    @objc private func defaultsChanged() {
        DispatchQueue.main.async { [weak self] in self?.settingsChanged() }
    }

    private func settingsChanged() {
        let visible = UserDefaults.standard.object(forKey: SettingsKey.showAssistantButton) as? Bool ?? true
        if button.view.isHidden == visible { button.view.isHidden = !visible }
    }

    // MARK: - Chat

    private func openChat() {
        guard presentedViewController == nil else { return }
        let screen = AssistantContextStore.shared.current
        let chat = UIHostingController(rootView: AssistantChatSheet(screen: screen))
        chat.modalPresentationStyle = .pageSheet
        if let sheet = chat.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = true
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        present(chat, animated: true)
    }
}

/// The round button: it breathes gently and bounces when the screen it can see changes.
private struct AssistantButton: View {
    let action: () -> Void

    @ObservedObject private var store = AssistantContextStore.shared
    @State private var glows = false

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                Circle()
                    .stroke(.white.opacity(glows ? 0.0 : 0.5), lineWidth: 2)
                    .scaleEffect(glows ? 1.25 : 0.95)
                Image(systemName: "sparkles")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.bounce, value: store.current.title)
            }
            .padding(2)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ask the assistant about \(store.current.title)")
        .onAppear {
            withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false)) { glows = true }
        }
    }
}

/// The chat opened by the button: one conversation across the app, with the screen it was opened from.
private struct AssistantChatSheet: View {
    let screen: AssistantScreen

    @ObservedObject private var store = AssistantContextStore.shared

    var body: some View {
        NavigationStack {
            TutorChatView(chat: chat, isSheet: true)
        }
    }

    private var chat: TutorChat {
        let screen = self.screen
        return TutorChat(
            intro: "I can see: \(screen.title). Ask about it, about German or about the app, in Italian or English.",
            suggestions: AssistantPrompt.suggestions(for: screen),
            messages: store.messages,
            allowsPhotos: true,
            clearMessage: "The questions and answers of this conversation are removed.",
            append: { message in AssistantContextStore.shared.messages.append(message) },
            clear: {
                let store = AssistantContextStore.shared
                GrammarChatImageStore.delete(store.messages.compactMap(\.imageName))
                store.messages = []
            },
            answer: { key, history in
                try await OpenRouterClient(apiKey: key, model: OpenRouterModels.grammarModel())
                    .tutorChat(system: AssistantPrompt.system(screen: screen), history: history)
            },
            title: "Assistant"
        )
    }
}
