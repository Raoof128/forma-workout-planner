# Test matrix: App Store release gauntlet, 1 December 2026

This matrix lists every automated suite and manual check that bears on the iPhone
and Apple Watch 1.0 release, with what was actually executed. It covers the web
app, the API and Worker, the shared Swift package, the iPhone app, the Watch app,
the widget and the Live Activity. Date: 1 December 2026 (Australia/Sydney). Tree:
branch `release/app-store-hardening-2026-11-30`. App version 1.0.0 (2).

- **Native code:** frozen at `fb065e1`, after native-app review round 8 (APPROVE).
- **Web and server code:** `8ac88d5` (the R4-01 fix and the semgrep annotation),
  then a pending web fix for the deletion-page spec. The final commit is
  PENDING-FINAL.
- **Gauntlet tree:** the non-browser steps and the browser and account suites ran
  on `19fcfba` (`final2/summary.txt`). Web code changed after it (`8ac88d5` and the
  pending fix), so the web re-run on the final commit is PENDING-FINAL.

## How to read this matrix

- **Executed** counts come from a test runner's own summary line. **Declared** counts
  come from a `grep` of test declarations and are never counted as passes.
- A suite that compiled but did not run is NOT RUN. A suite that cannot run for an
  external reason (a missing device, certificate or account record) is BLOCKED.
- PENDING-FINAL marks a result that will exist only after the final commit is set:
  the re-runs of the failed browser and account suites, the re-run of the one
  environmental UI-test failure, and the `fb065e1` Release build with its install
  and launch. The hosted XCTest suites are not the manual device checklist, which
  has not been run.
- Evidence paths name logs and reports held outside the repository with this
  session: `final2/` (the gauntlet on `19fcfba`), `device/` (Release builds,
  bundle checks and the hosted XCTest runs on the iPhone Air: `device/test3/` is
  `fb065e1`, `device/test2/` is `600157b`), `integration/` (the integrated tree
  before the review-round fixes, 30 November), `baseline/` (unmodified
  `origin/main` at `7663873`) and `reports/` (agent reports). They are not
  committed because they hold local paths, raw output and, for the device runs,
  personal data; the results are reproduced here.
- Toolchain: Xcode 27.2 (27B52), Swift 6.4.2, XcodeGen 2.49.0, Node 24.21.0,
  disposable PostgreSQL 18.7 from Homebrew on port 55432. No simulator runtime is
  installed and, by the owner's rule, none was used.

## Web app

| Suite                | Command                            | Count              | Executed | Passed | Failed | Skipped | Blocked | Evidence                                                                                                                                                                                                                                                                                                                                                    |
| -------------------- | ---------------------------------- | ------------------ | -------- | ------ | ------ | ------- | ------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Lint                 | `npm run lint`                     | n/a                | yes      | pass   | 0      | 0       | 0       | `final2/lint.log`                                                                                                                                                                                                                                                                                                                                           |
| Formatting           | `npm run format:check`             | n/a                | yes      | pass   | 0      | 0       | 0       | `final2/format.log`                                                                                                                                                                                                                                                                                                                                         |
| Type check           | `npm run typecheck`                | n/a                | yes      | pass   | 0      | 0       | 0       | `final2/typecheck.log`                                                                                                                                                                                                                                                                                                                                      |
| Documentation links  | `npm run docs:check`               | 243 Markdown files | yes      | pass   | 0      | 0       | 0       | `final2/docs.log`                                                                                                                                                                                                                                                                                                                                           |
| Web build            | `npm run build`                    | n/a                | yes      | pass   | 0      | 0       | 0       | `final2/build.log`                                                                                                                                                                                                                                                                                                                                          |
| Unit                 | `npm run test:unit`                | 189                | 189      | 189    | 0      | 0       | 0       | `final2/unit.log`                                                                                                                                                                                                                                                                                                                                           |
| Browser, development | `npm run test:browser`             | 561                | 561      | 554    | 7      | 0       | 0       | `final2/browser.log` (rc 1). Six firefox 30 s timeouts under host load (`workout-editing.spec.js:180`; `workout-release.spec.js:190`, `:314`, `:385`, `:452`, `:502`) and one webkit assertion, `regressions.spec.js:52` "concurrent tabs preserve independent edits and merge session fields" (expected 77, received 40), untriaged. Re-run: PENDING-FINAL |
| Browser, production  | `npm run test:browser:production`  | 175                | 175      | 175    | 0      | 0       | 0       | `final2/browser-production.log` (rc 0)                                                                                                                                                                                                                                                                                                                      |
| Accounts             | `npm run test:accounts`            | 47 × 5 projects    | 235      | 221    | 14     | 0       | 0       | `final2/accounts.log` (rc 1): chromium 4, chromium-mobile 2, firefox 4, webkit 1, webkit-mobile 3 failed; nearly all 30 s timeouts under host load while Xcode builds ran. The new deletion-page spec `accounts-public-pages.spec.js:230` fails on chromium for real; a web fix is pending. Final result: PENDING-FINAL                                     |
| Accounts, production | `npm run test:accounts:production` | 47 × 5 projects    | 235      | 232    | 3      | 0       | 0       | `final2/accounts-production.log` (rc 1): chromium 46 of 47 and chromium-mobile 46 of 47 (the deletion-page spec), firefox 46 of 47 (lifecycle timeout, `accounts-lifecycle.spec.js:100`), webkit 47 of 47, webkit-mobile 47 of 47. Final result: PENDING-FINAL                                                                                              |

The development browser suite includes the axe-core accessibility pages
(`tests/accessibility.spec.js`, WCAG 2.0 to 2.2 AA tags), the legal and support
pages and the Watch summary display; none of those failed. On unmodified `main`
the baseline was 561 of 561 and 175 of 175 (`baseline/test-browser.log`,
`baseline/test-browser-production.log`). Main's hosted CI was red on an
intermittent `tests/routine-preview.spec.js:271` failure (OPUS-01 A01, OPUS-20 F2);
it passed in every local run recorded here.

## API, Worker and operations

| Suite                   | Command                    | Count                   | Executed | Passed | Failed | Skipped | Blocked | Evidence                                                                                                                                             |
| ----------------------- | -------------------------- | ----------------------- | -------- | ------ | ------ | ------- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| API build               | `npm run build:server`     | n/a                     | yes      | pass   | 0      | 0       | 0       | `final2/build-server.log`                                                                                                                            |
| API, real PostgreSQL 18 | `npm run test:server`      | 121                     | 121      | 121    | 0      | 0       | 0       | `final2/server.log` (baseline 104)                                                                                                                   |
| Worker gateway          | `npm run test:worker`      | 47                      | 47       | 47     | 0      | 0       | 0       | `final2/worker.log` (baseline 44)                                                                                                                    |
| Operations              | `npm run test:operations`  | 14 Python + 9 Node = 23 | 23       | 23     | 0      | 0       | 0       | `final2/operations.log`                                                                                                                              |
| Whitespace              | `git diff --check`         | n/a                     | yes      | pass   | 0      | 0       | 0       | `final2/diff-check.log`                                                                                                                              |
| Hosted CI (`ci.yml`)    | push or pull request       | n/a                     | no       | n/a    | n/a    | n/a     | n/a     | NOT RUN: the branch is not yet pushed; it runs when the pull request is opened                                                                       |
| Secret scan (gitleaks)  | `gitleaks` over the branch | 50+ commits             | yes      | pass   | 0      | 0       | 0       | Only synthetic deletion-token fixtures, each fingerprinted in `.gitleaksignore` (exact fingerprints, no rule or path allowlist); clean (`security/`) |
| Dependencies (OSV)      | `osv-scanner` on the lock  | 498 packages            | yes      | pass   | 0      | 0       | 0       | No issues found (`security/`)                                                                                                                        |
| Semgrep (CI rule packs) | CI security job rule packs | n/a                     | yes      | pass   | 0      | 0       | 0       | 0 findings after the `nosemgrep` annotation of the false-positive `regex_dos` hit in `src/account/deletionLink.js` (O23-07, `8ac88d5`)               |

Release-relevant API suites inside `test:server`: `coach-health-boundary.test.ts`
(no coach token reads or changes a Watch summary), `native-deletion.test.ts`
(iPhone-only member finishes deletion with the emailed code),
`workspace-light-sync.test.ts` (`?view=revision` and `?ack=minimal`),
`runtime-role.test.ts` (grants and `/readyz`), `server-housekeeping.test.ts`
(30-day and 2-day retention) and `workspace.test.ts` (ownership, concurrency,
idempotency, cascade on deletion).

## iOS shared code (Swift package)

| Suite                      | Command                                                                                                               | Count                    | Executed | Passed | Failed | Skipped | Blocked | Evidence                                                                                        |
| -------------------------- | --------------------------------------------------------------------------------------------------------------------- | ------------------------ | -------- | ------ | ------ | ------- | ------- | ----------------------------------------------------------------------------------------------- |
| FORMACoreTests             | `swift test --package-path ios`                                                                                       | 231 (`19fcfba`)          | 231      | 231    | 0      | 0       | 0       | `final2/swift-test.log`; 234 of 234 on `fb065e1` (review rounds 6 to 8, `reports/REVIEW-r5.md`) |
| FORMASurfacesTests         | same command                                                                                                          | 45                       | 45       | 45     | 0      | 0       | 0       | `final2/swift-test.log`; 45 of 45 on `fb065e1`                                                  |
| Generated native resources | `node scripts/build-ios-resources.mjs --check`                                                                        | 6 resources, 1,711 IDs   | yes      | pass   | 0      | 0       | 0       | `final2/ios-resources.log`                                                                      |
| Bundled media              | `python3 scripts/build-ios-media.py --check`                                                                          | n/a                      | yes      | pass   | 0      | 0       | 0       | `final2/ios-media.log`                                                                          |
| Web and native contract    | `swift run --package-path ios FORMAContractProbe . <out>.json` then `node scripts/check-ios-contracts.mjs <out>.json` | 1,711 generated workouts | 1,711    | 1,711  | 0      | 0       | 0       | `final2/contract-probe.log`, `final2/contract-check.log`                                        |

`swift test` runs two bundles: on `19fcfba`, 231 FORMACore tests and 45
FORMASurfaces tests, 276 in all; on `fb065e1`, 234 and 45, 279 in all (the two
new `WatchDiscardNoticeTests` and one more `WatchSummaryTests`). Release-relevant
FORMACore classes on `19fcfba`: `AccountSyncTests` (40), `LightSyncTests` (24),
`WorkspaceStoreTests` (19), `WorkoutEngineTests` (15), `RestParityTests` (9),
`WatchSummaryTests` (9), `WatchRecordingIdentityTests` (8), `StoreSetAsideTests`
(4), `AccountDeletionWireTests` (6), `MeasurementInputHardeningTests` (8),
`SpokenMeasurementTests` (2), `FlattenedGuideTextTests` (3). FORMASurfaces
classes: `WorkoutActivityStateTests` (13), `SnapshotReaderTests` (10),
`TrainingPresentationTests` (10), `TrainingSnapshotTests` (7),
`ExtendedRestActivityTests` (4), `WidgetWeekdayLanguageTests` (1). These run on
the Mac (arm64e macOS 14 target), not on a phone.

## iPhone app

| Suite                                   | Command                                                                                                                                   | Count   | Executed                                          | Passed | Failed | Skipped | Blocked | Evidence                                                                                                                                                                                                                                                                                                                                                                                                                        |
| --------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- | ------- | ------------------------------------------------- | ------ | ------ | ------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Project generation and Debug test build | `cd ios && xcodegen generate`, then `xcodebuild build-for-testing -scheme FORMA -destination 'generic/platform=iOS' -configuration Debug` | n/a     | yes, on `fb065e1`                                 | pass   | 0      | 0       | 0       | Built for the device test run (`device/test3/xcodebuild-test.log`); the implementer's `build-for-testing` also succeeded in every native round through round 8 (`reports/IMPL-native-app-r3.md`)                                                                                                                                                                                                                                |
| Release build                           | `xcodebuild build -scheme FORMA -destination 'generic/platform=iOS' -configuration Release`, then dev-signed                              | n/a     | yes, on `a397d62`                                 | pass   | 0      | 0       | 0       | BUILD SUCCEEDED with Xcode 27.2: 1.0.0 (2), minimum iOS 17.0 and watchOS 10.0, `UIDeviceFamily` [1]; the Watch app, widget and Live Activity extensions built in the same run (`device/a397d62-binary-checks.txt`). `fb065e1` Release build: PENDING-FINAL (`device/rel2/`)                                                                                                                                                     |
| FORMAAppTests (hosted unit tests)       | `xcodebuild test -scheme FORMA -destination <iPhone Air>` (Debug, `fb065e1`)                                                              | 270     | 270                                               | 270    | 0      | 0       | 0       | Physical iPhone Air, iOS 27.x (`device/test3/`). Earlier: `600157b` 254 of 254 (`device/test2/`); `a397d62` 243 with one test bug, since fixed (logs not retained). No simulator used                                                                                                                                                                                                                                           |
| FORMAUITests                            | same                                                                                                                                      | 27      | 27                                                | 24     | 1      | 2       | 0       | `AccountExperienceTests.testSignInSubmitWaitsForAnEmailAndAPassword` failed: the phone's saved-password AutoFill suggestion covers the password field (environmental; confirmed from screen-recording frames in three runs, not committed because they hold personal data). Skipped by design: the manual-password and Home Screen gallery fixtures need an isolated simulator. Re-run: PENDING-FINAL. Same result on `600157b` |
| iOS 17 compatibility                    | `ios.yml` compatibility step                                                                                                              | n/a     | 0                                                 | 0      | 0      | 0       | 0       | NOT RUN: no iOS 17 runtime on the CI runner or this Mac (OPUS-20 F5)                                                                                                                                                                                                                                                                                                                                                            |
| Embedded extension check                | `python3 scripts/check-ios-widget-bundle.py <FORMA.app>`                                                                                  | n/a     | yes, on the dev-signed Release build of `a397d62` | pass   | 0      | 0       | 0       | Embedded signature verified; protected App Group on the widget only; Live Activity unprotected and local; no database or Health link in the extensions; privacy manifests in the app, Watch app, widget and Live Activity; six widget families. `--distribution` correctly refuses a development-signed bundle (`device/a397d62-binary-checks.txt`). `fb065e1`: PENDING-FINAL                                                   |
| Physical iPhone checklist               | [DEVICE_TEST_RESULTS.md](DEVICE_TEST_RESULTS.md)                                                                                          | 21 rows | 0                                                 | 0      | 0      | 0       | 0       | NOT RUN on build 2: the owner has not run the rows                                                                                                                                                                                                                                                                                                                                                                              |

FORMAAppTests on `fb065e1` include every test named by review rounds 4 to 8, for
example `WatchWorkoutCoordinatorTests` (46), `LaunchRecoveryTests` (25),
`AccountLifecycleTests` (34), `RootFailureTests` (5), `AccountSignOutRaceTests`
(1), `LiftingVolumeChangeWordingTests` (1) and `ReceiptWatchNoticeTests` (1), all
passed. The Debug-only `LaunchIsolation` change gives a hosted run its own storage
partition and an in-memory session, so the device run does not touch the owner's
training or Keychain session (`testTestLaunchesNeverTouchTheRealTrainingOrKeychain`
passed).

## Apple Watch

| Suite                    | Command                                                 | Count   | Executed             | Passed | Failed | Skipped | Blocked | Evidence                                                                                                                                                                                    |
| ------------------------ | ------------------------------------------------------- | ------- | -------------------- | ------ | ------ | ------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| watchOS test target      | none                                                    | 0       | 0                    | 0      | 0      | 0       | 0       | No watchOS test target exists (`ios/project.yml`; OPUS-20 F7). Gap, not a pass                                                                                                              |
| Watch logic in FORMACore | `swift test --package-path ios`                         | 19      | 19                   | 19     | 0      | 0       | 0       | `WatchSummaryTests` 9, `WatchRecordingIdentityTests` 8, `WatchTotalsTests` 2 on `19fcfba` (`final2/swift-test.log`); `fb065e1` adds `WatchDiscardNoticeTests` 2 and one `WatchSummaryTests` |
| iPhone Watch coordinator | FORMAAppTests `WatchWorkoutCoordinatorTests`            | 46      | 46                   | 46     | 0      | 0       | 0       | Part of the FORMAAppTests run on the iPhone Air on `fb065e1`; the Watch itself is not involved                                                                                              |
| watchOS build            | `xcodebuild build -scheme FORMAWatch` (generic watchOS) | n/a     | yes, through round 8 | pass   | 0      | 0       | 0       | BUILD SUCCEEDED in every native round through round 8 (implementer report, `reports/IMPL-native-app-r3.md`); also built as the embedded Watch app of the `a397d62` Release build            |
| Physical Watch checklist | [DEVICE_TEST_RESULTS.md](DEVICE_TEST_RESULTS.md)        | 23 rows | 0                    | 0      | 0      | 0       | 23      | BLOCKED: the Apple Watch Ultra 3 is unavailable to `devicectl`. Includes device checks D1 to D3 for O23-02 (rows W-21 to W-23)                                                              |

## Widget and Live Activity

| Suite                                   | Command                                                                                                                                                                                                                            | Count                   | Executed | Passed | Failed | Skipped | Blocked | Evidence                                                                                                              |
| --------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------- | -------- | ------ | ------ | ------- | ------- | --------------------------------------------------------------------------------------------------------------------- |
| Snapshot, presentation and LA state     | `swift test --package-path ios` (FORMASurfaces)                                                                                                                                                                                    | 45                      | 45       | 45     | 0      | 0       | 0       | `final2/swift-test.log`                                                                                               |
| Widget projection and rendering         | FORMAAppTests (`WidgetProjectionTests` 9, `WidgetRenderingTests` 2, `WidgetProjectionPerformanceTests` 1)                                                                                                                          | 12                      | 12       | 12     | 0      | 0       | 0       | iPhone Air run on `fb065e1`                                                                                           |
| Live Activity controller and intents    | FORMAAppTests (`WorkoutLiveActivityModelTests` 15, `WorkoutLiveActivityControllerTests` 14, `WorkoutLiveActivityMappingTests` 6, `WorkoutActivityRenderingTests` 2, `LiveActivitySystemEndTests` 2, `LiveActivityReEnableTests` 2) | 41                      | 41       | 41     | 0      | 0       | 0       | iPhone Air run on `fb065e1`. These tests swap in an inert ActivityKit host, so they do not exercise the real system   |
| Widget deep links and gallery           | FORMAUITests (`WidgetGalleryTests` 1, `TodayLayoutAndWidgetRoutingTests` 6)                                                                                                                                                        | 7                       | 7        | 6      | 0      | 1       | 0       | iPhone Air run on `fb065e1`; `WidgetGalleryTests` skips on a device by design; it was flaky on hosted CI (OPUS-20 F4) |
| On-device widget and Live Activity rows | [DEVICE_TEST_RESULTS.md](DEVICE_TEST_RESULTS.md)                                                                                                                                                                                   | rows I-09 to I-11, W-16 | 0        | 0      | 0      | 0       | 1       | iPhone rows NOT RUN; Smart Stack row BLOCKED                                                                          |

## Re-review and audit status

| Item                                    | State                                                                                                                                                                                                                                                          |
| --------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Server branch review (round 2)          | Approved with nits; R2-01 fixed                                                                                                                                                                                                                                |
| Native-engine branch review             | Approved with nits; round-2 fixes merged                                                                                                                                                                                                                       |
| Sync fixes, fresh-agent re-review       | Round 2 APPROVE WITH NITS (`reports/REVIEW-sync-r2.md`); RS2-01 fixed in native round 3                                                                                                                                                                        |
| Native-app fixes, fresh-agent re-review | Round 2 REQUEST CHANGES; rounds 3, 4 and 5 APPROVE WITH NITS (O23-02 partial in round 5); round 6 REQUEST CHANGES (R6-01, medium); round 7 APPROVE WITH NITS; round 8 APPROVE on `fb065e1` (`reports/REVIEW-native-app-r3.md`, `REVIEW-r4.md`, `REVIEW-r5.md`) |
| Auth fixes, fresh-agent re-review       | Rounds 2, 3 and 4 APPROVE WITH NITS (`reports/REVIEW-auth-r2.md`, `REVIEW-auth-legal-r3.md`, `REVIEW-r4.md`); R4-01 fixed in `8ac88d5`                                                                                                                         |
| Legal fixes, fresh-agent re-review      | Rounds 2 and 3 APPROVE WITH NITS (`reports/REVIEW-legal-r2.md`, `REVIEW-auth-legal-r3.md`)                                                                                                                                                                     |
| OPUS-23 independent final audit         | Done (`reports/OPUS-23.md`): NOT READY, and BLOCKED by external dependencies; no critical or high finding. O23-02 (medium) fixed in code over rounds 5 to 8, device checks D1 to D3 BLOCKED; O23-07 annotated                                                  |

## Totals for the final tree

Executed and passed: 189 web unit, 121 API, 47 Worker, 23 operations, 175
production browser tests, 276 Swift package tests on `19fcfba` (279 on
`fb065e1`), 1,711 contract cases, 270 FORMAAppTests and 24 FORMAUITests on the
iPhone Air (`fb065e1`), the `a397d62` Release build and the embedded-bundle check.

Failed: 7 of 561 development browser tests; 14 of 235 account tests; 3 of 235
production-build account tests (all on `19fcfba`, mostly timeouts under host load,
plus the deletion-page spec and the untriaged webkit concurrent-tab assertion); 1
FORMAUITests test (environmental AutoFill overlay). Skipped: 2 FORMAUITests tests,
by design. Re-runs on the final commit: PENDING-FINAL.

NOT RUN: iOS 17 compatibility and every manual physical-device row on the iPhone.
BLOCKED: every Watch device row, including D1 to D3.
