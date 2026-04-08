import Foundation

// MARK: - Bundle Extension

/// Provides a stable reference to the Toast framework bundle for localized string lookup.
///
/// In SPM packages, `Bundle.module` is synthesized automatically.
/// In Xcode framework targets, we locate the bundle by class reference, which works
/// in both static and dynamic framework configurations.
extension Bundle {
    static let toast: Bundle = {
        // `ToastBundleLocator` is defined in this file — its bundle is the Toast framework bundle.
        Bundle(for: ToastBundleLocator.self)
    }()
}

/// Private class used solely as a reference point for bundle location.
private final class ToastBundleLocator {}
