import SwiftUI

// MARK: - Design Tokens

/// Spacing and sizing constants calibrated to Apple Human Interface Guidelines.
/// Named rather than magic numbers so intent is preserved across the codebase.
private enum ToastMetrics {
    /// Corner radius matching Apple's modern rounded-rect controls (e.g., pill notifications).
    static let cornerRadius: CGFloat = 14

    /// Internal horizontal padding between content and edge.
    static let horizontalPadding: CGFloat = 14

    /// Internal vertical padding.
    static let verticalPadding: CGFloat = 10

    /// Spacing between icon and text block.
    static let iconTextSpacing: CGFloat = 8

    /// Spacing between title and subtitle.
    static let titleSubtitleSpacing: CGFloat = 1

    /// Icon frame dimension (SF Symbol, image scale .medium).
    static let iconSize: CGFloat = 20

    /// Minimum width to avoid overly narrow pills on short text.
    static let minimumWidth: CGFloat = 160

    /// Maximum width: constrained to leave comfortable margins on both sides.
    static let maximumWidthFraction: CGFloat = 0.88
}

// MARK: - Color Tokens

private extension ToastKind {
    /// Semantic accent color for icon tinting. Drawn from system palette to
    /// adapt automatically across light/dark and high-contrast environments.
    var accentColor: Color {
        switch self {
        case .success:
            Color(UIColor.systemGreen)
        case .warning:
            Color(UIColor.systemOrange)
        case .error:
            Color(UIColor.systemRed)
        case .info:
            Color(UIColor.systemBlue)
        }
    }
}

// MARK: - ToastView

/// The rendered visual representation of a single `ToastItem`.
///
/// `ToastView` is purely presentational — it carries no state and issues
/// no side effects. Dismiss callbacks flow up to the presenter.
struct ToastView: View {

    let item: ToastItem
    let onDismiss: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if #available(iOS 26, *), !reduceTransparency {
            content
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: ToastMetrics.cornerRadius, style: .continuous))
                .frame(minWidth: ToastMetrics.minimumWidth)
                .padding(.horizontal, 20)
                .contentShape(RoundedRectangle(cornerRadius: ToastMetrics.cornerRadius, style: .continuous))
                .onTapGesture {
                    if item.tapToDismiss {
                        onDismiss()
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityHint(item.tapToDismiss
                    ? NSLocalizedString("toast.accessibility.tapHint", bundle: .toast, comment: "Tap to dismiss")
                    : "")
                .accessibilityAddTraits(.isStaticText)
        } else {
            content
                .background(background)
                .clipShape(RoundedRectangle(cornerRadius: ToastMetrics.cornerRadius, style: .continuous))
                // Subtle shadow for depth without theatrics.
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
                .frame(minWidth: ToastMetrics.minimumWidth)
                .padding(.horizontal, 20)
                .contentShape(RoundedRectangle(cornerRadius: ToastMetrics.cornerRadius, style: .continuous))
                .onTapGesture {
                    if item.tapToDismiss {
                        onDismiss()
                    }
                }
                // Accessibility: expose the toast as a single element with a
                // combined label rather than letting VoiceOver traverse sub-elements.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityHint(item.tapToDismiss
                    ? NSLocalizedString("toast.accessibility.tapHint", bundle: .toast, comment: "Tap to dismiss")
                    : "")
                .accessibilityAddTraits(.isStaticText)
        }
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        HStack(alignment: .center, spacing: ToastMetrics.iconTextSpacing) {
            iconView
            textBlock
        }
        .padding(.horizontal, ToastMetrics.horizontalPadding)
        .padding(.vertical, ToastMetrics.verticalPadding)
    }

    @ViewBuilder
    private var iconView: some View {
        let iconName = resolvedIconName
        if !iconName.isEmpty {
            Image(systemName: iconName)
                .font(.system(size: ToastMetrics.iconSize, weight: .medium))
                .foregroundStyle(item.kind.accentColor)
                .imageScale(.medium)
                .accessibilityHidden(true)  // Icon is decorative; kind is in the label.
        }
    }

    @ViewBuilder
    private var textBlock: some View {
        VStack(alignment: .leading, spacing: ToastMetrics.titleSubtitleSpacing) {
            Text(item.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                .fixedSize(horizontal: false, vertical: true)

            if let subtitle = item.subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Background

    @ViewBuilder
    private var background: some View {
        if reduceTransparency {
            // Reduce Transparency: use an opaque system fill for maximum legibility.
            Color(UIColor.secondarySystemBackground)
        } else {
            // Regular material: sufficient contrast and subtlety without being heavy.
            Rectangle().fill(.regularMaterial)
        }
    }

    // MARK: - Helpers

    private var resolvedIconName: String {
        switch item.iconName {
        case let name? where !name.isEmpty:
            name  // Caller-provided icon.
        case let name? where name.isEmpty:
            ""    // Caller explicitly suppressed icon.
        default:
            item.kind.defaultIconName  // Kind default.
        }
    }

    private var accessibilityLabel: String {
        let kindLabel = item.kind.localizedLabel
        if let subtitle = item.subtitle, !subtitle.isEmpty {
            return "\(kindLabel). \(item.title). \(subtitle)"
        }
        return "\(kindLabel). \(item.title)"
    }
}

// MARK: - Accessibility Kind Label

private extension ToastKind {
    var localizedLabel: String {
        switch self {
        case .success:
            NSLocalizedString("toast.accessibility.success", bundle: .toast, comment: "")
        case .warning:
            NSLocalizedString("toast.accessibility.warning", bundle: .toast, comment: "")
        case .error:
            NSLocalizedString("toast.accessibility.error", bundle: .toast, comment: "")
        case .info:
            NSLocalizedString("toast.accessibility.info", bundle: .toast, comment: "")
        }
    }
}

// MARK: - Preview

#Preview("Toast Variants") {
    VStack(spacing: 16) {
        ToastView(item: ToastItem(kind: .success, title: "Photo saved"), onDismiss: {})
        ToastView(item: ToastItem(kind: .error, title: "Upload failed", subtitle: "Check your connection"), onDismiss: {})
        ToastView(item: ToastItem(kind: .warning, title: "Low storage", subtitle: "Less than 1 GB remaining"), onDismiss: {})
        ToastView(item: ToastItem(kind: .info, title: "Tip: Swipe right to archive"), onDismiss: {})
    }
    .padding()
    .background(Color(UIColor.systemGroupedBackground))
}
