# Build 3 deployment and rollback

Staging was retired on 18 November. Use isolated local and CI validation.
Production allows only public read-only checks during this task. On 4 December
the homepage, API health and Apple association file each returned HTTP 200
with curl. The [1 December API and Worker receipt](../release-readiness-2026-11-30/DEPLOYMENT_AND_ROLLBACK.md)
records the account protocol and policy rollout. Retain the previous API image
and Worker version and the encrypted verified backups. Apply the existing
recovery procedure only after separate production authority.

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

After local qualification and owner upload approval, select the exact signed
archive in Xcode Organizer and validate it. Export locally, verify the checksum,
then send the selected build to the existing FORMA record using the authorised
Apple distribution workflow. Complete export questions and wait for processing.
Add a small internal group and keep results and feedback tied to the build
number. External groups may require TestFlight beta review. Monitor crashes and
tester feedback in App Store Connect and record account, Watch and offline
retests with synthetic data. Set the selected build and review notes for App
Review only after separate owner approval. Choose a manual release if the owner
wants to retain the publication decision.
[Apple TestFlight](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/)
