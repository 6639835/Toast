import Foundation

/// The core value type representing a single toast notification.
///
/// `ToastItem` is immutable and Sendable. Presentation state is managed
/// separately by `ToastQueue` and `ToastWindowPresenter`.
public struct ToastItem: Identifiable, Sendable {

    // MARK: - Public Properties

    public let id: UUID

    /// Semantic kind: success, warning, error, or info.
    public let kind: ToastKind

    /// Primary label. Kept concise — ideally under 40 characters.
    public let title: String

    /// Optional secondary label providing additional context.
    public let subtitle: String?

    /// Optional SF Symbol name. If nil, the kind's default icon is used.
    /// Pass an empty string to suppress the icon entirely.
    public let iconName: String?

    /// Duration policy for auto-dismiss.
    public let duration: ToastDuration

    /// Where the toast appears on screen.
    public let position: ToastPosition

    /// Whether tapping the toast dismisses it immediately.
    public let tapToDismiss: Bool

    // MARK: - Internal

    /// Stable deduplication key: same kind + title + subtitle = same logical toast.
    var deduplicationKey: String {
        "\(kind)-\(title)-\(subtitle ?? "")"
    }

    /// Resolved display duration in seconds.
    var resolvedDuration: TimeInterval {
        duration.seconds == 0 ? kind.defaultDuration : duration.seconds
    }

    // MARK: - Initializer

    /// Create a toast item.
    ///
    /// - Parameters:
    ///   - kind: Semantic type controlling icon, color accent, and haptic.
    ///   - title: Short primary label.
    ///   - subtitle: Optional secondary label.
    ///   - iconName: SF Symbol name. Nil uses the kind default; empty string suppresses icon.
    ///   - duration: Auto-dismiss policy. Defaults to kind-appropriate timing.
    ///   - position: On-screen position. Defaults to `.bottom`.
    ///   - tapToDismiss: Whether a tap dismisses the toast. Defaults to `true`.
    public init(
        kind: ToastKind,
        title: String,
        subtitle: String? = nil,
        iconName: String? = nil,
        duration: ToastDuration = .default,
        position: ToastPosition = .bottom,
        tapToDismiss: Bool = true
    ) {
        self.id = UUID()
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
        self.duration = duration
        self.position = position
        self.tapToDismiss = tapToDismiss
    }
}
