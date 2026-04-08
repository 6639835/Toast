import Foundation

/// Position at which a toast is presented within the safe area.
public enum ToastPosition: Sendable {
    /// Above the home indicator / bottom safe area. Default for standard usage.
    case bottom
    /// Vertically centered in the display area.
    case center
    /// Below the status bar / top safe area.
    case top
}
