# Agent execution ledger: App Store release gauntlet, 30 November to 1 December 2026

Central task ledger for the iPhone and Apple Watch release-readiness gauntlet. Each
row records an agent that was actually invoked through Claude Code's Agent tool, the
model, the files it owned, and its returned status. Agent definitions live in
`.claude/agents/opus-NN-*.md`. Reports are cited by path under `reports/` and are
not committed. The release decision is in the [final go/no-go](FINAL_GO_NO_GO.md).

## Baseline

| Item         | Value                                                                  |
| ------------ | ---------------------------------------------------------------------- |
| Base         | `origin/main` at `7663873` (merge of PR #51)                           |
| Branch       | `release/app-store-hardening-2026-11-30` (worktree)                    |
| Owner's work | `deps/latest-2026-11-14` checkout with 14 uncommitted files, untouched |
| Xcode        | 27.2 (27B52); Swift 6.4.2; XcodeGen 2.49.0; Node 24.21.0               |
| Devices      | iPhone Air available; Apple Watch Ultra 3 unavailable                  |
| Simulators   | No runtimes installed; owner preference is no simulator                |
| Docker       | Not running; disposable PostgreSQL from Homebrew `postgresql@18`       |

## Wave 1: read-only audits

| Agent   | Area                                                                  | Model            | Owned files | Status                                                     | Report               |
| ------- | --------------------------------------------------------------------- | ---------------- | ----------- | ---------------------------------------------------------- | -------------------- |
| OPUS-01 | Repository architecture and dependencies                              | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-01.md` |
| OPUS-02 | App Review and distribution compliance; Phase One Apple documentation | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-02.md` |
| OPUS-03 | Swift 6 and SwiftUI architecture                                      | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-03.md` |
| OPUS-04 | iPhone interface and interaction                                      | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-04.md` |
| OPUS-05 | Apple Watch and workout sessions                                      | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-05.md` |
| OPUS-06 | HealthKit and health-data privacy                                     | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-06.md` |
| OPUS-07 | WidgetKit, App Groups and widget privacy                              | opus (requested) | Read-only   | PASS (source level); 2 low gaps; locked-device NOT RUN     | `reports/OPUS-07.md` |
| OPUS-08 | ActivityKit and Live Activities                                       | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-08.md` |
| OPUS-09 | Workout engine, timers and calculations                               | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-09.md` |
| OPUS-10 | SQLite persistence and recovery                                       | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-10.md` |
| OPUS-11 | Cross-platform sync                                                   | opus (requested) | Read-only   | PASS (static); 0 critical, 0 high, 2 medium, 3 low, 2 info | `reports/OPUS-11.md` |
| OPUS-12 | Fastify API and PostgreSQL                                            | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-12.md` |
| OPUS-13 | Better Auth, MFA and sessions                                         | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-13.md` |
| OPUS-14 | Mobile app security (MASVS)                                           | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-14.md` |
| OPUS-15 | Cloudflare and operational security                                   | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-15.md` |
| OPUS-16 | Privacy, legal and privacy manifests                                  | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-16.md` |
| OPUS-17 | Exercise content and licensing                                        | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-17.md` |
| OPUS-18 | Accessibility and localisation                                        | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-18.md` |
| OPUS-19 | Performance and energy                                                | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-19.md` |
| OPUS-20 | Automated and device QA                                               | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-20.md` |
| OPUS-21 | Signing and release engineering                                       | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-21.md` |
| OPUS-22 | App Store metadata and reviewer experience                            | opus (requested) | Read-only   | Report returned                                            | `reports/OPUS-22.md` |

## Baseline results (unmodified `origin/main`, 30 November 2026)

| Check                                                       | Result                                 |
| ----------------------------------------------------------- | -------------------------------------- |
| `npm ci`, `lint`, `format:check`, `typecheck`, `docs:check` | Pass                                   |
| `build`, `build:server`                                     | Pass                                   |
| `test:unit`                                                 | 165 of 165 pass                        |
| `test:worker`                                               | 44 of 44 pass                          |
| `test:operations`                                           | Pass (14 Python tests plus Node tests) |
| `test:server` (disposable PostgreSQL 18.7, port 55432)      | 104 of 104 pass                        |
| `build-ios-resources --check`, `build-ios-media --check`    | Pass                                   |
| `swift test --package-path ios`                             | 196 test cases pass                    |
| Contract probe and `check-ios-contracts`                    | Pass                                   |
| `git diff --check`                                          | Pass                                   |

## Incidents

- 21:17 AEDT: a network/DNS outage (`ENOTFOUND` to the API) stopped 18 of the 20
  running audit agents mid-task. None had edited the repository (read-only wave).
  All 18 were resumed with their context intact via SendMessage once connectivity
  returned. OPUS-07 had already written its complete report before the outage.

## Owner decisions (30 November 2026, 22:03 AEDT)

- Clear the npm cache, Homebrew cache and iPad DeviceSupport to free disk space.
- CC BY-SA exercise guides stay in 1.0 with the Terms corrected; flagged for counsel.
- Implement the full sync protocol change for 1.0 (API release required first).
- Bump the build number to 1.0.0 (2).
- 22:06: owner authorised autonomous continuation overnight. Production deployment,
  merging to `main` and any App Store Connect upload or submission still wait for a
  fresh owner yes.

## Wave 2: implementation (isolated worktrees, exclusive file ownership)

| Agent role | Area and worktree                                                                | Main findings                                                      | Reviewer area    | Status                                              |
| ---------- | -------------------------------------------------------------------------------- | ------------------------------------------------------------------ | ---------------- | --------------------------------------------------- |
| OPUS-12    | Server and coach boundary, `release-fix/server`                                  | H-01, H-02, H-05, OPUS12-01 to 03, P16-03, web coach confirm       | OPUS-06, OPUS-13 | Merged                                              |
| OPUS-11    | Sync protocol and storage, `release-fix/sync`                                    | P-01 to P-03, F2, F3, O10-02, O10-04, O9-01                        | OPUS-12, OPUS-10 | Merged                                              |
| OPUS-13    | Account deletion, auth UI, web legal and support, `release-fix/auth`             | A13-01, A13-05, M-2, S14-02, S14-06, OPUS-22 M1 and M2             | OPUS-14, OPUS-02 | Merged; later rounds on `release-fix/auth-r3`       |
| OPUS-05    | App lifecycle and Apple Watch, `release-fix/native-app`                          | W-01 to W-07, M-1, L-1 to L-3, O10-01, LA-2, S14-01, OPUS-20 F1    | OPUS-03, OPUS-08 | Merged; later rounds on `release-fix/native-app-r3` |
| OPUS-09    | Workout engine, Live Activity, UI and accessibility, `release-fix/native-engine` | O9-02 to O9-08, LA-1, LA-3, LA-4, S14-03, A18-01 to 05             | OPUS-18, OPUS-04 | Merged                                              |
| OPUS-16    | Legal, privacy manifests, content and release config, `release-fix/legal`        | H-03, H-04, P16-01 to 04, OPUS-17 F2 to F5, R21-04, R21-05, R21-07 | OPUS-02          | Merged                                              |

Disk space: after freeing caches the six worktrees share one `node_modules`
(symlink, excluded locally) to stay inside the free space.

## Wave 3: independent review (fresh agents that wrote none of the code)

| Branch                      | Reviewer roles            | Round 1 verdict                                                                                                | Fix rounds                                                                                                                                                                         | Final state                                               |
| --------------------------- | ------------------------- | -------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------- |
| `release-fix/server`        | OPUS-06, OPUS-13          | Request changes: R-01 Watch summary could be re-homed by id swap or re-timed; R-02 dialog bypass via step-up   | Round 1 fixed both; orchestrator `2ad3d4b` pinned the write response; reviewer round 2 approved with nits; `030ca7e` removed the session list from `watch_session_changed` (R2-01) | Approved                                                  |
| `release-fix/native-engine` | OPUS-18, OPUS-04, parity  | Approve with nits: R-02 one-line guides bold, R-04 Live Activity re-enable                                     | Round 2 fixed R-02, R-04, the receipt Watch notice and hosted-XCTest silence; R-03 skipped (needs a schema field)                                                                  | Approved with nits                                        |
| `release-fix/native-app`    | OPUS-03, OPUS-08, OPUS-10 | Request changes: RN-01 (high) unsent end could stop a new Watch recording; RN-02, RN-04, RN-03                 | Round 2 tied unsent commands and the pending summary to the recording; all-or-nothing set-aside; RN-05 to RN-13                                                                    | Re-reviewed in rounds 2 to 8 (Wave 4): round 8 APPROVE    |
| `release-fix/auth`          | OPUS-14, OPUS-02          | Approve with nits: RA-02, RA-03, RA-04                                                                         | Round 2 fixed them; round 3 made a lost deletion reply fail safe (automated security review); round 4 added the read-only token confirmation on iPhone                             | Re-reviewed in rounds 2 to 4 (Wave 4): approve with nits  |
| `release-fix/legal`         | OPUS-02, OPUS-17          | Request changes: R-01 (high) `UserDefaults` used without a declared reason; R-02 overclaim; R-03 token screens | Round 2 declared `CA92.1` (verified with `nm -u`), corrected wording and copy, Terms licence list, Crucifix guide                                                                  | Re-reviewed in rounds 2 and 3 (Wave 4): approve with nits |
| `release-fix/sync`          | OPUS-12, OPUS-10          | Approve with nits: L-01 background time, L-02 recovery copy, L-03 read-only evidence                           | Round 2 fixed all three and I-02                                                                                                                                                   | Re-reviewed in round 2 (Wave 4): approve with nits        |

The web read-only coach-token confirmation (`fd16382`) was added by the server agent in
response to the legal review.

## Integration (orchestrator)

- All six branches and both fix rounds merged into
  `release/app-store-hardening-2026-11-30` without conflicts.
- Orchestrator commits: `90b22d5` (account coach journey steps through the new dialog
  and a cancel journey), `2ad3d4b` (coach write response pinned), `a3df04c` (account
  gate no longer blames the cloud for a local failure), `030ca7e` (R2-01).
- Integrated tree before review rounds: every non-browser check passed, `test:browser`
  561/561, `test:browser:production` 175/175. The account suites from that run are void:
  the Mac slept overnight mid-test (one test showed 8.1 hours of wall-clock time) and
  the run was stopped at 07:11 on 1 December.
- Tree `030ca7e` (before the later review rounds): `test:unit` 185/185 and `swift test`
  223/223 passed. These results are superseded by the final gauntlet below.

## Wave 4: fresh-agent re-reviews and later fix rounds (1 December 2026)

Each reviewer was a fresh agent that wrote none of the code and made no repository
edits. Implementer claims were treated as unverified.

| Area                                       | Rounds and verdicts                                                                                                                                                                                                                                                                                                 | Report                                                                                                       |
| ------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| Native app (Watch, lifecycle, persistence) | Round 2 REQUEST CHANGES (RN2-01 to RN2-03, medium); round 3 APPROVE WITH NITS (on `600157b`); round 4 APPROVE WITH NITS (R4-02 low, R4-03 nit); round 5 APPROVE WITH NITS, O23-02 partial (R5-01 medium residual); round 6 REQUEST CHANGES (R6-01, medium); round 7 APPROVE WITH NITS; round 8 APPROVE on `fb065e1` | `reports/REVIEW-native-app-r2.md`, `REVIEW-native-app-r3.md`, `REVIEW-r4.md`, `REVIEW-r5.md` (rounds 5 to 8) |
| Auth and deletion                          | Round 2 APPROVE WITH NITS; round 3 APPROVE WITH NITS; round 4 APPROVE WITH NITS (R4-01 low, fixed in `8ac88d5`)                                                                                                                                                                                                     | `reports/REVIEW-auth-r2.md`, `REVIEW-auth-legal-r3.md`, `REVIEW-r4.md`                                       |
| Legal and privacy                          | Round 2 APPROVE WITH NITS; round 3 APPROVE WITH NITS                                                                                                                                                                                                                                                                | `reports/REVIEW-legal-r2.md`, `REVIEW-auth-legal-r3.md`                                                      |
| Sync                                       | Round 2 APPROVE WITH NITS; RS2-01 fixed in native round 3                                                                                                                                                                                                                                                           | `reports/REVIEW-sync-r2.md`                                                                                  |

Implementation rounds 3 to 8 on `release-fix/native-app-r3` and rounds 3 to 4 on
`release-fix/auth-r3` are recorded in `reports/IMPL-native-app-r3.md` and
`reports/IMPL-auth-r3.md`. The implementer built the FORMA scheme for testing and
the FORMAWatch scheme (generic watchOS) in every native round; both succeeded.

## Wave 5: independent final audit

| Agent   | Area                                                                              | Model            | Status                                                                                                                                                                                                                                                                                                            | Report               |
| ------- | --------------------------------------------------------------------------------- | ---------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------- |
| OPUS-23 | Independent final audit of the integrated branch (HEAD `adbe453`, code `19fcfba`) | opus (requested) | Verdict NOT READY, and BLOCKED by external dependencies. No critical or high finding. O23-02 (medium) fixed in code over native rounds 5 to 8, with device checks D1 to D3 BLOCKED; O23-07 (semgrep false positive) annotated in `8ac88d5`; R4-01 and R4-02 fixed. 17 evidence corrections applied to this folder | `reports/OPUS-23.md` |

## Device runs on the physical iPhone Air (1 December 2026)

Hosted XCTest, Debug, iOS 27.x. No simulator was used. Result bundles stay outside
the repository because they hold personal data.

| Tree      | FORMAAppTests                                                                                                       | FORMAUITests                                                                                                                                                                                                                                                                                  | Notes             |
| --------- | ------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------- |
| `a397d62` | 243 run, 1 failure (a test bug, `LaunchRecoveryTests.testTheLastGoodSaveExportsAsABackup`, fixed in native round 3) | not recorded                                                                                                                                                                                                                                                                                  | Logs not retained |
| `600157b` | 254/254                                                                                                             | 27 executed, 24 passed, 2 skipped, 1 failed (AutoFill overlay)                                                                                                                                                                                                                                | `device/test2/`   |
| `fb065e1` | 270/270                                                                                                             | 27 executed, 24 passed, 2 skipped (simulator-only fixtures by design), 1 failed: `AccountExperienceTests.testSignInSubmitWaitsForAnEmailAndAPassword`, environmental (the saved-password AutoFill suggestion covers the password field; confirmed from screen-recording frames in three runs) | `device/test3/`   |

Release builds: `a397d62` Release (`nm -u` app `NSUserDefaults` only, widget
`contentModificationDate` only, Watch and Live Activity none; bundle check pass;
`--distribution` correctly refuses a development-signed bundle). `fb065e1` Release
build, `nm -u`, bundle check, install and launch: PENDING-FINAL.

## Final gauntlet (`final2/`, tree `19fcfba`)

- rc 0: lint, format, typecheck, docs, build, build-server, operations, iOS
  resources and media checks, contract probe and check, `git diff --check`.
- `test:unit` 189/189; `test:worker` 47/47; `test:server` 121/121 (real PostgreSQL
  18); `swift test` FORMACoreTests 231/231 and FORMASurfacesTests 45/45 (234 and 45
  on `fb065e1`, review rounds 6 to 8).
- `test:browser:production` 175/175.
- `test:browser` 554/561: six firefox 30 s timeouts under host load and one
  untriaged webkit concurrent-tab assertion. Re-run: PENDING-FINAL.
- `test:accounts` rc 1 (14 failures across the five projects, nearly all timeouts
  while Xcode builds loaded the Mac; the new deletion-page spec fails on chromium
  for real and a web fix is pending). `test:accounts:production`: chromium and
  chromium-mobile 46/47 (the deletion-page spec), firefox 46/47 (lifecycle
  timeout), webkit and webkit-mobile 47/47. Final results: PENDING-FINAL.
- Security scans: gitleaks over every branch commit, clean after exact fingerprints
  for the synthetic deletion-token fixtures; osv-scanner on 498 packages, no
  issues; semgrep 0 findings after the O23-07 annotation.

## Incidents

- 30 November, about 21:27: the data volume filled (238 MB free); a worktree checkout and
  two browser suites failed with `ENOSPC`. The orchestrator removed its own empty fix
  worktrees and, with the owner's approval, cleared the npm cache, Homebrew cache and
  iPad DeviceSupport, freeing about 18 GB. The six fix worktrees then shared one
  `node_modules` through a locally excluded symlink.
- 1 December, 07:11: the overnight account-suite run was found stalled by system sleep.

## Open before a READY verdict

The ordered owner actions are in the [final go/no-go](FINAL_GO_NO_GO.md). In short:

- Re-run the failed browser and account suites and the one environmental UI test on
  the final commit (PENDING-FINAL); record the `fb065e1` Release build, install and
  launch (PENDING-FINAL).
- The manual iPhone checklist (NOT RUN) and every Apple Watch row, including device
  checks D1 to D3 (BLOCKED: the Watch is unavailable).
- Signed Release archive, export and Apple validation (no Apple Distribution certificate
  in the keychain; no App Store Connect record).
- Production API release before the 1.0.0 (2) app; Privacy Policy 1.5 effective date.
- Counsel items: CC BY-SA guides, age-assurance laws, OAIC Children's Online Privacy
  Code, EU trader status, policy wording.
