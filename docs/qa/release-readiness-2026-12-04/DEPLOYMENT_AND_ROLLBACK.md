# Build 3 deployment and rollback

Staging was retired on 18 November. Use isolated local and CI validation.
On 4 December the owner authorised the production rollout of the API and
Worker from `6d62a99250d427c78004eeaab49396ce2140ec95`. The existing migrations
completed, before and after table counts matched, and the backup procedure
completed on both sides of promotion. Health and readiness passed. The live
JS and CSS matched the deployed assets, the Apple association file returned
200 and anonymous workspace and revision requests returned 401. GitHub CI
completed successfully. [CI run](https://github.com/Raoof128/forma-workout-planner/actions/runs/47267871440)

The previous API image, Worker version and encrypted backups are retained.
The restricted operations receipt includes the exact versions and rollback
commands. The [1 December API and Worker receipt](../release-readiness-2026-11-30/DEPLOYMENT_AND_ROLLBACK.md)
records the prior account protocol and policy rollout.

After a compatible iPhone build saves explicit empty-string drafts from the
web, earlier numeric-only iPhone builds can fail to open that saved workspace.
Preserve the complete protected SQLite copy and export training before device
recovery. Use a forward native fix for these local workspaces. API and Worker
rollback can still preserve the version-two wire format.

Before applying the monitor update on an authorised target, verify that the
service can read its existing Ed25519 public key, issue signed archive
`HEAD` requests, and create and replace files in its state directory. The
edge checks the presence of the archive and both sidecars. The host verifies
the manifest signature. An isolated restore establishes current ciphertext
integrity and the database fingerprint. Preserve the previous monitor code
and state until the updated checks and alert delivery are verified.

## TestFlight and submission plan

Build 3 is processed and attached to the App Store Connect draft with manual
release selected. [Distribution receipt](SIGNING_AND_RELEASE.md#app-store-distribution-on-4-december-2026)

After the owner authorises TestFlight, add a small internal group and tie
results and feedback to the build number. External groups may require TestFlight
beta review. Monitor crashes and tester feedback in App Store Connect and
record account, Watch and offline retests with synthetic data. Obtain owner
approval for App Review after the release gates pass and use the verified
review notes. Release manually after Apple approval and owner authorisation.
[Apple TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)
