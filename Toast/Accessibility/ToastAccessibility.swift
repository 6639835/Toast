import UIKit

/// Posts VoiceOver announcements for toast presentation.
///
/// Announcements respect the system accessibility state — if VoiceOver
/// is not running, `UIAccessibility.post` is a no-op with negligible cost.
enum ToastAccessibility {

    /// Post a VoiceOver announcement for an incoming toast.
    ///
    /// The announcement is constructed from the toast's semantic content:
    /// kind label, title, and optional subtitle. The kind prefix grounds
    /// the announcement with context for non-sighted users.
    @MainActor
    static func announce(_ item: ToastItem) {
        let kindLabel = item.kind.accessibilityLabel
        let message: String
        if let subtitle = item.subtitle, !subtitle.isEmpty {
            message = "\(kindLabel). \(item.title). \(subtitle)"
        } else {
            message = "\(kindLabel). \(item.title)"
        }

        // Use `.announcement` for transient, non-interruptive toasts.
        // This maps naturally to how Apple's own transient feedback works.
        UIAccessibility.post(
            notification: .announcement,
            argument: NSAttributedString(
                string: message,
                attributes: [
                    .accessibilitySpeechQueueAnnouncement: true  // Queue behind current speech.
                ]
            )
        )
    }
}

// MARK: - Private Extension

private extension ToastKind {
    var accessibilityLabel: String {
        switch self {
        case .success:
            NSLocalizedString("toast.accessibility.success", bundle: .toast, comment: "Success notification")
        case .warning:
            NSLocalizedString("toast.accessibility.warning", bundle: .toast, comment: "Warning notification")
        case .error:
            NSLocalizedString("toast.accessibility.error", bundle: .toast, comment: "Error notification")
        case .info:
            NSLocalizedString("toast.accessibility.info", bundle: .toast, comment: "Info notification")
        }
    }
}
