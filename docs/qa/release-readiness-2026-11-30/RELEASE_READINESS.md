# Release readiness: FORMA 1.0.0 (2), 1 December 2026

This is the overview of the App Store release gauntlet for FORMA 1.0.0 (2): the
iPhone app, the Apple Watch app, the widget, the workout Live Activity, and the
web app, API and Worker they share. The gauntlet ran on 30 November and
1 December 2026 (Australia/Sydney) and covered audit, fixes and review. The
release decision and the full gate table are in the
[final go/no-go](FINAL_GO_NO_GO.md).

**Verdict: NOT READY**, and also **BLOCKED** by external dependencies. Decision:
**NO-GO.** Nothing has been deployed, uploaded, submitted or approved.

## Source

| Item              | Value                                                                                                                     |
| ----------------- | ------------------------------------------------------------------------------------------------------------------------- |
| Branch            | `release/app-store-hardening-2026-11-30` (pushed with a pull request for review; not merged). Pull request: PENDING-FINAL |
| Native code       | Frozen at `fb065e1`, after native-app review round 8 (APPROVE)                                                            |
| Web and server    | `8ac88d5` (R4-01 fix and the semgrep annotation), then a pending web fix for the deletion-page spec                       |
| Final commit      | PENDING-FINAL                                                                                                             |
| Gauntlet tree     | `19fcfba` for the non-browser steps and the browser and account suites; re-run on the final commit: PENDING-FINAL         |
| App version       | 1.0.0 (2). iPhone only (`UIDeviceFamily` [1]), with the Watch app, widget and Live Activity embedded                      |
| Deployment target | iOS 17.0, watchOS 10.0                                                                                                    |
| Toolchain         | Xcode 27.2 (27B52) and its bundled iOS and watchOS SDKs, Swift 6.4.2, XcodeGen 2.49.0, Node 24.21.0, PostgreSQL 18.7      |
| Signing           | Development only, team `3L5A4R7JNY`, automatic signing. No Apple Distribution identity, archive, export or validation     |

## Status ladder

| Stage                          | State                                                                                                                                                                                                                                                                                      |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Code implementation complete   | Yes, for every assigned finding. Native-app round 8: APPROVE. Auth, legal and sync: approve with nits. No open critical or high finding. The O23-02 fix still needs its device checks (D1 to D3), which are BLOCKED. The pending web fix for the deletion-page spec is not yet in the tree |
| Release build verified         | Partly. `a397d62` Release passes `nm -u` and the bundle check, and `--distribution` correctly refuses its development signature. `fb065e1` Release build, binary checks, install and launch: PENDING-FINAL. No distribution archive                                                        |
| Ready for App Store submission | No                                                                                                                                                                                                                                                                                         |
| Submitted to Apple             | No                                                                                                                                                                                                                                                                                         |
| Approved by Apple              | No                                                                                                                                                                                                                                                                                         |
| Published on the App Store     | No                                                                                                                                                                                                                                                                                         |

The gate count is PASS 4, FAIL 2, NOT RUN 8 and BLOCKED 9. Gate 11 (account
deletion) fails on a real web failure whose fix is pending. Gate 12 (all
automated tests) fails because the final-tree browser and account suites did not
pass. See the [gate table](FINAL_GO_NO_GO.md#gate-table).

## iPhone: NOT READY

- **Code and review.** Native-app review went round 2 REQUEST CHANGES, round 3
  to 5 APPROVE WITH NITS, round 6 REQUEST CHANGES (R6-01), round 7 APPROVE WITH
  NITS and round 8 APPROVE at `fb065e1`.
- **Hosted tests on the physical iPhone Air** (iOS 27.x, Debug, `fb065e1`):
  - FORMAAppTests 270/270 passed.
  - FORMAUITests: 24 passed, 2 skipped by design (simulator-only fixtures), and 1
    failed (`AccountExperienceTests.testSignInSubmitWaitsForAnEmailAndAPassword`).
  - The failure is environmental. The phone's saved-password AutoFill suggestion
    covers the password field; screen-recording frames from three runs confirm
    it. Re-run with AutoFill suggestions off: PENDING-FINAL.
- **Manual device checklist:** none of its 21 rows has been run.
- **Release binary:** the `fb065e1` Release build, install and launch are
  PENDING-FINAL.
- **Screenshots:** none taken.
- **Details:** [iPhone readiness](IPHONE_READINESS.md) and
  [device test results](DEVICE_TEST_RESULTS.md).

## Apple Watch: BLOCKED

- The Watch Ultra 3 is unavailable to `devicectl`. All 23 Watch rows are
  BLOCKED, including device checks D1 to D3, which confirm the O23-02 fix (a
  recording the person discarded must leave no Watch summary in FORMA).
- No watchOS test target exists. The `FORMAWatch` scheme builds for generic
  watchOS in every native round through round 8.
- On the iPhone side, WatchWorkoutCoordinatorTests 46/46 and the Watch-related
  LaunchRecoveryTests passed on the iPhone Air at `fb065e1`.
- There is no runtime evidence of the Watch app itself. Watch screenshots and the
  Watch and Health review recording are BLOCKED.
- **Details:** [Watch readiness](WATCH_READINESS.md),
  [HealthKit compliance](HEALTHKIT_COMPLIANCE.md) and
  [health data flow](HEALTH_DATA_FLOW.md).

## Test summary by platform

"Executed" comes from each runner's own summary. "Final tree" results for the web
are from `19fcfba`; their re-run on the final commit is PENDING-FINAL. The
[test matrix](TEST_MATRIX.md) has every suite, command and log.

### iPhone and shared Swift code

| Suite                                                 | Tree      | Executed | Passed | Failed | Skipped | Blocked or not run   |
| ----------------------------------------------------- | --------- | -------- | ------ | ------ | ------- | -------------------- |
| `swift test` FORMACoreTests                           | `fb065e1` | 234      | 234    | 0      | 0       |                      |
| `swift test` FORMASurfacesTests                       | `fb065e1` | 45       | 45     | 0      | 0       |                      |
| `swift test` (gauntlet)                               | `19fcfba` | 276      | 276    | 0      | 0       |                      |
| Contract probe and check (Swift-generated workouts)   | `19fcfba` | 1,711    | 1,711  | 0      | 0       |                      |
| FORMAAppTests, hosted on the iPhone Air               | `fb065e1` | 270      | 270    | 0      | 0       |                      |
| FORMAUITests on the iPhone Air                        | `fb065e1` | 27       | 24     | 1      | 2       | Re-run PENDING-FINAL |
| Release build, `nm -u`, bundle check, install, launch | `fb065e1` | n/a      |        |        |         | PENDING-FINAL        |
| Manual iPhone device checklist                        | n/a       | 0        | 0      | 0      | 0       | 21 rows NOT RUN      |

Earlier hosted runs on the same iPhone: `600157b` FORMAAppTests 254/254 with the
same UI-test result; `a397d62` 243, with one test bug that was fixed (logs not
retained).

### Apple Watch

| Suite                         | Executed | Passed | Failed | Skipped | Blocked or not run                  |
| ----------------------------- | -------- | ------ | ------ | ------- | ----------------------------------- |
| watchOS unit or UI tests      | 0        | 0      | 0      | 0       | None exist (OPUS-20 F7)             |
| `FORMAWatch` build            | n/a      | builds |        |         | Implementer runs, rounds 3 to 8     |
| Manual Watch device checklist | 0        | 0      | 0      | 0       | 23 rows BLOCKED (Watch unavailable) |

### Web app, API and Worker

| Suite                                                                                                        | Executed | Passed | Failed | Skipped | Notes                                                                                                                                               |
| ------------------------------------------------------------------------------------------------------------ | -------- | ------ | ------ | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| Lint, format, typecheck, docs, builds, `test:operations`, iOS resources and media checks, `git diff --check` | n/a      | rc 0   |        |         | `final2/summary.txt`                                                                                                                                |
| `test:unit`                                                                                                  | 189      | 189    | 0      | 0       |                                                                                                                                                     |
| `test:worker`                                                                                                | 47       | 47     | 0      | 0       |                                                                                                                                                     |
| `test:server`                                                                                                | 121      | 121    | 0      | 0       | Real PostgreSQL 18                                                                                                                                  |
| `test:browser`                                                                                               | 561      | 554    | 7      | 0       | Six firefox 30 s timeouts under host load; one webkit concurrent-tab assertion, untriaged. Re-run PENDING-FINAL                                     |
| `test:browser:production`                                                                                    | 175      | 175    | 0      | 0       |                                                                                                                                                     |
| `test:accounts`                                                                                              | 235      | 221    | 14     | 0       | All 5 projects failed; nearly all are 30 s timeouts under host load. The deletion-page spec fails on chromium for real (fix pending). PENDING-FINAL |
| `test:accounts:production`                                                                                   | 235      | 232    | 3      | 0       | chromium and chromium-mobile 46/47 (the deletion-page spec), firefox 46/47 (lifecycle timeout), webkit and webkit-mobile 47/47. PENDING-FINAL       |

## Security summary

| Severity | Found | Fixed | Open                                                                             |
| -------- | ----- | ----- | -------------------------------------------------------------------------------- |
| Critical | 0     | 0     | 0                                                                                |
| High     | 4     | 4     | 0                                                                                |
| Medium   | 12    | 7     | 5, all owner decisions or accepted risks: A13-02, A13-03, OPS-01, OPS-02, OPS-03 |
| Low      | 39    | 18    | 21, including O23-03 to O23-06, R5-03, R5-05 and R6-03                           |

- Two of the fixed mediums, O23-02 and R5-01, are fixed in code. Their device
  checks (D1 to D3) are BLOCKED.
- One high fix is not yet in effect: the coach-token boundary on Watch summaries
  (gate 5) needs the production API release.
- **Scans:**
  - gitleaks over every branch commit: clean. The only hits are synthetic
    deletion-token fixtures, each listed by exact fingerprint in
    `.gitleaksignore`.
  - osv-scanner on `package-lock.json` (498 packages): no issues.
  - semgrep with the CI rule packs: 0 findings after the O23-07 false-positive
    annotation.
- **Details:** [security audit](SECURITY_AUDIT.md).

## Owner actions

The ordered list is in the [final go/no-go](FINAL_GO_NO_GO.md#owner-actions-in-order).
The first three steps finish the evidence:

1. the final web fix and clean re-runs;
2. the `fb065e1` Release binary checks;
3. the UI-test re-run with AutoFill off.

The rest are owner steps:

- the production API, then the Worker (with the Policy 1.5 effective date);
- the iPhone checklist;
- the Watch rows;
- the App Store Connect record;
- the distribution archive and Apple validation;
- the review account;
- the App Privacy answers;
- screenshots;
- counsel items;
- upload, TestFlight and submission, each with a separate yes.

Staging was retired on 18 November 2026; `CLAUDE.md` still says staging first,
and the owner corrects it.

## Deliverables

| Document                                                            | Covers                                                                |
| ------------------------------------------------------------------- | --------------------------------------------------------------------- |
| [Final go/no-go](FINAL_GO_NO_GO.md)                                 | Decision, gate table, ordered owner actions                           |
| [Repository audit](REPOSITORY_AUDIT.md)                             | Targets, baseline, repository findings                                |
| [Agent execution ledger](AGENT_EXECUTION_LEDGER.md)                 | Every agent, review round and run, with outcomes                      |
| [Apple compliance matrix](APPLE_COMPLIANCE_MATRIX.md)               | App Review Guidelines and platform requirements                       |
| [HealthKit compliance](HEALTHKIT_COMPLIANCE.md)                     | Permissions, purpose strings, consent, discard and deletion behaviour |
| [Health data flow](HEALTH_DATA_FLOW.md)                             | Where Watch measurements go, are stored and are shared                |
| [Security audit](SECURITY_AUDIT.md)                                 | Findings by severity, scans, review status                            |
| [Privacy data inventory](PRIVACY_DATA_INVENTORY.md)                 | Data collected, privacy manifests, App Privacy answers                |
| [Content licensing audit](CONTENT_LICENSING_AUDIT.md)               | Exercise catalogue and media rights                                   |
| [iPhone readiness](IPHONE_READINESS.md)                             | iPhone verdict and evidence                                           |
| [Watch readiness](WATCH_READINESS.md)                               | Watch verdict and evidence                                            |
| [Widget and Live Activity audit](WIDGET_AND_LIVE_ACTIVITY_AUDIT.md) | WidgetKit and ActivityKit behaviour                                   |
| [Accessibility audit](ACCESSIBILITY_AUDIT.md)                       | VoiceOver, Dynamic Type, web WCAG checks                              |
| [Performance report](PERFORMANCE_REPORT.md)                         | Measured results and limits                                           |
| [Data integrity report](DATA_INTEGRITY_REPORT.md)                   | Offline storage, sync, isolation and recovery                         |
| [Test matrix](TEST_MATRIX.md)                                       | Every automated suite and manual check, with results                  |
| [Device test results](DEVICE_TEST_RESULTS.md)                       | The iPhone and Watch manual checklist                                 |
| [App Store metadata](APP_STORE_METADATA.md)                         | Listing text, categories, ratings, screenshot plan                    |
| [Reviewer instructions](REVIEWER_INSTRUCTIONS.md)                   | Review notes and the review account plan                              |
| [Signing and release](SIGNING_AND_RELEASE.md)                       | Signing, Release builds, archive and validation steps                 |
| [Submission checklist](SUBMISSION_CHECKLIST.md)                     | Every submission step with its state and owner                        |
| [Deployment and rollback](DEPLOYMENT_AND_ROLLBACK.md)               | API and Worker release order, backups, rollback                       |

The native submission guide is
[`ios/docs/app-store-submission.md`](../../../ios/docs/app-store-submission.md),
and the native privacy inventory is
[`ios/docs/privacy-inventory.md`](../../../ios/docs/privacy-inventory.md).
