# Submission checklist: FORMA 1.0.0 (2)

Every step between the current branch and an App Store submission of FORMA 1.0.0 (2)
for iPhone and Apple Watch, with who does it and its state. Written on
1 December 2026 against branch `release/app-store-hardening-2026-11-30` at
`a397d62`. States follow the release brief exactly: **PASS** (named evidence),
**FAIL** (tested, not satisfied), **BLOCKED** (external dependency),
**NOT RUN** (not yet verified) and **NOT APPLICABLE** (reasoned). FORMA has not
been uploaded, submitted or approved; there is no App Store Connect record.

**Current position: not ready for submission.** Any FAIL, BLOCKED or NOT RUN on a
mandatory row prevents that verdict; the final call belongs to `FINAL_GO_NO_GO.md`.

Related records: [App Store metadata](APP_STORE_METADATA.md),
[reviewer instructions](REVIEWER_INSTRUCTIONS.md),
[signing and release](SIGNING_AND_RELEASE.md),
[deployment and rollback](DEPLOYMENT_AND_ROLLBACK.md),
[release ledger](AGENT_EXECUTION_LEDGER.md) and the
[submission runbook](../../../ios/docs/app-store-submission.md).

## 1. Code, review and tests

| #   | Step                                                                                                                                                          | Who            | State   | Evidence or reason                                                                                                                                                                                                                       |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- | ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1.1 | Fixes from the six implementation branches merged                                                                                                             | Agent          | PASS    | Ledger, "Integration"; merges on the release branch                                                                                                                                                                                      |
| 1.2 | Fresh-agent re-review of the round-2 fixes (native-app, auth, legal, sync)                                                                                    | Agent          | NOT RUN | Ledger, "Open before a READY verdict"                                                                                                                                                                                                    |
| 1.3 | OPUS-23 independent final audit of the integrated branch                                                                                                      | Agent          | NOT RUN | Ledger                                                                                                                                                                                                                                   |
| 1.4 | `test:unit` and `swift test` on `030ca7e` (code at `a397d62` is the same; that commit is docs)                                                                | Agent          | PASS    | 185/185 and 223/223, ledger and `AGENT.md` 1 December entry                                                                                                                                                                              |
| 1.5 | Full gauntlet on the release commit (lint, format, typecheck, docs, builds, `test:server`, `test:worker`, `test:operations`, browser and both account suites) | Agent          | NOT RUN | Re-run in progress on 1 December; earlier account-suite run void (system sleep)                                                                                                                                                          |
| 1.6 | `FORMAAppTests` and `FORMAUITests`                                                                                                                            | Agent, owner   | NOT RUN | No simulator by owner rule; device plan not executed                                                                                                                                                                                     |
| 1.7 | CI on `main`                                                                                                                                                  | Owner          | FAIL    | Red on `7663873`: intermittent `tests/routine-preview.spec.js:271` (passed locally). Not re-run                                                                                                                                          |
| 1.8 | Deletion screen and policy say Apple Health records and exported backups are not deleted                                                                      | Agent, counsel | FAIL    | Found 1 December: neither `AccountPrivacyView.swift` nor Policy 1.5 says it. Fix in progress (`release-fix/auth-r3`); see [reviewer instructions](REVIEWER_INSTRUCTIONS.md#journey-detail-for-the-reviewer-and-for-the-owners-rehearsal) |
| 1.9 | Portrait-only or all orientations                                                                                                                             | Owner          | BLOCKED | Owner decision; `ios/FORMA/Info.plist` declares portrait and both landscapes                                                                                                                                                             |

## 2. Physical devices

| #   | Step                                                                                                    | Who          | State   | Evidence or reason                  |
| --- | ------------------------------------------------------------------------------------------------------- | ------------ | ------- | ----------------------------------- |
| 2.1 | iPhone Air: Release build of the final commit installed                                                 | Owner, agent | NOT RUN | Device plan not executed            |
| 2.2 | iPhone Air: guest workout, routine, set, rest, hold, Progress                                           | Owner, agent | NOT RUN |                                     |
| 2.3 | iPhone Air: Live Activity (Lock Screen, Dynamic Island, Complete set, Skip rest, +15)                   | Owner, agent | NOT RUN |                                     |
| 2.4 | iPhone Air: widgets, including locked-device placeholders                                               | Owner, agent | NOT RUN | OPUS-07 PASS at source level only   |
| 2.5 | iPhone Air: VoiceOver and Dynamic Type pass                                                             | Owner, agent | NOT RUN |                                     |
| 2.6 | Apple Watch Ultra 3: start, live heart rate and energy, Health save, summary, denied and revoked Health | Owner        | BLOCKED | Watch unavailable (ledger baseline) |
| 2.7 | In-app deletion end to end against production                                                           | Owner        | NOT RUN | Needs the API and Worker release    |

## 3. Back end

| #   | Step                                                                    | Who            | State   | Evidence or reason                                                              |
| --- | ----------------------------------------------------------------------- | -------------- | ------- | ------------------------------------------------------------------------------- |
| 3.1 | Migrations additive and non-destructive                                 | Agent          | PASS    | [Data compatibility](DEPLOYMENT_AND_ROLLBACK.md#data-compatibility)             |
| 3.2 | Staging exists or is retired                                            | Owner          | BLOCKED | `CLAUDE.md` and `AGENT.md` disagree                                             |
| 3.3 | Notice to members and Policy 1.5 effective date (three places)          | Owner, counsel | BLOCKED | [Effective date](DEPLOYMENT_AND_ROLLBACK.md#privacy-policy-15-effective-date)   |
| 3.4 | Production API release with backups and probes                          | Owner          | BLOCKED | Needs owner approval                                                            |
| 3.5 | Production Worker release and web probes                                | Owner          | BLOCKED | Follows 3.4                                                                     |
| 3.6 | RA-07: remove the legacy GET deletion route, one hour or more after 3.4 | Agent, owner   | NOT RUN | [Legacy deletion route](DEPLOYMENT_AND_ROLLBACK.md#legacy-deletion-route-ra-07) |
| 3.7 | Back end stays available and unchanged during review                    | Owner          | NOT RUN |                                                                                 |

## 4. Build, signing and upload

| #    | Step                                                                                | Who   | State   | Evidence or reason                                                                 |
| ---- | ----------------------------------------------------------------------------------- | ----- | ------- | ---------------------------------------------------------------------------------- |
| 4.1  | Version 1.0.0, build 2 on every target                                              | Agent | PASS    | `ios/project.yml`                                                                  |
| 4.2  | Bundle IDs confirmed final                                                          | Owner | BLOCKED | Permanent once the record exists                                                   |
| 4.3  | App Store Connect app record created                                                | Owner | BLOCKED | Owner only                                                                         |
| 4.4  | Release build of `a397d62`, `nm -u` and bundle check on the development-signed app  | Agent | PASS    | Orchestrator, 1 December 2026; [signing and release](SIGNING_AND_RELEASE.md#gates) |
| 4.5  | Distribution-signed archive of the final commit                                     | Owner | BLOCKED | Needs the owner's Xcode account session or an API key                              |
| 4.5a | `check-ios-widget-bundle.py --distribution` and per-bundle inspection of the export | Agent | BLOCKED | Needs 4.5 and 4.6                                                                  |
| 4.6  | App Store Connect export                                                            | Owner | BLOCKED | No Apple Distribution identity locally; cloud signing needs the owner              |
| 4.7  | Apple validation                                                                    | Owner | BLOCKED | Needs 4.3 and 4.6                                                                  |
| 4.8  | Upload                                                                              | Owner | BLOCKED | Separate owner yes                                                                 |
| 4.9  | TestFlight internal test on iPhone and Watch                                        | Owner | NOT RUN | Needs 4.8                                                                          |

## 5. App Store Connect entries

| #    | Step                                                            | Who            | State          | Evidence or reason                                                                      |
| ---- | --------------------------------------------------------------- | -------------- | -------------- | --------------------------------------------------------------------------------------- |
| 5.1  | Name, subtitle, promotional text, keywords, description drafted | Agent          | PASS           | [Metadata](APP_STORE_METADATA.md), lengths measured                                     |
| 5.2  | Name available                                                  | Owner          | NOT RUN        | Needs 4.3                                                                               |
| 5.3  | Metadata entered                                                | Owner          | NOT RUN        |                                                                                         |
| 5.4  | Categories and age rating answered (expect 9+)                  | Owner          | NOT RUN        | Answers drafted                                                                         |
| 5.5  | App Privacy answers match the manifest                          | Agent          | PASS           | Six types; runbook and `PrivacyInfo.xcprivacy` agree                                    |
| 5.6  | App Privacy entered, including the IP-address reading           | Owner          | NOT RUN        |                                                                                         |
| 5.7  | Regulated medical device: No                                    | Owner          | NOT RUN        | Mandatory field                                                                         |
| 5.8  | Export compliance                                               | Owner          | NOT RUN        | `ITSAppUsesNonExemptEncryption` false in the build                                      |
| 5.9  | Content rights (third-party CC BY-SA guides)                    | Owner, counsel | BLOCKED        | Counsel review                                                                          |
| 5.10 | EU trader status or EU storefronts off                          | Owner, counsel | BLOCKED        |                                                                                         |
| 5.11 | Age-assurance laws and the OAIC Children's Online Privacy Code  | Counsel        | BLOCKED        | Code due 10 December 2026                                                               |
| 5.12 | Support URL serves `#support`                                   | Owner          | BLOCKED        | Needs 3.5                                                                               |
| 5.13 | Privacy Policy URL serves Policy 1.5                            | Owner          | BLOCKED        | Needs 3.3 and 3.5                                                                       |
| 5.14 | iPhone screenshots (medium display required; large optional)    | Owner          | NOT RUN        | None from 1.0.0 (2); recipe in the metadata                                             |
| 5.15 | Apple Watch screenshots                                         | Owner          | BLOCKED        | Watch unavailable                                                                       |
| 5.16 | iPad screenshots                                                | -              | NOT APPLICABLE | iPhone only (`TARGETED_DEVICE_FAMILY` `1`)                                              |
| 5.17 | Owner sign-off on every screenshot and caption                  | Owner          | NOT RUN        |                                                                                         |
| 5.18 | Sign in with Apple                                              | -              | NOT APPLICABLE | Only FORMA's own email account (guideline 4.8)                                          |
| 5.19 | In-app purchase setup                                           | -              | NOT APPLICABLE | Free, no purchases (3.1)                                                                |
| 5.20 | Demo account created, verified, seeded, two-step off            | Owner          | NOT RUN        | Needs 3.4; credentials only in App Store Connect                                        |
| 5.21 | Review notes and review contact entered                         | Owner          | NOT RUN        | [Notes](REVIEWER_INSTRUCTIONS.md#app-review-notes-paste-into-app-store-connect) drafted |
| 5.22 | Watch and Health screen recording attached                      | Owner          | BLOCKED        | Watch unavailable                                                                       |
| 5.23 | Price free, storefronts chosen, "Manually release this version" | Owner          | NOT RUN        |                                                                                         |
| 5.24 | Recheck Apple's requirements and guidelines on the day          | Owner, agent   | NOT RUN        | Last read 30 November 2026                                                              |

## 6. Submission and release

| #   | Step                        | Who   | State   | Evidence or reason                                  |
| --- | --------------------------- | ----- | ------- | --------------------------------------------------- |
| 6.1 | `FINAL_GO_NO_GO.md` says go | Agent | NOT RUN | Not written by this record                          |
| 6.2 | Submit for review           | Owner | BLOCKED | Every mandatory row above first; separate owner yes |
| 6.3 | Release after approval      | Owner | BLOCKED | Manual release; back end verified first             |
