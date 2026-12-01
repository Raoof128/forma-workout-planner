# Apple Watch readiness: FORMA 1.0.0 (2), 1 December 2026

This report assesses the watchOS companion app and its workout session mirrored
to the iPhone: HealthKit permission and collection, the Watch summary kept with a
workout, recovery after disconnection or a crash, and what remains to prove on
hardware. Date: 1 December 2026 (Australia/Sydney). Tree: branch
`release/app-store-hardening-2026-11-30`, code at `030ca7e`; `a397d62` adds docs
only. Evidence paths (`final/`, `integration/`, `reports/`) are explained in the
[test matrix](TEST_MATRIX.md).

## Verdict

**Not ready for submission.** The round-2 re-review of the Watch and lifecycle
fixes asked for changes (three medium findings; a round-3 fix is in progress). The
Apple Watch Ultra 3 has been unavailable for the whole gauntlet, so no Watch behaviour has been observed on build 2, and the brief
requires physical-device proof for mirroring and HealthKit. The two high and five
medium defects found by code reading (OPUS-05) are fixed in code, and the parts
that could move into the shared Swift package pass their tests. Everything that
depends on HealthKit, WatchConnectivity or the radio link is BLOCKED.

## How the Watch app works (as read in code on `030ca7e`)

- The Watch runs an `HKWorkoutSession` with a live workout builder and mirrors it to
  the iPhone. The iPhone registers its mirroring handler at launch, so the system can
  start it in the background (`WatchWorkoutCoordinator`, created in `FORMAApp.init`).
- The Watch writes workouts, heart rate and active energy to Apple Health and reads
  only heart rate and active energy (`ios/Shared/WatchWorkout.swift:18-31`). Workout
  reading was removed in this gauntlet (H-07).
- Purpose strings on both apps now say the summary is saved with the FORMA workout
  and syncs to the account when signed in (`ios/FORMA/Info.plist:42-45`,
  `ios/FORMAWatch/Info.plist:31-34`).
- At Finish, FORMA keeps a rounded summary on the finished workout: average and
  highest heart rate, active energy and recorded time. It is bounded, dropped (never
  clamped) when out of range, and tied to the recording it measured.
- Coach tokens never read or change a Watch summary on any route
  (`server/tests/coach-health-boundary.test.ts`, part of `test:server` 121 of 121).
- Ordinary logging never needs Health access. With no paired Watch, Start begins the
  workout on the iPhone.
- `WKBackgroundModes` is `workout-processing`; both apps carry the HealthKit
  entitlement; the Watch target is watchOS 10, the minimum for mirroring.

## Gates

| Gate                                                     | State   | Evidence or reason                                                                                                                                                           |
| -------------------------------------------------------- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Watch summary rules (bounds, rounding, totals, identity) | PASS    | `WatchSummaryTests` 9, `WatchTotalsTests` 2, `WatchRecordingIdentityTests` 3: all pass (`final/swift-test.log`)                                                              |
| Web parity of the stored summary                         | PASS    | `unit/watch-summary.test.js` within `test:unit` 185 of 185; `WatchSummaryTests.testSharedBoundariesMatchTheWebSchema`                                                        |
| Coach-token health boundary                              | PASS    | `coach-health-boundary.test.ts` (2 tests) in `test:server` 121 of 121 (`final/server.log`)                                                                                   |
| watchOS build                                            | PASS    | `FORMAWatch.app` built inside the Release build of `a397d62` (BUILD SUCCEEDED, watchOS 10.0 minimum) (`device/a397d62-binary-checks.txt`)                                    |
| Automated Watch tests                                    | NOT RUN | No watchOS test target exists (OPUS-20 F7). The iPhone side's `WatchWorkoutCoordinatorTests` (35 declared) are part of the FORMAAppTests run on the iPhone Air: PENDING-ORCH |
| Detection, start and mirroring on hardware               | BLOCKED | Watch unavailable; device rows W-01 to W-05                                                                                                                                  |
| HealthKit permission, denial and revocation              | BLOCKED | Watch unavailable; row W-03. Denial paths have no automated test                                                                                                             |
| Exactly one Health workout per recording                 | BLOCKED | Rows W-06 to W-08                                                                                                                                                            |
| Disconnection, reconnection and failed end commands      | BLOCKED | Rows W-09 to W-12                                                                                                                                                            |
| Crash recovery and locked relaunch                       | BLOCKED | Rows W-13, W-14                                                                                                                                                              |
| Sign-out during a Watch recording                        | BLOCKED | Row W-15                                                                                                                                                                     |
| Battery and heart-rate sample density                    | BLOCKED | Row W-19; no battery figure exists for any build                                                                                                                             |
| Native-app round-2 fixes re-reviewed                     | FAIL    | REQUEST CHANGES; see below. Round-3 fix in progress on `release-fix/native-app-r3`                                                                                           |

The device rows are in the [device checklist](DEVICE_TEST_RESULTS.md).

## Fixed in this gauntlet (Watch and mirroring)

| Finding                                                | Severity        | Change                                                                                                                                              | Test and state                                                                       |
| ------------------------------------------------------ | --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------ |
| W-01 iPhone stuck "recording" after a disconnected end | high            | The invalid session is dropped on disconnect; a new start returns a dead recording to idle; a later reconnect is followed again                     | coordinator tests (PENDING-ORCH); row W-10                                           |
| W-02 failed Finish or Discard never shown              | high            | The unsent end is kept, shown on the receipt and at the app root, and resent when the Watch mirrors again                                           | coordinator tests (PENDING-ORCH); `ReceiptWatchNoticeTests` (PENDING-ORCH); row W-11 |
| RN-01 an old Discard could stop a new recording        | high (review)   | An unsent end and the final reading carry the recording's start date and go only to that recording                                                  | `WatchRecordingIdentityTests` (ran, pass); coordinator tests (PENDING-ORCH)          |
| RN-02 a reading could land on another workout          | medium (review) | Same identity rule for the summary target                                                                                                           | `testAFinalReadingBelongsOnlyToTheWorkoutItMeasured` (ran, pass)                     |
| RN-04 a lost Discard could become a save               | medium (review) | While a Discard is owed, a later end is sent as a discard                                                                                           | coordinator tests (PENDING-ORCH)                                                     |
| W-03 Watch send gate never reopened                    | medium          | Sends are no longer gated on a local flag; a delivered message marks the link as back                                                               | rule test in FORMAAppTests (PENDING-ORCH); row W-09                                  |
| W-04 activation failure hung Start                     | medium          | Each wait for WatchConnectivity is bounded at 5 s (`activationTimeout`); a failed activation can be retried                                         | coordinator tests (PENDING-ORCH); row W-02                                           |
| W-05 iPhone killed mid-session                         | medium          | A marker in `UserDefaults` (an opaque session ID and start, declared as reason `CA92.1`) lets a relaunched app say the Watch may still be recording | coordinator tests (PENDING-ORCH); row W-12                                           |
| W-06 recovered stopped session shown as running        | medium          | Recovery finishes a stopped session's save, using the best known end time (RN-06)                                                                   | decision tests (PENDING-ORCH); row W-13                                              |
| W-07 phone start during a Watch-only workout           | medium          | Start keeps the live recording; the sheet offers "Start and log sets here"                                                                          | coordinator tests (PENDING-ORCH); row W-05                                           |
| L-1 huge reading crashed the iPhone                    | low             | Range checked before integer conversion                                                                                                             | `testHugeFiniteReadingsAreDroppedWithoutTrapping` (ran, pass; failed before the fix) |
| L-3 / O10-03 final summary lost when locked            | low             | The pending summary is cleared only after it saves, and retried on unlock                                                                           | app test (PENDING-ORCH); row W-06                                                    |
| W-11 sign-out ends a Watch recording silently          | low             | Sign-out still ends and saves it to Health (the recording belongs to the leaving account) and now says so                                           | none automated; row W-15                                                             |
| A18-06 Watch clock ignored the locale                  | low             | The clock uses the system duration format                                                                                                           | `testTheWatchClockFollowsTheLocale` (PENDING-ORCH); row W-18                         |
| H-04 purpose strings omitted save and sync             | medium          | Both apps' strings now describe saving and syncing                                                                                                  | read on `030ca7e`                                                                    |
| H-07 unused workout read type                          | low             | Removed                                                                                                                                             | read on `030ca7e`; row W-03                                                          |

## Round-2 re-review (REQUEST CHANGES)

The fresh reviewer (`reports/REVIEW-native-app-r2.md`) confirmed RN-01, RN-03,
RN-05, RN-07 and RN-09 fixed, RN-02 fixed with one low residual, and RN-04, RN-06
and RN-08 partly fixed. No high or critical finding remains. Three medium findings
gate the release:

| ID     | Severity | Finding                                                                                                                                                                 |
| ------ | -------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| RN2-01 | medium   | Recording identity comes from two sources (the HealthKit session's start date and the snapshots' `startedAt`) and nothing checks that they agree. Needs a device check. |
| RN2-02 | medium   | An owed Discard does not survive process death, so a later Finish can save the discarded recording.                                                                     |
| RN2-03 | medium   | The sign-out alert says the Watch workout was saved to Health when the save may not have happened, or was a Discard.                                                    |

Lower items are RN2-04 to RN2-09 (low) and RN2-10 and RN2-11 (nits). They include
RN2-08, the member copy's automatic set-aside that is still not all-or-nothing (also
RS2-01 in the sync re-review), and RN2-09, a recovery stop-time fallback that
ignores pauses. The round-3 fix is in progress on `release-fix/native-app-r3` and is
not part of `a397d62`.

## Open items (Watch)

| Item                                                  | Severity          | State                                                                                                                |
| ----------------------------------------------------- | ----------------- | -------------------------------------------------------------------------------------------------------------------- |
| No watchOS test target; HealthKit denial untested     | high (OPUS-20 F7) | Open. Logic that moved into `FORMACore` is tested; the Watch's own session code is not                               |
| W-08 heartbeat keeps running after a recording fails  | low               | Open: `failed(_:from:)` in `WorkoutManager.swift` does not cancel the 20 s heartbeat                                 |
| W-09 retrying a save after the session ended          | low               | Device check only (row W-13)                                                                                         |
| W-12 summary at Finish may be up to 20 s old          | low               | Accepted; the final reading replaces it when it arrives                                                              |
| W-13 iPhone `pause()` and `resume()` have no callers  | info              | Pause and resume exist on the Watch only                                                                             |
| W-14 `ios/docs/apple-watch.md` drift                  | info              | Open: the doc still says Always On drops controls, metrics go about once a second and the button reads "End workout" |
| H-06 no way to delete only a Watch summary            | low               | Open; deleting the workout removes its summary                                                                       |
| P-11 iPhone wakes every 5 s during a mirrored workout | low               | Open (`WatchWorkoutCoordinator.swift:407`); see the [performance report](PERFORMANCE_REPORT.md)                      |
| FB24834050 heart-rate sample density on watchOS 27    | info              | Record in row W-19                                                                                                   |

## What it takes to clear the Watch gates

1. Reconnect the Apple Watch Ultra 3 and confirm `xcrun devicectl list devices`
   shows it available.
2. Build the final tree for watchOS and iOS (commands in the
   [iPhone readiness report](IPHONE_READINESS.md#how-to-reproduce-the-automated-evidence)).
3. Install build 2 and run rows W-01 to W-20 of the
   [device checklist](DEVICE_TEST_RESULTS.md), counting Health workouts after each.
4. Record results and Console excerpts with synthetic data only.
