import SwiftUI
import UIKit
import Combine

// MARK: - Pass-Through Window

/// A `UIWindow` subclass that forwards touches to the window below it
/// for any area not occupied by interactive toast content.
///
/// This is the correct approach for a non-blocking overlay: the window
/// exists above all other windows but only intercepts touches that land
/// on the active toast. All other touches fall through to the app normally.
final class PassThroughWindow: UIWindow {

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hitView = super.hitTest(point, with: event) else { return nil }
        // If the hit view is the root hosting controller's view itself
        // (i.e., nothing in the content hierarchy wants the touch), return nil
        // to pass the touch to the next window.
        return hitView === self.rootViewController?.view ? nil : hitView
    }
}

// MARK: - ToastOverlayRootView

/// Root SwiftUI view embedded in the overlay window.
///
/// Fills the full screen and delegates all rendering to `ToastContainerView`.
/// `ignoresSafeArea()` ensures the container can position content precisely
/// relative to safe area insets from within `ToastContainerView`.
private struct ToastOverlayRootView: View {

    @ObservedObject var state: ToastPresentationState

    var body: some View {
        // The container occupies the full screen including safe areas so it can
        // position toasts relative to device edges. The container itself manages
        // safe-area-aware padding for content placement.
        ToastContainerView(
            currentItem: state.currentItem,
            onDismiss: state.dismissAction
        )
    }
}

// MARK: - Presentation State

/// Observable object bridging the actor-isolated queue to the SwiftUI render loop.
@MainActor
final class ToastPresentationState: ObservableObject {

    @Published private(set) var currentItem: ToastItem?
    var dismissAction: () -> Void = {}

    func update(item: ToastItem?) {
        withAnimation {
            currentItem = item
        }
    }
}

// MARK: - ToastWindowPresenter

/// Manages a dedicated `PassThroughWindow` overlaid on a specific `UIWindowScene`.
///
/// Architecture rationale:
/// Pure SwiftUI overlay modifiers (`.overlay`, `.ZStack`) are trapped below
/// any presented sheet, full-screen cover, or navigation push within the same
/// view hierarchy. A UIKit `UIWindow` at a higher `windowLevel` sits above
/// all of these, ensuring toasts are always visible regardless of what the app
/// presents. This is the same approach used by system-level overlays (status bar,
/// Siri, etc.) and is the correct, robust solution for this class of UI.
@MainActor
final class ToastWindowPresenter {

    // MARK: - State

    private weak var scene: UIWindowScene?
    private var overlayWindow: PassThroughWindow?
    private let presentationState = ToastPresentationState()
    private let haptics = ToastHaptics()

    // MARK: - Initializer

    init(scene: UIWindowScene) {
        self.scene = scene
        setupWindow(in: scene)
    }

    // MARK: - Public Interface

    /// Show a toast item. Called by the queue actor when an item becomes current.
    func show(_ item: ToastItem) {
        haptics.fire(for: item.kind)
        ToastAccessibility.announce(item)
        presentationState.update(item: item)
    }

    /// Hide the currently presented toast.
    func hide() {
        presentationState.update(item: nil)
    }

    // MARK: - Window Setup

    private func setupWindow(in scene: UIWindowScene) {
        let state = presentationState
        let window = PassThroughWindow(windowScene: scene)
        window.windowLevel = .alert + 1  // Above alerts to be safe; below system overlays.
        window.backgroundColor = .clear
        window.isUserInteractionEnabled = true

        let hostingController = UIHostingController(
            rootView: ToastOverlayRootView(state: state)
        )
        hostingController.view.backgroundColor = .clear
        hostingController.view.isUserInteractionEnabled = true

        window.rootViewController = hostingController
        window.makeKeyAndVisible()
        // Immediately resign key status — we don't want to steal keyboard focus.
        window.resignKey()
        window.isHidden = false

        overlayWindow = window
    }

    /// Install the dismiss callback invoked when the user taps the toast.
    func setDismissAction(_ action: @escaping () -> Void) {
        presentationState.dismissAction = action
    }

    /// Tear down the overlay window, e.g., when a scene disconnects.
    func tearDown() {
        overlayWindow?.isHidden = true
        overlayWindow = nil
    }
}
