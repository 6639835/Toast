# ``Toast``

A production-ready iOS toast notification library that feels unmistakably Apple-native.

## Overview

Toast provides transient, non-blocking feedback notifications for iOS 17+ apps.
It is designed to meet the same standard as a hypothetical first-party Apple toast API:
restrained visuals, spring-based motion, full accessibility support, and a minimal public surface.

```swift
// Install once at your scene root:
ContentView()
    .toastHost()

// Show from anywhere:
ToastManager.shared.show(.success, title: "Photo saved")
ToastManager.shared.show(.error, title: "Upload failed", subtitle: "Check your connection")
```

## Architecture

Toast uses a `UIWindowScene`-backed overlay window sitting above the key window.
This ensures toasts are visible over sheets, full-screen covers, and navigation stacks —
something pure SwiftUI overlay modifiers cannot guarantee.

A Swift `actor`-isolated queue serializes all enqueue, dismiss, and timer operations,
eliminating concurrency bugs between auto-dismiss timers and rapid-fire enqueue events.

## Topics

### Showing Toasts

- ``ToastManager``
- ``ToastItem``
- ``ToastKind``
- ``ToastDuration``
- ``ToastPosition``

### SwiftUI Integration

- ``SwiftUI/View/toastHost()``
- ``SwiftUI/View/toast(item:)``
- ``SwiftUI/EnvironmentValues/toastManager``
