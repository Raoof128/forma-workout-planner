# Security audit

This document records the security assessment run for the first App Store
submission of FORMA for iPhone and Apple Watch: scope and method, every finding by
severity with its remediation status and fixing commit, the controls confirmed, what
the release binary was checked for, and what remains open. It was written on
1 December 2026 and describes the tree at `a397d62` on branch
`release/app-store-hardening-2026-11-30` (base `origin/main` at `7663873`). Nothing
here is deployed; the production API and Worker still run the 13 November 2026
release.

Reports are cited by ID: OPUS-12 (API and PostgreSQL), OPUS-13 (authentication,
MFA and sessions), OPUS-14 (mobile app security), OPUS-15 (Cloudflare and
operations), OPUS-06 (health data), the IMPL-\* implementation reports and the
REVIEW-\* independent reviews. They are not committed; the
[agent execution ledger](AGENT_EXECUTION_LEDGER.md) lists each one and its verdict.
No test touched a real member account or production data: server tests used a
disposable local PostgreSQL 18.7, and the account browser suites use disposable
schemas and an in-memory mail sink.

## Scope and method

- **Standards:** OWASP MASVS 2 and MASTG for the iPhone and Watch apps, OWASP ASVS
  5.0 for the account service, and the API Security Top 10 for the Worker and API.
  The existing mapping is in [`docs/security/`](../../security/README.md).
- **Areas:** authentication and sessions, MFA, access control and cross-member
  access (IDOR), coach-token abuse, injection, XSS, CSRF and the native client
  boundary, deep links, local storage, backups, transport, logging, dependencies,
  deserialisation, resource limits, account-deletion bypass, health-data disclosure,
  cross-account cache contamination, and release-binary contents.
- **Method:** line-by-line code reading by four specialist agents, a secret scan
  (gitleaks) and dependency audit on the base, regression tests written to fail
  before each fix, and fresh reviewers who had not written the code. Bypass probes
  against the coach boundary ran on real PostgreSQL (REVIEW-server round 2).

## Summary

| Severity | Found | Fixed on this tree | Open (owner decision or accepted)          |
| -------- | ----- | ------------------ | ------------------------------------------ |
| Critical | 0     | 0                  | 0                                          |
| High     | 4     | 4                  | 0                                          |
| Medium   | 8     | 3                  | 5 (A13-02, A13-03, OPS-01, OPS-02, OPS-03) |
| Low      | 27    | 13                 | 14                                         |

Info-level observations are listed separately and need no release action.

**Release gate "zero unresolved critical or high":** no critical finding was raised
and every high finding is fixed in code with a regression test. The gate is not yet
PASS: the round-2 fixes on the native-app, auth, legal and sync branches are under
fresh re-review: sync, auth and legal were approved with nits, and native-app requested changes on three medium items (RN2-01 to RN2-03), now being fixed in round 3 on `release-fix/native-app-r3`. The account browser suites on the final tree and the hosted iPhone tests (running on the iPhone Air) are PENDING-ORCH, and none of it is deployed.

## Findings

### High

| ID               | Area                | Finding                                                                                                                                                  | Status and commits                                                                                                                                                                                                            | Evidence                                                                                                                                                                                                                                                                                                                |
| ---------------- | ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| H-01 (OPUS-06)   | Health data, API    | `GET /api/coach/workspace/data` returned Apple Watch heart-rate and energy summaries to any full-access coach token, that is to third-party tools and AI | Fixed `4f4f67c`; hardened `d25cc39`, `030ca7e`. Not deployed                                                                                                                                                                  | `server/tests/coach-health-boundary.test.ts`, failed before the fix; `test:server` 121/121 on `a397d62`. REVIEW-server round 2: APPROVE WITH NITS                                                                                                                                                                       |
| P16-01 / H-03    | Privacy, disclosure | Members were invited to give a coaching tool or AI assistant a token, but no privacy text or consent step disclosed it (5.1.2(i))                        | Fixed: Policy 1.5 and notice 1.1 `0eeac31`, `be72499`; confirmation for every token on web `2d1a564`, `da900b7`, `fd16382` and iPhone `a816f80`, `8b1af8a`                                                                    | `unit/legal-release.test.js` (in `test:unit` 185/185). `tests/accounts-coach.spec.js`: PENDING-ORCH. iPhone confirmation: hosted tests PENDING-ORCH. Legal and auth round-2 re-review: approve with nits                                                                                                                |
| A13-01 (OPUS-13) | Account deletion    | An iPhone-only member could not finish deletion: the emailed link needed a browser session the app does not have (5.1.1(v))                              | Fixed `9155cc3` (email carries a code and a website link), `649c75f` (web), `616c2c9` (in-app "Finish deletion from email"); review rounds `0f26cb7`, `27f959a`, `fd262fd`                                                    | `server/tests/native-deletion.test.ts` and `deletion-email.test.ts` (in `test:server` 121/121); `AccountDeletionWireTests` (in `swift test` 223/223); `AccountLifecycleTests` hosted: PENDING-ORCH; `tests/accounts-public-pages.spec.js`: PENDING-ORCH; auth round-2 re-review: approve with nits                      |
| OPUS-20 F1       | Test isolation      | Hosted `FORMAAppTests` on a device used the real app store and account, so a test run could change or delete the owner's real training data              | Fixed in Debug only: `3796014` (`LaunchIsolation` store partition), `616c2c9` (account isolation), `27f959a` (one detector, RA-04), `20e1282` (widget snapshot and Watch marker, RN-09). Release is always the standard store | `testHostedTestLaunchesUseAnIsolatedAccount`, `LaunchRecoveryTests` (hosted, running on the iPhone Air: PENDING-ORCH). Native-app round-2 re-review: request changes (RN2-01 to RN2-03, medium; round 3 in progress). Do not run the hosted suites on the owner's iPhone before the device plan's preconditions are met |

### Medium

| ID                   | Area                  | Finding                                                                                                                                     | Status and commits                                                                                | Evidence                                                              |
| -------------------- | --------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| H-02 (OPUS-06)       | Health data integrity | A full-access coach PATCH replaced history wholesale, so a tool could forge a "Apple Watch" summary or erase real ones                      | Fixed `4f4f67c`                                                                                   | `coach-health-boundary.test.ts`                                       |
| R-01 (REVIEW-server) | Health data integrity | After the first fix, a coach could still re-attach a stored summary to another workout by swapping ids, or re-time the measured workout     | Fixed `d25cc39` (refused whole with `watch_session_changed`)                                      | Same test file; round-2 probes on real PostgreSQL                     |
| P16-03 (OPUS-16)     | Retention             | Sign-in records (IP address, user agent) and security counters were pruned only on about 1% of failed sign-ins, so they outlived the policy | Fixed `50fe105` (housekeeping 60 s after start, then hourly)                                      | `server/tests/server-housekeeping.test.ts`                            |
| A13-02 (OPUS-13)     | Authentication        | Anyone who knows an address can lock it permanently after 100 paced failures and keep its reset mail suppressed                             | Open. Owner-accepted risk R-08; the register describes only a 15-minute lock and needs correcting | `server/throttle.ts`; `docs/security/penetration-test-report.md` R-08 |
| A13-03 (OPUS-13)     | Authentication        | No breached or common password check (NIST SP 800-63B-4)                                                                                    | Open. Known risk R-10, owner decision                                                             | `docs/security/authentication.md`                                     |
| OPS-01 (OPUS-15)     | Backups               | The host's R2 credentials can delete every backup; no object lock or versioning is recorded                                                 | Open. Owner Cloudflare change (bucket lock of 33 days or less, or write-only upload)              | `ops/account-operations.py`                                           |
| OPS-02 (OPUS-15)     | Operations docs       | The repository still describes a live staging environment, retired on 18 November 2026; the retirement record is uncommitted elsewhere      | Open. Owner to commit the retirement record                                                       | `CLAUDE.md`, `wrangler.jsonc`, `package.json`                         |
| OPS-03 (OPUS-15)     | Monitoring            | The edge monitor checks liveness only; nothing watches the host monitor; both alert through one email path                                  | Open. Owner (heartbeat, readiness-backed probe, second channel)                                   | `ops/edge-monitor.mjs`                                                |

### Low

| ID                    | Finding                                                                                                         | Status and commits                                                                                                   |
| --------------------- | --------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| S14-01                | The app-switcher snapshot could show the TOTP key, recovery codes, a new coach token or a revealed password     | Fixed `3796014` (opaque cover over every scene when not active); keyboard part RN-10 `20e1282`. Device check BLOCKED |
| S14-02                | Secrets were selectable text, so the system Copy menu bypassed the local-only, two-minute pasteboard            | Fixed `a816f80`                                                                                                      |
| S14-03                | `--ui-testing` and XCTest checks reachable in Release                                                           | Fixed `b35748e` (`#if DEBUG`); IMPL-native-engine reports no `--ui-testing` string in a Release binary               |
| S14-04                | No app-wide default data-protection entitlement (defence in depth; every FORMA write already sets Complete)     | Open. Needs a locked-phone mirroring test first                                                                      |
| A13-04                | With a session, `verify-totp` skips the per-account lockout (only the per-IP limit applies)                     | Open. Step-up also needs the throttled password, which limits impact                                                 |
| A13-05                | For 24 hours after a deletion request, any session end was taken as a completed deletion                        | Fixed `616c2c9`; final rule `fd262fd`: only the exact "User deleted" reply removes local data                        |
| M-2 (OPUS-03)         | Sign-out raced a session-ended event and could force a second sign-out                                          | Fixed `616c2c9` (`AccountSignOutRaceTests`, hosted: PENDING-ORCH)                                                    |
| OPUS12-01             | `/readyz` ran `SELECT 1`, blind to a lost table grant                                                           | Fixed `ba5940b` (privilege probe per runtime table)                                                                  |
| OPUS12-02             | Runtime-role least privilege and the grant list were untested                                                   | Fixed `ba5940b` (`server/tests/runtime-role.test.ts`, `unit/runtime-grants.test.js`)                                 |
| OPUS12-03             | A failed `ROLLBACK` returned a broken client to the pool and hid the original error                             | Fixed `50fe105`                                                                                                      |
| H-05                  | No test pinned the coach health exclusion                                                                       | Fixed `4f4f67c`                                                                                                      |
| R-02 (REVIEW-server)  | The full-access confirmation could be bypassed by switching scope during a step-up                              | Fixed `da900b7` (request frozen at submit); iPhone equivalent `8b1af8a`                                              |
| R2-01 (REVIEW-server) | The `watch_session_changed` refusal named which workouts carry Watch data                                       | Fixed `030ca7e`                                                                                                      |
| RA-02 (REVIEW-auth)   | The deletion token stayed in browser history on cancel or error                                                 | Fixed `0f26cb7`                                                                                                      |
| RA-03 (REVIEW-auth)   | A lost deletion reply could leave the app in an unknown state                                                   | Fixed `27f959a`, then `fd262fd` (never treated as a deletion)                                                        |
| RA-01 (REVIEW-auth)   | Better Auth consumes a deletion token before the owner check, so a wrong-session attempt voids the owner's link | Accepted: upstream behaviour; the owner can request a new link                                                       |
| OPS-04                | API secrets passed as environment variables (R-03)                                                              | Open (owner)                                                                                                         |
| OPS-05                | The `migrate` service is not read-only (R-15)                                                                   | Open (owner)                                                                                                         |
| OPS-06                | `.env` patterns in the Docker ignore file match the root only (R-16)                                            | Open                                                                                                                 |
| OPS-07                | Unrestricted API egress; cloudflared metrics reachable from the API container                                   | Open (owner)                                                                                                         |
| OPS-08                | DigitalOcean cloud firewall never inspected; host patch status unrecorded                                       | Open (owner)                                                                                                         |
| OPS-09                | Last isolated restore drill 13 October 2026                                                                     | Open. Run a drill around the release (owner approval)                                                                |
| OPS-10                | The edge-monitor Worker has a full R2 binding to the production backup bucket                                   | Open (owner)                                                                                                         |
| OPS-11                | No edge rate limiting on `/api/auth/*` or `/api/coach/*`                                                        | Open (owner Cloudflare rule)                                                                                         |
| OPS-12                | No production credential expiry register                                                                        | Open (owner)                                                                                                         |
| OPS-13                | Non-secret operational identifiers are published in the public repository                                       | Open (owner)                                                                                                         |
| R-07 (REVIEW-server)  | An idle session's record can live about 8 days, against "up to 7 days of inactivity"                            | Open (pre-existing; 30-day absolute cap holds)                                                                       |

### Info

Recorded, no release action required: S14-05 (session Keychain item is
`AfterFirstUnlockThisDeviceOnly`; comment wording), S14-06 (otpauth scheme check,
fixed `a816f80`), S14-07 (Complete protection versus a locked-phone Watch launch;
handled by `3796014`, device check BLOCKED), S14-08 and S14-09 (resolved in the
privacy manifest, see [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md)),
S14-10 to S14-12; OPUS12-04 to OPUS12-09 (bounds pre-count, comment drift, no ETag,
plain `JSON.parse` with no reachable sink, a read-scope first insert, role
attributes); A13-06 to A13-08 (member-bound sign-out, IP in `list-sessions`, R-19
says deletion links last 24 hours while the code sets 1 hour); RA-04 to RA-09;
R2-02 to R2-05; REVIEW-server R-03 to R-06; OPS-14 to OPS-20 (including local
Playwright traces in the git-ignored `test-results/`, which must not be shared).

## Controls confirmed

By code reading on the base and re-checked where a fix touched them (OPUS-12,
OPUS-13, OPUS-14):

- **API boundary.** Deny-by-default routing: only exact `/healthz` and `/readyz`
  are public; every other request needs the Worker secret in constant time;
  mutations need the exact app Origin, the native marker with no browser headers, or
  a bearer coach PATCH. Better Auth is reachable only through `AUTH_ROUTES`. Member
  identity comes only from the session or the resolved coach token; `X-Forma-Member`
  is compared, never trusted.
- **Native boundary and CSRF.** A request is native only with `X-Forma-Client: ios`
  and no Origin, Referer or `Sec-Fetch-*`, checked at the Worker and again at the
  API. Cookies are `HttpOnly`, `Secure`, `SameSite=Lax`, `__Secure-` prefixed.
- **Coach tokens.** Digest-only storage, never logged, never valid on
  `/api/account/*` or `/api/auth/*`, 90-day expiry, revocable, writes through the
  same locked and revision-checked path as `PUT /api/workspace`, and no Watch
  summary in or out.
- **Validation and limits.** Strict zod schemas with aggregate bounds before
  parsing; 1 MiB global body limit, 20 MiB only on the two workspace writes, which
  authenticate before buffering; per-member write budgets.
- **Transport.** App Transport Security has no exceptions; the account origin must
  be HTTPS with no path, query or user info; the URL session is ephemeral with
  cookies, cache and credential storage off, TLS 1.2 minimum and every redirect
  refused. No certificate pinning is claimed.
- **Local storage.** The session lives in one Keychain item,
  `AfterFirstUnlockThisDeviceOnly`, not synchronisable, removed on sign-out and on
  reinstall. Every FORMA-written file uses Complete protection; the data and App
  Group directories are excluded from backup. Secrets are copied only local-only with
  a two-minute expiry.
- **Isolation.** One store per member and origin; widget consent and Live Activity
  actions are checked against an owner epoch; the guest store is never written while
  a member is signed in.
- **Deep links.** `forma://widget/...` has a strict parser and only navigates; no
  universal links (the association file serves `webcredentials` only); Live Activity
  intents require authentication.
- **Logging.** Fixed event names, request IDs and HMAC client keys on the server;
  `os.Logger` with private error text on device; no `print` or `NSLog`.

## Release binary

| Check                                   | State   | Evidence                                                                                                                                                                                                                                                                                                     |
| --------------------------------------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Debug-only test hooks compiled out      | PASS    | All `--ui-testing`, `--reset-workspace`, XCTest detection and staging Access header paths are inside `#if DEBUG` (source read on `a397d62`)                                                                                                                                                                  |
| Coverage instrumentation off in Release | PASS    | `ios/project.yml`: `ENABLE_CODE_COVERAGE: NO`, `CLANG_COVERAGE_MAPPING: NO` for Release                                                                                                                                                                                                                      |
| No secrets or staging credentials       | NOT RUN | On `a397d62`. `gitleaks git` over full history found 0 on the base (OPUS-15, 30 November); the 45 branch commits have not been scanned. CI runs gitleaks on push                                                                                                                                             |
| No unnecessary entitlements             | PASS    | iPhone: associated domains (`webcredentials:` only), HealthKit (empty access list), App Group. Watch: HealthKit. Widget: App Group and Complete protection. Live Activity: none. No push, iCloud or keychain groups                                                                                          |
| Required-reason symbols declared        | PASS    | `nm -u` on the unsigned Release device build of `a397d62` (1 December, Xcode 27.2): `NSUserDefaults` in the app (declared `CA92.1`), the `URLResourceValues.contentModificationDate` getter in the widget (declared `C617.1`), none in the Live Activity or the Watch app. A source grep on `a397d62` agrees |
| `get-task-allow` absent, signed archive | BLOCKED | `check-ios-widget-bundle.py --distribution` checks it, but no signed archive exists: no Apple Distribution certificate in the keychain and no App Store Connect record                                                                                                                                       |
| Keychain and file protection on device  | BLOCKED | Needs the device plan on the iPhone Air (not yet executed)                                                                                                                                                                                                                                                   |

## Dependencies

- npm: every dependency pinned exactly; `npm audit` and `npm audit --omit=dev`
  reported 0 vulnerabilities on the base (OPUS-01, 30 November). This branch adds no
  dependency. Not re-run on `a397d62`; CI runs OSV, Semgrep and `npm audit` on push.
- Swift: no external packages (`ios/Package.swift`); the only system library is
  SQLite.

## Re-review status

| Branch        | Round-1 verdict   | Latest verdict                                                                                              |
| ------------- | ----------------- | ----------------------------------------------------------------------------------------------------------- |
| server        | Request changes   | Approve with nits (round 2)                                                                                 |
| native-engine | Approve with nits | Round-2 fixes verified                                                                                      |
| native-app    | Request changes   | Round 2: request changes (RN2-01 to RN2-03, medium); round-3 fix in progress on `release-fix/native-app-r3` |
| auth          | Approve with nits | Rounds 2 to 4: approve with nits (RA2-01 to RA2-08, low and nits)                                           |
| legal         | Request changes   | Round 2: approve with nits (RL2-01 to RL2-07, low and nits)                                                 |
| sync          | Approve with nits | Round 2: approve with nits (RS2-01 to RS2-04, low and info)                                                 |

## Reproduce

```sh
npm run lint && npm run format:check && npm run typecheck
npm run test:unit
npm run test:worker
# Needs a disposable PostgreSQL 18 whose role may create and drop schemas.
TEST_DATABASE_URL=postgres://… npm run test:server
swift test --package-path ios
npm run test:accounts && npm run test:accounts:production
```

On `a397d62`: `test:unit` 185/185, `test:worker` 47/47, `test:server` 121/121,
`swift test` 223/223. `test:accounts` and `test:accounts:production`: PENDING-ORCH.
