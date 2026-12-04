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
Group identifiers for automated journeys that reset or mutate training. The
Debug `--ui-testing` flag isolates the training database and account session.
The widget bridge still addresses its configured App Group and the Watch
recording marker still uses the app's defaults. Release ignores the test flag.
The installed physical fixture supplies its own App Group and omits the
extensions. Paired, widget and HealthKit acceptance need an isolated
configuration that includes the relevant targets. Set widget test URLs to
the isolated scheme before sending them through the system resolver.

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
