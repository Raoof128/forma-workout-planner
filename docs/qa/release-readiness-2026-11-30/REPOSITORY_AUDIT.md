# Repository audit

This document records the repository baseline for the App Store release gauntlet:
the branch and base, the toolchain, every native target and package, the
dependency and CI position, the release configuration checked against the checkout,
the change footprint of this branch, baseline and final check results, and the
repository-level findings with their status. It was written on 1 December 2026 and
describes the tree at `a397d62` on branch `release/app-store-hardening-2026-11-30`,
cut from `origin/main` at `7663873` (the merge of PR #51). Nothing on the branch is
pushed, merged or deployed.

Audit reports are cited by ID (OPUS-01 is the repository and dependency audit,
OPUS-21 release engineering, OPUS-20 QA); they are summarised in the
[agent execution ledger](AGENT_EXECUTION_LEDGER.md) and are not committed.

## Baseline

| Item                      | Value                                                                                                              |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| Base                      | `origin/main` at `7663873`                                                                                         |
| Branch                    | `release/app-store-hardening-2026-11-30`, in its own worktree                                                      |
| Owner's work              | The `deps/latest-2026-11-14` checkout with 14 uncommitted files was left untouched                                 |
| Working tree at `a397d62` | Clean (`git status --short` empty)                                                                                 |
| Toolchain                 | Xcode 27.2 (27B52), `iphoneos27.2` and `watchos27.2` SDKs, Swift 6.4.2, XcodeGen 2.49.0, Node 24.21.0, npm 11.19.0 |
| Devices                   | iPhone Air connected; Apple Watch Ultra 3 unavailable                                                              |
| Simulators                | None installed; the owner's rule is device builds only                                                             |
| Database for tests        | Disposable PostgreSQL 18.7 from Homebrew (Docker was not running)                                                  |

## Native targets

Read from `ios/project.yml` on `a397d62`:

| Target                 | Type and platform            | Bundle ID                                | Device family | Notes                                                                           |
| ---------------------- | ---------------------------- | ---------------------------------------- | ------------- | ------------------------------------------------------------------------------- |
| `FORMA`                | Application, iOS 17.0        | `dev.raoufabedini.forma`                 | iPhone        | Links `FORMACore` and `FORMASurfaces`; embeds the Watch app and both extensions |
| `FORMAWidgets`         | WidgetKit extension, iOS     | `dev.raoufabedini.forma.widgets`         | iPhone        | App Group; Complete data protection                                             |
| `FORMAWorkoutActivity` | Live Activity extension, iOS | `dev.raoufabedini.forma.workoutactivity` | iPhone        | No entitlements by design                                                       |
| `FORMAWatch`           | Application, watchOS 10.0    | `dev.raoufabedini.forma.watchkitapp`     | Watch         | Sources `FORMAWatch/` and `Shared/` only; HealthKit; `workout-processing`       |
| `FORMAAppTests`        | Unit tests hosted in `FORMA` | `dev.raoufabedini.forma.apptests`        | iPhone        | 21 files; running on the iPhone Air: PENDING-ORCH                               |
| `FORMAUITests`         | UI tests                     | `dev.raoufabedini.forma.uitests`         | iPhone        | 9 files; running on the iPhone Air: PENDING-ORCH                                |

Swift package `ios/Package.swift`: products `FORMACore`, `FORMASurfaces` and the
executable `FORMAContractProbe`; a `CSQLite` system library; tests
`FORMACoreTests` and `FORMASurfacesTests`. There are no external Swift packages, so
there is no Swift supply chain to pin.

## Release configuration against the brief

The brief listed these as discovery references. Checked against the checkout:

| Setting                   | Brief                    | Checkout on `a397d62`                                    | Result                                                                     |
| ------------------------- | ------------------------ | -------------------------------------------------------- | -------------------------------------------------------------------------- |
| Version                   | 1.0.0                    | `MARKETING_VERSION: "1.0.0"`                             | Matches                                                                    |
| Build                     | 1                        | `CURRENT_PROJECT_VERSION: 2`                             | Changed by owner decision (`2739530`): build 1 was exported on 13 November |
| Bundle identifier         | `dev.raoufabedini.forma` | Same                                                     | Matches                                                                    |
| iOS deployment target     | 17.0                     | `"17.0"`                                                 | Matches                                                                    |
| watchOS deployment target | 10.0                     | `"10.0"`                                                 | Matches                                                                    |
| Swift language mode       | Swift 6                  | `SWIFT_VERSION: "6.0"`                                   | Matches                                                                    |
| Strict concurrency        | Complete                 | `SWIFT_STRICT_CONCURRENCY: complete`                     | Matches                                                                    |
| Project generation        | XcodeGen                 | `minimumXcodeGenVersion: 2.44.1`                         | Matches                                                                    |
| Coverage in Release       | (not stated)             | `ENABLE_CODE_COVERAGE: NO`, `CLANG_COVERAGE_MAPPING: NO` | Off                                                                        |

The 13 November signed archive is historical evidence only; it does not prove
build 2.

## Dependencies and CI

- **npm:** 9 runtime and 16 development dependencies, all pinned exactly, lockfile
  v3, every package from the npm registry. One narrow `overrides` entry (Miniflare to
  Undici). `npm audit` and `npm audit --omit=dev` reported 0 vulnerabilities on the
  base (OPUS-01, 30 November). This branch adds no dependency.
- **CI:** `ci.yml` runs on every push and pull request: gitleaks, OSV, Semgrep and a
  CycloneDX SBOM from digest-pinned images, then the full Verify chain including four
  Playwright suites. `ios.yml` runs only on pull requests touching `ios/**` and on
  manual dispatch, with Xcode 26.3 and a Debug simulator build.

## Change footprint

`git diff --shortstat 7663873..a397d62`: 148 files changed, 12,542 insertions and
1,407 deletions, in 45 non-merge commits and 16 merges (six fix branches and their
review rounds). The areas: `server/` and its tests, `worker/tests/`, `src/` (legal,
public pages, account UI, catalogue), `ios/` (app, Watch, shared, core packages and
tests), `scripts/`, `unit/`, `tests/`, `docs/`, and 23 agent definitions under
`.claude/agents/`.

## Results

| Check                                                           | Baseline on `7663873`        | Final tree `a397d62`     |
| --------------------------------------------------------------- | ---------------------------- | ------------------------ |
| `npm ci`, `lint`, `format:check`, `typecheck`, `docs:check`     | Pass                         | Pass                     |
| `build`, `build:server`                                         | Pass                         | Pass                     |
| `test:unit`                                                     | 165/165                      | 185/185                  |
| `test:worker`                                                   | 44/44                        | 47/47                    |
| `test:operations`                                               | Pass (14 Python, Node tests) | Pass (14 Python, 9 Node) |
| `test:server` (disposable PostgreSQL 18.7)                      | 104/104                      | 121/121                  |
| `build-ios-resources.mjs --check`, `build-ios-media.py --check` | Pass                         | Pass                     |
| `swift test --package-path ios`                                 | 196                          | 223/223                  |
| Contract probe and `check-ios-contracts.mjs`                    | Pass                         | Pass (1,711 cases)       |
| `git diff --check`                                              | Pass                         | Pass                     |
| `test:browser`                                                  | 561/561                      | PENDING-ORCH             |
| `test:browser:production`                                       | 175/175                      | PENDING-ORCH             |
| `test:accounts`                                                 | NOT RUN                      | PENDING-ORCH             |
| `test:accounts:production`                                      | NOT RUN                      | PENDING-ORCH             |
| `FORMAAppTests`, `FORMAUITests` (physical iPhone Air)           | NOT RUN                      | PENDING-ORCH             |

The account suites from the integrated run before the review rounds are void: the
Mac slept overnight mid-test and that run was stopped on 1 December at 07:11. The
final run uses `caffeinate`.

## Findings

| ID             | Severity | Finding                                                                                                                                                         | Status                                                                                                                                          |
| -------------- | -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- |
| A01            | High     | CI on `main` at `7663873` is red: `tests/routine-preview.spec.js:271` (reduced-motion preview) failed on Chromium and Firefox; intermittent                     | Open. Passed locally in the baseline run; the final-tree result is PENDING-ORCH. One green CI run is needed before the release commit is tagged |
| A02            | Medium   | `ios.yml` never runs on a push to `main`                                                                                                                        | Open (CI change)                                                                                                                                |
| A03            | Medium   | CI builds only Debug for the simulator with Xcode 26.3; no Release, device or archive build, and the shipping toolchain (Xcode 27.2) is not in CI               | Open. Local unsigned Release device builds were made on 30 November and, from `a397d62`, on 1 December for symbol checks                        |
| A04            | Medium   | iOS 17 has never been exercised, in CI or locally                                                                                                               | Open: test on an iOS 17 or 18 device, or raise the deployment target (owner)                                                                    |
| A05            | Medium   | Flaky UI tests (`WidgetGalleryTests.swift:52` and two others) fail even on docs-only pull requests                                                              | Open                                                                                                                                            |
| A06            | Medium   | Docs and tooling still describe a live staging environment, retired on 18 November 2026                                                                         | Open (owner: commit the retirement record from the owner's checkout)                                                                            |
| A07            | Low      | `CLAUDE.md` says the native app is "Not an App Store release"                                                                                                   | Fixed on this branch (1 December 2026)                                                                                                          |
| A08            | Low      | Native setup docs require a simulator and name Xcode 26.1+, while release work uses Xcode 27.2 on devices                                                       | Open                                                                                                                                            |
| A09            | Low      | `ios/docs/app-review-matrix.md` contradicted the 13 November archive facts                                                                                      | Closed: the file is marked historical and points to [APPLE_COMPLIANCE_MATRIX.md](APPLE_COMPLIANCE_MATRIX.md)                                    |
| A10            | Low      | The `CLAUDE.md` repository map omits `FORMAWorkoutActivity/`, the test targets and `Fixtures/`, and over-states which `ios/FORMA/Resources` files are generated | Open                                                                                                                                            |
| A11            | Low      | `drizzle-orm` is a runtime dependency no source file imports                                                                                                    | Open (after release; needs an API image rebuild)                                                                                                |
| A12            | Low      | The Undici override is keyed to an exact Miniflare version and becomes a silent no-op when Wrangler is bumped                                                   | Open (dev-only)                                                                                                                                 |
| A13            | Low      | `SECURITY.md` and `CONTRIBUTING.md` do not mention the native apps                                                                                              | Open                                                                                                                                            |
| A14            | Low      | `WKCompanionAppBundleIdentifier` is a literal                                                                                                                   | Accepted for 1.0; the bundle checker now verifies it (`2739530`)                                                                                |
| R21-04         | Low      | The bundle checker missed the Watch app, the companion ID, privacy manifests, version parity and `get-task-allow`, and relied on `assert`                       | Fixed `2739530`, `9cdc91d`                                                                                                                      |
| R21-05         | Low      | Build 1 already used by the 13 November export                                                                                                                  | Fixed `2739530` (build 2)                                                                                                                       |
| R21-07         | Low      | Extension `Info.plist` files lacked `CFBundleInfoDictionaryVersion` and `CFBundleDevelopmentRegion`                                                             | Fixed `2739530`                                                                                                                                 |
| OPUS-20 F3, F7 | High     | `ios.yml` never on push; no watchOS tests; HealthKit denial untested                                                                                            | Open. Watch behaviour depends on the device plan (BLOCKED)                                                                                      |
| A15 to A18     | Info     | Duplicate CI on branch pushes; Dependabot and `docker run` digests; no Swift static analysis; Node 24 tests against a Node 26 image                             | Recorded                                                                                                                                        |

### Open pull requests (as found on 30 November)

| PR  | Content                                                        | Recommendation (OPUS-01)                                                                                  |
| --- | -------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| #52 | Node 26.13.1 base image                                        | Not needed for the app; an API image change means an API release while App Review depends on the back end |
| #53 | better-auth, lucide-react and motion updates                   | Superseded by the owner's dependency branch; do not land separately                                       |
| #55 | Replaces machine-specific local paths in three audit documents | Land before release (public-repository hygiene, docs only)                                                |
| #56 | Draggable tab-bar selection                                    | Owner decision; if wanted in 1.0 it must land before the final archive and be re-verified on device       |
| #57 | Development dependency group                                   | Do not land before release (red CI, stale override)                                                       |

## Documentation drift found while writing these documents

Fixed on this branch on 1 December 2026 by the orchestrator:

- `ios/docs/app-store-submission.md`, "Debug hooks" row: no longer says the
  `--ui-testing` argument silences rest notifications and Live Activities "in any
  build"; since `b35748e` that silencing is Debug-only.
- `docs/accounts/api.md`: the full-scope `GET /api/coach/workspace/data` row now says
  Apple Watch summaries are removed (since `4f4f67c`).
- `docs/security/penetration-test-report.md`: R-08 now records the permanent lock
  after 100 consecutive failures (OPUS-13 A13-02), and R-19 the 1-hour deletion link
  (A13-08).
- `CLAUDE.md`: no longer says the native app is "Not an App Store release" (A07).

## Release-blocker inventory

| Blocker                                                                                                                        | State        | Where tracked                                            |
| ------------------------------------------------------------------------------------------------------------------------------ | ------------ | -------------------------------------------------------- |
| Signed Release archive, export and Apple validation                                                                            | BLOCKED      | [APPLE_COMPLIANCE_MATRIX.md](APPLE_COMPLIANCE_MATRIX.md) |
| App Store Connect record, App Privacy answers, age rating, medical device, EU trader                                           | BLOCKED      | [APPLE_COMPLIANCE_MATRIX.md](APPLE_COMPLIANCE_MATRIX.md) |
| Physical Watch and iPhone device plan                                                                                          | BLOCKED      | [HEALTHKIT_COMPLIANCE.md](HEALTHKIT_COMPLIANCE.md)       |
| Hosted `FORMAAppTests` and `FORMAUITests`                                                                                      | PENDING-ORCH | This document                                            |
| Browser and account suites on `a397d62`                                                                                        | PENDING-ORCH | This document                                            |
| Native-app round-2 re-review: request changes (RN2-01 to RN2-03); round 3 in progress. Sync, auth and legal approved with nits | FAIL         | [SECURITY_AUDIT.md](SECURITY_AUDIT.md#re-review-status)  |
| CC BY-SA guides in the App Store build                                                                                         | BLOCKED      | [CONTENT_LICENSING_AUDIT.md](CONTENT_LICENSING_AUDIT.md) |
| Counsel: age assurance, OAIC Children's Online Privacy Code (10 December 2026), policy wording                                 | BLOCKED      | [PRIVACY_DATA_INVENTORY.md](PRIVACY_DATA_INVENTORY.md)   |
| Production API release before the Worker; Policy 1.5 notice and effective date                                                 | NOT RUN      | [HEALTH_DATA_FLOW.md](HEALTH_DATA_FLOW.md#open-items)    |
| Green CI on the release commit                                                                                                 | NOT RUN      | Finding A01                                              |

## Reproduce

From the repository root:

```sh
git rev-parse --short HEAD && git status --short
npm ci
npm run lint && npm run format:check && npm run typecheck && npm run docs:check
npm run build && npm run build:server
npm run test:unit && npm run test:worker && npm run test:operations
node scripts/build-ios-resources.mjs --check
python3 scripts/build-ios-media.py --check
swift test --package-path ios
swift run --package-path ios FORMAContractProbe . /tmp/forma-native-contracts.json
node scripts/check-ios-contracts.mjs /tmp/forma-native-contracts.json
# Disposable PostgreSQL 18 only; never a real environment.
TEST_DATABASE_URL=postgres://… npm run test:server
git diff --check
npm run test:browser && npm run test:browser:production
TEST_DATABASE_URL=postgres://… npm run test:accounts
TEST_DATABASE_URL=postgres://… npm run test:accounts:production
```
