# iPhone readiness

The project specifies the iPhone device family and minimum iOS 17. Source and
automated verification cover the workout, picker, persistence, account, widgets
and access boundaries documented in [repository audit](REPOSITORY_AUDIT.md).
The physical target discovered is iPhone Air on iOS 27.2.1, with paired
Developer Mode enabled. See [device results](DEVICE_TEST_RESULTS.md) for the
candidate install, upgrade and rehearsal evidence.

The iOS 17.0 picker fallback needs explicit review because
`searchPresentationToolbarBehavior` starts at 17.1. Verified layout,
accessibility and release screenshots require a running app.
[Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) ·
[SwiftUI](https://developer.apple.com/documentation/swiftui/)
