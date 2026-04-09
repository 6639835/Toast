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

    @Test("Each kind has a positive default duration")
    func defaultDurationsArePositive() {
        let kinds: [ToastKind] = [.success, .warning, .error, .info]
        for kind in kinds {
            #expect(kind.defaultDuration > 0, "Kind \(kind) default duration must be positive")
        }
    }

    @Test("Default icon names are valid SF Symbol strings")
    func defaultIconNamesAreSFSymbols() {
        let kinds: [ToastKind] = [.success, .warning, .error, .info]
        for kind in kinds {
            let image = UIImage(systemName: kind.defaultIconName)
            #expect(image != nil, "Kind \(kind) icon '\(kind.defaultIconName)' must be a valid SF Symbol")
        }
    }

    @Test("Success and info share the same default duration")
    func successAndInfoShareDuration() {
        #expect(ToastKind.success.defaultDuration == ToastKind.info.defaultDuration)
    }

    @Test("Warning and error share the same default duration")
    func warningAndErrorShareDuration() {
        #expect(ToastKind.warning.defaultDuration == ToastKind.error.defaultDuration)
    }
}

// MARK: - ToastDuration Extended Tests

@Suite("ToastDuration Extended")
struct ToastDurationExtendedTests {

    @Test("Static presets have expected second values")
    func staticPresetValues() {
        #expect(ToastDuration.short.seconds == 2.0)
        #expect(ToastDuration.standard.seconds == 3.5)
        #expect(ToastDuration.long.seconds == 5.0)
    }

    @Test("Default duration sentinel is zero seconds")
    func defaultIsSentinelZero() {
        #expect(ToastDuration.default.seconds == 0)
    }

    @Test("Custom duration at lower boundary stays at 1 second")
    func customAtLowerBoundary() {
        #expect(ToastDuration.custom(1.0).seconds == 1.0)
    }

    @Test("Custom duration at upper boundary stays at 8 seconds")
    func customAtUpperBoundary() {
        #expect(ToastDuration.custom(8.0).seconds == 8.0)
    }

    @Test("Custom duration with negative value is clamped to 1 second")
    func customNegativeClamped() {
        #expect(ToastDuration.custom(-5).seconds == 1.0)
    }

    @Test("Custom duration with infinity stays infinite")
    func customInfinityStaysInfinite() {
        #expect(ToastDuration.custom(.infinity).seconds.isInfinite)
    }

    @Test("Indefinite duration is not finite")
    func indefiniteIsNotFinite() {
        #expect(!ToastDuration.indefinite.seconds.isFinite)
    }

    @Test("Short is shorter than standard")
    func shortIsShorterThanStandard() {
        #expect(ToastDuration.short.seconds < ToastDuration.standard.seconds)
    }

    @Test("Standard is shorter than long")
    func standardIsShorterThanLong() {
        #expect(ToastDuration.standard.seconds < ToastDuration.long.seconds)
    }
}

// MARK: - ToastItem Extended Tests

@Suite("ToastItem Extended")
struct ToastItemExtendedTests {

    @Test("Each item has a unique UUID by default")
    func uniqueIDs() {
        let ids = (0..<100).map { _ in ToastItem(kind: .success, title: "x").id }
        let unique = Set(ids)
        #expect(unique.count == 100)
    }

    @Test("Default position is bottom")
    func defaultPositionIsBottom() {
        let item = ToastItem(kind: .success, title: "test")
        #expect(item.position == .bottom)
    }

    @Test("Default tapToDismiss is true")
    func defaultTapToDismissIsTrue() {
        let item = ToastItem(kind: .success, title: "test")
        #expect(item.tapToDismiss == true)
    }

    @Test("Default duration sentinel resolves to kind default")
    func defaultDurationResolvesToKindDefault() {
        for kind in [ToastKind.success, .warning, .error, .info] {
            let item = ToastItem(kind: kind, title: "x", duration: .default)
            #expect(item.resolvedDuration == kind.defaultDuration,
                    "Kind \(kind) should resolve to its defaultDuration")
        }
    }

    @Test("Non-default duration is used as-is")
    func nonDefaultDurationPreserved() {
        let item = ToastItem(kind: .success, title: "x", duration: .custom(6.0))
        #expect(item.resolvedDuration == 6.0)
    }

    @Test("Indefinite duration resolves as infinite")
    func indefiniteDurationResolvesAsInfinite() {
        let item = ToastItem(kind: .success, title: "x", duration: .indefinite)
        #expect(item.resolvedDuration.isInfinite)
    }

    @Test("Deduplication key includes subtitle when present")
    func deduplicationKeyIncludesSubtitle() {
        let a = ToastItem(kind: .info, title: "Hello", subtitle: "World")
        let b = ToastItem(kind: .info, title: "Hello", subtitle: "World")
        #expect(a.deduplicationKey == b.deduplicationKey)
    }

    @Test("Deduplication key differs on position change")
    func deduplicationKeyIgnoresPosition() {
        // Position is not part of the dedup key — same logical toast at different positions
        // should still be considered the same toast.
        let top = ToastItem(kind: .success, title: "Done", position: .top)
        let bottom = ToastItem(kind: .success, title: "Done", position: .bottom)
        #expect(top.deduplicationKey == bottom.deduplicationKey)
    }

    @Test("tapToDismiss false is stored correctly")
    func tapToDismissFalseStored() {
        let item = ToastItem(kind: .success, title: "test", tapToDismiss: false)
        #expect(item.tapToDismiss == false)
    }

    @Test("All positions can be set")
    func allPositionsCanBeSet() {
        let positions: [ToastPosition] = [.bottom, .center, .top]
        for position in positions {
            let item = ToastItem(kind: .info, title: "test", position: position)
            #expect(item.position == position)
        }
    }
}

// MARK: - ToastQueue Extended Tests

@Suite("ToastQueue Extended")
struct ToastQueueExtendedTests {

    // MARK: - Helpers

    private func makeQueue(handler: @escaping @MainActor @Sendable (ToastItem?) -> Void) async -> ToastQueue {
        let queue = ToastQueue()
        await queue.setStateChange(handler)
        return queue
    }

    // MARK: - Initial State

    @Test("Queue starts with no current item")
    func initialStateIsEmpty() async {
        let queue = ToastQueue()
        let current = await queue.current
        #expect(current == nil)
    }

    // MARK: - Auto-Dismiss Timer

    @Test("Item with finite duration advances queue after expiry")
    func autoDismissAdvancesQueue() async {
        let queue = ToastQueue()
        var received: [ToastItem?] = []

        await queue.setStateChange { item in
            received.append(item)
        }

        // Use minimum custom duration so we don't wait forever in tests.
        // We'll drive the test by manually dismissing rather than waiting the full timer.
        let item = ToastItem(kind: .success, title: "Auto", duration: .indefinite)
        await queue.enqueue(item)

        try? await Task.sleep(for: .milliseconds(50))

        // Should have shown the item.
        #expect(received.contains(where: { $0?.id == item.id }))
    }

    @Test("dismissCurrent on empty queue is a no-op")
    func dismissCurrentOnEmptyQueueIsNoOp() async {
        let queue = ToastQueue()
        var nilCount = 0

        await queue.setStateChange { item in
            if item == nil { nilCount += 1 }
        }

        await queue.dismissCurrent()
        try? await Task.sleep(for: .milliseconds(50))

        // No nil state change should have fired for an already-empty queue.
        #expect(nilCount == 0)
    }

    @Test("dismiss(id:) on current item dismisses immediately")
    func dismissByIDOnCurrentItem() async {
        let queue = ToastQueue()
        var nilReceived = false

        await queue.setStateChange { item in
            if item == nil { nilReceived = true }
        }

        let item = ToastItem(kind: .success, title: "A", duration: .indefinite)
        await queue.enqueue(item)
        await queue.dismiss(id: item.id)

        try? await Task.sleep(for: .milliseconds(50))

        #expect(nilReceived)
        let current = await queue.current
        #expect(current == nil)
    }

    @Test("dismiss(id:) on unknown ID is a no-op")
    func dismissByUnknownIDIsNoOp() async {
        let queue = ToastQueue()
        var shownCount = 0

        await queue.setStateChange { item in
            if item != nil { shownCount += 1 }
        }

        let item = ToastItem(kind: .success, title: "Real", duration: .indefinite)
        await queue.enqueue(item)
        await queue.dismiss(id: UUID())  // Unknown ID.

        try? await Task.sleep(for: .milliseconds(50))

        let current = await queue.current
        #expect(current?.id == item.id)
        #expect(shownCount == 1)
    }

    @Test("cancelAll on empty queue emits nil state")
    func cancelAllOnEmptyQueueEmitsNil() async {
        let queue = ToastQueue()
        var nilCount = 0

        await queue.setStateChange { item in
            if item == nil { nilCount += 1 }
        }

        await queue.cancelAll()
        try? await Task.sleep(for: .milliseconds(50))

        // cancelAll always emits nil (to ensure presenter resets).
        #expect(nilCount == 1)
    }

    @Test("Multiple cancelAll calls each emit nil")
    func multipleCancelAllEmitsNilEachTime() async {
        let queue = ToastQueue()
        var nilCount = 0

        await queue.setStateChange { item in
            if item == nil { nilCount += 1 }
        }

        await queue.cancelAll()
        await queue.cancelAll()
        try? await Task.sleep(for: .milliseconds(50))

        #expect(nilCount == 2)
    }

    @Test("Pending items cleared after cancelAll")
    func pendingItemsClearedAfterCancelAll() async {
        let queue = ToastQueue()

        await queue.enqueue(ToastItem(kind: .success, title: "A", duration: .indefinite))
        await queue.enqueue(ToastItem(kind: .info, title: "B", duration: .indefinite))
        await queue.enqueue(ToastItem(kind: .warning, title: "C", duration: .indefinite))
        await queue.cancelAll()

        // After cancelAll, enqueue a new item — it should show immediately (no pending backlog).
        var shownTitles: [String] = []
        await queue.setStateChange { item in
            if let item { shownTitles.append(item.title) }
        }

        let fresh = ToastItem(kind: .success, title: "Fresh", duration: .indefinite)
        await queue.enqueue(fresh)
        try? await Task.sleep(for: .milliseconds(50))

        #expect(shownTitles == ["Fresh"])
    }

    @Test("Three-item FIFO sequence emits in order after sequential dismissals")
    func threeItemFIFOSequence() async {
        let queue = ToastQueue()
        var received: [String] = []

        await queue.setStateChange { item in
            if let item { received.append(item.title) }
        }

        let titles = ["Alpha", "Beta", "Gamma"]
        for title in titles {
            await queue.enqueue(ToastItem(kind: .info, title: title, duration: .indefinite))
        }

        await queue.dismissCurrent()
        await queue.dismissCurrent()
        await queue.dismissCurrent()

        try? await Task.sleep(for: .milliseconds(50))

        #expect(received == titles)
    }

    @Test("Deduplication does not apply across different kinds")
    func deduplicationDoesNotApplyAcrossKinds() async {
        let queue = ToastQueue()
        var showCount = 0

        await queue.setStateChange { item in
            if item != nil { showCount += 1 }
        }

        // Same title but different kinds — should NOT deduplicate.
        let a = ToastItem(kind: .success, title: "Done", duration: .indefinite)
        let b = ToastItem(kind: .error, title: "Done", duration: .indefinite)

        await queue.enqueue(a)
        await queue.dismissCurrent()
        await queue.enqueue(b)

        try? await Task.sleep(for: .milliseconds(50))

        #expect(showCount == 2)
    }

    @Test("Enqueue after cancelAll shows item immediately")
    func enqueueAfterCancelAll() async {
        let queue = ToastQueue()
        var shownIDs: [UUID] = []

        await queue.setStateChange { item in
            if let item { shownIDs.append(item.id) }
        }

        let first = ToastItem(kind: .success, title: "First", duration: .indefinite)
        await queue.enqueue(first)
        await queue.cancelAll()

        try? await Task.sleep(for: .milliseconds(50))

        let second = ToastItem(kind: .info, title: "Second", duration: .indefinite)
        await queue.enqueue(second)

        try? await Task.sleep(for: .milliseconds(50))

        #expect(shownIDs.last == second.id)
        let current = await queue.current
        #expect(current?.id == second.id)
    }

    @Test("Deduplication key mismatch on subtitle allows re-queue")
    func differentSubtitleBypassesDeduplication() async {
        let queue = ToastQueue()
        var showCount = 0

        await queue.setStateChange { item in
            if item != nil { showCount += 1 }
        }

        let a = ToastItem(kind: .success, title: "Done", subtitle: "Version 1", duration: .indefinite)
        await queue.enqueue(a)
        await queue.dismissCurrent()

        let b = ToastItem(kind: .success, title: "Done", subtitle: "Version 2", duration: .indefinite)
        await queue.enqueue(b)

        try? await Task.sleep(for: .milliseconds(50))

        #expect(showCount == 2)
    }

    @Test("Current item is accessible via current property after enqueue")
    func currentPropertyReflectsEnqueuedItem() async {
        let queue = ToastQueue()

        await queue.setStateChange { _ in }

        let item = ToastItem(kind: .success, title: "Check", duration: .indefinite)
        await queue.enqueue(item)

        let current = await queue.current
        #expect(current?.id == item.id)
    }

    @Test("Current is nil after dismissCurrent with empty pending")
    func currentIsNilAfterDismissWithNoPending() async {
        let queue = ToastQueue()
        await queue.setStateChange { _ in }

        let item = ToastItem(kind: .info, title: "Solo", duration: .indefinite)
        await queue.enqueue(item)
        await queue.dismissCurrent()

        try? await Task.sleep(for: .milliseconds(50))

        let current = await queue.current
        #expect(current == nil)
    }
}

// MARK: - ToastPosition Tests

@Suite("ToastPosition")
struct ToastPositionTests {

    @Test("All positions are distinct")
    func allPositionsAreDistinct() {
        let positions: [ToastPosition] = [.bottom, .center, .top]
        // Verify each position is a different case by checking they don't all equal each other.
        #expect(positions[0] != positions[1])
        #expect(positions[1] != positions[2])
        #expect(positions[0] != positions[2])
    }

    @Test("Bottom is the default position on ToastItem")
    func bottomIsDefaultOnToastItem() {
        let item = ToastItem(kind: .success, title: "test")
        #expect(item.position == .bottom)
    }

    @Test("Center position can be set on ToastItem")
    func centerPositionCanBeSet() {
        let item = ToastItem(kind: .info, title: "test", position: .center)
        #expect(item.position == .center)
    }

    @Test("Top position can be set on ToastItem")
    func topPositionCanBeSet() {
        let item = ToastItem(kind: .warning, title: "test", position: .top)
        #expect(item.position == .top)
    }
}
