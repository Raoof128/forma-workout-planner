# Data integrity report: FORMA 1.0.0 (2), 1 December 2026

This report covers how training data is stored offline, synchronised between the
iPhone, the web app and the account API, kept apart between guests and members,
recovered after damage and deleted. Each claim names the test that proves it and
whether it ran. Date: 1 December 2026 (Australia/Sydney), updated the same day for
the final tree. Tree: branch `release/app-store-hardening-2026-11-30`, native code
frozen at `fb065e1` (native review round 8, APPROVE); web and server at `8ac88d5`
plus a pending deletion-page fix (final commit PENDING-FINAL). Sources: `reports/OPUS-10.md` (SQLite), `reports/OPUS-11.md` (sync),
`reports/IMPL-sync.md`, `reports/REVIEW-sync.md`, `reports/IMPL-native-app.md`,
`reports/IMPL-auth.md` and the code. The protocol is described in
[member data sync](../../member-data-sync.md). Evidence paths are explained in the
[test matrix](TEST_MATRIX.md).

## Verdict

**Native, server and unit evidence: PASS. Browser and account suites: not yet
passing. End-to-end on devices: NOT RUN.** The code review found no silent loss, no
duplication, no client-trusted identity and no lost pending writes. The Swift
package, server, Worker and web unit tests below pass, and the hosted FORMAAppTests
passed 270/270 on the physical iPhone Air at `fb065e1`. The final browser runs did
not pass: in `test:browser` the webkit data-integrity spec
`tests/regressions.spec.js:52` ("concurrent tabs preserve independent edits and
merge session fields") failed its assertion (expected 77, received 40), probably
from host load but untriaged, and `test:accounts` failed 14 tests, nearly all 30 s
timeouts under host load. Re-runs: PENDING-FINAL. The brief's eight-step
cross-platform scenario has not been run with a real iPhone, the website and the
API together. The fresh-agent re-review of the sync round-2 fixes approved them
with nits (`reports/REVIEW-sync-r2.md`); RS2-01 was then fixed in native round 3.

## Gates

| Requirement (brief §11)                         | State   | Evidence                                                                                                                                                                                                                                                                        |
| ----------------------------------------------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Atomic local writes and durable acknowledgement | PASS    | `WorkspaceStoreTests` 18 (`testCommitSurvivesNewConnectionAndPreservesCompletedSet`, `testSQLiteWriteFailureRollsBackRevisionAndLeavesPreviousCommitReadable`)                                                                                                                  |
| Revisions and concurrent writers                | PASS    | `testTwoWritersCannotSilentlyOverwriteSameRevision`; server `workspace.test.ts` (ownership, concurrency, idempotency, cascade)                                                                                                                                                  |
| Idempotent writes (operation ID)                | PASS    | `testLostAcknowledgementIsReplayedNotAppliedTwice`, `testTransientFailureKeepsExactBytesAndOperationThenRetriesIdentically`, `testReusedOperationIdentifierStartsOverWithAFreshOne`; web `cloud-repository.test.js`                                                             |
| Revision probe and minimal acknowledgement      | PASS    | Server `workspace-light-sync.test.ts` (2), Worker `light-sync.test.ts`, `LightSyncTests` 24                                                                                                                                                                                     |
| Batched workout uploads without loss            | PASS    | `testScheduledSendsCoalesceIntoOneUpload`, `testASteadyStreamOfEditsIsStillSentByTheDeadline`, `testAScheduledChangeSurvivesTheAppStoppingBeforeItIsSent`                                                                                                                       |
| Conflict detection, no silent overwrite         | PASS    | `testStaleRevisionEntersConflictAndKeepsLocalWork`, `testRefreshWithUnsentLocalWorkAndAMovedAccountIsAConflictWithoutSending`; web `accounts-conflicts.spec.js` timed out on firefox in the final `test:accounts` run (passed in the other four projects); re-run PENDING-FINAL |
| Corrupt or unreadable store                     | PASS    | `testCorruptDatabaseIsNotReplacedWithStarterData`, `testCorruptedSnapshotPreservesRawDataAndLastGoodRecoverySnapshot`, `StoreSetAsideTests` 3                                                                                                                                   |
| Schema migration                                | PASS    | `testVersionOneGuestStoreMigratesWithoutLosingAnything`, `testUnsupportedStoreSchemaIsNotSilentlyDowngraded`                                                                                                                                                                    |
| Guest and member isolation                      | PASS    | `testMemberStoreURLsAreSafeDistinctAndCaseInsensitiveFriendly`, `testGuestSavesWithoutAccountSyncStayUntouched`, `testMemberRemovalClosesOnlyItsStoreAndRemovesOnlyItsIdentifiableArtifacts`; web "workspace requests stay bound to the member that created the repository"     |
| Web and native contract                         | PASS    | 1,711 Swift-generated workouts pass strict web validation                                                                                                                                                                                                                       |
| Offline workout then reconnect, on a device     | NOT RUN | Device row I-04                                                                                                                                                                                                                                                                 |
| Eight-step cross-platform scenario              | NOT RUN | Device row I-05 (iPhone, website and API together)                                                                                                                                                                                                                              |
| File protection and backup exclusion on device  | NOT RUN | Code sets complete protection and excludes the data directory from backup; device row I-20                                                                                                                                                                                      |
| Account deletion end to end                     | NOT RUN | Server and wire tests pass; device row I-13                                                                                                                                                                                                                                     |
| Sync round-2 fixes re-reviewed by a fresh agent | PASS    | APPROVE WITH NITS (`reports/REVIEW-sync-r2.md`): RS2-01 low, RS2-02 nit, RS2-03 and RS2-04 info                                                                                                                                                                                 |

All named FORMACore tests ran in `swift test --package-path ios` (FORMACoreTests 231
of 231 and FORMASurfacesTests 45 of 45 at `19fcfba`, `final2/swift-test.log`; 234 and
45 at `fb065e1`); server tests in `test:server` (121 of 121, real PostgreSQL 18);
Worker tests in `test:worker` (47 of 47); web unit tests in `test:unit` (189 of 189),
all at `19fcfba`. Per-class counts in the tables come from the earlier `030ca7e` run
(`final/swift-test.log`).

## Offline storage (iPhone)

- Each store is SQLite with `journal_mode = WAL`, `synchronous = FULL` and
  `secure_delete = ON`. Every write runs in `BEGIN IMMEDIATE` … `COMMIT` and rolls
  back on any error. A save checks that exactly one row changed.
- The app updates its in-memory workspace only after `COMMIT`. The unsent flag is
  set in the same transaction as the save.
- The data directory is created with complete file protection and excluded from
  backup; protection is re-applied to every file after each open. The in-app privacy
  notice says local data is not backed up.
- The guest's only copy is lost on a phone change unless exported first: the native
  app has no import (O10-10, disclosed, product decision).
- A launch while the phone is locked now waits for unlock instead of failing (LA-2).

## Synchronisation

| Mechanism                             | Behaviour                                                                                                                                                                                                                                                                                                                    | Proof                                                                                                                          |
| ------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------ |
| Whole-document optimistic concurrency | Each `PUT /api/workspace` carries `expectedRevision` and `operationId`. The server locks the member's row, checks the idempotency ledger, checks the revision and writes `revision + 1`. A mismatch is 409 `stale_revision` with the latest copy.                                                                            | `workspace.test.ts`; `AccountSyncTests`                                                                                        |
| Operation ID idempotency              | The same ID and bytes replay the original acknowledgement; different bytes under the same ID are `operation_id_reused`. The ledger keeps the latest 1,000 operations per member for up to 30 days (`server/workspace.ts`). The iPhone stores the operation ID and exact bytes before sending and resends them byte for byte. | `testLostAcknowledgementIsReplayedNotAppliedTwice`; light-sync replay test                                                     |
| `GET /api/workspace?view=revision`    | Answers `{revision, updatedAt}` only, for the session's own member, with `no-store`. An older API ignores the flag and returns the full workspace, which the app accepts.                                                                                                                                                    | `workspace-light-sync.test.ts`; `testAnAccountThatPredatesTheProbeIsReadInFull`                                                |
| `PUT /api/workspace?ack=minimal`      | The same locked, revision-checked, idempotent write; the answer is `{revision, updatedAt}`. Conflicts still carry the full latest copy. Unknown or repeated flags are 400 before the write budget is spent.                                                                                                                  | `workspace-light-sync.test.ts`; `testASaveIsAcknowledgedWithoutTheWorkspaceEchoedBack`                                         |
| Batched uploads                       | Outside a workout, each change is sent at once. During a workout, one upload after a 20 s pause and at least every 90 s (`AppModel+Account.swift:478-480`). Finish, discard and going to the background send at once under a background-task allowance.                                                                      | `LightSyncTests` (coalescing, deadline, immediate send, app stop)                                                              |
| Backward compatibility                | Requests without the flags behave exactly as before, so the 13 November build and the web app are unaffected. Release the API before the app.                                                                                                                                                                                | `reports/REVIEW-sync.md` §1                                                                                                    |
| Conflict resolution                   | No client merges. The iPhone offers export of its own copy, export of the account's copy (new), "Reload cloud data" or "Keep my version"; the web offers export and reload.                                                                                                                                                  | `testResolvingAConflictWithTheAccountCopyReplacesLocal`, `testResolvingAConflictByKeepingLocalResendsAgainstTheLatestRevision` |

## Account isolation

- **Guest versus member.** The guest store is `workspace.sqlite`; each member has
  `member-<injective encoding>.sqlite`. A commit queued under another owner is
  refused. Guest training reaches an account only through "Bring your phone
  training", which needs a saved export of the account copy, an acknowledgement and
  a confirmation, and replaces the account copy as a whole. The import is now
  marked done only when the account confirms it (OPUS-11 F3, fixed).
- **Member identity.** The server takes the member from the Better Auth session; the
  app's member reference is an HMAC minted by the server, and the transport is
  pinned to it, so a request from a changed member is refused (409
  `account_changed`). Every workspace query is scoped by the session's user ID.
- **Signed-out copies.** Signing out keeps the member's copy on the iPhone, under
  complete protection and out of backup, for the next sign-in of the same member;
  the guest space never reads it. "Sign out and remove" deletes that member's
  database, its WAL and SHM files, recovery and set-aside copies, and clears the
  Keychain session; it is refused while changes are unsent. On the web,
  `account_changed` clears member data from memory.
- **Widget and Live Activity.** The widget is blanked before an account switch and
  hidden on sign-out; the Live Activity ends; deep links need the current owner's
  epoch.
- **Tests:** `testAccountChangedSignsOutAndKeepsTheMemberCache`,
  `testStoppingSyncRejectsADownloadThatFinishesAfterSignOut`,
  `testGuestResetPreservesMemberRecoveryOriginalsAndHistoricalUnscopedEvidence`,
  web `cloud-repository.test.js` ("account_changed clears member data and does not
  retry a stale write under a new cookie"). `AccountLifecycleTests` in FORMAAppTests
  cover more of this: 34/34 passed on the iPhone Air at `fb065e1`. The account
  isolation spec `accounts-security.spec.js:134` timed out in three projects of the
  final `test:accounts` run under host load; re-run PENDING-FINAL.

## Recovery

| Situation                        | Behaviour                                                                                                                                                               | Proof                                                                                                 |
| -------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| Snapshot fails validation        | The raw bytes are kept as a `.recovery-<UUID>.json` copy and the store refuses to load; starter data never replaces it                                                  | `testCorruptedSnapshotPreservesRawDataAndLastGoodRecoverySnapshot` (ran)                              |
| Store cannot open at launch      | FORMA's own message; Export a copy (last good save, recovery copies or the raw database); an all-or-nothing set-aside that keeps the old files as `.unreadable-<stamp>` | `StoreSetAsideTests` (ran); `LaunchRecoveryTests` 25/25 (passed, `fb065e1`); device row I-21          |
| Damaged member copy              | Set aside and downloaded again; its unsent state is read through a read-only connection and the member is told if changes could not be sent                             | `testUnsentChangesInADamagedCopyAreReadWithoutWritingToIt` (ran, hashes the files before and after)   |
| Crash mid-workout                | Every set is committed; the recovery copy is refreshed on start, finish, discard and background                                                                         | `testAfterACrashMidWorkoutTheNextBackgroundStillUpdatesTheRecoveryCopy` (ran); device rows I-06, I-07 |
| Lost acknowledgement             | Resent under the same operation ID, not shown as a conflict                                                                                                             | `testRefreshAfterALostAcknowledgementResendsInsteadOfFalseConflict` (ran)                             |
| Final Watch reading while locked | Kept until it saves; retried on unlock                                                                                                                                  | app test (passed, `fb065e1`); device row W-06                                                         |
| Reset after a failed `COMMIT`    | Recovery originals are removed only after `COMMIT`                                                                                                                      | `testResetCommitsEvenWhenARecoveryOriginalCannotBeRemoved` (ran; failed on the old store)             |

## Deletion

- **Account deletion.** The API deletes the Better Auth user; foreign-key cascades
  remove the workspace and the idempotency records. Backups age out within the
  documented retention.
- **iPhone-only members** can now finish deletion in the app: the email carries a
  code and a website link; the app posts the token with its own session. Local data
  is removed only on the exact "User deleted" reply; any other answer, including a
  lost reply, keeps the copy and signs out. The old guess that "session ended within
  24 hours means deleted" is gone.
- **Proof:** server `native-deletion.test.ts` (3 tests: the code works only with the
  requesting member's session, the right member header and once; a request with an
  `Origin` is refused), `AccountDeletionWireTests` 6, web
  `accounts-lifecycle.spec.js` (timed out under host load in the final runs, and
  the new deletion-page spec `accounts-public-pages.spec.js:230` fails on chromium
  pending a web fix; re-run PENDING-FINAL), hosted `AccountLifecycleTests` 34/34
  (`fb065e1`). Device row I-13 NOT RUN.
- **Guest deletion.** Delete local data resets the guest store and now also removes
  the set-aside database.

## Remaining gaps

| Gap                                                       | Severity      | Detail                                                                                                                                                                                           |
| --------------------------------------------------------- | ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| OPUS-11 F1 disjoint edits always conflict                 | medium        | An offline workout on the iPhone and an unrelated web edit become a whole-document conflict; the member must choose a side. Nothing is lost silently. Owner decision.                            |
| OPUS-11 F4 web unsent save is memory-only                 | low           | Closing the tab after the warning loses an unsent account-mode save.                                                                                                                             |
| OPUS-11 F5 aged-out operation                             | low           | A pending operation unsent for more than 30 days, or behind 1,000 later ones, returns a false conflict whose "latest" is the member's own data.                                                  |
| OPUS-10 O10-06 phone-training ledger                      | low           | `phone-training-import.json` keeps an opaque member reference with no clean-up path.                                                                                                             |
| OPUS-10 O10-07 durability settings                        | info          | The WAL mode result is not read back; `fullfsync` and `temp_store = MEMORY` are not set.                                                                                                         |
| RS2-03 locking the phone between sets                     | info          | Each trip to the background sends at once, so a member who locks the phone between sets uploads after every set. Correct and durable, but the 20 s and 90 s batching does not help that pattern. |
| Recovery copy during a workout (REVIEW-sync L-02, RS2-02) | low, accepted | Between start and background, "FORMA last good save" holds the workout as it was at the last refresh point, not each set. The main snapshot has every set.                                       |
| Watch summaries in the account                            | info          | The summary syncs with the member's workout and is deleted with it; there is no way to delete only the summary (H-06).                                                                           |
| No end-to-end device run                                  | gate          | Rows I-04, I-05, I-13 and I-20 of the [device checklist](DEVICE_TEST_RESULTS.md).                                                                                                                |

RS2-01 (the automatic member-copy set-aside moved files one by one, also RN2-08)
was fixed in native round 3 (`71d6dc8`): it now uses the all-or-nothing
`StoreSetAside`.
