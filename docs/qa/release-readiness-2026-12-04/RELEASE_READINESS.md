# FORMA build 3 release evidence

Candidate: FORMA 1.0.0 (3), iPhone and Apple Watch. This record starts at
`c7c871bcfb7c0fc86d840f7c20563c6da691c98c` on 4 December 2026. The
[build 2 record](../release-readiness-2026-11-30/SIGNING_AND_RELEASE.md) documents
the previous upload separately.

The integrated shipping source is `5732eeef4ff1b0c208e3dd3c79570e990e84ba41`.
Apple shows **Waiting for Review** after the owner authorised submission on
4 December 2026. Manual release is selected. Public release qualification
remains **BLOCKED** by the gate matrix. The iPhone Air passed all 394 hosted
cases again. The full UI rerun passed 28, failed one and skipped two. The failed local-deletion
case passed in isolation. Manual Device Hub testing passed guest workouts
and timer recovery. The App Store distribution export passed strict signing
checks, and Apple processed build 3. The exact build was submitted to App
Review after the screenshots, contact and reviewer login passed the Apple
draft checks. [Distribution evidence](SIGNING_AND_RELEASE.md#app-store-distribution-on-4-december-2026)

- [Decision](FINAL_GO_NO_GO.md) and [all release gates](RELEASE_GATES.md)
- [Plan](EXECUTION_PLAN.md), [checkpoint](SESSION_CHECKPOINT.md),
  [agents](AGENT_EXECUTION_LEDGER.md), [ownership](FILE_OWNERSHIP.md) and
  [findings](FINDINGS_REGISTER.md)
- [Architecture](REPOSITORY_AUDIT.md), [coverage](FILE_COVERAGE_LEDGER.md),
  [security](SECURITY_AUDIT.md) and [data integrity](DATA_INTEGRITY_REPORT.md)
- [iPhone](IPHONE_READINESS.md), [Watch](WATCH_READINESS.md),
  [widgets and Live Activities](WIDGET_AND_LIVE_ACTIVITY_AUDIT.md),
  [accessibility](ACCESSIBILITY_AUDIT.md) and [performance](PERFORMANCE_REPORT.md)
- [HealthKit](HEALTHKIT_COMPLIANCE.md), [health data flow](HEALTH_DATA_FLOW.md),
  [privacy inventory](PRIVACY_DATA_INVENTORY.md), [Apple compliance](APPLE_COMPLIANCE_MATRIX.md)
  and [content rights](CONTENT_LICENSING_AUDIT.md)
- [Test matrix](TEST_MATRIX.md), [device results](DEVICE_TEST_RESULTS.md) and
  [archive and signing](SIGNING_AND_RELEASE.md)
- [Metadata](APP_STORE_METADATA.md), [review instructions](REVIEWER_INSTRUCTIONS.md),
  [submission checklist](SUBMISSION_CHECKLIST.md) and [deployment](DEPLOYMENT_AND_ROLLBACK.md)

Public evidence uses synthetic data and summarised checks. The local workspace's
private `backups/release-evidence-2026-12-04` directory holds the test bundles
and release artifacts generated during this run.
