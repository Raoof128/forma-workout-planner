# iPhone readiness

The project specifies the iPhone device family and minimum iOS 17. Source and
automated verification cover the workout, picker, persistence, account, widgets
and access boundaries documented in [repository audit](REPOSITORY_AUDIT.md).
The isolated candidate installed and ran on iPhone Air with iOS 27.2.1.
It passed 394 hosted tests and a manual guest logging and timer run. The
full UI rerun completed with 28 passes, one local-deletion failure and two
skips. The focused deletion case passed. The full-run failure and remaining
device journeys are recorded separately. [Device results](DEVICE_TEST_RESULTS.md)

The iOS 17.0 picker fallback needs explicit review because
`searchPresentationToolbarBehavior` starts at 17.1. Verified layout,
accessibility and release screenshots require a running app.
[Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) ·
[SwiftUI](https://developer.apple.com/documentation/swiftui/)
