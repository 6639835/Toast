import Foundation

/// Duration policy for a toast's auto-dismiss timer.
public struct ToastDuration: Sendable {
    let seconds: TimeInterval

    /// Dismiss automatically after the kind's default duration.
    public static let `default` = ToastDuration(seconds: 0)  // resolved at enqueue time

    /// Short: 2 seconds. Appropriate for simple confirmations.
    public static let short = ToastDuration(seconds: 2.0)

    /// Standard: 3.5 seconds. Balanced for most cases.
    public static let standard = ToastDuration(seconds: 3.5)

    /// Long: 5 seconds. For warnings or content needing more read time.
    public static let long = ToastDuration(seconds: 5.0)

    /// No auto-dismiss. Must be dismissed programmatically or by user tap.
    public static let indefinite = ToastDuration(seconds: .infinity)

    /// Custom duration, clamped to 1–8 seconds if finite.
    public static func custom(_ seconds: TimeInterval) -> ToastDuration {
        let clamped = seconds.isInfinite ? seconds : min(max(seconds, 1.0), 8.0)
        return ToastDuration(seconds: clamped)
    }
}
