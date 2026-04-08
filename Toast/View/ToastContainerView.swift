import SwiftUI
import UIKit
import Combine

// MARK: - Animation Constants

private enum ToastAnimation {
    static let entry = Animation.spring(response: 0.35, dampingFraction: 0.82)
    static let exit = Animation.spring(response: 0.28, dampingFraction: 0.88)
    static let reducedEntry = Animation.easeInOut(duration: 0.25)
    static let reducedExit = Animation.easeIn(duration: 0.18)
}

// MARK: - Positioning Constants

private enum ToastSpacing {
    /// Clearance above the bottom safe area.
    ///
    /// ~20pt above the home-indicator inset matches first-party Apple apps
    /// ("Copied", "Saved to Photos", "Added to Library").
    static let bottomClearance: CGFloat = 20

    /// Clearance below the top safe area.
    ///
    /// `safeAreaInsets.top` already reaches the bottom of the Dynamic Island
    /// (≈59 pt on Pro models). An extra 20 pt gives 79 pt from the physical
    /// top edge, creating a clear visual gap below the island.
    static let topClearance: CGFloat = 20

    /// Clearance above the software keyboard.
    static let keyboardClearance: CGFloat = 8
}

// MARK: - Safe Area Preference Key

/// Captures live safe area insets from a view that is NOT inside an
/// `ignoresSafeArea` context, so they reflect the actual device safe areas.
private struct SafeAreaInsetsKey: PreferenceKey {
    static let defaultValue: EdgeInsets = EdgeInsets()
    static func reduce(value: inout EdgeInsets, nextValue: () -> EdgeInsets) {
        value = nextValue()
    }
}

// MARK: - Keyboard Height Observer

/// Tracks the visible keyboard height by listening to UIKit frame notifications.
///
/// The overlay window does not participate in SwiftUI automatic keyboard
/// avoidance, so the container handles keyboard displacement manually.
@MainActor
private final class KeyboardObserver: ObservableObject {

    @Published private(set) var keyboardHeight: CGFloat = 0

    private var cancellables: Set<AnyCancellable> = []

    init() {
        NotificationCenter.default.publisher(
            for: UIResponder.keyboardWillChangeFrameNotification
        )
        .sink { [weak self] notification in self?.handleKeyboardFrame(notification) }
        .store(in: &cancellables)

        NotificationCenter.default.publisher(
            for: UIResponder.keyboardWillHideNotification
        )
        .sink { [weak self] _ in
            withAnimation(ToastAnimation.entry) { self?.keyboardHeight = 0 }
        }
        .store(in: &cancellables)
    }

    private func handleKeyboardFrame(_ notification: Notification) {
        guard let frame = notification.userInfo?[
            UIResponder.keyboardFrameEndUserInfoKey
        ] as? CGRect else { return }

        let height = max(0, UIScreen.main.bounds.height - frame.minY)
        withAnimation(ToastAnimation.entry) { keyboardHeight = height }
    }
}

// MARK: - ToastContainerView

/// Positions and animates a `ToastView`, adapting to safe area insets,
/// keyboard visibility, and Reduce Motion preference.
///
/// ## Safe Area Strategy
///
/// The overlay window fills the full screen via `.ignoresSafeArea`, but a
/// `GeometryReader` placed in the *background* — before safe area is ignored —
/// reads the true device insets via a preference key. The main overlay content
/// then uses those captured values to position toasts correctly, including
/// below the Dynamic Island on Pro models.
struct ToastContainerView: View {

    let currentItem: ToastItem?
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var keyboard = KeyboardObserver()

    /// Captured from the background reader; reflects actual device safe area.
    @State private var safeArea: EdgeInsets = EdgeInsets()

    var body: some View {
        Color.clear
            // 1. Background reader: lives INSIDE the safe area, so GeometryReader
            //    reports the real insets (non-zero on Dynamic Island / notch devices).
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(
                        key: SafeAreaInsetsKey.self,
                        value: proxy.safeAreaInsets
                    )
                }
            }
            .onPreferenceChange(SafeAreaInsetsKey.self) { safeArea = $0 }
            // 2. Overlay: expands to full screen and positions toasts using the
            //    safe area values captured above.
            .overlay {
                ZStack {
                    if let item = currentItem {
                        positioned(toast: item)
                            .transition(transition(for: item.position))
                            .id(item.id)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(edges: .all)
            }
            .animation(
                currentItem != nil
                    ? (reduceMotion ? ToastAnimation.reducedEntry : ToastAnimation.entry)
                    : (reduceMotion ? ToastAnimation.reducedExit : ToastAnimation.exit),
                value: currentItem?.id
            )
            // Disable hit testing on the full-screen container — touches must
            // only be intercepted by the toast view itself (via PassThroughWindow).
            .allowsHitTesting(false)
    }

    // MARK: - Positioning

    @ViewBuilder
    private func positioned(toast item: ToastItem) -> some View {
        VStack(spacing: 0) {
            switch item.position {
            case .top:
                ToastView(item: item, onDismiss: onDismiss)
                    .padding(.top, safeArea.top + ToastSpacing.topClearance)
                    .allowsHitTesting(true)
                Spacer().allowsHitTesting(false)
            case .center:
                Spacer().allowsHitTesting(false)
                ToastView(item: item, onDismiss: onDismiss)
                    .allowsHitTesting(true)
                Spacer().allowsHitTesting(false)
            case .bottom:
                Spacer().allowsHitTesting(false)
                ToastView(item: item, onDismiss: onDismiss)
                    .padding(.bottom, bottomPadding)
                    .allowsHitTesting(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
    }

    /// Bottom offset, rising above the keyboard when it is visible.
    private var bottomPadding: CGFloat {
        keyboard.keyboardHeight > 0
            ? keyboard.keyboardHeight + ToastSpacing.keyboardClearance
            : safeArea.bottom + ToastSpacing.bottomClearance
    }

    // MARK: - Transitions

    private func transition(for position: ToastPosition) -> AnyTransition {
        if reduceMotion { return .opacity }
        switch position {
        case .bottom:
            return .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .bottom).combined(with: .opacity)
            )
        case .top:
            return .asymmetric(
                insertion: .move(edge: .top).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity)
            )
        case .center:
            return .asymmetric(
                insertion: .scale(scale: 0.92).combined(with: .opacity),
                removal: .scale(scale: 0.92).combined(with: .opacity)
            )
        }
    }
}

// MARK: - Preview

#Preview("Bottom") {
    ToastContainerView(
        currentItem: ToastItem(kind: .success, title: "Saved", subtitle: "Your changes were saved"),
        onDismiss: {}
    )
}

#Preview("Top") {
    ToastContainerView(
        currentItem: ToastItem(kind: .error, title: "No connection", position: .top),
        onDismiss: {}
    )
}
