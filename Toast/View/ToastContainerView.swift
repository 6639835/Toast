import SwiftUI
import UIKit

// MARK: - Animation Constants

private enum ToastAnimation {
    /// Spring for entry. Feels snappy and system-like without bounce theatrics.
    static let entry = Animation.spring(response: 0.35, dampingFraction: 0.82)

    /// Spring for dismissal. Slightly faster than entry feels clean.
    static let exit = Animation.spring(response: 0.28, dampingFraction: 0.88)

    /// Reduce Motion alternative: simple opacity fade. No translation.
    static let reducedEntry = Animation.easeInOut(duration: 0.25)
    static let reducedExit = Animation.easeIn(duration: 0.18)
}

// MARK: - ToastContainerView

/// Positions and animates a `ToastView` according to the active position,
/// adapting to the device's safe area insets and Reduce Motion preference.
///
/// This view is hosted in the overlay window's root SwiftUI view. It observes
/// `currentItem` from the presenter and drives all presentation transitions.
struct ToastContainerView: View {

    /// The item to display. Nil means no toast is visible.
    let currentItem: ToastItem?

    /// Dismiss callback forwarded to the toast view.
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let item = currentItem {
                    positioned(toast: item, safeArea: proxy.safeAreaInsets)
                        .transition(transition(for: item.position))
                        .id(item.id)  // Force view replacement on item change.
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(currentItem != nil)
        }
        .animation(
            currentItem != nil
                ? (reduceMotion ? ToastAnimation.reducedEntry : ToastAnimation.entry)
                : (reduceMotion ? ToastAnimation.reducedExit : ToastAnimation.exit),
            value: currentItem?.id
        )
        // Expand to fill the full screen so GeometryReader reports full insets.
        .ignoresSafeArea(edges: .all)
        .allowsHitTesting(currentItem != nil)
    }

    // MARK: - Positioning

    @ViewBuilder
    private func positioned(toast item: ToastItem, safeArea: EdgeInsets) -> some View {
        VStack(spacing: 0) {
            switch item.position {
            case .top:
                // Respect status bar / Dynamic Island / notch safe area.
                toastView(for: item)
                    .padding(.top, safeArea.top + 4)
                Spacer()
            case .center:
                Spacer()
                toastView(for: item)
                Spacer()
            case .bottom:
                Spacer()
                toastView(for: item)
                    // Clear home indicator safe area.
                    .padding(.bottom, safeArea.bottom + 4)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(true)
    }

    private func toastView(for item: ToastItem) -> some View {
        ToastView(item: item, onDismiss: onDismiss)
    }

    // MARK: - Transitions

    private func transition(for position: ToastPosition) -> AnyTransition {
        if reduceMotion {
            return AnyTransition.opacity
        }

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

#Preview("Bottom position") {
    ToastContainerView(
        currentItem: ToastItem(kind: .success, title: "Saved", subtitle: "Your changes were saved"),
        onDismiss: {}
    )
}

#Preview("Top position") {
    ToastContainerView(
        currentItem: ToastItem(kind: .error, title: "No connection", position: .top),
        onDismiss: {}
    )
}
