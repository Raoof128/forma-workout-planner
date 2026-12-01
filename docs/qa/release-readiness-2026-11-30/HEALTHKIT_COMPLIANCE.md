# HealthKit compliance

This document reviews FORMA's HealthKit use against App Review Guidelines 5.1.1,
5.1.2(i) and 5.1.3 and Apple's HealthKit privacy expectations: what is requested,
when, with what wording, how denial and revocation behave, where the data goes and
whether any third party can reach it. It was written on 1 December 2026 and
describes the tree at `a397d62` on branch `release/app-store-hardening-2026-11-30`.
It is an engineering review, not legal advice. The end-to-end trace is in
[HEALTH_DATA_FLOW.md](HEALTH_DATA_FLOW.md); the canonical privacy inventory is
[`ios/docs/privacy-inventory.md`](../../../ios/docs/privacy-inventory.md).

Gate states: **PASS** (verified by reproducible evidence), **FAIL**, **BLOCKED**
(external dependency), **NOT RUN**, **NOT APPLICABLE** (with reasoning). Reports are
cited by ID (OPUS-06 is the HealthKit audit); they are summarised in the
[agent execution ledger](AGENT_EXECUTION_LEDGER.md) and are not committed.

## Verdict

**Not established.** The wave-1 audit (OPUS-06) failed HealthKit on two high
findings: a full-access coach token returned Apple Watch heart-rate and energy
summaries to third-party tools and AI (H-01), and neither the Privacy Policy nor the
app disclosed that sharing (H-03). Both are fixed on this tree and pinned by server
and unit tests that pass. The gate stays open because the physical Watch tests are
BLOCKED, the hosted app tests (running on the iPhone Air) and the account browser suites on the final tree are PENDING-ORCH, the native-app round-2 re-review requested changes (RN2-01 to RN2-03, round 3 in progress), and the server change is not in production.

## Request and wording

| Check                       | State   | Evidence                                                                                                                                                                                                                                            |
| --------------------------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Minimum necessary types     | PASS    | `ios/Shared/WatchWorkout.swift` on `a397d62`: share workouts, heart rate, active energy; read heart rate and active energy only. The unused workout read type was removed (H-07, `3796014`). No HealthKit query exists in the native sources (grep) |
| No clinical records         | PASS    | `com.apple.developer.healthkit.access` is an empty array in `ios/FORMA/FORMA.entitlements` and `ios/FORMAWatch/FORMAWatch.entitlements`                                                                                                             |
| HealthKit only where needed | PASS    | Entitlement on the iPhone and Watch apps only; the widget and Live Activity extensions have none (entitlements read)                                                                                                                                |
| Accurate purpose strings    | PASS    | Text below, from both `Info.plist` files; pinned by `unit/legal-release.test.js` ("HealthKit purpose strings say the summary is saved and synced"), part of `test:unit` 185/185 on `a397d62`                                                        |
| Strings shown on device     | BLOCKED | Needs the paired Apple Watch (unavailable)                                                                                                                                                                                                          |
| Request timing              | PASS    | Source read: asked only when a workout is started with Apple Watch, after availability and pairing checks; never at launch. The launch-time mirroring handler does not prompt (OPUS-06 §2). Device confirmation BLOCKED                             |

### Purpose strings

iPhone and Watch, `NSHealthShareUsageDescription` (the Watch says "your heart rate"
where the iPhone says "the heart rate your Apple Watch records"):

> FORMA shows the heart rate and active energy your Apple Watch records during
> workouts you start, and saves a summary (average and highest heart rate, active
> energy) with the workout in FORMA. If you're signed in, the summary syncs to your
> FORMA account.

Both, `NSHealthUpdateUsageDescription`:

> When you allow it, FORMA saves the workouts you record with Apple Watch, with their
> heart rate and active energy, to Apple Health.

These replaced strings that said only that FORMA "shows" the values (H-04,
`2739530`).

## Consent, denial and independence

| Check                                                  | State   | Evidence                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| ------------------------------------------------------ | ------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Workout logging works without HealthKit                | PASS    | The iPhone workout path has no HealthKit dependency; the summary is optional (`watch: WorkoutWatchSummary? = nil`). Training without a Watch never touches HealthKit (OPUS-06 §2). `swift test` 223/223 covers the engine without HealthKit                                                                                                                                                                                                           |
| Guest use without Health permission                    | PASS    | Source read: guest mode needs no account and no Health permission (OPUS-02; native notice). Device check BLOCKED                                                                                                                                                                                                                                                                                                                                      |
| Denial of workout writes                               | BLOCKED | Code returns to idle with a recoverable notice and the Settings path; heart-rate or energy denial records without those values (OPUS-06 §2). Device tests T2 and T15 in the Watch plan: BLOCKED                                                                                                                                                                                                                                                       |
| Revocation after use                                   | BLOCKED | Revocation stops new recordings; stored summaries stay until the member deletes the workout or account. Policy 1.5 says consent is withdrawn by deleting the records or the account. Device test: BLOCKED                                                                                                                                                                                                                                             |
| Explicit consent to store and sync                     | PASS    | Separate health-consent checkbox at sign-up (`AuthFlowView.swift`); Privacy Policy 1.5 "Health-related information" covers the Watch summary. The server stores no consent record (P16-05, counsel item)                                                                                                                                                                                                                                              |
| Discard keeps nothing, and is never turned into a save | FAIL    | A discarded recording keeps no summary. RN-04 (a lost Discard could become a Health save) and RN-01 (a stale end could stop a new recording) are fixed in `20e1282`; their hosted `FORMAAppTests` are PENDING-ORCH. The round-2 re-review found that an owed Discard is lost if the iPhone app is killed, so a later Finish can save the discarded recording to Apple Health (RN2-02, medium); round-3 fix in progress on `release-fix/native-app-r3` |

## Use and disclosure

| Check                                                 | State   | Evidence                                                                                                                                                                                                                                                                                  |
| ----------------------------------------------------- | ------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| No advertising, marketing or data mining              | PASS    | No third-party SDK in any target (`ios/Package.swift` has no remote packages); all four privacy manifests declare tracking false with no tracking domains (read on `a397d62`); Policy 1.5 says Health data is not used for advertising or marketing and is not sold                       |
| No personal health information in iCloud (5.1.3(ii))  | PASS    | No iCloud, CloudKit or key-value store entitlement or API; the workspace is excluded from device backup. A member-initiated export can land in iCloud Drive, which the notice discloses (OPUS-06 H-09). File attributes on device: BLOCKED                                                |
| Coach tokens cannot read Watch summaries              | PASS    | `4f4f67c`; `server/tests/coach-health-boundary.test.ts` ("the coach summary never serialises a Watch summary or its fields"; "no coach token reads Watch summaries, and a full-access edit keeps stored ones exactly"); `test:server` 121/121 on `a397d62` with a disposable PostgreSQL   |
| Coach tokens cannot add, change, move or re-time them | PASS    | `d25cc39`, `030ca7e`; same test file; REVIEW-server round 2 probed id swaps, re-timing and date re-spelling against real PostgreSQL and approved with nits                                                                                                                                |
| Sharing with third-party AI disclosed (5.1.2(i))      | PASS    | Privacy Policy 1.5 "Coach access for coaching tools and AI assistants" (`0eeac31`, `be72499`); `unit/legal-release.test.js` pins the section and the Watch exclusion                                                                                                                      |
| Explicit permission before sharing                    | NOT RUN | Every token, read-only or full, now needs a confirmation naming what is shared and that Watch measurements never are (web `2d1a564`, `da900b7`, `fd16382`; iPhone `8b1af8a`). Web journey `tests/accounts-coach.spec.js`: PENDING-ORCH. iPhone: hosted tests PENDING-ORCH; device BLOCKED |
| Boundary live in production                           | NOT RUN | Requires the owner-approved API release (API before Worker). Until then the 13 November image returns summaries to full-access tokens                                                                                                                                                     |
| App Privacy answers include Health                    | PASS    | App manifest declares Health (linked, App Functionality, not tracking); answers in [`app-store-submission.md`](../../../ios/docs/app-store-submission.md#app-privacy-answers); `check-ios-widget-bundle.py` fails if the two drift. Entry in App Store Connect: BLOCKED (no record)       |

## Deletion and Apple Health

| Check                                                | State   | Evidence                                                                                                                                                                                                                                                                                                                                      |
| ---------------------------------------------------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Account deletion removes summaries from live systems | PASS    | Cascade from `user`; `server/tests/native-deletion.test.ts` (an iPhone-only member finishes deletion with the emailed code); `test:server` 121/121                                                                                                                                                                                            |
| Backups expire                                       | NOT RUN | 34-day lifecycle documented in `docs/accounts/production-launch.md`; the bucket rule is not recorded in the repository (P16-07)                                                                                                                                                                                                               |
| Deletion distinguishes FORMA data from Apple Health  | FAIL    | The native notice says individual readings stay in Apple Health, but neither the deletion screens (`AccountPrivacyView.swift`) nor the notice's "Deleting your account" section says that workouts already saved to Apple Health are not removed by deleting the FORMA account. Finding HK-G1 below; fix in progress on `release-fix/auth-r3` |

## Findings

OPUS-06 findings and the related health-integrity findings from other audits and
reviews. Commits are on this branch.

| ID     | Severity | Finding                                                                                                                                                                               | Status                                                                                                             |
| ------ | -------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| H-01   | High     | Full-access coach GET returned Watch summaries to external tools and AI                                                                                                               | Fixed `4f4f67c`; test passes. Not deployed                                                                         |
| H-03   | High     | Privacy texts silent on coach tokens and AI sharing                                                                                                                                   | Fixed `0eeac31`, `be72499` (Policy 1.5, notice 1.1); counsel to review wording. Legal re-review: approve with nits |
| H-02   | Medium   | Coach PATCH replaced history wholesale: could forge or erase summaries                                                                                                                | Fixed `4f4f67c`; REVIEW-server R-01 (re-home or re-time by id swap) fixed `d25cc39`                                |
| H-04   | Medium   | Purpose strings omitted save and sync                                                                                                                                                 | Fixed `2739530`                                                                                                    |
| H-05   | Low      | No test pinned the health exclusion                                                                                                                                                   | Fixed `4f4f67c` (`coach-health-boundary.test.ts`)                                                                  |
| H-06   | Low      | No way to remove only a summary                                                                                                                                                       | Accepted for 1.0: Policy 1.5 states that consent is withdrawn by deleting the workout or the account               |
| H-07   | Low      | Unused workout read type requested                                                                                                                                                    | Fixed `3796014`; device check of recovery and mirroring BLOCKED                                                    |
| H-08   | Low      | Docs and a source comment out of date                                                                                                                                                 | Fixed `3796014`, `0eeac31`, `9cdc91d`                                                                              |
| R2-01  | Low      | The `watch_session_changed` refusal listed which workouts carry Watch data                                                                                                            | Fixed `030ca7e` (no session list)                                                                                  |
| R-03   | Info     | A late summary bumps the revision; a polling coach can infer that a Watch was used, not any value                                                                                     | Accepted (REVIEW-server)                                                                                           |
| RN-01  | High     | A stale unsent end could stop, or discard, a new Watch recording (Health data loss)                                                                                                   | Fixed `20e1282`, confirmed by the round-2 re-review; hosted tests PENDING-ORCH                                     |
| RN-02  | Medium   | A later recording's final numbers could overwrite an earlier workout's summary                                                                                                        | Fixed `20e1282` (round-2 re-review: fixed, low residual RN2-04); hosted tests PENDING-ORCH                         |
| RN-04  | Medium   | An unsent Discard could later become a Health save                                                                                                                                    | Partly fixed `20e1282`; not across process death (RN2-02)                                                          |
| RN2-01 | Medium   | Recording identity compares the mirrored session's start with the start the Watch stamps; nothing checks they agree, so a mismatch would drop every final reading and an owed Discard | Open: round-3 fix in progress on `release-fix/native-app-r3`; device check needed                                  |
| RN2-02 | Medium   | An owed Discard does not survive the iPhone app being killed, so a later Finish saves the discarded recording                                                                         | Open: round-3 fix in progress                                                                                      |
| RN2-03 | Medium   | The sign-out alert claims a Health save that may not have happened, or was a Discard                                                                                                  | Open: round-3 fix in progress                                                                                      |
| RL2-03 | Info     | A full-access token can still learn, one probe per workout, which workouts were recorded with an Apple Watch (no values)                                                              | Open: counsel to decide whether this needs a policy clause (REVIEW-legal round 2)                                  |
| L-1    | Low      | A huge finite reading trapped the iPhone app                                                                                                                                          | Fixed `a1e6ff0`; `WatchSummaryTests` passes in `swift test`                                                        |
| L-3    | Low      | Final summary target cleared before the save, so a locked-phone failure lost it                                                                                                       | Fixed `3796014`; hosted tests PENDING-ORCH                                                                         |
| HK-G1  | Low      | Deletion copy does not say Apple Health records stay after FORMA account deletion                                                                                                     | Fix in progress on `release-fix/auth-r3`. Found in this documentation pass; suggested copy below                   |

Suggested HK-G1 copy, for the owner (the deletion sheet and the notice's "Deleting
your account" section; notice text is generated from `scripts/build-ios-resources.mjs`):
"Workouts already saved to Apple Health stay there. Delete them in the Health app if
you want them gone."

## Device checks still required

From the Watch device plan (OPUS-05 B1 to B20, script T1 to T17), the
HealthKit-specific ones are: B2 permission prompts on both devices, B5 live heart
rate and energy with the iPhone locked, B7 and B8 exactly one Health workout per
save, B9 Discard saves nothing, B15 failed save and retry with Workouts write turned
off, B16 every Health-denied path, and B20 the no-Watch fallback. All are
**BLOCKED**: the Apple Watch Ultra 3 is unavailable.

## Owner and counsel items

- Counsel: whether Policy 1.5's wording meets 5.1.2(i) and 5.1.3(i), and whether an
  individual developer handling Watch-derived summaries raises any 5.1.1(ix) question
  (OPUS-02 F11).
- Owner: release the API before the Worker that serves Policy 1.5; set the policy's
  effective date at deploy, after notice to account holders (REVIEW-legal R-04).
- Owner and counsel: whether to record consent time and policy version on the server
  (P16-05). It needs a numbered migration and a grant entry.
