# Build 3 physical device tests

| Device                                                       | OS             | Initial evidence                                                                                                                |
| ------------------------------------------------------------ | -------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| iPhone Air                                                   | iOS 27.2.1     | Core Device reported paired, local-network transport, and Developer Mode enabled. Installed FORMA 1.0.0 (3), source unverified. |
| Apple Watch Ultra 3                                          | watchOS 27.2.1 | Core Device reported paired, local-network transport, and Developer Mode enabled. Installed FORMA 1.0.0 (3), source unverified. |
| Compact and large iPhone, iOS 17.0 and latest iOS simulators | Pending        | No simulator runtime discovered during initial inventory.                                                                       |
| Watch simulator                                              | Pending        | No watchOS simulator runtime discovered during initial inventory.                                                               |

Use synthetic guest and member fixtures. Maintain the existing training
workspace during development installs. Capture exact candidate, test result,
evidence file and whether the harness or the owner executed the step. The
[prior manual matrix](../release-readiness-2026-11-30/DEVICE_TEST_RESULTS.md)
contains the journeys to rerun. Production member data stays outside testing.

Use a disposable device or a development build with separate bundle and App
Group identifiers for journeys that reset or mutate training. The Debug
`--ui-testing` flag isolates the training database and account session.
The widget bridge addresses its configured App Group and the Watch recording
marker uses the app's defaults. Release ignores the test flag. Use the QA
scheme when testing widget links through the system resolver.

## Build 3 additions to the manual matrix

| Journey                                 | Expected behaviour                                                                                                                                                                          |
| --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| First unlock                            | After a reboot the phone refuses locked set changes until first unlock. After first unlock a supported locked action writes durably.                                                        |
| Active workout, Watch and Live Activity | Show the first unfinished set. A duplicate receipt or stale button leaves a later set or rest intact. Workout and owner transitions remove obsolete activities.                             |
| Discard on both devices                 | For an interrupted request, verify the exact recording after relaunch and count only the intended Apple Health writes. No test writes fabricated measurements.                              |
| Picker on iOS 17.0 and current iOS      | With the keyboard active at ordinary and accessibility sizes, select from two searches. Add follows the selection order. Keep retains the choices and Discard leaves the routine unchanged. |
| Account reconciliation                  | Register, log in, enrol MFA, sync an offline workout around a web edit, revoke the session and finish deletion with a disposable account.                                                   |

The older Face ID expectation for each Lock Screen workout button no longer
applies to the owner-approved first-unlock design. Test unlocked, locked
after first unlock, and locked immediately after restart separately.

## Executed setup and connection checks

An isolated development app from `c86abbf` built and signed successfully for
the iPhone Air and installed through Core Device. Its separate ID, app group and
invalid account origin preserve the owner's installed app and training. It
omits the Watch, HealthKit and Live Activity targets from this physical test
fixture. The launch was refused while the phone was locked. At resume the phone
was unavailable (Core Device 4016) and the paired Watch was disconnected.
The 13:28 AEDT Core Device recheck again reported the iPhone unavailable and
paired Watch disconnected. Developer Mode remained enabled on both devices.
The physical matrix and App Store captures remain open.

The latest iOS simulator runtime, iOS 27.2 build 24B114, finished downloading
and appeared as ready. The minimum iOS 17 and watchOS runtimes are still absent.

## Large iPhone simulator

The iPhone 18 Pro Max on iOS 27.2 ran the hosted Debug suite at `cc5dd88`.
Of 382 completed cases, 371 passed, 11 failed and none skipped. The 11 cases
produced 33 failure events. Six required actual file-protection attributes
which this simulator returned as nil. Three Watch cases prompted a queue fix
and fixture corrections. Two widget rendering cases remain separate from the
12 passing widget projection cases.

The full UI suite began one Motion Off case. Free disk fell below 1 GiB
and the orchestrator canceled the run. The 383 entries in the Xcode summary
include the canceled UI case as the twelfth failed entry. It produced no UI
verdict. A genuine 1320 × 2868 PNG of the You screen was captured from the
synthetic app during the run. It is internal visual evidence.

Private evidence lives under `simulator/large-light-cc5dd88.xcresult`,
`simulator/large-light-cc5dd88.log` and
`simulator/large-current-ui-cc5dd88.png`. The synthetic large simulator was
removed after retaining the evidence, preserving room for a targeted recheck.
Physical protection and release verification require actual devices.
[Apple guidance on testing release builds](https://developer.apple.com/documentation/xcode/testing-a-release-build)

## Compact iPhone simulator

The iPhone SE (3rd generation) on iOS 27.2 (24B114) ran a focused hosted
recheck at `6d1f879`. All six cases passed, four Watch cases and both
unaltered widget rendering tests. This run exercised the corrected Watch
discard order and restored the expected test session setup. It also
successfully rendered the widget states and standalone privacy-redaction
control. The earlier image-provider and PNG failures did not recur.
The six real file-protection cases were outside this recheck.

Both light and dark Today screenshots are genuine 750 × 1334 PNGs from the
running synthetic workspace. They show the primary workout action and tab
bar at compact height. An early light capture landed on the launch screen.
The settled light and dark captures are the visual evidence. Their size and
simulator scope make them internal QA material.

Private evidence is in `simulator/compact-light-6d1f879.xcresult`,
`simulator/compact-light-6d1f879-summary.json` and the two
`simulator/compact-today-*-6d1f879.png` captures.

A separate Xcode run at `81bce3c` passed one hosted account case and
15 UI cases. It reached exercise picking, the three screenshot tours, both
performance cases, widget routes, largest accessibility text, compact
landscape, navigation and the first completed offline-workout scenario.
The disk monitor interrupted the next session-notes case below 1.5 GiB.
Xcode exit 75 recorded 17 entries with 16 passes, one canceled failure
entry and zero skips. The 16 completed cases had zero functional failures.
The rest of the requested UI target remains open.

All three screenshot tours passed and exported 15 genuine PNGs at 750 × 1334
in `simulator/compact-screenshot-tour-81bce3c`. The attachment manifest maps
Today, plan, routine, active logging, rest, receipt, progress, account,
library, technique and hold screens to their files. These have a separate
scope from final App Store screenshot sets. The exact test evidence is
`simulator/compact-ui-light-81bce3c.xcresult`.

The exact `a4f1daf` probe passed 48 hosted cases and the UI test for a
completed set surviving process termination and finishing once. It
covered cleared or omitted measure display, Live Activity action gating,
queued rest identity and Watch end and recovery regressions. Zero
completed cases failed or skipped. The session-notes case started and
was canceled by the disk monitor, so the terminal Xcode summary has 49
passes and one canceled entry shown as failed. Exit 75 records an
interruption. The private receipt is
`simulator/final-compact-light-a4f1daf.xcresult`.

The task-created iOS 27.2 simulator and runtime were removed after the
result bundles and screenshot captures were verified. The owner's
physical app and records were preserved.

Xcode 27.2 returned exit 70 for `-downloadPlatform iOS -buildVersion 17.0`
and `-downloadPlatform watchOS -buildVersion 10.0` with the arm64 variant.
It reported that neither exact minimum runtime was available for download.
The project's 17.0 and 10.0 deployment settings are recorded separately.

## Apple Watch simulator

The exact `a4f1daf` Watch app built in Debug and installed on an unpaired
Apple Watch Ultra 3 (49 mm) simulator running watchOS 27.2 (24S116). The app
opened and relaunched after terminating its first process. Two genuine
422 × 514 PNGs were visually checked. Each shows FORMA's strength workout
start screen. The Watch workout was never started and no HealthKit data was
recorded or transferred. Paired workout, permissions, and recovery remain
physical-device journeys.

The Xcode bundle `simulator/supported-watch-a4f1daf.xcresult`, the build,
install and launch logs, and the `-home.png` and `-relaunch.png` captures
are in the private evidence directory. Xcode reported a successful build
with an AppIntents extraction diagnostic for the standalone Watch target.

## Final iPhone draft and Watch request regressions

Xcode's recovery download supplied iOS 27.2 (24B91016s), an iPhone Duo
runtime. Its device catalog contains iPhone Duo only. The combined
configuration-and-test run at `43beabc` stopped at the disk reserve before
executing a test. The exact `091fd8a` generic simulator
`build-for-testing` subsequently passed.

Running the prebuilt bundle on the same iPhone Duo completed 14 hosted
passes, with zero failures or skips in those cases. This tested same-count
set shifts, owner and store changes, equal drafts before a SQLite refresh,
and both Watch receipt and superseded Finish ordering. The UI process
started, and the disk monitor cancelled the lane before a UI verdict.
The execution wrapper returned 75. The private receipts are
`simulator/draft-build-for-testing-091fd8a.xcresult` and
`simulator/final-draft-prebuilt-091fd8a.xcresult`.

The separate full hosted execution used the same prebuilt `091fd8a` product
and iPhone Duo runtime. All 394 cases completed, with 388 passing, six
failing and zero skipped. All six failures occurred in
`StoreProtectionTests`. Simulator returned missing protection attributes
and the access probe could not establish the requested class. The full
hosted run also passed both widget rendering cases, all Watch suites and
the new draft and Finish regressions.

Xcode was interrupted near its disk reserve while collecting results.
After cleanup, the retained `simulator/final-hosted-prebuilt-091fd8a.xcresult`
was readable and independently confirmed the counts. The temporary iPhone
Duo and its runtime were removed. Actual locked-device protection and the
complete current UI target still need their own results.

## Physical iPhone Air recheck on 4 December 2026

Core Device reached the unlocked iPhone Air on iOS 27.2.1 (24B156) over the
local network. Xcode 27.2 (27B52) built FORMA QA from `091fd8a` and later
`5732eee`. Before both installs, the signed app passed checks for its separate
bundle, App Group, URL scheme, invalid account origin and iPhone-only family.
The QA configuration scopes the Keychain service separately and embeds only
its own widget, with HealthKit entitlements removed. The device installed and
launched this separate app with synthetic fixtures.

| Source    | Device test target  | Passed | Failed | Skipped | Result                                                                    |
| --------- | ------------------- | -----: | -----: | ------: | ------------------------------------------------------------------------- |
| `091fd8a` | Hosted app (Debug)  |    393 |      1 |       0 | Sub-millisecond Watch progress timestamps failed the spacing assertion.   |
| `5732eee` | Hosted app (Debug)  |    394 |      0 |       0 | The Watch spacing regression and all eight file-protection cases passed.  |
| `091fd8a` | UI runner attempt 1 |      0 |      0 |       0 | Runner initialisation timed out before the first app test.                |
| `5732eee` | UI runner attempt 2 |      0 |      0 |       0 | The same setup timeout recurred. Core Device still reported it unlocked. |

All eight `StoreProtectionTests` passed on the phone in both hosted runs.
They include all six cases that failed to establish file attributes on the
simulator. The hosted account test also passed against the device Keychain
with distinct synthetic account origins. Before-first-unlock and
locked-after-first-unlock journeys still need direct testing. The Watch
progress regression uses a fake mirrored session inside the hosted target.
Xcode could see the paired Apple Watch Ultra 3 on watchOS 27.2.1 (24S132).
No Watch or HealthKit journey ran.

Each UI attempt exited 65 with XCTest `Timed out while enabling automation
mode`. Each result bundle contains one runner-level failure entry and zero
executed app test cases. The owner's UI Automation setting and a direct USB
test connection are the next verifiable steps before rerunning the UI target.
[Apple's UI automation setup](https://developer.apple.com/documentation/SiriEvaluations/evaluating-your-apps-integration-with-siri)

Private receipts are in `device/iphone-air-return-091fd8a`, with the corrected
run in `retest-5732eee`. Each has a signed isolation receipt, hosted and UI
`.xcresult` bundles, summaries and logs.

### Device Hub manual checks at `5732eee`

Xcode Device Hub displayed the running physical iPhone. The orchestrator
used its screen and keyboard controls with the already-installed FORMA QA
app, launched with `--ui-testing`. All entries were synthetic guest data.
[Device Hub controls](https://developer.apple.com/documentation/xcode/interacting-with-your-app-in-device-hub)

| Journey | Observed result |
| ------- | --------------- |
| Guest dashboard, Plan and exercise guide | Opened the starter routine and the animated bench press technique guide. The start sheet offered the iPhone-only fallback. |
| Decimal logging | Saved 42.5 kg and eight reps, observed values fill the remaining sets, and marked the first set complete. The 1:30 rest countdown started. |
| Relaunch and timer controls | Paused at 1:21. Core Device terminated and relaunched the isolated app. Resume reopened the same completed set and paused timer at 1:21. Add 15 seconds showed 1:36, then resume and skip worked. |
| Completion and history | Finished the strength workout once. The receipt, Progress and the single journal entry agreed on one set at 42.5 kg × 8 and 340 kg × reps of volume. |
| Routine creation and exercise search | Searched for Plank, selected it, saved a new one-exercise routine and reopened it with three 60-second sets. |
| Timed set and completion | The full 60-second hold logged exactly one set and started rest. Finish saved the timed session with one completed set and zero lifting volume. |

The private `retest-5732eee/iphone-air-screenshots` folder contains 15 original
1125 × 2436 PNGs and a manifest with their checksums. Captures include Today,
Plan, technique, workout logging, rest recovery, exercise search, hold,
receipts and history. These are QA evidence. Required final iPhone and Watch
store sizes and release surfaces are pending.
[Device Hub capture procedure](https://developer.apple.com/documentation/xcode/capturing-screenshots-and-videos-from-devices)

Remaining physical checks include the automated UI suite, a live isolated
account and offline cross-platform sync, first-unlock and locked behavior,
WidgetKit installation and caching, Live Activities, accessibility and
performance, and paired Watch and HealthKit. The iPhone-only run used the
isolated account origin and took place with an active network connection.

## iPhone Air automated rerun

At 14:42 AEDT on 4 December, Xcode started XCTest on the same signed isolated
`5732eee` fixture over the local network. The iPhone Air ran iOS 27.2.1
(24B156). The fixture passed its isolation checks before execution.

| Execution | Passed | Failed | Skipped | Exit |
| --------- | -----: | -----: | ------: | ---: |
| Full `FORMAUITests` | 28 | 1 | 2 | 65 |
| Full `FORMAAppTests` | 394 | 0 | 0 | 0 |
| Focused local-deletion UI rerun | 1 | 0 | 0 | 0 |

The full run failed `testDeletingLocalTrainingClearsAnAlreadyOpenHistoryDetail`
at `ios/FORMAUITests/OfflineWorkoutTests.swift:252`. XCTest found the delete
button and reported it as unhittable. It stopped before
confirming deletion. The focused run on the same fixture reached the button,
confirmed deletion, and passed the checks for the open history detail. The
cause of the intermittent button reachability failure remains unverified.
The full-suite result retains that failure.

The widget gallery and manual-password cases skipped because those fixtures
require an isolated Simulator. All three Light screenshot tours passed and
produced 15 private app PNGs at 1124 × 2436. Both XCTest performance cases
passed. The 394 hosted passes again include the eight file-protection cases.
[Performance samples](PERFORMANCE_REPORT.md)

Private proof is under
`device/iphone-air-return-091fd8a/retest-5732eee/rerun-20261204T034236Z`.
It includes the full UI, hosted, and focused `.xcresult` bundles, summaries,
logs, failure diagnostics and the `screenshot-tours` attachment manifest.
