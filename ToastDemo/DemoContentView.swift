import SwiftUI
import Toast

struct DemoContentView: View {

    @Environment(\.toastManager) private var toast

    var body: some View {
        NavigationStack {
            List {
                kindSection
                positionSection
                contentSection
                durationSection
                queueSection
            }
            .navigationTitle("Toast")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    // MARK: - Sections

    private var kindSection: some View {
        Section("Kind") {
            DemoRow(
                label: "Success",
                icon: "checkmark.circle.fill",
                color: .green
            ) {
                toast?.show(.success, title: "Photo saved")
            }
            DemoRow(
                label: "Warning",
                icon: "exclamationmark.circle.fill",
                color: .orange
            ) {
                toast?.show(.warning, title: "Low storage", subtitle: "Less than 1 GB remaining")
            }
            DemoRow(
                label: "Error",
                icon: "xmark.circle.fill",
                color: .red
            ) {
                toast?.show(.error, title: "Upload failed", subtitle: "Check your connection")
            }
            DemoRow(
                label: "Info",
                icon: "info.circle.fill",
                color: .blue
            ) {
                toast?.show(.info, title: "Tip: Swipe right to archive")
            }
        }
    }

    private var positionSection: some View {
        Section("Position") {
            DemoRow(label: "Bottom (default)", icon: "arrow.down.to.line", color: .purple) {
                toast?.show(.info, title: "Bottom toast", position: .bottom)
            }
            DemoRow(label: "Center", icon: "circle.fill", color: .purple) {
                toast?.show(.info, title: "Center toast", position: .center)
            }
            DemoRow(label: "Top", icon: "arrow.up.to.line", color: .purple) {
                toast?.show(.info, title: "Top toast", position: .top)
            }
        }
    }

    private var contentSection: some View {
        Section("Content") {
            DemoRow(label: "Title only", icon: "text.quote", color: .gray) {
                toast?.show(.success, title: "Saved")
            }
            DemoRow(label: "Title + subtitle", icon: "text.alignleft", color: .gray) {
                toast?.show(.info, title: "iCloud sync complete", subtitle: "All your devices are up to date")
            }
            DemoRow(label: "Custom icon", icon: "star.fill", color: .yellow) {
                toast?.show(ToastItem(kind: .success, title: "Starred", iconName: "star.fill"))
            }
            DemoRow(label: "No icon", icon: "minus.circle", color: .gray) {
                toast?.show(ToastItem(kind: .info, title: "No icon here", iconName: ""))
            }
            DemoRow(label: "Long text", icon: "text.word.spacing", color: .gray) {
                toast?.show(
                    .warning,
                    title: "Your session is about to expire",
                    subtitle: "Save your work now to avoid losing unsaved changes when the session ends"
                )
            }
        }
    }

    private var durationSection: some View {
        Section("Duration") {
            DemoRow(label: "Short (2s)", icon: "timer", color: .teal) {
                toast?.show(.success, title: "Short", duration: .short)
            }
            DemoRow(label: "Standard (3.5s)", icon: "timer", color: .teal) {
                toast?.show(.success, title: "Standard", duration: .standard)
            }
            DemoRow(label: "Long (5s)", icon: "timer", color: .teal) {
                toast?.show(.info, title: "Long", duration: .long)
            }
            DemoRow(label: "Indefinite (tap to dismiss)", icon: "hand.tap", color: .teal) {
                toast?.show(ToastItem(
                    kind: .warning,
                    title: "Tap me to dismiss",
                    duration: .indefinite,
                    tapToDismiss: true
                ))
            }
        }
    }

    private var queueSection: some View {
        Section("Queue") {
            DemoRow(label: "Rapid fire (3 toasts)", icon: "square.stack.3d.up", color: .indigo) {
                toast?.show(.success, title: "First")
                toast?.show(.info, title: "Second")
                toast?.show(.warning, title: "Third")
            }
            DemoRow(label: "Duplicate (dedup)", icon: "arrow.2.squarepath", color: .indigo) {
                toast?.show(.info, title: "Deduplicated")
                toast?.show(.info, title: "Deduplicated")   // Same → refreshes timer only.
                toast?.show(.info, title: "Deduplicated")
            }
            DemoRow(label: "Dismiss current", icon: "xmark", color: .indigo) {
                toast?.dismissCurrent()
            }
            DemoRow(label: "Cancel all", icon: "trash", color: .red) {
                toast?.cancelAll()
            }
        }
    }
}

// MARK: - DemoRow

private struct DemoRow: View {
    let label: String
    let icon: String
    let color: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(label)
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(color)
            }
        }
    }
}

// MARK: - Preview

#Preview {
    DemoContentView()
        .toastHost()
}
