import UIKit
import SwiftUI

// MARK: - ToastManager

/// The primary entry point for triggering toasts programmatically.
///
/// `ToastManager` is bound to a `UIWindowScene` and manages the full toast
/// lifecycle for that scene: queueing, deduplication, timing, haptics, and
/// accessibility announcements.
///
/// ## Usage
///
/// In a scene-based app, obtain a manager from `ToastManager.manager(for:)`.
/// For single-scene apps, use the `shared` convenience accessor.
///
/// ```swift
/// // From a view model or action handler:
/// await ToastManager.shared.show(.success, title: "Saved")
///
/// // From a SwiftUI view (via modifier):
/// .toastHost()
/// ```
@MainActor
public final class ToastManager {

    // MARK: - Per-Scene Registry

    /// Per-scene manager storage. Keyed by `ObjectIdentifier` of the `UIWindowScene`.
    private static var registry: [ObjectIdentifier: ToastManager] = [:]

    /// Retrieve or create the manager for a given scene.
    public static func manager(for scene: UIWindowScene) -> ToastManager {
        let key = ObjectIdentifier(scene)
        if let existing = registry[key] {
            return existing
        }
        let manager = ToastManager(scene: scene)
        registry[key] = manager
        return manager
    }

    /// Convenience accessor for the first connected foreground scene.
    ///
    /// Appropriate for single-scene applications. In multi-scene environments,
    /// prefer `manager(for:)` with the correct scene.
    public static var shared: ToastManager {
        guard let scene = UIApplication.shared.connectedScenes
            .first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene
            ?? UIApplication.shared.connectedScenes.first as? UIWindowScene
        else {
            preconditionFailure("ToastManager.shared: no connected UIWindowScene found. Use manager(for:) in multi-scene apps.")
        }
        return manager(for: scene)
    }

    /// Remove the manager for a scene when it disconnects.
    public static func removeManager(for scene: UIWindowScene) {
        let key = ObjectIdentifier(scene)
        registry[key]?.presenter.tearDown()
        registry.removeValue(forKey: key)
    }

    // MARK: - Instance State

    private let queue = ToastQueue()
    private let presenter: ToastWindowPresenter

    // MARK: - Initializer

    private init(scene: UIWindowScene) {
        self.presenter = ToastWindowPresenter(scene: scene)

        // Wire the queue's state change callback to the presenter.
        // The callback is @MainActor-isolated, matching the presenter.
        Task { [weak self] in
            guard let self else { return }
            await queue.setStateChange { [weak self] item in
                guard let self else { return }
                if let item {
                    self.presenter.show(item)
                } else {
                    self.presenter.hide()
                }
            }
        }

        // Install the dismiss action into the presentation state.
        presenter.setDismissAction { [weak self] in
            self?.dismissCurrent()
        }
    }

    // MARK: - Public Show API

    /// Show a fully configured `ToastItem`.
    public func show(_ item: ToastItem) {
        Task { await queue.enqueue(item) }
    }

    /// Show a toast with semantic convenience.
    ///
    /// - Parameters:
    ///   - kind: Semantic type. Determines icon, haptic, and default duration.
    ///   - title: Short primary label.
    ///   - subtitle: Optional secondary context.
    ///   - duration: Auto-dismiss policy. Defaults to kind-appropriate timing.
    ///   - position: On-screen position. Defaults to `.bottom`.
    public func show(
        _ kind: ToastKind,
        title: String,
        subtitle: String? = nil,
        duration: ToastDuration = .default,
        position: ToastPosition = .bottom
    ) {
        show(ToastItem(
            kind: kind,
            title: title,
            subtitle: subtitle,
            duration: duration,
            position: position
        ))
    }

    // MARK: - Dismiss API

    /// Dismiss the currently visible toast immediately.
    public func dismissCurrent() {
        Task { await queue.dismissCurrent() }
    }

    /// Dismiss a specific toast by ID.
    public func dismiss(id: UUID) {
        Task { await queue.dismiss(id: id) }
    }

    /// Cancel all pending and visible toasts.
    public func cancelAll() {
        Task { await queue.cancelAll() }
    }
}

// MARK: - Queue State Change Hook

/// Extends `ToastQueue` to expose a method for setting the state change handler.
/// This avoids exposing the mutable `onStateChange` property publicly.
extension ToastQueue {
    func setStateChange(_ handler: @escaping @MainActor @Sendable (ToastItem?) -> Void) {
        onStateChange = handler
    }
}
