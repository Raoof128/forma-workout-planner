# Deployment and rollback: back end for FORMA 1.0.0 (2)

Release plan and record for the production API and Worker changes that FORMA
1.0.0 (2) relies on, and the rollback for each layer and for the app. Written on
1 December 2026 against branch `release/app-store-hardening-2026-11-30` (base
`origin/main` `7663873`) and updated on 2 December 2026. **The production API and
Worker were released on 1 December 2026, with the owner's authorisation**, from
`ea417f8` (build 1.0.0 (2)); see [Production release, 1 December 2026](#production-release-1-december-2026).
The plan below is kept for the next release (RA-07, and build 1.0.0 (3) if it
needs back-end changes). Every production step needs an explicit owner yes, given
for that step.

Related records: [submission checklist](SUBMISSION_CHECKLIST.md),
[signing and release](SIGNING_AND_RELEASE.md), the general
[deployment guide](../../deployment.md), [account operations](../../accounts/operations.md),
the previous [1.0 back-end release](../app-store-1.0-2026-11-13/README.md) and the
[release ledger](AGENT_EXECUTION_LEDGER.md).

## Status

| Step                                                   | State   | Reason                                                                                                                                                                                                                                      |
| ------------------------------------------------------ | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Migrations are additive and non-destructive            | PASS    | No migration file changed; the production migration ran as a no-op. See [Data compatibility](#data-compatibility) |
| Full test gauntlet on the release commit               | PASS    | `final3` on `78fe747` (web-identical to `ea417f8` apart from the legal dates): every non-browser step rc 0; `test:browser` 558/561, with the 3 webkit load stalls passing on a serial re-run; `test:browser:production` 175/175 on `ea417f8`; `test:accounts` 235/235; `test:accounts:production` 234/235, with the 1 failure passing on re-run ([test matrix](TEST_MATRIX.md)) |
| Fresh-agent re-review of the round-2 fixes             | PASS    | Native-app round 8 approve; auth rounds 2 to 5, legal rounds 2 and 3 and sync round 2 approve with nits ([ledger](AGENT_EXECUTION_LEDGER.md)) |
| Owner decision on Policy 1.5 notice and effective date | PASS    | Policy 1.5 and Terms 1.1 take effect on 1 December 2026 (`ea417f8`); the live bundle carries that date |
| API release to production                              | PASS    | 1 December 2026, `forma-api:app-store-20261201-ea417f8` |
| Worker release to production                           | PASS    | 1 December 2026, version `37768273-900a-4f69-9509-b1cb9033f063` |
| Removal of the legacy deletion route (RA-07)           | NOT RUN | Now due (the new API has been live for more than an hour); still open. Code change and a second API release |
| App release                                            | NOT RUN | Build 1.0.0 (2) is uploaded, not submitted; build 1.0.0 (3) will replace it. See [signing and release](SIGNING_AND_RELEASE.md) |

## What reaches production

**API image** (`server/`, built from `ops/Dockerfile`):

- Coach tokens never receive Apple Watch summaries, and coach writes cannot add,
  change, move or re-time them (`watch_session_changed`).
- Sync flags `GET /api/workspace?view=revision` and `PUT /api/workspace?ack=minimal`;
  requests without them behave as before.
- `/readyz` fails when the runtime role lacks any DML grant on the ten runtime tables.
- Hourly housekeeping enforces the Privacy Policy's retention periods (first pass
  about 60 seconds after start).
- Deletion email: carries a code and a link to the website's `#delete-account`
  page instead of the API callback; native deletion with the pasted token.
- Migration runner and coach-token transactions discard a connection whose
  `ROLLBACK` fails.

**Worker** (`dist/` plus `worker/index.ts`, which is unchanged apart from tests):

- Privacy Policy 1.5 and Terms 1.1; legal and `#support` pages that render even
  when the session check fails; `#delete-account` and `#account-deleted` pages;
  the coach-token confirmation dialog; 61 guide source credits and 20 guide
  descriptions edited; the deletion page no longer says nothing was deleted after
  an unknown outcome (R4-01, `8ac88d5`), and the deletion page drops its held
  token when the address leaves it, on every engine (auth round 5, `8a3183e`);
  Policy 1.5 and Terms 1.1 effective 1 December 2026 (`ea417f8`).

## Data compatibility

Verified on 1 December 2026 from the repository, not on the hosts.

| Check                                  | Result                                                                                                                                                                                                                                                                                                                                                                                      |
| -------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| New or edited migration files          | None. `git diff --stat origin/main -- server/migrations` is empty; the set is still `0001` to `0006`, all applied in production per earlier records                                                                                                                                                                                                                                         |
| `server/migrate.ts`                    | Error handling only: a failed `ROLLBACK` or unlock destroys the client instead of reusing it. No SQL changed                                                                                                                                                                                                                                                                                |
| `server/schema.ts`                     | Adds the `WorkspaceRevision` TypeScript type only. Validation is unchanged                                                                                                                                                                                                                                                                                                                  |
| `src/storage.js` (shared with the API) | Unchanged, so the workspace format and accepted fields are the same in both directions                                                                                                                                                                                                                                                                                                      |
| Catalogue IDs                          | 1,645 IDs on both `origin/main` and the branch, none added or removed; only `description` (20) and `source` (61) fields changed                                                                                                                                                                                                                                                             |
| `ops/grant-runtime-access.sql`         | Unchanged; no new table needs a grant                                                                                                                                                                                                                                                                                                                                                       |
| Rows deleted by the release            | Housekeeping removes only rows the Privacy Policy already says are gone: sessions expired over a day or older than 30 days, expired verification rows, coach-token records 30 days past expiry or revocation, and security counters older than two days that lock nothing (`server/throttle.ts`). This is intended retention, not a migration, and pruned rows come back only from a backup |

Consequence: migrations run as a no-op, and rolling the API back to the
13 November image is data-safe. The 13 November image already accepts timed
holds and Watch summaries, so the "never roll back past timed holds" rule in
`CLAUDE.md` does not bite.

## Release order

The app talks only to the production API, so the order is **API, then Worker, then
app**. The new app also works against the current API (it accepts full answers
when the flags are ignored, per the sync review), so the order is driven by the
health-data boundary and the legal text, not by the protocol:

- Policy 1.5, the in-app notice and the coach confirmation all say Apple Watch
  measurements are never shared through coach tokens. That is true only once the
  new API is live.
- The new API's deletion email links to `#delete-account`, which only the new
  Worker serves. The 13 November web app falls back to its overview page for an
  unknown hash, so the gap between the API and Worker releases must be minutes,
  not days.
- The Worker publishes Policy 1.5, which needs its effective date and the member
  notice settled first. Hence that decision comes before the API release, not
  after it.

### Staging

Staging was retired on 18 November 2026 (recorded in `AGENT.md`); this is the
owner's decision. `CLAUDE.md` still says "staging before production"; that line is
out of date and is the owner's to correct. Production is therefore the first
environment for this release, and the pre-release backup and the previous image are
the safety net.

### Privacy Policy 1.5 effective date

Done for this release: `ea417f8` sets Policy 1.5 and Terms 1.1 to take effect on
1 December 2026, the date of the production release, in all three places below,
and build 1.0.0 (2) was archived from that commit. The policy promises account
holders notice of significant changes before they take effect, and the Terms
promise 14 days' notice of changes that materially affect members; whether the
notice given meets those promises is a counsel item. Keep these rules for any
later change:

The date is in three places, and all must agree:

- `src/legal/content.js`: the policy's `effective` and the shared `EFFECTIVE`
  constant used by the Terms.
- `scripts/build-ios-resources.mjs`: the native notice's own `effective`.
- `ios/FORMA/Resources/legal.json`, regenerated by
  `node scripts/build-ios-resources.mjs`. The app bundles the policy and Terms
  text, so set the date **before the final archive**, or the shipped binary
  disagrees with the repository.

Recommended sequence (owner and counsel decide; no legal conclusion is drawn
here): send the notice to account holders; choose the release day so the notice
period has passed; commit that date in all three places; archive the app from that
commit; release the API and Worker on that day; release the app after it.

### Steps

| #   | Step                                                                                              | Who                          | Command or check                                                                                                                                                                                           |
| --- | ------------------------------------------------------------------------------------------------- | ---------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 0   | Preconditions: gauntlet green on the release commit, re-reviews done, merged as the owner decides | Owner, agent                 | Ledger; `git rev-parse HEAD` recorded                                                                                                                                                                      |
| 1   | Notice to account holders about Policy 1.5                                                        | Owner                        | Email or in-app; record the date sent (no addresses in the repo)                                                                                                                                           |
| 2   | Set the effective date in all three places; regenerate iOS resources                              | Agent                        | `node scripts/build-ios-resources.mjs`, then `--check`; commit                                                                                                                                             |
| 3   | Record the live state                                                                             | Owner                        | On the host: `grep '^IMAGE_TAG=' /opt/forma-production/.env`. Worker: `npx wrangler deployments list` (record the current version ID)                                                                      |
| 4   | Build the API image off-host for `linux/amd64`, unique tag, SHA-256                               | Agent                        | Tag form `app-store-2026MMDD-<sha7>`; keep the previous image on the host                                                                                                                                  |
| 5   | Verified, encrypted, signed off-host backup                                                       | Owner                        | `cd /opt/forma-production && python3 operations/account-operations.py operations/config.json backup`                                                                                                       |
| 6   | Migrations (expected no-op)                                                                       | Owner                        | `IMAGE_TAG=<tag> docker compose -p forma-production --env-file ../.env -f compose.yaml -f compose.production-host.yaml --profile migrate run --rm migrate < /dev/null`                                     |
| 7   | Switch the API image; wait for Docker health (`/healthz`); switch back if unhealthy               | Owner                        | As in `docs/qa/holds-timer/api-release.sh` step 4. Always pass `-p forma-production`                                                                                                                       |
| 8   | Readiness probe (the Compose health check does not call `/readyz`)                                | Owner                        | See [Probes](#verification-probes)                                                                                                                                                                         |
| 9   | First housekeeping pass (about 60 s after start) succeeded                                        | Owner                        | `docker logs --since 5m forma-production-api-1 2>&1 \| grep -c 'housekeeping failed'` returns 0                                                                                                            |
| 10  | Second backup; row counts; unrelated containers unchanged; API error lines                        | Owner                        | As in `api-release.sh` step 5, with a counts file written for this release. Session, verification, coach-token and throttle counts may fall (step 9); member, workspace and account counts must not change |
| 11  | Anonymous HTTPS probes                                                                            | Owner or agent with approval | [Probes](#verification-probes)                                                                                                                                                                             |
| 12  | Signed-in probes with the review account (synthetic data)                                         | Owner                        | [Probes](#verification-probes)                                                                                                                                                                             |
| 13  | Worker release, straight after 11 and 12 pass                                                     | Owner                        | `npm run worker:deploy:production`; then `npx wrangler deployments list` to confirm the new version is live                                                                                                |
| 14  | Web probes                                                                                        | Owner or agent with approval | [Probes](#verification-probes)                                                                                                                                                                             |
| 15  | Record the release in a dated `docs/qa/` folder                                                   | Agent                        | Image tag, checksums, backup names, Worker version IDs, probe results; no secrets, addresses or member data                                                                                                |
| 16  | At least one hour later: RA-07                                                                    | Agent, then owner            | See [Legacy deletion route](#legacy-deletion-route-ra-07)                                                                                                                                                  |
| 17  | Only now: upload, submit for review, and release the app manually after approval                  | Owner                        | [Signing and release](SIGNING_AND_RELEASE.md); App Store Connect "Manually release this version"                                                                                                           |

Keep the production API and Worker stable for the whole review: no other release
while FORMA is in review unless it fixes an outage.

## Production release, 1 December 2026

Run by the orchestrator with the owner's authorisation, using
`docs/qa/holds-timer/api-release.sh`. Evidence (`api/release.log`,
`api/worker-deploy.log`, `api/probes.txt`) is kept outside the repository.

| Item                     | Result                                                                                                                                    |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------- |
| Source                   | `ea417f8` (build 1.0.0 (2))                                                                                                               |
| API image                | `forma-api:app-store-20261201-ea417f8`, `linux/amd64`; archive SHA-256 `2f946b67…9058`, verified on the host                              |
| Backup before            | Encrypted, signed, off-host, `forma-production-20261201T064432Z` (06:44:32Z)                                                              |
| Migration                | No-op                                                                                                                                     |
| Previous image           | `app-store-20261113-191b4a7`, kept on the host for rollback                                                                               |
| API after the switch     | Healthy; `/readyz` 200 `{"status":"ready"}`; `/healthz` 200; housekeeping 0 failures; 0 API error lines                                   |
| Backup after             | Encrypted, signed, off-host, `forma-production-20261201T064452Z`                                                                          |
| Row counts               | Unchanged                                                                                                                                 |
| Other containers         | Unchanged                                                                                                                                 |
| Worker                   | Version `37768273-900a-4f69-9509-b1cb9033f063`                                                                                            |
| Public probes            | Site 200; `/api/health` 200; anonymous `/api/workspace` and `?view=revision` 401; unknown `/api/` route 404 JSON; get-session `null`; the app-site-association file names `3L5A4R7JNY.dev.raoufabedini.forma` |
| Live bundle              | `index-CgmE657s.js`, identical to the local build; it carries the 1 December 2026 effective date and the Policy 1.5 text               |
| Coach boundary           | In effect in production: coach tokens no longer receive Apple Watch summaries                                                            |

Not run in this release: the signed-in probes with a review account (no review
account exists yet), the in-app sync and deletion probes, and the full-access coach
token probe. RA-07 is now due and still open.

## Verification probes

| Probe                                                                  | Expected                                                                                                                          |
| ---------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------- |
| In the API container: `/healthz`                                       | 200 `{"status":"ok"}`                                                                                                             |
| In the API container: `/readyz`                                        | 200 `{"status":"ready"}`; 503 means a runtime grant is missing: roll back, then run `ops/grant-runtime-access.sh` before retrying |
| `GET https://forma.raoufabedini.dev/api/health`                        | 200                                                                                                                               |
| `GET /api/workspace` and `GET /api/workspace?view=revision`, anonymous | 401 for both (flags are read only after the session check)                                                                        |
| `GET` of an unknown `/api/` path                                       | 404 JSON, not the web page                                                                                                        |
| `GET /api/auth/get-session`, anonymous                                 | `null`                                                                                                                            |
| `/.well-known/apple-app-site-association`                              | JSON naming `3L5A4R7JNY.dev.raoufabedini.forma`                                                                                   |
| Signed in: `GET /api/workspace?view=revision`                          | Exactly `revision` and `updatedAt`                                                                                                |
| Signed in: `GET /api/workspace?view=other`                             | 400 `invalid_request`                                                                                                             |
| Signed in on the iPhone (Release build): edit, Sync now                | Change appears on the website; no error                                                                                           |
| A full-access coach token on the review account                        | Its workspace read carries no Watch summary; revoke the token afterwards                                                          |
| Deletion with a disposable account in the app                          | Code from the email, pasted in Finish deletion from email, deletes the account; sign-in then fails                                |
| Website `#privacy` and `#terms`                                        | Policy 1.5 and Terms 1.1 with the chosen effective date                                                                           |
| Website `#support`                                                     | Support page with contact and the deletion route                                                                                  |
| Website `#delete-account?token=x`, signed out                          | "Sign in to finish deleting your account", not a JSON error                                                                       |
| Page and asset hashes                                                  | Match the local account-mode build                                                                                                |

Container probe, without adding tools to the read-only image:

```sh
docker exec forma-production-api-1 node -e \
  "fetch('http://127.0.0.1:3000/readyz').then(async r => { console.log(r.status, await r.text()); if (!r.ok) process.exit(1) })"
```

## Legacy deletion route (RA-07)

`GET /api/auth/delete-user/callback` stays in `AUTH_ROUTES` (`server/app.ts`) so
that deletion emails sent by the old API shortly before the release still work. It
deletes on a GET with only the session and no confirmation step. Deletion tokens
expire after one hour (`deleteTokenExpiresIn` in `server/auth.ts`), so once the new
API has been live for an hour no outstanding email can use it. Then:

1. Remove the route from `AUTH_ROUTES`, and update red-team case RT-16 and
   `tests/accounts-lifecycle.spec.js` in the same change (the review's request).
2. Run `test:server` and the account suites; independent review.
3. Release that API through the same steps, with owner approval.

Until then the route is a known, accepted exposure for one hour, not a blocker.

## Rollback

### API

Set `IMAGE_TAG` back to the previous tag in `/opt/forma-production/.env` and
recreate only `api` (`up -d --no-deps api`, with `-p forma-production`). The
previous image, `app-store-20261113-191b4a7`, is kept on the host. The data are compatible (no migration, `src/storage.js`
unchanged). What a rollback undoes:

- Coach tokens can again read Apple Watch summaries. Policy 1.5, the in-app notice
  and the coach confirmation would then be untrue, so roll the Worker back too,
  hold the app release (or, if the app is already live, fix forward within the
  day), and tell the owner.
- Deletion emails revert to the API callback link; emails sent by the new API
  (website link) still work only while the new Worker is live.
- Sync flags are ignored; the 1.0.0 (2) app falls back to full answers.
- Rows already removed by housekeeping are not restored; they were past their
  stated retention.

Prefer fixing forward once members have used the new deletion email or the app is
live.

### Worker

Roll back to the previous version in the deployment history
(`npx wrangler deployments list`, then `npx wrangler rollback <previous version id>`),
or use the Cloudflare dashboard. The current version is
`37768273-900a-4f69-9509-b1cb9033f063`. Re-check `/api/health`, `#privacy` and the asset hashes. A
Worker rollback while the new API runs breaks the website deletion link in new
emails (the old app has no `#delete-account` page); the iPhone path is unaffected.

### Database

Never restore over the live database. A restore goes only into a new
`forma_restore_*` database after the backup signature is verified
([infrastructure runbook](../../accounts-infrastructure.md#encrypted-backup-and-isolated-restore)).
This release changes no schema, so no database rollback is expected.

### App

There is no earlier App Store version of FORMA to fall back to.

- **Before release:** choose "Manually release this version". If a problem
  appears in review or after approval, do not release; remove the build from
  review if needed and upload build 3 or later.
- **After release:** remove FORMA from sale in Pricing and Availability if it must
  stop spreading, and ship a fixed 1.0.1 with a new build number (an expedited
  review request is possible). Installed copies keep working offline in guest
  mode; signed-in copies depend on the API staying compatible, which this release
  does.
- **TestFlight:** expire the affected build.

## Not done

- RA-07 (remove the legacy GET deletion route): due, not done.
- Signed-in production probes: no review account exists yet.
- No restore drill, mail delivery test or alert test.
- The app is uploaded but not submitted, so the App rollback steps above have not
  been needed.
