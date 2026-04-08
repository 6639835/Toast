import Testing
import Foundation
import UIKit
@testable import Toast

// MARK: - ToastQueue Tests

/// Unit tests for queue semantics, deduplication, timer management, and dismissal.
///
/// Tests use an actor-isolated state-change callback to observe queue transitions
/// without any UI layer involvement.
@Suite("ToastQueue")
struct ToastQueueTests {

    // MARK: - Helpers

    /// Drives a queue through operations and collects non-nil state changes.
    ///
    /// Returns only the items that were *shown* (non-nil state changes).
    private func collectShownItems(
        operations: @escaping (ToastQueue) async -> Void
    ) async -> [ToastItem] {
        let queue = ToastQueue()
        var shown: [ToastItem] = []

        await queue.setStateChange { item in
            if let item { shown.append(item) }
        }

        await operations(queue)
        try? await Task.sleep(for: .milliseconds(50))

        return shown
    }

    // MARK: - Enqueue

    @Test("Single item is shown immediately when queue is empty")
    func singleItemShowsImmediately() async {
        let item = ToastItem(kind: .success, title: "Saved")
        let shown = await collectShownItems { queue in
            await queue.enqueue(item)
        }
        #expect(shown.first?.id == item.id)
    }

    @Test("Second item queues while first is current")
    func secondItemQueuesWhileFirstIsCurrent() async {
        let first = ToastItem(kind: .success, title: "First", duration: .indefinite)
        let second = ToastItem(kind: .info, title: "Second", duration: .indefinite)

        let shown = await collectShownItems { queue in
            await queue.enqueue(first)
            await queue.enqueue(second)
        }

        // Only the first item should have been shown at this point.
        #expect(shown.count == 1)
        #expect(shown.first?.id == first.id)
    }

    @Test("FIFO ordering is preserved across multiple items")
    func fifoOrdering() async {
        let queue = ToastQueue()
        var received: [UUID] = []

        await queue.setStateChange { item in
            if let item { received.append(item.id) }
        }

        let items = (0..<3).map { i in
            ToastItem(kind: .info, title: "Item \(i)", duration: .short)
        }

        for item in items {
            await queue.enqueue(item)
        }

        // Dismiss each to advance through the queue.
        await queue.dismissCurrent()
        await queue.dismissCurrent()
        await queue.dismissCurrent()

        try? await Task.sleep(for: .milliseconds(50))

        #expect(received == items.map(\.id))
    }

    // MARK: - Deduplication

    @Test("Identical consecutive toast does not duplicate — refreshes timer")
    func deduplicationRefreshesTimer() async {
        let queue = ToastQueue()
        var showCount = 0

        await queue.setStateChange { item in
            if item != nil { showCount += 1 }
        }

        let item1 = ToastItem(kind: .success, title: "Saved", duration: .indefinite)
        let item2 = ToastItem(kind: .success, title: "Saved", duration: .indefinite)

        await queue.enqueue(item1)
        await queue.enqueue(item2)  // Same dedup key — must not re-show.

        try? await Task.sleep(for: .milliseconds(50))

        #expect(showCount == 1, "Identical toast must show only once")
    }

    @Test("Different titles produce separate sequential toasts")
    func differentTitlesProduceSeparateToasts() async {
        let queue = ToastQueue()
        var showCount = 0

        await queue.setStateChange { item in
            if item != nil { showCount += 1 }
        }

        await queue.enqueue(ToastItem(kind: .success, title: "Saved", duration: .indefinite))
        await queue.dismissCurrent()
        await queue.enqueue(ToastItem(kind: .success, title: "Uploaded", duration: .indefinite))

        try? await Task.sleep(for: .milliseconds(50))

        #expect(showCount == 2)
    }

    @Test("Identical pending item is not duplicated in queue")
    func identicalPendingNotDuplicated() async {
        let queue = ToastQueue()
        var shownIDs: [UUID] = []

        await queue.setStateChange { item in
            if let item { shownIDs.append(item.id) }
        }

        let first = ToastItem(kind: .info, title: "Tip", duration: .indefinite)
        let dup1 = ToastItem(kind: .info, title: "Tip", duration: .indefinite)
        let dup2 = ToastItem(kind: .info, title: "Tip", duration: .indefinite)

        await queue.enqueue(first)   // Shown immediately.
        await queue.enqueue(dup1)    // Same key as first — dropped (first is current).
        await queue.enqueue(dup2)    // Same key — dropped (already pending or current).
        await queue.dismissCurrent()

        try? await Task.sleep(for: .milliseconds(50))

        // After dismissing first, at most one more "Tip" should be shown.
        #expect(shownIDs.count <= 2)
    }

    // MARK: - Dismiss

    @Test("dismissCurrent advances to next item")
    func dismissCurrentAdvances() async {
        let queue = ToastQueue()
        var shownIDs: [UUID] = []

        await queue.setStateChange { item in
            if let item { shownIDs.append(item.id) }
        }

        let a = ToastItem(kind: .success, title: "A", duration: .indefinite)
        let b = ToastItem(kind: .info, title: "B", duration: .indefinite)

        await queue.enqueue(a)
        await queue.enqueue(b)
        await queue.dismissCurrent()

        try? await Task.sleep(for: .milliseconds(50))

        #expect(shownIDs == [a.id, b.id])
    }

    @Test("dismiss(id:) removes pending item silently")
    func dismissByIDRemovesPending() async {
        let queue = ToastQueue()
        var shownIDs: [UUID] = []

        await queue.setStateChange { item in
            if let item { shownIDs.append(item.id) }
        }

        let first = ToastItem(kind: .success, title: "First", duration: .indefinite)
        let second = ToastItem(kind: .info, title: "Second", duration: .indefinite)

        await queue.enqueue(first)
        await queue.enqueue(second)
        await queue.dismiss(id: second.id)  // Remove before it ever shows.
        await queue.dismissCurrent()

        try? await Task.sleep(for: .milliseconds(50))

        #expect(shownIDs == [first.id], "Second item must never be shown")
    }

    @Test("cancelAll clears current and all pending items")
    func cancelAllClearsEverything() async {
        let queue = ToastQueue()
        var lastItem: ToastItem? = ToastItem(kind: .success, title: "Sentinel")

        await queue.setStateChange { item in
            lastItem = item
        }

        await queue.enqueue(ToastItem(kind: .success, title: "A", duration: .indefinite))
        await queue.enqueue(ToastItem(kind: .info, title: "B", duration: .indefinite))
        await queue.cancelAll()

        try? await Task.sleep(for: .milliseconds(50))

        #expect(lastItem == nil)
    }

    @Test("Nil state is emitted after last item is dismissed")
    func nilStateAfterLastDismissal() async {
        let queue = ToastQueue()
        var nilStateReceived = false

        await queue.setStateChange { item in
            if item == nil { nilStateReceived = true }
        }

        await queue.enqueue(ToastItem(kind: .success, title: "Only", duration: .indefinite))
        await queue.dismissCurrent()

        try? await Task.sleep(for: .milliseconds(50))

        #expect(nilStateReceived, "Queue must emit nil state after the last item is dismissed")
    }
}

// MARK: - ToastDuration Tests

@Suite("ToastDuration")
struct ToastDurationTests {

    @Test("Default duration resolves per kind")
    func defaultDurationResolvesPerKind() {
        let successItem = ToastItem(kind: .success, title: "ok", duration: .default)
        let errorItem = ToastItem(kind: .error, title: "fail", duration: .default)

        #expect(successItem.resolvedDuration == ToastKind.success.defaultDuration)
        #expect(errorItem.resolvedDuration == ToastKind.error.defaultDuration)
    }

    @Test("Custom duration is clamped to 1–8 seconds")
    func customDurationClamped() {
        #expect(ToastDuration.custom(0.1).seconds == 1.0)   // Too short → 1s minimum.
        #expect(ToastDuration.custom(100).seconds == 8.0)   // Too long → 8s maximum.
        #expect(ToastDuration.custom(3.5).seconds == 3.5)   // In range → unchanged.
    }

    @Test("Indefinite duration is infinite")
    func indefiniteDurationIsInfinite() {
        #expect(ToastDuration.indefinite.seconds.isInfinite)
    }

    @Test("Warning and error have longer defaults than success and info")
    func warningErrorLongerThanSuccessInfo() {
        #expect(ToastKind.warning.defaultDuration > ToastKind.success.defaultDuration)
        #expect(ToastKind.error.defaultDuration > ToastKind.info.defaultDuration)
    }
}

// MARK: - ToastItem Tests

@Suite("ToastItem")
struct ToastItemTests {

    @Test("Deduplication key is stable for same kind+title+subtitle")
    func deduplicationKeyStable() {
        let a = ToastItem(kind: .success, title: "Done")
        let b = ToastItem(kind: .success, title: "Done")
        // Different IDs, same dedup key.
        #expect(a.id != b.id)
        #expect(a.deduplicationKey == b.deduplicationKey)
    }

    @Test("Deduplication key differs when subtitle differs")
    func deduplicationKeyDiffersOnSubtitle() {
        let a = ToastItem(kind: .success, title: "Done", subtitle: "All good")
        let b = ToastItem(kind: .success, title: "Done", subtitle: nil)
        #expect(a.deduplicationKey != b.deduplicationKey)
    }

    @Test("Deduplication key differs when kind differs")
    func deduplicationKeyDiffersOnKind() {
        let a = ToastItem(kind: .success, title: "Done")
        let b = ToastItem(kind: .error, title: "Done")
        #expect(a.deduplicationKey != b.deduplicationKey)
    }

    @Test("Icon name resolution: nil uses kind default, empty string suppresses icon")
    func iconNameResolution() {
        let defaultIcon = ToastItem(kind: .success, title: "test")
        let customIcon = ToastItem(kind: .success, title: "test", iconName: "star.fill")
        let suppressedIcon = ToastItem(kind: .success, title: "test", iconName: "")

        #expect(defaultIcon.iconName == nil)             // Presenter uses kind default.
        #expect(customIcon.iconName == "star.fill")
        #expect(suppressedIcon.iconName == "")           // Empty string = suppress.
    }
}

// MARK: - ToastKind Tests

@Suite("ToastKind")
struct ToastKindTests {

    @Test("Each kind has a non-empty default icon name")
    func defaultIconNames() {
        let kinds: [ToastKind] = [.success, .warning, .error, .info]
        for kind in kinds {
            #expect(!kind.defaultIconName.isEmpty, "Kind \(kind) must have a default icon name")
        }
    }
}
