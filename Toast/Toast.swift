/// Toast — a production-ready iOS toast notification library.
///
/// Toast provides transient, non-blocking feedback notifications that feel
/// unmistakably Apple-native. It is designed for iOS 17+ apps that demand
/// visual quality, accessibility compliance, and engineering correctness.
///
/// ## Quick Start
///
/// 1. Install the host modifier at the top of your scene view:
/// ```swift
/// ContentView()
///     .toastHost()
/// ```
///
/// 2. Show a toast from anywhere:
/// ```swift
/// // From a view model or async action:
/// await ToastManager.shared.show(.success, title: "Saved")
///
/// // From a SwiftUI view:
/// @Environment(\.toastManager) var toastManager
/// toastManager.show(.error, title: "Upload failed", subtitle: "Check your connection")
/// ```
///
/// ## Public Surface
///
/// - ``ToastKind`` — `.success`, `.warning`, `.error`, `.info`
/// - ``ToastItem`` — core value type for a toast notification
/// - ``ToastDuration`` — `.default`, `.short`, `.standard`, `.long`, `.indefinite`, `.custom(_:)`
/// - ``ToastPosition`` — `.bottom` (default), `.center`, `.top`
/// - ``ToastManager`` — show, dismiss, and cancel toasts per scene
/// - `View.toastHost()` — modifier to install toast infrastructure
/// - `View.toast(item:)` — modifier for binding-driven presentation
/// - `EnvironmentValues.toastManager` — environment access to the scene manager

@_exported import Foundation

// Re-export the types that form the public API.
// All public types are declared in their respective files with `public` access.
// This file documents the module's intent and exported surface.
