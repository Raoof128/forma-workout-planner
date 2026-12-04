# Build 3 go or no-go

**Waiting for Review.** FORMA 1.0.0 (3) was submitted to Apple on 4 December
2026 at 19:28 AEDT under the owner’s account. Manual release is selected.
Public release qualification remains **BLOCKED** by the open requirements
in the [release gate matrix](RELEASE_GATES.md).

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
- App Store Connect accepted seven iPhone screenshots and one Apple Watch
  screenshot. The disposable reviewer account passed a fresh sign-in and
  the Apple draft contains the verified credentials, contact and walkthrough.
  The corrected seven-category privacy label was published after owner approval.
  [Submission material](APP_STORE_METADATA.md) · [Privacy](PRIVACY_DATA_INVENTORY.md)
- Prior-member consent evidence and the remaining underlying content rights
  review are open. [HealthKit](HEALTHKIT_COMPLIANCE.md) · [Content rights](CONTENT_LICENSING_AUDIT.md)

## Owner steps

1. Bring the unlocked iPhone Air and paired Apple Watch Ultra 3 within reach
   for the remaining isolated companion, HealthKit and lock-state journeys.
   [Outstanding checks](DEVICE_TEST_RESULTS.md)
2. Verify the prior-member HealthKit notice and consent evidence or confirm
   a re-consent approach. Confirm remaining rights, accessibility and regional
   answers. [Submission checklist](SUBMISSION_CHECKLIST.md)
3. Review any Apple feedback and authorise manual release once Apple approves
   and the release requirements pass. [Rollback procedure](DEPLOYMENT_AND_ROLLBACK.md)
