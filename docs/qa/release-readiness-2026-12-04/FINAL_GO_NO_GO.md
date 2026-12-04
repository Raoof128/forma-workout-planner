# Build 3 go or no-go

**BLOCKED for App Store submission.** FORMA 1.0.0 (3), iPhone and Apple Watch.
See [all 27 gates](RELEASE_GATES.md) for the evidence required to change the
verdict. The preceding App Store Connect upload reported in the history was
build 2.

## Evidence and dependencies

- The release branch contains the integrated fixes and record of all 23
  specialist assignments plus the additional independent coverage.
  [Findings](FINDINGS_REGISTER.md) · [Coverage](FILE_COVERAGE_LEDGER.md) ·
  [Agent ledger](AGENT_EXECUTION_LEDGER.md)
- The final browser public-page matrix passed 36 cases. The full exact
  hosted run passed 388 and failed six Simulator protection cases.
  The complete current UI target and physical journeys remain open.
  [Test matrix](TEST_MATRIX.md) · [Device test receipts](DEVICE_TEST_RESULTS.md)
- An isolated QA app installed on iPhone Air. Its first launch required
  unlock. The last inventory showed the iPhone unavailable and paired Watch
  disconnected. Physical offline recovery, synchronisation, HealthKit,
  accessibility, protection and complete performance tests remain open.
  [Device matrix](DEVICE_TEST_RESULTS.md)
- The exact `091fd8a` archive and development IPA passed local verification.
  App Store export exited 70 because all four targets lacked distribution
  signing. SOL-23 independently verified the archive and issued a
  submission no-go. [Archive and signing](SIGNING_AND_RELEASE.md)
- Live privacy values, prior-member consent, outstanding rights, approved
  iPhone and Watch screenshots, and reviewer access need final evidence.
  [Apple matrix](APPLE_COMPLIANCE_MATRIX.md) · [Privacy](PRIVACY_DATA_INVENTORY.md) ·
  [HealthKit](HEALTHKIT_COMPLIANCE.md) · [Content rights](CONTENT_LICENSING_AUDIT.md)

## Owner steps

1. Connect and unlock iPhone Air, keep Developer Mode enabled and bring the
   unlocked, paired Apple Watch Ultra 3 within reach. Authorise synthetic
   device testing through the existing isolated setup. Keep the owner's
   training and installed FORMA workspace intact.
2. Sign in under **Xcode → Settings → Accounts** for the intended developer
   team. Make Apple Distribution signing and provisioning available for the
   four bundled targets, then qualify the local App Store export.
3. Verify the prior-member HealthKit notice and consent evidence or confirm
   a re-consent approach. Confirm the outstanding asset rights and live
   App Privacy, copyright, accessibility, age, export and regional answers.
   Provide an authorised disposable reviewer account and review contact
   through the private review channel.
4. Authorise the release backend promotion, App Store Connect upload, App
   Review submission and publication separately once their gates pass.
   [Submission checklist](SUBMISSION_CHECKLIST.md) ·
   [TestFlight and rollback procedure](DEPLOYMENT_AND_ROLLBACK.md)
