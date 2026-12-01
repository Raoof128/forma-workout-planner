# Accessibility audit: FORMA 1.0.0 (2), 1 December 2026

This report covers accessibility and localisation for the iPhone app, the Watch
app, the widget and Live Activity, and the web app's automated accessibility
checks. It records what a code review found, what was fixed, what automated tests
prove and what still needs a person with VoiceOver and the largest text sizes on a
device. Date: 1 December 2026 (Australia/Sydney). Tree: branch
`release/app-store-hardening-2026-11-30`, code at `030ca7e`; `a397d62` adds docs
only. Source: `reports/OPUS-18.md` (a read-only code audit of 61 Swift files,
about 19,400 lines), the native-engine and native-app implementation reports, and
the code on `030ca7e`. Evidence paths are explained in the
[test matrix](TEST_MATRIX.md).

## Verdict

**Code review: PASS. Device verification: NOT RUN.** The audit found no critical
or high issue in the active-workout flow. The one medium finding (the volume change
was spoken without its direction) is fixed. No VoiceOver, Voice Control, Switch
Control, Dynamic Type or Increase Contrast pass has been done on a device, so the
accessibility gate cannot pass yet.

## Gates

| Area                                                               | State          | Evidence or reason                                                                                                                                 |
| ------------------------------------------------------------------ | -------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| iPhone code review (labels, traits, targets, Dynamic Type, colour) | PASS           | `reports/OPUS-18.md`: every icon-only button labelled, decorative images hidden, 44 pt minimum targets in the workout flow, text styles throughout |
| Spoken units in set rows (A18-04)                                  | PASS           | `SpokenMeasurementTests` 2 (`final/swift-test.log`)                                                                                                |
| Widget weekday language (A18-03)                                   | PASS           | `WidgetWeekdayLanguageTests` 1 (`final/swift-test.log`)                                                                                            |
| Volume change direction in words (A18-01)                          | PASS (code)    | `ProgressView.swift` now builds "Up N% on previous", "Down N% on previous" or "Same as before"; `LiftingVolumeChangeWordingTests` PENDING-ORCH     |
| Web pages, axe-core WCAG 2.0 to 2.2 AA                             | PENDING-ORCH   | `tests/accessibility.spec.js` in `test:browser`; the integrated tree passed all 561 browser tests (`integration/browser.log`)                      |
| Web keyboard focus and account focus                               | PENDING-ORCH   | `tests/keyboard-focus.spec.js`, `tests/accounts-auth-focus.spec.js`                                                                                |
| VoiceOver through a full workout (iPhone)                          | NOT RUN        | Device row I-16                                                                                                                                    |
| Largest accessibility text size (iPhone)                           | NOT RUN        | Device row I-17                                                                                                                                    |
| Reduce Motion, Increase Contrast, Reduce Transparency              | NOT RUN        | Code honours them (`FormaMotion.swift`, `GlassControls.swift`, `TrainingTabBar.swift`); device row I-18                                            |
| Voice Control and Switch Control                                   | NOT RUN        | Voice Control input labels exist on the hold, rest and close controls; no device pass                                                              |
| Audio Graphs on the volume chart (A18-09)                          | NOT RUN        | The chart has per-bar labels and an `AXChartDescriptor`; whether the container label hides the bars needs a device                                 |
| Watch VoiceOver and large text                                     | BLOCKED        | Watch unavailable; device row W-17                                                                                                                 |
| Live Activity and widget with VoiceOver                            | NOT RUN        | Timers have spoken labels in code; device rows I-09, I-11                                                                                          |
| Localisation beyond English (Australia)                            | NOT APPLICABLE | 1.0 ships in English (Australia) only. There is no String Catalog (A18-02); this blocks a second language, not this release                        |
| Right-to-left layout                                               | NOT APPLICABLE | No right-to-left language ships. Layout uses leading and trailing edges; three arrow symbols would not mirror (A18-07)                             |

## Checked and passing in code (OPUS-18, not on device)

- **Set rows:** each row is one container with a summary label; fields are named
  "Set N, kg" or "Reps"; the complete button has a label, a "Completed" or "Not
  completed" value and a hint; the keyboard toolbar's Previous and Next walk the
  fields in reading order; completing a set announces the rest; validation errors
  are announced and scrolled into view.
- **Timers:** hold, rest and elapsed readouts have stable labels, spoken values and
  `.updatesFrequently`; "Rest finished" is announced; Live Activity timers have
  spoken labels; the Watch countdown has a "Start now" action.
- **Adjusters:** hold length buttons say the resulting length and have Voice Control
  names; Plan uses the system `Stepper`; reordering has "Move up", "Move down" and
  "Remove" actions.
- **Charts:** per-bar labels, an Audio Graphs descriptor and a "Read chart values"
  list; focus shown by shape as well as colour.
- **Colour-only state:** a completed set changes fill, glyph and accessibility
  value; Today's week strip uses shape and explains it in text.
- **Sheets:** after Finish, focus moves to the receipt headline; a swipe over unsaved
  notes asks first.
- **Dates and numbers:** formatters use Australia/Sydney and the `en_AU` locale.

## Fixed in this gauntlet

| Finding                                           | Severity    | Change                                                                    | Test and state                                                        |
| ------------------------------------------------- | ----------- | ------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| A18-01 volume change spoken without direction     | medium      | Direction in the words                                                    | `LiftingVolumeChangeWordingTests` (PENDING-ORCH); string read in code |
| A18-03 widget weekdays in the device language     | low         | Uses the app's own language, as Today does                                | `WidgetWeekdayLanguageTests` (ran, pass)                              |
| A18-04 "sec" and "m" read ambiguously             | low         | Spoken summary: "30 seconds, 400 metres, 25 kilograms", "8 left, 7 right" | `SpokenMeasurementTests` (ran, pass)                                  |
| A18-05 Progress readout truncated at large sizes  | low         | No line limit, vertical layout at accessibility sizes                     | none; device row I-17                                                 |
| A18-06 Watch clock built by hand                  | low         | System duration format with the locale                                    | `testTheWatchClockFollowsTheLocale` (PENDING-ORCH)                    |
| A18-08 Watch read Reduce Motion directly          | info        | One property wrapper is the only Watch read                               | read on `030ca7e`: only `WatchMotion.swift` reads it                  |
| A18-10 extension plists had no development region | info        | `en` added to the widget and Live Activity plists                         | read on `030ca7e`                                                     |
| OPUS-04 F1, F7 raw or misleading error text       | medium, low | Launch failure and the account gate use FORMA's own wording               | `LaunchRecoveryTests` (PENDING-ORCH)                                  |
| OPUS-17 F10 guide Markdown shown raw              | low         | Headings, bullets and steps render; links and images are stripped         | `GuideTextTests`, `FlattenedGuideTextTests` (ran, pass)               |

## Open items

| Item                           | Severity | Detail                                                                                                                        |
| ------------------------------ | -------- | ----------------------------------------------------------------------------------------------------------------------------- |
| A18-02 no String Catalog       | low      | English plural helpers and concatenated strings cannot be translated. Not a 1.0 blocker.                                      |
| A18-07 arrows do not mirror    | info     | `arrow.right`, `arrow.left`, `chevron.right`; switch to the `forward` and `backward` symbols before a right-to-left language. |
| A18-09 chart reachability      | info     | Device check with VoiceOver and Audio Graphs.                                                                                 |
| A18-11 rest dock width reserve | info     | A rest of 10 minutes or more can make the row jump; nothing clips.                                                            |
| OPUS-04 F8 raw system text     | low      | Account and data screens still append system error text (for example `SyncDetailsView.swift`, `TrainingDataView.swift`).      |
| OPUS-04 F12 landscape          | info     | The workout screen has no landscape layout; device row I-19, then an owner decision.                                          |

## How to run the device spot checks

Use rows I-16 to I-18 and W-17 of the [device checklist](DEVICE_TEST_RESULTS.md).
For each, note whether every control was reachable and labelled, whether any text
was clipped, and whether the workout could be logged and finished without sight
or with the largest text. Record failures as findings with the screen and control.
