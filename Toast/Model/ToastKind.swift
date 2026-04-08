import Foundation

/// Semantic kind of a toast, determining icon, haptic feedback, and default duration.
public enum ToastKind: Hashable, Sendable {
    case success
    case warning
    case error
    case info

    /// Default SF Symbol icon name for this kind.
    var defaultIconName: String {
        switch self {
        case .success:
            "checkmark.circle.fill"
        case .warning:
            "exclamationmark.circle.fill"
        case .error:
            "xmark.circle.fill"
        case .info:
            "info.circle.fill"
        }
    }

    /// Default duration for auto-dismiss, accounting for content complexity.
    var defaultDuration: TimeInterval {
        switch self {
        case .success, .info:
            3.0
        case .warning, .error:
            4.0
        }
    }
}
