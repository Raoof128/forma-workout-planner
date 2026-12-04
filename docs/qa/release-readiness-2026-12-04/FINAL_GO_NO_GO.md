# Build 3 go or no-go

**BLOCKED for App Store submission.** FORMA 1.0.0 (3), iPhone and Apple Watch.
Apple processed build 3 and the App Store Connect version remains in
**Prepare for Submission** with manual release selected. See
[all 27 gates](RELEASE_GATES.md) for the evidence required to change the verdict.

## Evidence and dependencies

- The release branch contains the integrated fixes and record of all 23
  specialist assignments plus the additional independent coverage.
  [Findings](FINDINGS_REGISTER.md) · [Coverage](FILE_COVERAGE_LEDGER.md) ·
  [Agent ledger](AGENT_EXECUTION_LEDGER.md)
- The final browser public-page matrix passed 36 cases. The simulator
  hosted run passed 388 cases and failed six protection cases. All eight
  protection cases passed on iPhone Air. The 394-case physical hosted suite
  passed after fixing the Watch timestamp gap.
  [Test matrix](TEST_MATRIX.md) · [Device test receipts](DEVICE_TEST_RESULTS.md)
- The signed QA app on iPhone Air completed the UI rerun with 28 passes,
  one failure and two skips. The local-deletion case passed in isolation
  after failing to tap the delete button in the full suite. Device Hub also
  passed the guest workouts and rest recovery. Paired Watch and HealthKit,
  account synchronisation, assistive technologies, lock-after-restart and
  Release performance remain open.
  [Device matrix](DEVICE_TEST_RESULTS.md)
- The `5732eee` Release archive passed App Store distribution verification.
  Xcode uploaded build 3 under the owner’s Developer team, and Apple
  processed it. [Archive and signing](SIGNING_AND_RELEASE.md)
- Publication of the updated privacy declaration, prior-member consent,
  outstanding rights, final iPhone and Watch screenshots and reviewer access
  need evidence.
  [Apple matrix](APPLE_COMPLIANCE_MATRIX.md) · [Privacy](PRIVACY_DATA_INVENTORY.md) ·
  [HealthKit](HEALTHKIT_COMPLIANCE.md) · [Content rights](CONTENT_LICENSING_AUDIT.md)

## Owner steps

1. Bring the unlocked iPhone Air and paired Apple Watch Ultra 3 within reach
   for the remaining isolated companion, HealthKit and lock-state journeys.
   [Outstanding checks](DEVICE_TEST_RESULTS.md)
2. Verify the prior-member HealthKit notice and consent evidence or confirm
   a re-consent approach. Confirm the outstanding asset rights and live
   App Privacy, copyright, accessibility, age, export and regional answers.
   Provide an authorised disposable reviewer account and review contact
   through the private review channel.
3. Authorise the privacy declaration, App Review submission and publication
   once their requirements pass.
   [Submission checklist](SUBMISSION_CHECKLIST.md) ·
   [TestFlight and rollback procedure](DEPLOYMENT_AND_ROLLBACK.md)
