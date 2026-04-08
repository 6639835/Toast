import UIKit

/// Fires haptic feedback appropriate for a toast kind.
///
/// Haptics degrade gracefully: if the device lacks a Taptic Engine or the
/// user has disabled haptics in Settings > Sounds & Haptics, the system
/// silently swallows the request.
@MainActor
final class ToastHaptics {

    private var generator: UINotificationFeedbackGenerator?

    /// Prepare the generator to minimize latency on first presentation.
    func prepare() {
        let gen = UINotificationFeedbackGenerator()
        gen.prepare()
        generator = gen
    }

    /// Fire the haptic notification appropriate for a toast kind.
    func fire(for kind: ToastKind) {
        let gen = generator ?? UINotificationFeedbackGenerator()
        gen.notificationOccurred(kind.notificationFeedbackType)
        generator = nil  // Release after use; re-prepare on next toast.
    }
}

// MARK: - UIKit Mapping

private extension ToastKind {
    var notificationFeedbackType: UINotificationFeedbackGenerator.FeedbackType {
        switch self {
        case .success:
            .success
        case .warning:
            .warning
        case .error:
            .error
        case .info:
            .warning  // Info maps to warning — no "info" haptic in UIKit.
        }
    }
}
