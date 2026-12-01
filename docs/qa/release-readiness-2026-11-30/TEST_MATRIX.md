# Test matrix: App Store release gauntlet, 1 December 2026

This matrix lists every automated suite and manual check that bears on the iPhone
and Apple Watch 1.0 release, with what was actually executed. It covers the web
app, the API and Worker, the shared Swift package, the iPhone app, the Watch app,
the widget and the Live Activity. Date: 1 December 2026 (Australia/Sydney). Tree:
branch `release/app-store-hardening-2026-11-30`; the code under test is `030ca7e`,
and `a397d62` adds only `AGENT.md`, `CHANGELOG.md` and the
[agent ledger](AGENT_EXECUTION_LEDGER.md). App version 1.0.0 (2).

## How to read this matrix

- **Executed** counts come from a test runner's own summary line. **Declared** counts
  come from a `grep` of test declarations and are never counted as passes.
- A suite that compiled but did not run is NOT RUN. A suite that cannot run for an
  external reason (a missing device, certificate or account record) is BLOCKED.
- PENDING-ORCH marks a result that the orchestrator is still collecting. The browser
  and account Playwright suites on the final tree, and FORMAAppTests and
  FORMAUITests on the physical iPhone Air (Debug build of `a397d62`), were running
  when this file was written. Those XCTest suites are not the manual device
  checklist, which has not been run.
- Evidence paths name logs and reports held outside the repository with this
  session: `final/` (final tree), `device/` (Release build and bundle checks on
  `a397d62`), `integration/` (the integrated tree before the
  review-round fixes, 30 November), `baseline/` (unmodified `origin/main` at
  `7663873`) and `reports/` (agent reports). They are not committed because they
  hold local paths and raw output; the results are reproduced here.
- Toolchain: Xcode 27.2 (27B52), Swift 6.4.2, XcodeGen 2.49.0, Node 24.21.0,
  disposable PostgreSQL 18.7 from Homebrew on port 55432. No simulator runtime is
  installed and, by the owner's rule, none was used.

## Web app

| Suite                | Command                            | Count                | Executed     | Passed       | Failed       | Skipped      | Blocked      | Evidence                                                                           |
| -------------------- | ---------------------------------- | -------------------- | ------------ | ------------ | ------------ | ------------ | ------------ | ---------------------------------------------------------------------------------- |
| Lint                 | `npm run lint`                     | n/a                  | yes          | pass         | 0            | 0            | 0            | `final/lint.log`                                                                   |
| Formatting           | `npm run format:check`             | n/a                  | yes          | pass         | 0            | 0            | 0            | `final/format.log`                                                                 |
| Type check           | `npm run typecheck`                | n/a                  | yes          | pass         | 0            | 0            | 0            | `final/typecheck.log`                                                              |
| Documentation links  | `npm run docs:check`               | 223 Markdown files   | yes          | pass         | 0            | 0            | 0            | `final/docs.log` (before these release documents existed)                          |
| Web build            | `npm run build`                    | n/a                  | yes          | pass         | 0            | 0            | 0            | `final/build.log` (chunk-size warning only)                                        |
| Unit                 | `npm run test:unit`                | 185                  | 185          | 185          | 0            | 0            | 0            | `final/unit.log`                                                                   |
| Browser, development | `npm run test:browser`             | PENDING-ORCH (final) | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | `final/browser.log`; integrated tree 561 of 561 passed (`integration/browser.log`) |
| Browser, production  | `npm run test:browser:production`  | PENDING-ORCH (final) | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | integrated tree 175 of 175 passed (`integration/browser-production.log`)           |
| Accounts             | `npm run test:accounts`            | PENDING-ORCH (final) | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | integrated-tree run void: the Mac slept mid-run (`integration/accounts.log`)       |
| Accounts, production | `npm run test:accounts:production` | PENDING-ORCH (final) | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | integrated-tree run void (`integration/accounts-production.log`)                   |

The development browser suite includes the axe-core accessibility pages
(`tests/accessibility.spec.js`, WCAG 2.0 to 2.2 AA tags), the legal and support
pages and the Watch summary display. On unmodified `main` the baseline was 561 of
561 and 175 of 175 (`baseline/test-browser.log`,
`baseline/test-browser-production.log`). Main's hosted CI was red on an
intermittent `tests/routine-preview.spec.js:271` failure (OPUS-01 A01, OPUS-20 F2);
it passed in every local run recorded here.

## API, Worker and operations

| Suite                  | Command                   | Count                   | Executed | Passed | Failed | Skipped | Blocked | Evidence                                                                  |
| ---------------------- | ------------------------- | ----------------------- | -------- | ------ | ------ | ------- | ------- | ------------------------------------------------------------------------- |
| API build              | `npm run build:server`    | n/a                     | yes      | pass   | 0      | 0       | 0       | `final/build-server.log`                                                  |
| API, real PostgreSQL   | `npm run test:server`     | 121                     | 121      | 121    | 0      | 0       | 0       | `final/server.log` (baseline 104)                                         |
| Worker gateway         | `npm run test:worker`     | 47                      | 47       | 47     | 0      | 0       | 0       | `final/worker.log` (baseline 44)                                          |
| Operations             | `npm run test:operations` | 14 Python + 9 Node = 23 | 23       | 23     | 0      | 0       | 0       | `final/operations.log`                                                    |
| Whitespace             | `git diff --check`        | n/a                     | yes      | pass   | 0      | 0       | 0       | `final/diff-check.log`                                                    |
| Hosted CI (`ci.yml`)   | push or pull request      | n/a                     | no       | n/a    | n/a    | n/a     | n/a     | NOT RUN: the branch is not pushed                                         |
| Secret scan (gitleaks) | CI security job           | n/a                     | no       | n/a    | n/a    | n/a     | n/a     | NOT RUN on this tree; 0 findings on the audit base (`reports/OPUS-15.md`) |

Release-relevant API suites inside `test:server`: `coach-health-boundary.test.ts`
(no coach token reads or changes a Watch summary), `native-deletion.test.ts`
(iPhone-only member finishes deletion with the emailed code),
`workspace-light-sync.test.ts` (`?view=revision` and `?ack=minimal`),
`runtime-role.test.ts` (grants and `/readyz`), `server-housekeeping.test.ts`
(30-day and 2-day retention) and `workspace.test.ts` (ownership, concurrency,
idempotency, cascade on deletion).

## iOS shared code (Swift package)

| Suite                      | Command                                                                                                               | Count                    | Executed | Passed | Failed | Skipped | Blocked | Evidence                                               |
| -------------------------- | --------------------------------------------------------------------------------------------------------------------- | ------------------------ | -------- | ------ | ------ | ------- | ------- | ------------------------------------------------------ |
| FORMACoreTests             | `swift test --package-path ios`                                                                                       | 223                      | 223      | 223    | 0      | 0       | 0       | `final/swift-test.log`                                 |
| FORMASurfacesTests         | same command                                                                                                          | 45                       | 45       | 45     | 0      | 0       | 0       | `final/swift-test.log`                                 |
| Generated native resources | `node scripts/build-ios-resources.mjs --check`                                                                        | 6 resources, 1,711 IDs   | yes      | pass   | 0      | 0       | 0       | `final/ios-resources.log`                              |
| Bundled media              | `python3 scripts/build-ios-media.py --check`                                                                          | n/a                      | yes      | pass   | 0      | 0       | 0       | `final/ios-media.log`                                  |
| Web and native contract    | `swift run --package-path ios FORMAContractProbe . <out>.json` then `node scripts/check-ios-contracts.mjs <out>.json` | 1,711 generated workouts | 1,711    | 1,711  | 0      | 0       | 0       | `final/contract-probe.log`, `final/contract-check.log` |

`swift test` runs two bundles: 223 FORMACore tests and 45 FORMASurfaces tests, 268
in all. Release-relevant FORMACore classes: `AccountSyncTests` (40),
`LightSyncTests` (24), `WorkspaceStoreTests` (18), `WorkoutEngineTests` (15),
`RestParityTests` (9), `WatchSummaryTests` (9), `WatchRecordingIdentityTests` (3),
`StoreSetAsideTests` (3), `AccountDeletionWireTests` (6),
`MeasurementInputHardeningTests` (8), `SpokenMeasurementTests` (2),
`FlattenedGuideTextTests` (3). FORMASurfaces classes: `WorkoutActivityStateTests`
(13), `SnapshotReaderTests` (10), `TrainingPresentationTests` (10),
`TrainingSnapshotTests` (7), `ExtendedRestActivityTests` (4),
`WidgetWeekdayLanguageTests` (1). These run on the Mac (arm64e macOS 14 target),
not on a phone.

## iPhone app

| Suite                                   | Command                                                                                                                                   | Count        | Executed                                          | Passed       | Failed       | Skipped      | Blocked      | Evidence                                                                                                                                                                                                                                                                                                              |
| --------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------- | ------------ | ------------------------------------------------- | ------------ | ------------ | ------------ | ------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Project generation and Debug test build | `cd ios && xcodegen generate`, then `xcodebuild build-for-testing -scheme FORMA -destination 'generic/platform=iOS' -configuration Debug` | n/a          | PENDING-ORCH                                      | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | Built as part of the device test run on `a397d62`; earlier, the integrated tree built for testing on 30 November 22:28 (`integration/ios-build.log`)                                                                                                                                                                  |
| Release build                           | `xcodebuild build -scheme FORMA -destination 'generic/platform=iOS' -configuration Release`, then dev-signed                              | n/a          | yes, on `a397d62`                                 | pass         | 0            | 0            | 0            | BUILD SUCCEEDED with Xcode 27.2: 1.0.0 (2), minimum iOS 17.0 and watchOS 10.0, `UIDeviceFamily` [1]; the Watch app, widget and Live Activity extensions built in the same run (`device/a397d62-binary-checks.txt`)                                                                                                    |
| FORMAAppTests (hosted unit tests)       | `xcodebuild test -scheme FORMA -destination <iPhone Air>` (Debug, `a397d62`)                                                              | 243 declared | PENDING-ORCH                                      | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | Running on the physical iPhone Air at the time of writing; no simulator used                                                                                                                                                                                                                                          |
| FORMAUITests                            | same                                                                                                                                      | 27 declared  | PENDING-ORCH                                      | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | Running on the physical iPhone Air (Debug, `a397d62`). Two tests skip themselves on a device by design. Hosted CI (`ios.yml`) not run on this branch                                                                                                                                                                  |
| iOS 17 compatibility                    | `ios.yml` compatibility step                                                                                                              | n/a          | 0                                                 | 0            | 0            | 0            | 0            | NOT RUN: no iOS 17 runtime on the CI runner or this Mac (OPUS-20 F5)                                                                                                                                                                                                                                                  |
| Embedded extension check                | `python3 scripts/check-ios-widget-bundle.py <FORMA.app>`                                                                                  | n/a          | yes, on the dev-signed Release build of `a397d62` | pass         | 0            | 0            | 0            | Embedded signature verified; protected App Group on the widget only; Live Activity unprotected and local; no database or Health link in the extensions; privacy manifests in the app, Watch app, widget and Live Activity; six widget families. Distribution signing not checked (`device/a397d62-binary-checks.txt`) |
| Physical iPhone checklist               | [DEVICE_TEST_RESULTS.md](DEVICE_TEST_RESULTS.md)                                                                                          | 21 rows      | 0                                                 | 0            | 0            | 0            | 0            | NOT RUN on build 2                                                                                                                                                                                                                                                                                                    |

FORMAAppTests include the release fixes' app-target tests (for example
`WatchWorkoutCoordinatorTests`, 35 declared; `LaunchRecoveryTests`, 16 declared;
`NativeEngineReleaseFixTests`; `AccountLifecycleTests`). The Debug-only
`LaunchIsolation` change gives a hosted run its own storage partition and an
in-memory session, so the device run does not touch the owner's training or
Keychain session.

## Apple Watch

| Suite                    | Command                                              | Count       | Executed          | Passed       | Failed       | Skipped      | Blocked      | Evidence                                                                                              |
| ------------------------ | ---------------------------------------------------- | ----------- | ----------------- | ------------ | ------------ | ------------ | ------------ | ----------------------------------------------------------------------------------------------------- |
| watchOS test target      | none                                                 | 0           | 0                 | 0            | 0            | 0            | 0            | No watchOS test target exists (`ios/project.yml`; OPUS-20 F7). Gap, not a pass                        |
| Watch logic in FORMACore | `swift test --package-path ios`                      | 14          | 14                | 14           | 0            | 0            | 0            | `WatchSummaryTests` 9, `WatchRecordingIdentityTests` 3, `WatchTotalsTests` 2 (`final/swift-test.log`) |
| iPhone Watch coordinator | FORMAAppTests `WatchWorkoutCoordinatorTests`         | 35 declared | PENDING-ORCH      | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | Part of the FORMAAppTests run on the iPhone Air; the Watch itself is not involved                     |
| watchOS build            | built as the embedded Watch app of the Release build | n/a         | yes, on `a397d62` | pass         | 0            | 0            | 0            | `FORMAWatch.app` built in the same Release run (`device/a397d62-binary-checks.txt`)                   |
| Physical Watch checklist | [DEVICE_TEST_RESULTS.md](DEVICE_TEST_RESULTS.md)     | 20 rows     | 0                 | 0            | 0            | 0            | 20           | BLOCKED: the Apple Watch Ultra 3 is unavailable                                                       |

## Widget and Live Activity

| Suite                                   | Command                                                                                                    | Count                     | Executed     | Passed       | Failed       | Skipped      | Blocked      | Evidence                                                                                                           |
| --------------------------------------- | ---------------------------------------------------------------------------------------------------------- | ------------------------- | ------------ | ------------ | ------------ | ------------ | ------------ | ------------------------------------------------------------------------------------------------------------------ |
| Snapshot, presentation and LA state     | `swift test --package-path ios` (FORMASurfaces)                                                            | 45                        | 45           | 45           | 0            | 0            | 0            | `final/swift-test.log`                                                                                             |
| Widget projection and rendering         | FORMAAppTests (`WidgetProjectionTests`, `WidgetRenderingTests`, `WidgetProjectionPerformanceTests`)        | declared, part of the 243 | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | Part of the iPhone Air run                                                                                         |
| Live Activity controller and intents    | FORMAAppTests (`WorkoutLiveActivityTests`, `WorkoutActivityRenderingTests`, `NativeEngineReleaseFixTests`) | declared, part of the 243 | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | Part of the iPhone Air run. These tests swap in an inert ActivityKit host, so they do not exercise the real system |
| Widget deep links and gallery           | FORMAUITests (`WidgetGalleryTests`, `TodayLayoutAndWidgetRoutingTests`)                                    | declared, part of the 27  | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | PENDING-ORCH | Part of the iPhone Air run; `WidgetGalleryTests` skips on a device; it was flaky on hosted CI (OPUS-20 F4)         |
| On-device widget and Live Activity rows | [DEVICE_TEST_RESULTS.md](DEVICE_TEST_RESULTS.md)                                                           | rows I-09 to I-11, W-16   | 0            | 0            | 0            | 0            | 1            | iPhone rows NOT RUN; Smart Stack row BLOCKED                                                                       |

## Re-review and audit status

| Item                                                 | State                                                                                                                                                |
| ---------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| Server branch review (round 2)                       | Approved with nits; R2-01 fixed in `030ca7e`                                                                                                         |
| Native-engine branch review                          | Approved with nits; round-2 fixes merged                                                                                                             |
| Sync round-2 fixes, fresh-agent re-review            | APPROVE WITH NITS (`reports/REVIEW-sync-r2.md`: RS2-01 low, the automatic member-copy set-aside is not all-or-nothing)                               |
| Native-app round-2 fixes, fresh-agent re-review      | REQUEST CHANGES (`reports/REVIEW-native-app-r2.md`: no high; three medium, RN2-01 to RN2-03). Round-3 fix in progress on `release-fix/native-app-r3` |
| Auth round-2 to round-4 fixes, fresh-agent re-review | APPROVE WITH NITS (`reports/REVIEW-auth-r2.md`: lows RA2-01 to RA2-05)                                                                               |
| Legal round-2 fixes, fresh-agent re-review           | APPROVE WITH NITS (`reports/REVIEW-legal-r2.md`: lows RL2-01 to RL2-03)                                                                              |
| OPUS-23 final audit of the integrated branch         | NOT RUN                                                                                                                                              |

## Totals for the final tree

Executed and passed, excluding PENDING-ORCH suites: 185 web unit, 121 API, 47
Worker, 23 operations, 268 Swift package tests (FORMACoreTests 223 plus
FORMASurfacesTests 45), 1,711 contract cases, the Release build of `a397d62` and
the embedded-bundle check. Failed: 0. Skipped: 0. PENDING-ORCH: the four Playwright
suites on the final tree, FORMAAppTests (243 declared) and FORMAUITests (27
declared) on the iPhone Air. NOT RUN: iOS 17 compatibility and every manual
physical-device row on the iPhone. BLOCKED: every Watch device row.
