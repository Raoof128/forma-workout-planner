# App Store 1.0.0 (2) release readiness — 30 November to 1 December 2026

For the qualification of build 1.0.0 (3), see the
[4 December release evidence](../release-readiness-2026-12-04/RELEASE_READINESS.md).
The [signing record](SIGNING_AND_RELEASE.md) and [production receipt](DEPLOYMENT_AND_ROLLBACK.md)
capture the later build-2 upload and production rollout.

The owner asked for a full App Store production-readiness pass on FORMA 1.0.0 (2):
the iPhone app, the Apple Watch app, the widget, the workout Live Activity, and
the web app, API and Worker behind them. Specialist agents audited the code. Fixes
landed on `release/app-store-hardening-2026-11-30` and went through independent
review rounds and a final independent audit. Nothing was deployed, uploaded to
App Store Connect or submitted to Apple.

**Decision: NO-GO. Verdict: NOT READY**, and also BLOCKED by external
dependencies. See the [final go/no-go](FINAL_GO_NO_GO.md) and the
[release readiness overview](RELEASE_READINESS.md).

## Source

| Item           | Value                                                                           |
| -------------- | ------------------------------------------------------------------------------- |
| Branch         | `release/app-store-hardening-2026-11-30`, from `origin/main` at `7663873`       |
| Native code    | Frozen at `fb065e1` (native-app review round 8: APPROVE)                        |
| Web and server | `8ac88d5`, then a pending web fix for `tests/accounts-public-pages.spec.js:230` |
| Final commit   | PENDING-FINAL                                                                   |
| App version    | 1.0.0 (2), iOS 17.0 and watchOS 10.0, development-signed only                   |
| Schema         | No migration added or changed                                                   |

## Results in brief

- **Done:**
  - Every high finding is fixed and re-reviewed, and no critical or high
    finding is open.
  - gitleaks, osv-scanner and semgrep are clean.
  - `test:unit` 189/189, `test:worker` 47/47, `test:server` 121/121 and
    `swift test` all pass.
  - FORMAAppTests passed 270/270 on the physical iPhone Air at `fb065e1`.
- **Failed:**
  - `test:browser` failed 7 of 561.
  - The account suites failed: mostly timeouts under host load, plus one real
    deletion-page failure whose fix is pending.
  - One UI test failed for an environmental reason (saved-password AutoFill).
  - Re-runs: PENDING-FINAL.
- **Not run:**
  - The iPhone manual device checklist.
  - The `fb065e1` Release install and launch (PENDING-FINAL).
  - iPhone screenshots.
- **Blocked:**
  - Every Apple Watch row, because the Watch is unavailable to `devicectl`.
  - The distribution archive and Apple validation, because there is no Apple
    Distribution identity and no App Store Connect record.
  - The production API and Worker release, which waits on the owner.

## Documents

Start with the [release readiness overview](RELEASE_READINESS.md), which links
every deliverable. In brief:

- **Decision:** [final go/no-go](FINAL_GO_NO_GO.md) and
  [submission checklist](SUBMISSION_CHECKLIST.md).
- **Platforms:** [iPhone readiness](IPHONE_READINESS.md),
  [Watch readiness](WATCH_READINESS.md) and
  [widget and Live Activity audit](WIDGET_AND_LIVE_ACTIVITY_AUDIT.md).
- **Tests:** [test matrix](TEST_MATRIX.md),
  [device test results](DEVICE_TEST_RESULTS.md),
  [performance report](PERFORMANCE_REPORT.md) and
  [data integrity report](DATA_INTEGRITY_REPORT.md).
- **Compliance:** [Apple compliance matrix](APPLE_COMPLIANCE_MATRIX.md),
  [HealthKit compliance](HEALTHKIT_COMPLIANCE.md),
  [health data flow](HEALTH_DATA_FLOW.md),
  [privacy data inventory](PRIVACY_DATA_INVENTORY.md),
  [content licensing audit](CONTENT_LICENSING_AUDIT.md) and
  [accessibility audit](ACCESSIBILITY_AUDIT.md).
- **Security and process:** [security audit](SECURITY_AUDIT.md),
  [repository audit](REPOSITORY_AUDIT.md) and
  [agent execution ledger](AGENT_EXECUTION_LEDGER.md).
- **Submission and release:** [App Store metadata](APP_STORE_METADATA.md),
  [reviewer instructions](REVIEWER_INSTRUCTIONS.md),
  [signing and release](SIGNING_AND_RELEASE.md) and
  [deployment and rollback](DEPLOYMENT_AND_ROLLBACK.md).

## Not done

- No production or staging deploy. Staging was retired on 18 November 2026, and
  releases go straight to production with the backup and rollback steps in
  [deployment and rollback](DEPLOYMENT_AND_ROLLBACK.md).
- No App Store Connect record, distribution archive, upload, TestFlight build or
  submission.
- No review account, App Privacy answers or screenshots.
- No physical Watch test, and no manual iPhone checklist.

## Evidence handling

Raw logs, xcresult bundles and agent reports were kept outside the repository with
the session. They hold local paths and, for the device runs, personal data such as
the owner's email address and the device name. The documents reproduce the results.
Screen-recording frames used to diagnose the UI-test failure are not committed.
