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
- The final browser public-page matrix passed 36 cases. The simulator
  hosted run passed 388 cases and failed six protection cases. All eight
  protection cases passed on iPhone Air. The 394-case physical hosted suite
  passed after fixing the Watch timestamp gap.
  [Test matrix](TEST_MATRIX.md) · [Device test receipts](DEVICE_TEST_RESULTS.md)
- The signed QA app installed and launched on iPhone Air. Both UI attempts
  timed out during automation setup before any app test ran. Device Hub
  passed the guest strength and timed workout journeys, including rest
  recovery after process termination. Paired Watch and HealthKit, offline
  synchronisation, accessibility, lock-after-restart and performance remain
  open.
  [Device matrix](DEVICE_TEST_RESULTS.md)
- The `5732eee` Release archive and development IPA passed local
  verification. App Store export exited 70 because all four targets lacked
  distribution signing. [Archive and signing](SIGNING_AND_RELEASE.md)
- Live privacy values, prior-member consent, outstanding rights, approved
  iPhone and Watch screenshots, and reviewer access need final evidence.
  [Apple matrix](APPLE_COMPLIANCE_MATRIX.md) · [Privacy](PRIVACY_DATA_INVENTORY.md) ·
  [HealthKit](HEALTHKIT_COMPLIANCE.md) · [Content rights](CONTENT_LICENSING_AUDIT.md)

## Owner steps

1. On iPhone Air, check **Settings → Developer → Enable UI Automation**.
   Connect directly by USB and keep the phone unlocked through the UI run.
   Bring the unlocked, paired Apple Watch Ultra 3 within reach for the
   separate HealthKit and companion journeys.
   [Apple's UI automation setup](https://developer.apple.com/documentation/SiriEvaluations/evaluating-your-apps-integration-with-siri)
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
