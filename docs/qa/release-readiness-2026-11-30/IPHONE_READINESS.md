# iPhone readiness: FORMA 1.0.0 (2), 1 December 2026

This report assesses the native iPhone app for its first App Store submission:
build configuration, the release findings fixed in this gauntlet, the automated
evidence, the open items and the device work still to do. iPad is out of scope.
Date: 1 December 2026 (Australia/Sydney), updated 2 December. Tree: branch
`release/app-store-hardening-2026-11-30`. Build 1.0.0 (2) is `ea417f8`: the
native code of `fb065e1` (native-app review round 8, APPROVE) plus the
owner-reported UI fixes `5e55a3c`, `6e121fa` and `bc9df76` (reviewed APPROVE WITH
NITS), with Privacy Policy 1.5 and Terms 1.1 taking effect on 1 December 2026.
`20b44cf` after it changes only a UI-test helper. The final gauntlet ran on
`78fe747` (`final3/`). Build 1.0.0 (3), with owner-reported fixes, is in progress
on the branch and will replace build 2; it is not covered here. Evidence paths
(`final3/`, `rerun/`, `device/`, `archive/`, `reports/`) are explained in the
[test matrix](TEST_MATRIX.md).

## Verdict

**Not ready for submission.** The code for every assigned iPhone finding is
implemented and reviewed (native-app review round 8: APPROVE), the shared Swift
package passes, and the hosted app tests pass on the physical iPhone Air on
`ea417f8` (FORMAAppTests 271 of 271). Build 1.0.0 (2) was archived, exported with
Apple Distribution signing, checked and uploaded to App Store Connect on
1 December 2026, where it was processing. Still open: the full UI-test suite on
the final tree (NOT RUN: the device connection dropped twice), the manual device
checklist (not run), screenshots and the review account. In the brief's terms:
code implementation is complete for build 2's scope; the Release build is
verified for build 2; the app is not ready for submission, not submitted (an
upload is not a submission), not approved and not published. The overall position is in
[release readiness](RELEASE_READINESS.md) and the
[final go/no-go](FINAL_GO_NO_GO.md).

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
| Signing            | Apple Distribution signing through Xcode automatic signing (the Xcode account), team `3L5A4R7JNY`. The App Store Connect record exists ("FORMA Workout Planner") | `archive/export.log`, `archive/upload.log` |
| Release build      | `a397d62`, Release, `generic/platform=iOS`: BUILD SUCCEEDED; `UIDeviceFamily` [1]; minimum iOS 17.0 and watchOS 10.0; Watch app and both extensions built in the same run | `device/a397d62-binary-checks.txt`  |
| Release build      | `5e55a3c`, Release: built, installed and launched on the iPhone Air (`device/rel3/`). `ea417f8`: Release archive, Apple Distribution export, `--distribution` bundle check and `nm -u` pass; uploaded 1 December 2026 at 17:57 AEDT as build 1.0.0 (2), "Upload succeeded", processing | `device/rel3/`; `archive/distribution-checks.txt`, `archive/upload.log` |

## Gates

| Gate                                             | State   | Evidence or reason                                                                                                                                                                                                                                                                                                                                                                                |
| ------------------------------------------------ | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| iPhone-only configuration and version            | PASS    | `ios/project.yml`: device family 1, iOS 17.0, 1.0.0 (2)                                                                                                                                                                                                                                                                                                                                           |
| Workout engine, store and sync logic             | PASS    | `swift test --package-path ios`: FORMACoreTests 234 of 234 and FORMASurfacesTests 45 of 45 on `78fe747` (`final3/swift-test.log`); the same counts on `fb065e1` (review rounds 6 to 8) |
| Web and native data contract                     | PASS    | 1,711 Swift-generated workouts pass strict web validation on `78fe747` (`final3/contract-check.log`) |
| Generated resources and media                    | PASS    | `build-ios-resources.mjs --check` and `build-ios-media.py --check` on `78fe747` (`final3/ios-resources.log`, `final3/ios-media.log`) |
| Release build                                    | PASS    | Build 1.0.0 (2), `ea417f8`: archive, Apple Distribution export, `check-ios-widget-bundle.py --distribution` (rc 0) and `nm -u` (app `NSUserDefaults` only; widget, Live Activity and Watch none) (`archive/distribution-checks.txt`). The orchestrator reports codesign verification OK; that step is not in the saved check file. A Release build of `5e55a3c` installed and launched on the iPhone Air (`device/rel3/`). Earlier: `a397d62` (`device/a397d62-binary-checks.txt`). No TestFlight install yet |
| App-target tests (FORMAAppTests)                 | PASS    | Physical iPhone Air, Debug, `ea417f8`: 271 of 271 passed (`device/test4/`). Earlier: `fb065e1` 270 of 270, including every test named by review rounds 4 to 8 (`device/test3/`); `600157b` 254 of 254; `a397d62` 243 with one test bug (fixed; logs not retained). No simulator used |
| UI tests (FORMAUITests)                          | NOT RUN | Final tree: on `ea417f8`, 11 of 27 ran (9 passed, 2 failed) before the device connection dropped ("An error occurred while communicating with a remote process"). `ScreenshotTourTests.testPrimaryScreensTour` failed because the phone switched to another app mid-test (environmental); `MotionExperienceTests.testReceiptWaitsForTheConfirmedFinish` failed on a test-helper issue fixed in `20b44cf`. The re-run on `20b44cf` lost the connection to the test runner before launch (`device/test4/`, `device/test5/`). Earlier, on `fb065e1`: 24 passed, 2 skipped (simulator-only fixtures by design), 1 failed because the saved-password AutoFill suggestion covered the password field |
| iOS 17 compatibility                             | NOT RUN | No iOS 17 runtime on the CI runner or this Mac (OPUS-20 F5)                                                                                                                                                                                                                                                                                                                                       |
| Complete journeys on the owner's iPhone          | NOT RUN | [Device checklist](DEVICE_TEST_RESULTS.md) rows I-01 to I-21; the owner has not run them                                                                                                                                                                                                                                                                                                          |
| In-app account deletion (App Review 5.1.1(v))    | NOT RUN | Server `native-deletion.test.ts` and `AccountDeletionWireTests` pass; hosted `AccountLifecycleTests` pass on `ea417f8` (in 271 of 271); the account browser suites pass on `78fe747`, including the deletion-page spec fixed in auth round 5 (`8a3183e`); device row I-13 not run. The production API with the deletion code is live (1 December 2026). Auth review rounds 2 to 5 APPROVE WITH NITS. Deletion copy says Apple Health workouts and exports are not deleted (`AccountPrivacyView.swift:287`); counsel review of the wording remains |
| Accessibility on device                          | NOT RUN | See the [accessibility audit](ACCESSIBILITY_AUDIT.md)                                                                                                                                                                                                                                                                                                                                             |
| Performance budgets on device                    | NOT RUN | See the [performance report](PERFORMANCE_REPORT.md)                                                                                                                                                                                                                                                                                                                                               |
| Distribution-signed archive and Apple validation | PASS    | `ea417f8` archived and exported with Apple Distribution signing; `--distribution` bundle check passes; App Store Connect accepted the upload ("Upload succeeded") on 1 December 2026 and was processing it. The processing outcome is not recorded here. Build 1.0.0 (3) must repeat this |
| Native-app fixes re-reviewed                     | PASS    | Round 2 REQUEST CHANGES; rounds 3, 4, 5 and 7 APPROVE WITH NITS; round 6 REQUEST CHANGES (R6-01, fixed in round 7); round 8 APPROVE on `fb065e1` (`reports/REVIEW-native-app-r3.md`, `reports/REVIEW-r4.md`, `reports/REVIEW-r5.md`). UI fixes `5e55a3c`, `6e121fa`, `bc9df76`: APPROVE WITH NITS (`reports/REVIEW-ui-fixes.md`). No open critical, high or medium code finding. O23-02 is fixed in code; its forced-failure device checks D1 to D3 are NOT RUN |
| Hosted Native iOS CI on the release head         | NOT RUN | `ios.yml` runs only on pull requests and manual dispatch; the branch was not pushed at the time of writing, so no pull request exists yet |

Any FAIL, BLOCKED or NOT RUN above prevents a READY FOR SUBMISSION verdict.

## Fixed in this gauntlet (iPhone)

Each row was fixed on an implementation branch and merged into the release
branch; build 1.0.0 (2) is `ea417f8`. "Test" names the regression test and
whether it ran. "Hosted" results are from the iPhone Air run on `fb065e1`; every
class passed again on `ea417f8` (271 of 271).

| Finding                                        | Severity         | Change                                                                                                                                                                                                   | Test and state                                                                                                                   |
| ---------------------------------------------- | ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------- |
| A13-01 in-app deletion could not finish        | high             | The app takes the emailed link or code and completes deletion with its own session; local data goes only on the exact "User deleted" reply                                                               | `AccountDeletionWireTests` (ran, pass); server `native-deletion.test.ts` (ran, pass); `AccountLifecycleTests` (hosted, 34 of 34) |
| OPUS-20 F1 hosted tests touch real data        | high             | Debug-only `LaunchIsolation`: hosted and UI tests use their own folder and an in-memory session                                                                                                          | `testTestLaunchesNeverTouchTheRealTrainingOrKeychain` (hosted, pass); Release compiles it out (claim)                            |
| O10-01 and OPUS-04 F1 no launch recovery       | medium           | `LaunchFailureView` in FORMA's words; Export a copy; an all-or-nothing set-aside that keeps the old files                                                                                                | `StoreSetAsideTests` (ran, pass); `LaunchRecoveryTests` (hosted, 25 of 25)                                                       |
| LA-2 locked launch ended the Live Activity     | medium           | Launch waits for protected data instead of failing                                                                                                                                                       | `testALockedLaunchWaitsForUnlockAndKeepsTheLiveActivity` (hosted, pass)                                                          |
| O9-01 Today count stale after Finish           | medium           | The training clock moves when a newer workout lands (not into the future)                                                                                                                                | none automated; device row I-02                                                                                                  |
| O9-02, O9-03 rest rules differed from web      | medium           | Rest after a set is the exercise rest, else the session rest; the session rest is never overwritten                                                                                                      | `RestParityTests` (ran, pass)                                                                                                    |
| O9-04 Lock Screen completion undone            | low              | Completion sets the state the person saw instead of toggling                                                                                                                                             | `RestParityTests` (ran, pass)                                                                                                    |
| O9-05 to O9-08 measurement input               | low              | Refuses grouping, exponents and `+`; normalises -0; names the failing field; caps each side at 50                                                                                                        | `MeasurementInputHardeningTests` (ran, pass)                                                                                     |
| M-2 sign-out race                              | medium           | A requested sign-out no longer triggers a second, forced one                                                                                                                                             | `AccountSignOutRaceTests` (hosted, 1 of 1)                                                                                       |
| S14-01 app-switcher snapshot                   | low              | An opaque privacy window covers the app whenever it is not active; the keyboard is dismissed on background                                                                                               | `testThePrivacyCoverIsUpWheneverTheAppIsNotActive` (hosted, pass); device row I-12                                               |
| S14-02, S14-06 secrets and authenticator links | low              | No text selection on secrets; only `otpauth` links open                                                                                                                                                  | `testOnlyAnOtpauthLinkOpensTheAuthenticator` (ran, pass)                                                                         |
| S14-03 test hooks in Release                   | low              | `--ui-testing` checks are Debug-only                                                                                                                                                                     | `strings` on a Release build found 0 (claim, `reports/IMPL-native-engine.md`)                                                    |
| OPUS-04 F3 to F7, F9                           | low              | Read-only account screens no longer block widget links; Cancel disabled while starting; no duplicate alert; export failure wording; no "Cloud" wording for a local failure; iOS 17 and 18 Today top edge | view changes, no automated test; device rows                                                                                     |
| OPUS-04 F8 raw system text                     | low              | Sync, Training data and account connection failures use FORMA's own wording; system text is logged privately                                                                                             | `RootFailureTests.testExportFailuresNeverShowSystemWording` (hosted, pass); review round 4: FIXED                                |
| OPUS-17 F6, F9, F10 guides and credits         | low              | Guide Markdown renders; one-line guides split; clip titles and accurate credits                                                                                                                          | `GuideTextTests`, `FlattenedGuideTextTests` (ran, pass)                                                                          |
| Coach-token confirmation                       | high (with H-03) | Creating any coach token asks for confirmation that names what is shared and says Watch measurements never are                                                                                           | `CoachTokenRequestTests` (ran, pass)                                                                                             |
| Deletion copy and Apple Health (HK-G1)         | low              | The deletion screen and the Privacy Policy say Apple Health workouts and exports are not deleted                                                                                                         | Fixed in code (`AccountPrivacyView.swift:287`, `src/legal/content.js:157`); counsel review of the wording remains                |

## Open items (iPhone)

| Item                                                               | Severity      | State and owner                                                                   |
| ------------------------------------------------------------------ | ------------- | --------------------------------------------------------------------------------- |
| Full FORMAUITests run on the final tree                            | environmental | NOT RUN: the device connection dropped twice. Re-run on build 1.0.0 (3) with the phone unlocked and untouched and AutoFill suggestions off |
| OPUS-04 F2 haptics behind the workout cover                        | medium        | Code changed; needs device row I-15                                               |
| OPUS-04 F10 no training-sounds setting                             | low           | Open (feature parity with the website)                                            |
| OPUS-04 F11 support contact is a hard-coded personal mailto        | info          | Open; owner decision (a support address or the new `#support` page)               |
| OPUS-04 F12 landscape enabled, workout screen untested             | info          | Open; device row I-19, then owner decision on portrait-only                       |
| OPUS-11 F1 disjoint edits always conflict                          | medium        | Owner decision; conflict choices are explicit and nothing is lost silently        |
| OPUS-10 O10-06 phone-training ledger keeps a member reference      | low           | Open                                                                              |
| Native-engine R-01 re-tick keeps the running rest                  | low           | Deliberate difference from the web; owner decision                                |
| Native-engine R-03 rest-ring span with out-of-order sets           | low           | Needs a schema field; known limit for 1.0                                         |
| O23-05 guest Watch summary lost on a quick sign-in                 | low           | Open; no misattribution (`reports/OPUS-23.md`)                                    |
| Review lows R5-03, R5-05, R6-03; nit R7-02                         | low           | Open as declared (`reports/REVIEW-r5.md`)                                         |
| Widget W-1, W-2                                                    | low           | Open; see the [widget and Live Activity audit](WIDGET_AND_LIVE_ACTIVITY_AUDIT.md) |
| Performance P-04 to P-11                                           | low to medium | Open; see the [performance report](PERFORMANCE_REPORT.md)                         |
| Hosted CI flakiness (`WidgetGalleryTests.swift:52` and two others) | medium        | Open (OPUS-20 F4)                                                                 |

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

The distribution archive of `ea417f8` was made with `xcodebuild archive`, exported
with an App Store Connect export options file and uploaded with `xcodebuild
-exportArchive` (`archive/`). FORMAAppTests and FORMAUITests ran on the iPhone Air
(Debug, last `ea417f8` and `20b44cf`) with `xcodebuild test -scheme FORMA` and the
device as the destination. The result bundle is kept outside the repository because it
holds personal data.
