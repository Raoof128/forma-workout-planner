# Accessibility audit

Prior results are in the [native frontend audit](../../../ios/docs/audits/native-frontend-2026-11/EXECUTIVE_AUDIT.md).
The candidate's active workout must verify set completion, timer operation,
return from interruption, and finish at large text sizes, with VoiceOver and
with Reduce Motion. Check contrast, focus and non-colour state cues on actual
devices. Record Voice Control and Switch Control as independent test rows.
The development screenshots and scaled assets must remain legible.

The final source review verified a single set of distinct labels across the
chart, the values list and Audio Graphs, including when a workout name contains
a number used in a different label. The chart descriptor retains fractional
volumes, and native set input labels say kilograms and repetitions. The
Progress tab's animation keeps the existing Reduce Motion route and iOS 17
compatibility. XCTest coverage is separate from physical VoiceOver, Voice
Control and Switch Control verification.

Select App Store Accessibility Nutrition Labels based on verified support.
[Apple Accessibility Nutrition Labels](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/overview-of-accessibility-nutrition-labels/)
