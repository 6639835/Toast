# Changelog

All notable changes to Toast are documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).
Toast adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.0.0] - 2026-04-08

### Added

- Scene-aware `ToastManager` with per-`UIWindowScene` isolation
- Actor-isolated `ToastQueue` with FIFO ordering and deduplication
- `UIWindowScene` overlay window (pass-through hit-testing)
- Four semantic kinds: `.success`, `.warning`, `.error`, `.info`
- Configurable duration: `.default`, `.short`, `.standard`, `.long`, `.indefinite`, `.custom(_:)`
- Three display positions: `.bottom`, `.center`, `.top`
- SwiftUI integration: `.toastHost()`, `.toast(item:)`, `@Environment(\.toastManager)`
- Full VoiceOver and Reduce Motion accessibility support
- `UINotificationFeedbackGenerator` haptics per kind
- Safe area and keyboard-aware layout
- `Localizable.xcstrings` with English accessibility strings
- DocC documentation catalog
- Comprehensive unit test suite using Swift Testing

[1.0.0]: https://github.com/your-username/Toast/releases/tag/1.0.0
