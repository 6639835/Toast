import Foundation

// MARK: - Queue Entry

/// Internal representation of a queued toast, including its dismiss task.
struct ToastQueueEntry: Sendable {
    let item: ToastItem
    /// Task managing the auto-dismiss timer. Nil for indefinite duration.
    var dismissTask: Task<Void, Never>?
}

// MARK: - ToastQueue

/// Actor-isolated FIFO queue managing the lifecycle of toast items.
///
/// Responsibilities:
/// - Enforcing FIFO ordering of toast presentation
/// - Deduplicating identical consecutive toasts (refreshes timer instead of duplicating)
/// - Managing auto-dismiss timers with safe cancellation
/// - Notifying the presentation layer of state changes
///
/// All mutations are serialized through actor isolation, eliminating race
/// conditions between timer callbacks and new enqueue events.
actor ToastQueue {

    // MARK: - State

    /// The item currently presented. Nil when no toast is visible.
    private(set) var current: ToastItem?

    /// Pending items waiting to be shown.
    private var pending: [ToastItem] = []

    /// Running dismiss task for the current item.
    private var currentDismissTask: Task<Void, Never>?

    // MARK: - Change Handler

    /// Called on the main actor whenever visible state changes.
    /// The presenter installs this to drive UI updates.
    var onStateChange: (@MainActor @Sendable (ToastItem?) -> Void)?

    // MARK: - Public Interface

    /// Enqueue a toast item.
    ///
    /// If an identical toast (same kind + title + subtitle) is already current,
    /// its dismiss timer is reset rather than duplicating the toast.
    /// Otherwise, it is appended to the FIFO queue.
    func enqueue(_ item: ToastItem) {
        if let current, current.deduplicationKey == item.deduplicationKey {
            // Identical toast already showing — reset timer, do not duplicate.
            refreshTimer(for: current)
            return
        }

        // Check pending queue for the same deduplication key — skip if already queued.
        let alreadyPending = pending.contains { $0.deduplicationKey == item.deduplicationKey }
        if alreadyPending { return }

        if current == nil {
            show(item)
        } else {
            pending.append(item)
        }
    }

    /// Dismiss the currently presented toast immediately.
    func dismissCurrent() {
        guard let item = current else { return }
        cancel(item)
        advance()
    }

    /// Dismiss a specific toast by ID.
    ///
    /// If the item is current, it is dismissed immediately.
    /// If it is pending, it is removed from the queue silently.
    func dismiss(id: UUID) {
        if current?.id == id {
            dismissCurrent()
            return
        }
        pending.removeAll { $0.id == id }
    }

    /// Cancel all pending and current toasts.
    func cancelAll() {
        currentDismissTask?.cancel()
        currentDismissTask = nil
        current = nil
        pending.removeAll()
        notifyStateChange(nil)
    }

    // MARK: - Private Helpers

    private func show(_ item: ToastItem) {
        current = item
        notifyStateChange(item)
        scheduleAutoDismiss(for: item)
    }

    private func scheduleAutoDismiss(for item: ToastItem) {
        guard item.resolvedDuration.isFinite else { return }

        let duration = item.resolvedDuration
        currentDismissTask?.cancel()
        currentDismissTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .seconds(duration))
            } catch {
                return  // Task was cancelled — do not advance.
            }
            await self?.didTimerFire(for: item.id)
        }
    }

    private func refreshTimer(for item: ToastItem) {
        scheduleAutoDismiss(for: item)
    }

    private func cancel(_ item: ToastItem) {
        currentDismissTask?.cancel()
        currentDismissTask = nil
        current = nil
    }

    private func advance() {
        if let next = pending.first {
            pending.removeFirst()
            show(next)
        } else {
            notifyStateChange(nil)
        }
    }

    private func didTimerFire(for id: UUID) {
        guard current?.id == id else { return }  // Stale timer — item already replaced.
        current = nil
        currentDismissTask = nil
        advance()
    }

    private func notifyStateChange(_ item: ToastItem?) {
        let handler = onStateChange
        Task { @MainActor in
            handler?(item)
        }
    }
}
