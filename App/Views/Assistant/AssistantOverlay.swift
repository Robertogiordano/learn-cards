import LearnCore
import SwiftUI
import UIKit

/// The floating assistant button. It lives in a small window of its own, exactly as big as the
/// button, above the app: it stays visible over sheets and full-screen exercises, and since the
/// window covers nothing but the button, every other touch reaches the app as usual.
@MainActor
final class AssistantOverlay: NSObject {
    static let shared = AssistantOverlay()

    /// The window: the button plus room for its glow.
    private static let side: CGFloat = 72
    private static let margin: CGFloat = 6
    private static let sideKey = "assistantButtonOnLeft"
    private static let heightKey = "assistantButtonHeight"

    private var window: UIWindow?
    private weak var scene: UIWindowScene?
    private var keyboardTop: CGFloat?
    private var isChatOpen = false

    /// Called once the app's scene is on screen.
    func install() {
        guard window == nil else { return }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        self.scene = scene

        let host = UIHostingController(rootView: AssistantButton { [weak self] in self?.openChat() })
        host.view.backgroundColor = .clear
        host.safeAreaRegions = []
        host.view.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(drag(_:))))

        let window = UIWindow(windowScene: scene)
        // Above the app and its sheets, below system alerts.
        window.windowLevel = UIWindow.Level(rawValue: UIWindow.Level.normal.rawValue + 1)
        window.backgroundColor = .clear
        window.rootViewController = host
        window.frame = CGRect(x: 0, y: 0, width: Self.side, height: Self.side)
        self.window = window
        place(animated: false)

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(keyboardChanged(_:)),
                           name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
        center.addObserver(self, selector: #selector(keyboardHidden(_:)),
                           name: UIResponder.keyboardWillHideNotification, object: nil)
        center.addObserver(self, selector: #selector(defaultsChanged),
                           name: UserDefaults.didChangeNotification, object: nil)
        updateVisibility()
    }

    // MARK: - Position

    /// The app's own window, for the screen size, safe area and presenting the chat.
    private var appWindow: UIWindow? {
        guard let scene else { return nil }
        let others = scene.windows.filter { $0 !== window && !$0.isHidden && $0.windowLevel == .normal }
        return others.first(where: \.isKeyWindow) ?? others.first
    }

    private var bounds: CGRect { appWindow?.bounds ?? scene?.screen.bounds ?? .zero }

    private var insets: UIEdgeInsets { appWindow?.safeAreaInsets ?? .zero }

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

    private func place(animated: Bool) {
        guard let window else { return }
        let bounds = self.bounds
        guard bounds.height > 0 else { return }
        let insets = self.insets
        let half = Self.side / 2
        let x = isOnLeft ? insets.left + Self.margin + half : bounds.width - insets.right - Self.margin - half
        let top = insets.top + Self.margin + half
        var bottom = bounds.height - insets.bottom - 50 - half
        if let keyboardTop { bottom = min(bottom, keyboardTop - Self.margin - half) }
        let y = min(max(bounds.height * heightShare, top), max(top, bottom))
        let frame = CGRect(x: x - half, y: y - half, width: Self.side, height: Self.side)
        if animated {
            UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.4,
                           options: [.allowUserInteraction]) { window.frame = frame }
        } else {
            window.frame = frame
        }
    }

    @objc private func drag(_ gesture: UIPanGestureRecognizer) {
        guard let window, let button = gesture.view else { return }
        switch gesture.state {
        case .began:
            UIView.animate(withDuration: 0.15) { button.transform = CGAffineTransform(scaleX: 1.1, y: 1.1) }
        case .changed:
            // Measured in the app's window, which stays still while this one follows the finger.
            let translation = gesture.translation(in: appWindow)
            window.center = CGPoint(x: window.center.x + translation.x, y: window.center.y + translation.y)
            gesture.setTranslation(.zero, in: appWindow)
        case .ended, .cancelled, .failed:
            // A flick carries the button to the side it was thrown towards.
            let velocity = gesture.velocity(in: appWindow)
            let bounds = self.bounds
            isOnLeft = window.center.x + velocity.x * 0.15 < bounds.width / 2
            heightShare = min(max((window.center.y + velocity.y * 0.1) / max(bounds.height, 1), 0), 1)
            UIView.animate(withDuration: 0.15) { button.transform = .identity }
            place(animated: true)
        default:
            break
        }
    }

    @objc private func keyboardChanged(_ note: Notification) {
        guard let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
        keyboardTop = frame.minY < bounds.height ? frame.minY : nil
        place(animated: true)
    }

    @objc private func keyboardHidden(_ note: Notification) {
        keyboardTop = nil
        place(animated: true)
    }

    @objc private func defaultsChanged() {
        DispatchQueue.main.async { [weak self] in self?.updateVisibility() }
    }

    private func updateVisibility() {
        let enabled = UserDefaults.standard.object(forKey: SettingsKey.showAssistantButton) as? Bool ?? true
        let hidden = !enabled || isChatOpen
        if window?.isHidden != hidden { window?.isHidden = hidden }
        if !hidden { place(animated: false) }
    }

    // MARK: - Chat

    /// The chat is a sheet of the app itself, over whatever is on screen; the button hides meanwhile.
    private func openChat() {
        guard !isChatOpen, var top = appWindow?.rootViewController else { return }
        while let presented = top.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        let screen = AssistantContextStore.shared.current
        let chat = AssistantChatController(rootView: AssistantChatSheet(screen: screen))
        chat.onClose = { [weak self] in
            self?.isChatOpen = false
            self?.updateVisibility()
        }
        chat.modalPresentationStyle = .pageSheet
        if let sheet = chat.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = true
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        isChatOpen = true
        updateVisibility()
        top.present(chat, animated: true)
    }
}

/// The chat sheet; tells the overlay when it is gone, however it was closed.
private final class AssistantChatController: UIHostingController<AssistantChatSheet> {
    var onClose: (() -> Void)?

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isBeingDismissed || presentingViewController == nil {
            onClose?()
            onClose = nil
        }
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
            .frame(width: 58, height: 58)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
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
