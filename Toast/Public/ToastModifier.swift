import SwiftUI
import UIKit

// MARK: - .toastHost() modifier

/// Installs the toast infrastructure for a view hierarchy.
///
/// Place `.toastHost()` once, high in the view tree (e.g., on the root `ContentView`
/// or the root scene view). This sets up the scene-bound `ToastManager` and injects
/// it into the SwiftUI environment for child views to access.
///
/// ```swift
/// @main
/// struct MyApp: App {
///     var body: some Scene {
///         WindowGroup {
///             ContentView()
///                 .toastHost()
///         }
///     }
/// }
/// ```
@MainActor
public struct ToastHostModifier: ViewModifier {

    public func body(content: Content) -> some View {
        content
            .environment(\.toastManager, ToastManager.shared)
    }
}

// MARK: - .toast() modifier (binding-driven)

/// A lightweight modifier for presenting a single toast triggered by a binding.
///
/// Suitable for screens that need simple local toast feedback.
/// The binding is cleared immediately after the toast is enqueued.
///
/// ```swift
/// @State private var toastItem: ToastItem?
///
/// Button("Save") {
///     toastItem = ToastItem(kind: .success, title: "Saved")
/// }
/// .toast(item: $toastItem)
/// ```
@MainActor
public struct ToastBindingModifier: ViewModifier {

    @Binding var item: ToastItem?

    public func body(content: Content) -> some View {
        content
            .onChange(of: item?.id) { _, _ in
                guard let toastItem = item else { return }
                ToastManager.shared.show(toastItem)
                item = nil
            }
    }
}

// MARK: - View Extensions

public extension View {

    /// Install the toast host for this view hierarchy. Call once at the scene root.
    @MainActor
    func toastHost() -> some View {
        modifier(ToastHostModifier())
    }

    /// Present a toast when `item` becomes non-nil.
    @MainActor
    func toast(item: Binding<ToastItem?>) -> some View {
        modifier(ToastBindingModifier(item: item))
    }
}

// MARK: - Environment Key

/// Environment key for accessing the scene-bound `ToastManager`.
///
/// Default is `nil` — install `.toastHost()` to populate this in your view hierarchy.
private struct ToastManagerKey: EnvironmentKey {
    nonisolated static let defaultValue: ToastManager? = nil
}

public extension EnvironmentValues {
    /// The `ToastManager` bound to the current scene.
    ///
    /// Only non-nil when `.toastHost()` has been installed in the hierarchy.
    var toastManager: ToastManager? {
        get { self[ToastManagerKey.self] }
        set { self[ToastManagerKey.self] = newValue }
    }
}
