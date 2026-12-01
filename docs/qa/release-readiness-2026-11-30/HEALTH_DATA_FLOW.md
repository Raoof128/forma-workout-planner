# Health data flow

This document traces the health data FORMA handles, from the Apple Watch sensor to
deletion: what is collected, where each copy lives, who can read it, how long it is
kept and which control or test stands behind each step. It was written on
1 December 2026 and describes the tree at `a397d62` on branch
`release/app-store-hardening-2026-11-30` (base `origin/main` at `7663873`). Nothing
on this branch is deployed: the production API still runs the 13 November 2026 image,
so the coach-token boundary described below is true of this tree, not yet of
production. The HealthKit rule-by-rule review is in
[HEALTHKIT_COMPLIANCE.md](HEALTHKIT_COMPLIANCE.md).

Audit reports are cited by ID (for example OPUS-06, IMPL-server, REVIEW-server).
They were written in the session workspace and are not committed; the
[agent execution ledger](AGENT_EXECUTION_LEDGER.md) records each agent and verdict.

## What counts as health data here

| Data                           | Source                            | Kept by FORMA?                                                                                   |
| ------------------------------ | --------------------------------- | ------------------------------------------------------------------------------------------------ |
| Live heart rate                | Watch `HKLiveWorkoutBuilder`      | In memory only, on the Watch and the iPhone screen while recording                               |
| Workout summary (`watch`)      | Watch builder statistics          | Yes: elapsed seconds, average and highest heart rate, active energy (kcal), whole numbers        |
| Individual heart-rate samples  | HealthKit                         | No. They stay in Apple Health                                                                    |
| Workouts saved to Apple Health | Watch, after the member allows it | No copy in FORMA beyond the summary. FORMA never queries Health                                  |
| Workout records and notes      | The member                        | Yes. The Privacy Policy treats them as possibly health-related (sensitive) information           |
| Basal energy, other types      | n/a                               | Not requested. Basal energy was removed earlier; the unused workout read type was removed (H-07) |

HealthKit types, verified in `ios/Shared/WatchWorkout.swift`:

- Share (write): workouts, active energy, heart rate. Only the Watch writes, through
  its live workout builder.
- Read: heart rate and active energy. There is no `HKSampleQuery`,
  `HKStatisticsQuery`, `HKAnchoredObjectQuery` or `HKObserverQuery` anywhere in the
  native sources (OPUS-06 grep).

## Flow

```text
Apple Watch (HealthKit live builder)
  │  samples ──────────────────────────────▶ Apple Health (when allowed)
  │  metrics snapshot (JSON, mirrored session)
  ▼
iPhone FORMA (memory) ── summary at Finish, final snapshot replaces it
  ▼
SQLite workspace on the iPhone: history[].watch
  (Complete file protection, excluded from device backup)
  ├─▶ Export file (member chooses the destination)
  └─▶ Signed in only: PUT /api/workspace over HTTPS
        ▼
      Worker (/api gateway) ─▶ Access + Tunnel ─▶ Fastify API
        ▼
      PostgreSQL member_workspace.data (JSONB), Sydney
        ├─▶ Website (Insights) for the same member
        ├─▶ Coach tokens: summaries removed from every read; writes cannot add,
        │   change or move them
        └─▶ Daily encrypted backups (34-day lifecycle, deleted within 35 days)
```

## Stage by stage

| #   | Stage                   | What happens                                                                                                                                                                                                                                                                                                                                                                      | Control and evidence                                                                                                                                                                                           |
| --- | ----------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Permission              | Asked only when a workout is started with Apple Watch: on the iPhone from the start sheet (`WatchWorkoutCoordinator.open`) after Health availability, pairing and the installed Watch app are confirmed, and on the Watch when Start is pressed. Never at launch.                                                                                                                 | Code read (OPUS-06 §2). Purpose strings quoted in [HEALTHKIT_COMPLIANCE.md](HEALTHKIT_COMPLIANCE.md#purpose-strings). Device check of the prompts: BLOCKED (Watch unavailable)                                 |
| 2   | Collection on the Watch | `HKLiveWorkoutBuilder` statistics become `WatchMetrics` (current, average and highest heart rate, active energy, elapsed). Samples go to Apple Health if the member allows it. The Watch writes no file or defaults of its own; its logs carry error text only, marked private.                                                                                                   | OPUS-06 §3; `ios/FORMAWatch/WorkoutManager.swift`                                                                                                                                                              |
| 3   | Watch to iPhone         | JSON `WatchWorkoutMessage.metrics` over the HealthKit mirrored workout session: on a change, at most every 2 seconds, and a heartbeat at least every 20 seconds. A discarded recording is flagged `discarded`, and the iPhone keeps no summary for it. WatchConnectivity application context carries only the routine name and a time.                                            | `ios/Shared/WatchWorkout.swift`; input accepted only from the current or just-ended mirrored session, stale snapshots dropped by `sentAt` (OPUS-14 controls)                                                   |
| 4   | iPhone memory           | Live values shown on the workout screen. A summary is attached at Finish and replaced by the Watch's final snapshot. Since `20e1282` the final reading lands only on the workout its own recording was followed by (`WatchSummaryTarget` with the recording's start). A reading that fails to save is held and retried on unlock.                                                 | `a1e6ff0` (out-of-range values dropped, no trap; `WatchSummaryTests`, run in `swift test`). `3796014` and `20e1282` (RN-02); their hosted tests in `FORMAAppTests` are running on the iPhone Air: PENDING-ORCH |
| 5   | iPhone storage          | `history[].watch` in the SQLite workspace under Application Support: `FileProtectionType.complete`, `isExcludedFromBackup`. Account caches live in the same protected root, one file per member. No iCloud, CloudKit or key-value store entitlement or API.                                                                                                                       | `ios/FORMA/App/AppModel.swift`; entitlements read on this tree. Actual file attributes on a locked device: BLOCKED (device plan not executed)                                                                  |
| 6   | Widget, Live Activity   | Neither carries health data. The widget snapshot holds routine and set counts only; the Live Activity draws names, counts and timers. A source grep of `FORMAWidgets`, `FORMAWorkoutActivity`, `FORMASurfaces` and `WidgetPresentation` for heart rate, energy and the summary type finds nothing.                                                                                | Grep on `a397d62`; `ios/docs/privacy-inventory.md`                                                                                                                                                             |
| 7   | Notifications           | The rest reminder says only "Rest finished / Ready for your next set."                                                                                                                                                                                                                                                                                                            | `ios/FORMA/App/RestReminder.swift`                                                                                                                                                                             |
| 8   | Export                  | A backup export contains the whole workspace, summaries included. The member picks the destination, which may be iCloud Drive or another provider. The in-app notice says exports outlive sign-out and deletion.                                                                                                                                                                  | `AppModel.exportData`; `ios/FORMA/Resources/native-privacy.md` ("Local protection")                                                                                                                            |
| 9   | Sync (signed in only)   | The iPhone sends the workspace with `PUT /api/workspace`; the new light calls (`?view=revision`, `?ack=minimal`) return no workspace data. Guest mode makes no request.                                                                                                                                                                                                           | `489c84f`, `server/tests/workspace-light-sync.test.ts` (in `test:server` 121/121 on `a397d62`)                                                                                                                 |
| 10  | API validation          | `watchSummarySchema` in `src/storage.js` accepts only whole numbers: elapsed 0 to 86,400 s, heart rate 25 to 250, energy 0 to 10,000 kcal, highest at least the average, and only on finished history entries (`active.watch` is an unknown field).                                                                                                                               | Schema read; native mirror `WorkoutWatchSummary` uses the same ranges                                                                                                                                          |
| 11  | Server storage          | `member_workspace.data` (JSONB) in PostgreSQL, Sydney. The idempotency table `member_workspace_operations` stores only the revision and time of each write, so it holds no health copy.                                                                                                                                                                                           | `server/migrations/0002-workspace.sql`; `server/workspace.ts`                                                                                                                                                  |
| 12  | Website                 | The member's own Insights view shows the summary (`WatchBadge`, `WatchSummaryPanel`). A web backup export contains it, and importing that backup into guest mode keeps it in the browser's `localStorage`.                                                                                                                                                                        | `src/components/Insights.jsx`, `src/components/WatchSummary.jsx`                                                                                                                                               |
| 13  | Coach token, read       | `GET /api/coach/workspace` (read scope) maps sessions field by field and never includes `watch`. `GET /api/coach/workspace/data` (full scope) returns `coachWorkspaceView`, which removes `watch` from every history entry.                                                                                                                                                       | `4f4f67c`; `server/tests/coach-health-boundary.test.ts` (in `test:server` 121/121). Not in production until the API release                                                                                    |
| 14  | Coach token, write      | A full-access PATCH has every client-sent `watch` dropped, and `restoreStoredWatch` puts the stored ones back under the write lock. An edit that re-times or re-homes a Watch-recorded workout is refused whole with `watch_session_changed`, and since `030ca7e` the refusal names no workouts. Deleting a whole workout (confirmed with `removesSessions`) deletes its summary. | `4f4f67c`, `d25cc39`, `2ad3d4b`, `030ca7e`; same server test file; REVIEW-server round 2 probes (APPROVE WITH NITS)                                                                                            |
| 15  | Logs                    | API logs carry fixed event names, request IDs and HMAC client keys, never request bodies or workout payloads. Native logs use `os.Logger` with private error text.                                                                                                                                                                                                                | `CLAUDE.md` logging rule; OPUS-14 and OPUS-16 code reads                                                                                                                                                       |
| 16  | Backups                 | Daily `pg_dump`, age-encrypted and Ed25519-signed, uploaded to a private Cloudflare R2 bucket. Summaries are in every backup. A 34-day lifecycle rule deletes them within the policy's 35 days.                                                                                                                                                                                   | `ops/account-operations.py`; `docs/accounts/production-launch.md`. The bucket's lifecycle rule and location are not recorded in the repository (P16-07, owner)                                                 |
| 17  | Account deletion        | Deleting the `user` row cascades to `member_workspace`, `member_workspace_operations` and `member_coach_token`. Backups expire on their lifecycle. On the iPhone, local data is removed only on Better Auth's exact "User deleted" reply.                                                                                                                                         | `0002-workspace.sql`, `0005-coach-tokens.sql`; `server/tests/native-deletion.test.ts`; `616c2c9`, `fd262fd`                                                                                                    |
| 18  | Apple Health            | Workouts and samples the Watch saved to Apple Health stay there. FORMA does not delete them on discard of the FORMA workout, sign-out or account deletion; the member manages them in the Health app.                                                                                                                                                                             | Behaviour by design. The deletion screens do not say this; see [HEALTHKIT_COMPLIANCE.md](HEALTHKIT_COMPLIANCE.md#findings) (HK-G1, fix in progress on `release-fix/auth-r3`)                                   |

## Retention summary

| Copy                               | Retention                                                         |
| ---------------------------------- | ----------------------------------------------------------------- |
| Watch memory                       | The recording only                                                |
| iPhone workspace                   | Until the member deletes the workout, resets, or removes the copy |
| Export files                       | Outside FORMA's control                                           |
| Server workspace                   | Until the member deletes the workout or the account               |
| Backups                            | Scheduled deletion after 34 days, deleted within 35 days          |
| Data a coach tool already received | Never includes summaries (from this tree onwards)                 |
| Apple Health                       | Managed by the member in the Health app                           |

## Not in this flow

- No advertising, analytics, tracking or crash-reporting SDK exists in any target
  (privacy manifests declare tracking false and no domains; OPUS-02 and OPUS-16).
- No raw heart-rate series, location, route or clinical record is read or stored
  (`healthkit.access` is an empty array on both apps).
- The Watch sends nothing to the network itself; the iPhone syncs the summary.

## Open items

- **Production.** Until the API from this branch is released (after a verified
  backup, with owner approval), the production full-access coach route still returns
  `history[].watch`. Privacy Policy 1.5 states the exclusion, so the Worker serving
  it must follow the API release (REVIEW-legal R-04).
- **Device evidence.** Permission prompts, denial and revocation, locked-phone saves
  and file protection attributes are BLOCKED until the iPhone Air and Apple Watch
  Ultra 3 device plan runs.
- **Backup location and lifecycle** are owner-recorded facts still missing from the
  repository (P16-07).
- **Re-review.** The native-app round-2 re-review confirmed the summary binding (RN-02) but requested changes on three medium items: RN2-01 (the recording identity rests on two start dates agreeing, unchecked), RN2-02 (an owed Discard is lost if the iPhone app is killed, so a later Finish saves it to Apple Health) and RN2-03 (sign-out copy claims a Health save). The round-3 fix is in progress on `release-fix/native-app-r3`.
