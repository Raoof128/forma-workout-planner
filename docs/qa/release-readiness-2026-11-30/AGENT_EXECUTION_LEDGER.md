# Agent execution ledger: App Store release gauntlet, 30 November 2026

Central task ledger for the iPhone and Apple Watch release-readiness gauntlet. Each
row records an agent that was actually invoked through Claude Code's Agent tool, the
model, the files it owned, and its returned status. Agent definitions live in
`.claude/agents/opus-NN-*.md`.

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
| OPUS-01 | Repository architecture and dependencies                              | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-01.md` |
| OPUS-02 | App Review and distribution compliance; Phase One Apple documentation | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-02.md` |
| OPUS-03 | Swift 6 and SwiftUI architecture                                      | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-03.md` |
| OPUS-04 | iPhone interface and interaction                                      | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-04.md` |
| OPUS-05 | Apple Watch and workout sessions                                      | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-05.md` |
| OPUS-06 | HealthKit and health-data privacy                                     | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-06.md` |
| OPUS-07 | WidgetKit, App Groups and widget privacy                              | opus (requested) | Read-only   | PASS (source level); 2 low gaps; locked-device NOT RUN     | `reports/OPUS-07.md` |
| OPUS-08 | ActivityKit and Live Activities                                       | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-08.md` |
| OPUS-09 | Workout engine, timers and calculations                               | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-09.md` |
| OPUS-10 | SQLite persistence and recovery                                       | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-10.md` |
| OPUS-11 | Cross-platform sync                                                   | opus (requested) | Read-only   | PASS (static); 0 critical, 0 high, 2 medium, 3 low, 2 info | `reports/OPUS-11.md` |
| OPUS-12 | Fastify API and PostgreSQL                                            | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-12.md` |
| OPUS-13 | Better Auth, MFA and sessions                                         | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-13.md` |
| OPUS-14 | Mobile app security (MASVS)                                           | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-14.md` |
| OPUS-15 | Cloudflare and operational security                                   | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-15.md` |
| OPUS-16 | Privacy, legal and privacy manifests                                  | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-16.md` |
| OPUS-17 | Exercise content and licensing                                        | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-17.md` |
| OPUS-18 | Accessibility and localisation                                        | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-18.md` |
| OPUS-19 | Performance and energy                                                | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-19.md` |
| OPUS-20 | Automated and device QA                                               | opus (requested) | Read-only   | Running                                                    | `reports/OPUS-20.md` |
| OPUS-21 | Signing and release engineering                                       | opus (requested) | Read-only   | Running (started after first wave freed slots)             | `reports/OPUS-21.md` |
| OPUS-22 | App Store metadata and reviewer experience                            | opus (requested) | Read-only   | Running (started after first wave freed slots)             | `reports/OPUS-22.md` |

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

| Agent role | Area and worktree                                                                | Main findings                                                      | Reviewer area    | Status  |
| ---------- | -------------------------------------------------------------------------------- | ------------------------------------------------------------------ | ---------------- | ------- |
| OPUS-12    | Server and coach boundary, `release-fix/server`                                  | H-01, H-02, H-05, OPUS12-01 to 03, P16-03, web coach confirm       | OPUS-06, OPUS-13 | Running |
| OPUS-11    | Sync protocol and storage, `release-fix/sync`                                    | P-01 to P-03, F2, F3, O10-02, O10-04, O9-01                        | OPUS-12, OPUS-10 | Running |
| OPUS-13    | Account deletion, auth UI, web legal and support, `release-fix/auth`             | A13-01, A13-05, M-2, S14-02, S14-06, OPUS-22 M1 and M2             | OPUS-14, OPUS-02 | Running |
| OPUS-05    | App lifecycle and Apple Watch, `release-fix/native-app`                          | W-01 to W-07, M-1, L-1 to L-3, O10-01, LA-2, S14-01, OPUS-20 F1    | OPUS-03, OPUS-08 | Running |
| OPUS-09    | Workout engine, Live Activity, UI and accessibility, `release-fix/native-engine` | O9-02 to O9-08, LA-1, LA-3, LA-4, S14-03, A18-01 to 05             | OPUS-18, OPUS-04 | Running |
| OPUS-16    | Legal, privacy manifests, content and release config, `release-fix/legal`        | H-03, H-04, P16-01 to 04, OPUS-17 F2 to F5, R21-04, R21-05, R21-07 | OPUS-02          | Running |

Disk space: after freeing caches the six worktrees share one `node_modules`
(symlink, excluded locally) to stay inside the free space.

## Wave 3: independent review (fresh agents that wrote none of the code)

| Branch                      | Reviewer roles            | Round 1 verdict                                                                                                | Fix rounds                                                                                                                                                                         | Final state                                |
| --------------------------- | ------------------------- | -------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------ |
| `release-fix/server`        | OPUS-06, OPUS-13          | Request changes: R-01 Watch summary could be re-homed by id swap or re-timed; R-02 dialog bypass via step-up   | Round 1 fixed both; orchestrator `2ad3d4b` pinned the write response; reviewer round 2 approved with nits; `030ca7e` removed the session list from `watch_session_changed` (R2-01) | Approved                                   |
| `release-fix/native-engine` | OPUS-18, OPUS-04, parity  | Approve with nits: R-02 one-line guides bold, R-04 Live Activity re-enable                                     | Round 2 fixed R-02, R-04, the receipt Watch notice and hosted-XCTest silence; R-03 skipped (needs a schema field)                                                                  | Approved with nits                         |
| `release-fix/native-app`    | OPUS-03, OPUS-08, OPUS-10 | Request changes: RN-01 (high) unsent end could stop a new Watch recording; RN-02, RN-04, RN-03                 | Round 2 tied unsent commands and the pending summary to the recording; all-or-nothing set-aside; RN-05 to RN-13                                                                    | Fixes not yet re-reviewed by a fresh agent |
| `release-fix/auth`          | OPUS-14, OPUS-02          | Approve with nits: RA-02, RA-03, RA-04                                                                         | Round 2 fixed them; round 3 made a lost deletion reply fail safe (automated security review); round 4 added the read-only token confirmation on iPhone                             | Fixes not yet re-reviewed by a fresh agent |
| `release-fix/legal`         | OPUS-02, OPUS-17          | Request changes: R-01 (high) `UserDefaults` used without a declared reason; R-02 overclaim; R-03 token screens | Round 2 declared `CA92.1` (verified with `nm -u`), corrected wording and copy, Terms licence list, Crucifix guide                                                                  | Fixes not yet re-reviewed by a fresh agent |
| `release-fix/sync`          | OPUS-12, OPUS-10          | Approve with nits: L-01 background time, L-02 recovery copy, L-03 read-only evidence                           | Round 2 fixed all three and I-02                                                                                                                                                   | Fixes not yet re-reviewed by a fresh agent |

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
- Final tree `030ca7e`: `test:unit` 185/185 and `swift test` 223/223 passed; the full
  gauntlet is being re-run under `caffeinate` and its results will be added here.

## Incidents

- 30 November, about 21:27: the data volume filled (238 MB free); a worktree checkout and
  two browser suites failed with `ENOSPC`. The orchestrator removed its own empty fix
  worktrees and, with the owner's approval, cleared the npm cache, Homebrew cache and
  iPad DeviceSupport, freeing about 18 GB. The six fix worktrees then shared one
  `node_modules` through a locally excluded symlink.
- 1 December, 07:11: the overnight account-suite run was found stalled by system sleep.

## Open before a READY verdict

- Fresh-agent re-review of the round-2 fixes on native-app, auth, legal and sync, and an
  OPUS-23 final audit of the integrated branch.
- Physical-device runs on the iPhone Air and Apple Watch Ultra 3 (Watch unavailable).
- Signed Release archive, export and Apple validation (no Apple Distribution certificate
  in the keychain; no App Store Connect record).
- Production API release before the 1.0.0 (2) app; Privacy Policy 1.5 effective date.
- Counsel items: CC BY-SA guides, age-assurance laws, OAIC Children's Online Privacy
  Code, EU trader status, policy wording.
