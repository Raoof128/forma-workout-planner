# iPhone readiness: FORMA 1.0.0 (2), 1 December 2026

This report assesses the native iPhone app for its first App Store submission:
build configuration, the release findings fixed in this gauntlet, the automated
evidence, the open items and the device work still to do. iPad is out of scope.
Date: 1 December 2026 (Australia/Sydney). Tree: branch
`release/app-store-hardening-2026-11-30`, code at `030ca7e`; `a397d62` adds docs
only. Evidence paths (`final/`, `integration/`, `reports/`) are explained in the
[test matrix](TEST_MATRIX.md).

## Verdict

**Not ready for submission.** The code for every assigned iPhone finding is
implemented, the shared Swift package passes, and a Release build of `a397d62`
succeeds with the embedded-bundle check passing on the dev-signed app. The
app-target and UI tests are running on the iPhone Air (PENDING-ORCH), the manual
device checklist has not been run on build 2, the native-app round-2 re-review
asked for changes (a round-3 fix is in progress), and there is no distribution-signed
archive. In the brief's terms: code implementation is complete for the assigned
scope except the round-3 Watch fixes; a Release build exists but is not
distribution-signed or validated by Apple; the app is not ready for submission, not
submitted, not approved and not published.

## Build facts

| Item               | Value                                                                                                                                                                     | Source                              |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------- |
| Version            | 1.0.0 (2) on every target (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`)                                                                                                | `ios/project.yml:23-24`             |
| Device family      | iPhone only (`TARGETED_DEVICE_FAMILY` 1); Watch target 4                                                                                                                  | `ios/project.yml`                   |
| Deployment targets | iOS 17.0, watchOS 10.0                                                                                                                                                    | `ios/project.yml:7-10`              |
| Targets            | App, Watch app, training widget, workout Live Activity                                                                                                                    | `ios/project.yml`                   |
| Local toolchain    | Xcode 27.2 (27B52), SDKs iphoneos 27.2 and watchos 27.2, XcodeGen 2.49.0                                                                                                  | ledger; `reports/OPUS-21.md`        |
| CI toolchain       | Xcode 26.1 or later, iOS 26.2 simulator, XcodeGen 2.44.1                                                                                                                  | `.github/workflows/ios.yml`         |
| Orientations       | Portrait and both landscape orientations are enabled                                                                                                                      | `ios/FORMA/Info.plist:60-65`        |
| Signing            | No Apple Distribution certificate in the local keychain; no App Store Connect record                                                                                      | `reports/OPUS-21.md` R21-01, R21-02 |
| Release build      | `a397d62`, Release, `generic/platform=iOS`: BUILD SUCCEEDED; `UIDeviceFamily` [1]; minimum iOS 17.0 and watchOS 10.0; Watch app and both extensions built in the same run | `device/a397d62-binary-checks.txt`  |

## Gates

| Gate                                             | State        | Evidence or reason                                                                                                                                                                                                                                                                                                          |
| ------------------------------------------------ | ------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| iPhone-only configuration and version            | PASS         | `ios/project.yml` read on `030ca7e`: device family 1, iOS 17.0, 1.0.0 (2)                                                                                                                                                                                                                                                   |
| Workout engine, store and sync logic             | PASS         | `swift test --package-path ios`: FORMACoreTests 223 of 223, FORMASurfacesTests 45 of 45 (`final/swift-test.log`)                                                                                                                                                                                                            |
| Web and native data contract                     | PASS         | 1,711 Swift-generated workouts pass strict web validation (`final/contract-check.log`)                                                                                                                                                                                                                                      |
| Generated resources and media                    | PASS         | `build-ios-resources.mjs --check` and `build-ios-media.py --check` (`final/ios-resources.log`, `final/ios-media.log`)                                                                                                                                                                                                       |
| Release build of the final tree                  | PASS         | `a397d62`, Release, Xcode 27.2: BUILD SUCCEEDED, 1.0.0 (2), iOS 17.0, iPhone only; `scripts/check-ios-widget-bundle.py` passes on the dev-signed app (embedded signature verified, protected App Group on the widget only, privacy manifests in all four bundles) (`device/a397d62-binary-checks.txt`)                      |
| App-target tests (FORMAAppTests, 243 declared)   | PENDING-ORCH | Running on the physical iPhone Air (Debug, `a397d62`); no simulator used                                                                                                                                                                                                                                                    |
| UI tests (FORMAUITests, 27 declared)             | PENDING-ORCH | Running on the physical iPhone Air (Debug, `a397d62`); two tests skip on a device by design                                                                                                                                                                                                                                 |
| iOS 17 compatibility                             | NOT RUN      | No iOS 17 runtime on the CI runner or this Mac (OPUS-20 F5)                                                                                                                                                                                                                                                                 |
| Complete journeys on the owner's iPhone          | NOT RUN      | [Device checklist](DEVICE_TEST_RESULTS.md) rows I-01 to I-21                                                                                                                                                                                                                                                                |
| In-app account deletion (App Review 5.1.1(v))    | NOT RUN      | Server `native-deletion.test.ts` and `AccountDeletionWireTests` (6 of 6) pass; device row I-13 not run; auth re-review APPROVE WITH NITS (`reports/REVIEW-auth-r2.md`; RA2-03 says the "nothing was removed" message after a timed-out request is stated too firmly)                                                        |
| Accessibility on device                          | NOT RUN      | See the [accessibility audit](ACCESSIBILITY_AUDIT.md)                                                                                                                                                                                                                                                                       |
| Performance budgets on device                    | NOT RUN      | See the [performance report](PERFORMANCE_REPORT.md)                                                                                                                                                                                                                                                                         |
| Distribution-signed archive and Apple validation | BLOCKED      | No Apple Distribution certificate locally and no App Store Connect record (owner)                                                                                                                                                                                                                                           |
| Native-app round-2 fixes re-reviewed             | FAIL         | REQUEST CHANGES (`reports/REVIEW-native-app-r2.md`): no high, three medium (RN2-01 recording identity from two unchecked sources; RN2-02 an owed Discard does not survive process death; RN2-03 the sign-out alert claims a Health save that may not have happened). Round-3 fix in progress on `release-fix/native-app-r3` |
| Hosted Native iOS CI on the release head         | NOT RUN      | `ios.yml` runs only on pull requests and manual dispatch; needs the owner's approval to push or dispatch                                                                                                                                                                                                                    |

Any FAIL, BLOCKED or NOT RUN above prevents a READY FOR SUBMISSION verdict.

## Fixed in this gauntlet (iPhone)

Each row was fixed on an implementation branch and merged into `030ca7e`. "Test"
names the regression test and whether it ran.

| Finding                                        | Severity         | Change                                                                                                                                                                                                   | Test and state                                                                                                               |
| ---------------------------------------------- | ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| A13-01 in-app deletion could not finish        | high             | The app takes the emailed link or code and completes deletion with its own session; local data goes only on the exact "User deleted" reply                                                               | `AccountDeletionWireTests` (ran, pass); server `native-deletion.test.ts` (ran, pass); `AccountLifecycleTests` (PENDING-ORCH) |
| OPUS-20 F1 hosted tests touch real data        | high             | Debug-only `LaunchIsolation`: hosted and UI tests use their own folder and an in-memory session                                                                                                          | `testTestLaunchesNeverTouchTheRealTrainingOrKeychain` (PENDING-ORCH); Release compiles it out (claim)                        |
| O10-01 and OPUS-04 F1 no launch recovery       | medium           | `LaunchFailureView` in FORMA's words; Export a copy; an all-or-nothing set-aside that keeps the old files                                                                                                | `StoreSetAsideTests` (ran, pass); `LaunchRecoveryTests` (PENDING-ORCH)                                                       |
| LA-2 locked launch ended the Live Activity     | medium           | Launch waits for protected data instead of failing                                                                                                                                                       | `testALockedLaunchWaitsForUnlockAndKeepsTheLiveActivity` (PENDING-ORCH)                                                      |
| O9-01 Today count stale after Finish           | medium           | The training clock moves when a newer workout lands (not into the future)                                                                                                                                | none automated; device row I-02                                                                                              |
| O9-02, O9-03 rest rules differed from web      | medium           | Rest after a set is the exercise rest, else the session rest; the session rest is never overwritten                                                                                                      | `RestParityTests` (ran, pass)                                                                                                |
| O9-04 Lock Screen completion undone            | low              | Completion sets the state the person saw instead of toggling                                                                                                                                             | `RestParityTests` (ran, pass)                                                                                                |
| O9-05 to O9-08 measurement input               | low              | Refuses grouping, exponents and `+`; normalises -0; names the failing field; caps each side at 50                                                                                                        | `MeasurementInputHardeningTests` (ran, pass)                                                                                 |
| M-2 sign-out race                              | medium           | A requested sign-out no longer triggers a second, forced one                                                                                                                                             | `AccountSignOutRaceTests` (PENDING-ORCH)                                                                                     |
| S14-01 app-switcher snapshot                   | low              | An opaque privacy window covers the app whenever it is not active; the keyboard is dismissed on background                                                                                               | decision test (PENDING-ORCH); device row I-12                                                                                |
| S14-02, S14-06 secrets and authenticator links | low              | No text selection on secrets; only `otpauth` links open                                                                                                                                                  | `testOnlyAnOtpauthLinkOpensTheAuthenticator` (ran, pass)                                                                     |
| S14-03 test hooks in Release                   | low              | `--ui-testing` checks are Debug-only                                                                                                                                                                     | `strings` on a Release build found 0 (claim, `reports/IMPL-native-engine.md`)                                                |
| OPUS-04 F3 to F7, F9                           | low              | Read-only account screens no longer block widget links; Cancel disabled while starting; no duplicate alert; export failure wording; no "Cloud" wording for a local failure; iOS 17 and 18 Today top edge | view changes, no automated test; device rows                                                                                 |
| OPUS-17 F6, F9, F10 guides and credits         | low              | Guide Markdown renders; one-line guides split; clip titles and accurate credits                                                                                                                          | `GuideTextTests`, `FlattenedGuideTextTests` (ran, pass)                                                                      |
| Coach-token confirmation                       | high (with H-03) | Creating any coach token asks for confirmation that names what is shared and says Watch measurements never are                                                                                           | `CoachTokenRequestTests` (ran, pass)                                                                                         |

## Open items (iPhone)

| Item                                                               | Severity      | State and owner                                                                                |
| ------------------------------------------------------------------ | ------------- | ---------------------------------------------------------------------------------------------- |
| OPUS-04 F2 haptics behind the workout cover                        | medium        | Code changed; needs device row I-15                                                            |
| OPUS-04 F8 raw system text on account and data screens             | low           | Open: `SyncDetailsView.swift` and `TrainingDataView.swift` still append `localizedDescription` |
| OPUS-04 F10 no training-sounds setting                             | low           | Open (feature parity with the website)                                                         |
| OPUS-04 F11 support contact is a hard-coded personal mailto        | info          | Open; owner decision (a support address or the new `#support` page)                            |
| OPUS-04 F12 landscape enabled, workout screen untested             | info          | Open; device row I-19, then owner decision on portrait-only                                    |
| OPUS-11 F1 disjoint edits always conflict                          | medium        | Owner decision; conflict choices are explicit and nothing is lost silently                     |
| OPUS-10 O10-06 phone-training ledger keeps a member reference      | low           | Open                                                                                           |
| Native-engine R-01 re-tick keeps the running rest                  | low           | Deliberate difference from the web; owner decision                                             |
| Native-engine R-03 rest-ring span with out-of-order sets           | low           | Needs a schema field; known limit for 1.0                                                      |
| Widget W-1, W-2                                                    | low           | Open; see the [widget and Live Activity audit](WIDGET_AND_LIVE_ACTIVITY_AUDIT.md)              |
| Performance P-04 to P-11                                           | low to medium | Open; see the [performance report](PERFORMANCE_REPORT.md)                                      |
| Hosted CI flakiness (`WidgetGalleryTests.swift:52` and two others) | medium        | Open (OPUS-20 F4)                                                                              |

## How to reproduce the automated evidence

```sh
node scripts/build-ios-resources.mjs --check
python3 scripts/build-ios-media.py --check
swift test --package-path ios
swift run --package-path ios FORMAContractProbe . "$TMPDIR/forma-native-contracts.json"
node scripts/check-ios-contracts.mjs "$TMPDIR/forma-native-contracts.json"
cd ios && xcodegen generate
xcodebuild build-for-testing -project FORMA.xcodeproj -scheme FORMA \
  -destination 'generic/platform=iOS' -configuration Debug CODE_SIGNING_ALLOWED=NO
xcodebuild build -project FORMA.xcodeproj -scheme FORMA \
  -destination 'generic/platform=iOS' -configuration Release CODE_SIGNING_ALLOWED=NO
```

The Release build has been run on `a397d62` and succeeded; the Debug build is part
of the device test run. FORMAAppTests and FORMAUITests are running on the iPhone
Air (Debug, `a397d62`); their results are PENDING-ORCH.
