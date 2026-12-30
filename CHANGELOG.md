# Changelog

Notable changes are recorded here. Dates use Australia/Sydney. No versioned release tags have been published by this documentation update.

## Unreleased

### 2026-12-30 — FORMA website and interactive tour

- Try the three-part sample at `/tour/`. Change the time, mark individual
  sets and turn the result into a print. The sample uses no saved training.
- See the selected routine and resume an active session from Today. On a
  small screen, use five labeled tabs with motion tied to the selected icon.
- Keep the routine editor steady while exercise fields load. A quick drop
  keeps its place in the list, and moving toward an edge scrolls the editor.
- Time a set or finish a session immediately after waking a browser tab.
  Timers update when the displayed second changes. Rest after an expired
  hold keeps the original deadline.
- Step through a movement with adjacent poses ready in advance. Data
  saving mode requests only the selected pose. Retry a missing guide.
- Preview a home page or tour link with separate artwork based on the
  fixed training sample. Added the FORMA Home Screen icon.
- Load a smaller exercise artwork index. Validate browser workspaces
  without probing dynamic code generation under the site's script policy.
- Adjust a single workout with Session Cut. Jump to a set with Set Map,
  revisit a saved workout and export a Session Print at 1080 × 1350.
- Updated the routine editor, library, active workout, history, progress,
  account, legal pages and mobile navigation. Added captioned poses to all
  39 animated guides and filtered the built demonstration library.
- The iPhone app and website show a separate original entry credit when a
  movement and its current guide have different attribution. Older workouts
  retain the credit on the recorded movement.
- Added a narrow Worker entry point for the local and deployment runtimes.
  The gateway and account schema retain their existing contracts.
- [Website walkthrough, research and verification](docs/qa/web-redesign-2026-12-30/README.md)

### 2026-12-30 — FORMA 1.0.0 (4) local review candidate

- Fit one workout to a time budget with Session Cut. Keep selected exercises
  and supersets, rule out equipment and see conflicts before starting.
- Choose a studio cover, switch routines on Today and compare movements
  using other equipment while building a routine.
- Follow a Set Map as you train. Compare logged movements in Session Replay
  and turn set counts into an optional Session Print. Choose a finish and
  angle before sharing a still image.
- Updated workout, history, Watch, widget and Live Activity layouts and
  motion. Added separate choices for Watch linking and importing summaries.
  Removed nine demonstration videos and their posters from the native app.
- See the workout name and completed set count above the folding tab bar.
  Each tab draws its own selection animation when motion is enabled.
- Study 39 movements one step at a time. New animations cover back squat,
  deadlift, row, incline press, shoulder press, pull-up and calf press.
- [Local verification, review draft and remaining checks](docs/qa/review-upgrade-2026-12-30/README.md)

### Raouf: 2026-12-04 — Submit FORMA build 3 for App Review

- App Store Connect accepted the reviewer information and screenshot set.
  Apple received build 3 at 19:28 AEDT and displayed Waiting for Review
  on the evening recheck. The corrected privacy label lists seven types.
  Manual release is selected.
  [Review evidence](docs/qa/release-readiness-2026-12-04/FINAL_GO_NO_GO.md)

### Raouf: 2026-12-04 — Validate build 3 for App Store distribution

- Uploaded the signed iPhone and Watch candidate. App Store Connect
  processed 1.0.0 (3) and saved it on the version draft for manual release.
  [Release evidence](docs/qa/release-readiness-2026-12-04/SIGNING_AND_RELEASE.md)

### Raouf: 2026-12-04 — Preserve Watch set-update ordering through fast iPhone writes

- The iPhone reserves a full millisecond between Watch set-progress
  timestamps so quickly sent updates stay distinguishable on receipt.
- The isolated iPhone Air retest passed all 394 hosted cases and the manual
  guest logging and relaunch check. XCTest UI setup still timed out.
  [Device results](docs/qa/release-readiness-2026-12-04/DEVICE_TEST_RESULTS.md)

### Raouf: 2026-12-04 — Qualify FORMA build 3 in a dedicated release branch

- Apple Watch discard persists before local removal, targets the chosen
  recording, survives relaunch and keeps incompatible saves from a later
  account from taking effect. Only a confirmed Health save adds new summary
  measurements to FORMA training history.
- Widget sharing turns off only after the shared snapshot is invalidated.
  Owner rotation retries revocation after unlock. Live Activity actions are
  bound to a specific workout revision.
- Offline recovery preserves related SQLite files and exports from a
  protected staged copy. Sign-out handles a deferred session end, and the
  app reports when a late edit keeps the saved account copy.
- Progress preserves fractional spoken values, labels repeated workouts
  consistently and handles extreme historical comparisons. Set fields speak
  full measurements. The hold timer uses a documented synthesised cue.
- The backend applies the coach-token history boundary, retires the legacy
  deletion GET path and prunes revoked tokens to policy. The build 3
  candidate contains these changes for separate deployment approval.
- Native account sync preserves cleared and omitted web set measurements.
  Imported drafts keep their original values while the iPhone, Watch and
  Live Activity require entries before completing a set. A recovered stopped
  Watch workout waits for a verified disposition or a new decision.
- The Worker pins rewritten redirects to FORMA's app origin. If the
  session store is temporarily unavailable, the auth proxy returns a
  retryable error before forwarding the operation.
- Unsaved iPhone workout edits stay associated with the workout and saved
  copy they came from. If account sync replaces the workout, the editor keeps
  the values available for manual recovery. Watched sets and finish requests
  are checked again before the save.
- The web deletion page ignores replies that arrive after the confirmation
  is replaced or closed, and refreshes the account after a successful deletion.
- The host verifies backup manifests and the presence of their archives.
  The edge checks the three required backup objects. The host retains
  monitoring after malformed state and saves state atomically.
- Qualification evidence and submission drafts are in the
  [4 December release record](docs/qa/release-readiness-2026-12-04/RELEASE_READINESS.md).

### Raouf: 2026-12-02 — Release gauntlet finished, production released, App Store record and build 2 uploaded

- **Scope:** finish the 30 November App Store gauntlet for FORMA 1.0.0 (iPhone and
  Apple Watch): re-reviews of the round-2 fixes, the OPUS-23 final audit, the final-tree
  runs, the physical iPhone and Watch checks, the evidence set, the production back-end
  release, the App Store Connect record and the first upload. The owner authorised doing
  all of it, including Docker on the production host.
- **Summary:**
  - Review rounds: sync, auth and legal round 2 approved with nits; native app needed
    rounds 3 to 8 (Watch-named recordings, owed Finish/Discard persisted and held, a
    discard notice over `transferUserInfo`, no Watch numbers kept from a discarded
    recording), auth rounds 3 to 5 (honest deletion outcomes, consent naming exactly what
    a coach token returns, Apple Health and exports named as not deleted, the deletion
    page dropping its held token when Chromium's Back races React). OPUS-23: NOT READY
    and externally BLOCKED, no critical or high; its O23-02 medium and 17 evidence
    corrections were applied.
  - Owner UI fixes on the iPhone Air and Watch Ultra 3: the grey band behind pinned
    bottom actions (iOS 26 bottom scroll-edge effect) is hidden in `formaBottomBar`;
    the Start workout sheet opens at its content height; Watch screens take the
    scene's horizontal margins. Privacy Policy 1.5 and Terms 1.1 take effect on
    1 December 2026.
  - Production (1 December, about 17:45 AEDT): API image
    `forma-api:app-store-20261201-ea417f8` released with
    `docs/qa/holds-timer/api-release.sh` (encrypted signed backups before and after,
    migration no-op, healthy, counts and other containers unchanged, zero error lines,
    `/readyz` 200), then the Worker (version `37768273-…`). Public probes pass and the
    live bundle equals the local build. The coach boundary is now in effect in
    production. RA-07 (remove the legacy GET deletion route) is due.
  - App Store Connect: record "FORMA Workout Planner" (FORMA and FORMA Training are
    taken), listing, Health & Fitness, content rights, age rating 9+, App Privacy
    published (six types, linked, app functionality, no tracking), free. Build 1.0.0 (2)
    of `ea417f8` archived, exported with Apple Distribution signing (created by Xcode
    automatic signing), `--distribution` bundle check passed, uploaded.
  - Owner-reported defects for build 1.0.0 (3), in progress: exercise picker redesign
    (merged, reviewed); set deletion, fill-down like the web, rest timer stuck at 0:01,
    glitchy tick (reviewed, finishing); ticking sets and following the rest on the
    Watch, with the training store moved to `completeUntilFirstUserAuthentication` and
    the Lock Screen Complete set / Skip rest intents allowed while locked (owner
    decision; under review).
- **Files:** release branch `release/app-store-hardening-2026-11-30` (see its log);
  `docs/qa/release-readiness-2026-11-30/`; `ios/docs/`; `CHANGELOG.md`; `AGENT.md`.
- **Verification:** final web tree: lint, format, typecheck, build, unit 189/189, worker
  47/47, operations, server 121/121, Swift 234 + 45, contract checks pass;
  `test:browser` 558/561 with the 3 load stalls passing on serial re-run;
  `test:browser:production` 175/175; `test:accounts` 235/235;
  `test:accounts:production` 234/235 with the 1 failure passing on re-run. gitleaks,
  OSV and Semgrep clean. iPhone Air: FORMAAppTests 271/271 on `ea417f8`; the full
  FORMAUITests run did not complete (device connection dropped twice). Watch: owner-run
  Start, Finish (one Health workout, receipt summary) and Discard (nothing saved)
  confirmed with the HealthKit mirroring log. Not run: forced-failure Watch checks
  D1 to D3, screenshots, review account, submission.
- **Follow-ups:**
  - Build 1.0.0 (3): merge the remaining fix branches after review, full iPhone run
    (keep the phone unlocked and untouched), owner device checks, archive and upload.
  - Owner: availability (EU trader status undecided), screenshots, review account on
    production, submit. Counsel items unchanged.
  - RA-07 API change and release; correct `CLAUDE.md` staging wording (staging retired).
  - Rules learned: never run browser suites while Xcode, Docker or device builds run on
    this Mac; keep 5 GB free (Docker Desktop's VM and parallel builds filled the disk
    twice); `devicectl` pads process lines, so never anchor a grep on end-of-line; a
    personal iPhone's saved-password AutoFill and other apps interrupt UI tests, so ask
    the owner to leave it alone; App Store Connect "Select all" availability skips
    Europe until the DSA trader question is answered.

### Raouf: 2026-12-01 — Native app round 8: a session failure while discarding

- **Scope:** review round 7 (`REVIEW-r5`, "Round 7"): R7-03 and R7-01, on `release-fix/native-app-r3` after merging `release/app-store-hardening-2026-11-30` at `8ac88d5`. Last change before freeze.
- **Summary:** a Watch session failure while a Discard is ending now sets `failedDiscard`: the Watch offers only "Discard recording" with the discard wording, marks the reading discarded and queues the discard notice, never "Try saving again" (R7-03). A comment at `wasDiscarded` records why the 1 s start-only tolerance is safe (R7-01). R7-02 (held notices are memory-only on the Watch) stays documented.
- **Files:** `ios/FORMAWatch/WorkoutManager.swift`, `ios/FORMA/App/WatchWorkoutCoordinator.swift`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** `swift test --package-path ios` passed (FORMACoreTests 234, FORMASurfacesTests 45, 0 failures, 0 warnings); `xcodebuild build-for-testing` (FORMA, generic iOS) and `xcodebuild build` (FORMAWatch, generic watchOS) succeeded under `nice -n 19` with a private derived-data path. No automated test for the Watch path (watchOS code); FORMAAppTests not run here.
- **Follow-ups:** not deployed; nothing pushed.

### Raouf: 2026-12-01 — Native app round 7: the discard notice marks the reading

- **Scope:** review round 6 (`REVIEW-r5`, "Round 6"): R6-01 (medium), R6-02, R6-04, on `release-fix/native-app-r3` after merging `release/app-store-hardening-2026-11-30` at `6d3a03f` (fast-forward).
- **Summary:** a Watch discard notice now marks the matching latest reading as discarded, and Finish attaches nothing, binds no target and never asks the Watch to save a recording reported discarded in this run. This closes the order "save fails on the Watch, Discard on the Watch, then Finish on the iPhone" (R6-01). A notice settles only owed ends that name that very recording (R6-02). The Watch holds a notice made before WatchConnectivity activation completes and sends it afterwards (R6-04). R6-03 stays documented with R5-05.
- **Files:** `ios/FORMA/App/WatchWorkoutCoordinator.swift`, `ios/FORMA/App/AppModel.swift`, `ios/FORMAWatch/WorkoutManager.swift`, `ios/FORMAAppTests/LaunchRecoveryTests.swift`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** `swift test --package-path ios` passed (FORMACoreTests 234, FORMASurfacesTests 45, 0 failures, 0 warnings); `xcodebuild build-for-testing` (FORMA, generic iOS) and `xcodebuild build` (FORMAWatch, generic watchOS) succeeded under `nice -n 19` with a private derived-data path. FORMAAppTests not run here (new: `testAFinishAfterTheWatchsDiscardNoticeAttachesNoSummary`, `testAStartOnlyNoticeNeverSettlesAnEndByGuess`).
- **Follow-ups:** device checks D1 and D2 still stand. Not deployed; nothing pushed.

### Raouf: 2026-12-01 — Native app round 6: a Watch discard always reaches the iPhone

- **Scope:** review round 5 (`REVIEW-r5`): R5-01 (medium), R5-02, R5-04 and R5-06, on `release-fix/native-app-r3` after merging `release/app-store-hardening-2026-11-30` at `cfcb6ed` (fast-forward).
- **Summary:** whenever the Watch discards a recording it now also queues a `WatchDiscardNotice` with `WCSession.transferUserInfo`, which WatchConnectivity delivers even after the workout session has ended (the snapshot sent then was best effort). It names the recording's identifier only (its start only when the Watch gave it none). The iPhone settles that recording's owed ends as discarded and reports the discard once per recording through the same path as the snapshot, which removes any stored Watch summary. A failed Discard on the Watch is worded and offered as a Discard, and "Try saving again" clears the discarded flag (R5-02). A Finish added behind four owed Discards is kept one over the limit with its notice (R5-04). Behaviour note (R5-07): when the Watch discards a recording, Watch numbers shown on that workout's receipt disappear; the person is not separately told.
- **Durable rules:** the notice is user info `{formaNotice: "recordingDiscarded", recordingID}` (or `recordingStart`); unknown `formaNotice` values and extra keys are ignored, so it can grow. Older builds ignore it both ways. `Sources/FORMACore/WatchDiscardNotice.swift` is compiled into the Watch target as well; keep it Foundation-only.
- **Left documented:** R5-03 (a removal can be skipped while a final-reading commit is in flight), R5-05 (a sign-out or relaunch race loses a removal; a sync conflict resolved with the account's copy restores a removed summary, now noted in the privacy inventory).
- **Files:** `ios/Sources/FORMACore/WatchDiscardNotice.swift` (new), `ios/Tests/FORMACoreTests/WatchDiscardNoticeTests.swift` (new), `ios/project.yml`, `ios/FORMAWatch/WorkoutManager.swift`, `ios/FORMAWatch/WatchViews.swift`, `ios/FORMA/App/WatchWorkoutCoordinator.swift`, `ios/FORMA/App/AppModel.swift`, `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`, `ios/FORMAAppTests/LaunchRecoveryTests.swift`, `ios/docs/privacy-inventory.md`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** `swift test --package-path ios` passed (FORMACoreTests 234, FORMASurfacesTests 45, 0 failures, 0 warnings); `xcodegen generate`, `xcodebuild build-for-testing` (FORMA, generic iOS) and `xcodebuild build` (FORMAWatch, generic watchOS) succeeded under `nice -n 19` with a private derived-data path. FORMAAppTests not run here. Device check D1: Finish on the iPhone, make the Watch's Health save fail, tap "Discard recording" on the Watch, and confirm the workout loses its Watch summary on the iPhone and, after sync, on the web.
- **Follow-ups:** not deployed; nothing pushed.

### Raouf: 2026-12-01 — Native app round 5: no numbers from a discarded Watch recording

- **Scope:** OPUS-23 finding O23-02 (medium) and review nit R4-03, on `release-fix/native-app-r3` after merging `release/app-store-hardening-2026-11-30` at `fe4184f` (no conflicts).
- **Summary:** when the Watch's Health save or discard threw, the final snapshot went out as ended without `discarded`, so the iPhone stored and synced the heart-rate and energy summary, and a later "Discard recording" snapshot was ignored. The Watch's failure path now sends `discarded = true` when the person asked for a Discard. The iPhone reports a discard once even after the recording's end was reported (`onRecordingDiscarded`); the workout bound to it drops a pending final reading and has any stored summary removed through an ordinary commit (`WorkoutEngine.removeWatchSummary`), so the removal syncs, retried after unlock if the store was locked. R4-03: Finish uses the live session's token only when no marker names the workout's recording.
- **Durable rules:** no message shape changed; `discarded` already existed. A summary from a recording later reported discarded is removed, not just left unstored.
- **Files:** `ios/FORMAWatch/WorkoutManager.swift`, `ios/FORMA/App/WatchWorkoutCoordinator.swift`, `ios/FORMA/App/AppModel.swift`, `ios/Sources/FORMACore/WorkoutEngine.swift`, `ios/Tests/FORMACoreTests/WatchSummaryTests.swift`, `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`, `ios/FORMAAppTests/LaunchRecoveryTests.swift`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** `swift test --package-path ios` passed (FORMACoreTests 232, FORMASurfacesTests 45, 0 failures, 0 warnings); `xcodebuild build-for-testing` (FORMA, generic iOS) and `xcodebuild build` (FORMAWatch, generic watchOS) succeeded under `nice -n 19` with a private derived-data path. FORMAAppTests not run here. The Watch failure path has no automated test (watchOS app code); device check: make a Watch save fail, choose Discard, and confirm the iPhone workout keeps no Watch summary.
- **Follow-ups:** not deployed; nothing pushed.

### Raouf: 2026-12-01 — Native app review round 4: held Finish, several owed ends

- **Scope:** the round-3 review of the native app (`REVIEW-native-app-r3`: RN3-01 to RN3-06) and its note on `AccountClient`, on `release-fix/native-app-r3` after merging `release/app-store-hardening-2026-11-30` at `600157b` (no conflicts).
- **Summary:** a Finish sent to a re-mirrored session before its first snapshot, while a Discard is owed, is held until the session names its recording and then goes as a Discard if it is the discarded one (RN3-01). Owed ends are a list, at most four, merged per recording with a Discard winning; the oldest beyond four is settled and reported if it was a Discard (RN3-02). The owed state is read again when protected data becomes available (RN3-03), an unread "Check Apple Health" report is kept with it (RN3-04), Finish takes the live session's token only when it may be the marker's recording (RN3-05), and the stored record decodes field by field (RN3-06). Account connection failures no longer show the system's `URLError` wording.
- **Durable rules:** the marker key `watchRecordingSessionID` now writes `owedEnds` (a list) and `discardReportUnread`; the first JSON form's single `unsentEnd` still reads. Never send `save: true` to a session that hasn't named its recording while a Discard is owed elsewhere.
- **Files:** `ios/Sources/FORMACore/WatchRecordingIdentity.swift`, `ios/FORMA/App/WatchWorkoutCoordinator.swift`, `ios/FORMA/App/AppModel.swift`, `ios/FORMA/App/AppModel+Account.swift`, `ios/FORMA/Account/AccountClient.swift`, `ios/Tests/FORMACoreTests/WatchRecordingAndSetAsideTests.swift`, `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`, `ios/FORMAAppTests/LaunchRecoveryTests.swift`, `ios/FORMAAppTests/RootFailureTests.swift`, `ios/docs/privacy-inventory.md`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** `swift test --package-path ios` passed (FORMACoreTests 231, FORMASurfacesTests 45, 0 failures, 0 warnings). `xcodebuild build-for-testing` (FORMA, generic iOS) and `xcodebuild build` (FORMAWatch, generic watchOS), both under `nice -n 10` with a private derived-data path, succeeded. FORMAAppTests were not run here (device run by the orchestrator).
- **Follow-ups:** the device checks from round 3 still stand; add one for a Finish during the first seconds after a reconnect with a Discard owed. Not deployed; nothing pushed.

### Raouf: 2026-12-01 — Native app review round 3: the Watch names its recordings

- **Scope:** fix round 3 of the native iPhone and Apple Watch review (`REVIEW-native-app-r2`: RN2-01 to RN2-11) and the sync review's RS2-01, on branch `release-fix/native-app-r3` from `a397d62`. Account, coach-token, web and server files were not touched.
- **Summary:** recording identity no longer compares the iPhone's mirrored `HKWorkoutSession.startDate` with the Watch's snapshot start (RN2-01). The Watch makes a random recording identifier at Start, sends it in every snapshot and in nothing else, and HealthKit keeps it on the builder as `HKMetadataKeyExternalUUID` so a restored recording keeps it; the iPhone learns which recording a mirrored session is only from that session's own snapshots (`WatchRecordingKey`: identifier first, else the Watch's start date) and resends nothing before the first one. End requests name their recording and the Watch ignores one meant for another. An unsent Finish or Discard is kept in the Watch recording marker and restored at launch, so a discarded recording that mirrors again is discarded and a later Finish of it sends a Discard (RN2-02). The sign-out alert says the Watch was asked to end and save its workout only when the request was delivered (RN2-03). Finish binds only to the recording the workout started with or is following live (RN2-04); sessions are told apart by a UUID token (RN2-05); a session mirroring while the start sheet waits is not taken for the new start until it says which recording it is (RN2-06); an end that never knew its recording belongs to the one running when it was asked (RN2-07); the member copy is set aside all or nothing and a failure stops the open (RN2-08, RS2-01); a restored stop is never before the last sample or pause event (RN2-09); the rollback test now reaches the rollback (RN2-10); only the owed recording's end, or a later one's, settles an owed end, and a Discard that never arrived is reported ("Check Apple Health") unless the Watch said it discarded the recording (RN2-11). Added in the same round: the marker keeps a recording by its identifier alone (a start time only from a Watch build that sends none), never a measurement, and sign-out forgets the workout marker but keeps an owed end, which names only a Watch recording on this device and must still be honoured (legal review RL2-02; the marker stays in `UserDefaults`, which is in device backups, so the privacy manifest is unchanged and the notice wording is an owner decision); Sync and Training data no longer show a system error's wording (OPUS-04 F8); and `testTheLastGoodSaveExportsAsABackup`, which failed on the iPhone Air because it bumped the revision before `save`, now saves at its own revision.
- **Durable rules:** never identify a Watch recording by comparing an iPhone-side date with a Watch-side one; use `WatchRecordingKey` from the Watch's snapshots. `WatchWorkoutMessage.end` and `WatchMetrics` gained optional fields only, so an older iPhone or Watch build decodes both ways (tested); keep new fields optional. The marker key `watchRecordingSessionID` now holds JSON (`WatchRecordingRecord`); both earlier formats still read. Forgetting the finished workout keeps an owed end.
- **Files:** `ios/Sources/FORMACore/WatchRecordingIdentity.swift`, `ios/Shared/WatchWorkout.swift`, `ios/FORMAWatch/WorkoutManager.swift`, `ios/FORMA/App/WatchWorkoutCoordinator.swift`, `ios/FORMA/App/AppModel.swift`, `ios/FORMA/App/AppModel+Account.swift`, `ios/FORMA/App/FORMAApp.swift`, `ios/Tests/FORMACoreTests/WatchRecordingAndSetAsideTests.swift`, `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`, `ios/FORMAAppTests/LaunchRecoveryTests.swift`, `ios/docs/privacy-inventory.md`, `ios/FORMA/Account/SyncDetailsView.swift`, `ios/FORMA/Account/TrainingDataView.swift`, `ios/FORMAAppTests/RootFailureTests.swift`, `ios/Tests/FORMACoreTests/WorkspaceStoreTests.swift`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** `swift test --package-path ios` passed (FORMACoreTests 229, FORMASurfacesTests 45, 0 failures); the new rollback test fails with the rollback loop removed. `xcodegen generate`, then `xcodebuild build-for-testing` (scheme FORMA, generic iOS, Debug, `CODE_SIGNING_ALLOWED=NO`) and `xcodebuild build` (schemes FORMA, generic iOS, and FORMAWatch, generic watchOS) succeeded with no new warnings, so FORMAAppTests compile. FORMAAppTests (including the new coordinator, relaunch and sign-out tests) were not run: no simulator by owner rule and no device run. Lint, server, browser and account suites were not run (no web or server change).
- **Follow-ups (device):** on paired hardware, start from the iPhone and confirm the first snapshot carries the identifier and the iPhone starts the workout; walk out of range and back and confirm an owed Discard reaches the same recording; quit FORMA on the iPhone after a failed Discard, relaunch, let the Watch re-mirror and confirm it is discarded; quit the Watch app mid-recording and confirm the restored recording keeps its identifier (`builder.metadata`); quit during the save of a paused workout and confirm it saves (RN2-09); check that the saved Health workout's external identifier is acceptable. Not deployed; nothing pushed.

### Raouf: 2026-12-01 — App Store release gauntlet: audit, fixes and independent review

- **Scope:** the owner asked for a full production-readiness pass of FORMA for iPhone and Apple Watch (HealthKit, widgets, Live Activities, the web app and the account back end), run by specialist Opus agents with independent review, ending in App Store submission readiness. iPad is out of scope. Work ran from 30 November 2026 21:00 to 1 December 2026 (Australia/Sydney) on branch `release/app-store-hardening-2026-11-30`, cut from `origin/main` at `7663873`. The owner's uncommitted `deps/latest-2026-11-14` checkout was left untouched.
- **Process:** 23 agent definitions were added under `.claude/agents/`. Wave 1 ran 22 read-only audits (OPUS-01 to OPUS-22); a DNS outage at 21:17 stopped 18 of them mid-task and all 18 were resumed with their context. Wave 2 ran six implementation agents in isolated worktrees with exclusive file ownership (server, sync, auth, native-app, native-engine, legal). Every branch then went to a fresh reviewer that had not written it. The server, legal and native-app reviews requested changes and the other three approved with nits; all findings went back to the implementers, and the fixes were re-reviewed or verified (auth took four rounds). The ledger is `docs/qa/release-readiness-2026-11-30/AGENT_EXECUTION_LEDGER.md`.
- **Owner decisions (30 November, 22:03):** keep the CC BY-SA wger guides in 1.0 with the Terms corrected, flagged for counsel; implement the full sync protocol change for 1.0; bump the build to 1.0.0 (2); clear the npm cache, Homebrew cache and iPad DeviceSupport to free disk. At 22:06 the owner authorised autonomous continuation overnight; production deployment, merging to `main` and any App Store Connect upload or submission were held for a fresh yes.
- **Health data (high):** coach tokens no longer receive Apple Watch heart-rate or energy summaries on any route, and a coach write cannot add, change or move one (a full-access token can still delete a whole workout, which removes its summary). Coach edits that re-time a Watch-recorded workout are refused with `watch_session_changed`, which names no workouts. The coach write response is pinned to `{revision, updatedAt, replayed}`. Creating any coach token, read-only or full, now needs an explicit confirmation on web and iPhone that names what is shared, says Watch measurements never are, and says the tool's provider handles the data under its own terms (App Review 5.1.2(i)).
- **Account deletion (high, 5.1.1(v)):** an iPhone-only member could not finish deletion, because the emailed link needed a browser session. The app now takes the pasted link or code and completes deletion with its own session; the email carries a code and a website link; a signed-out browser gets a sign-in page instead of a JSON 404; local data is removed only on Better Auth's exact "User deleted" reply. The 24-hour "session ended means deleted" guess is gone, and a lost reply signs the member out and keeps the copy.
- **Sync protocol (owner decision):** additive and backward compatible. `GET /api/workspace?view=revision` returns only the revision; `PUT /api/workspace?ack=minimal` skips echoing the workspace; the iPhone probes the revision on foreground, uses minimal acknowledgements, and batches workout uploads (20 s quiet, 90 s maximum, immediate on finish, discard and background). Requests without the flags behave exactly as before, so the shipped 13 November build and the web client are unaffected. Each logged set now writes the local snapshot once; the recovery copy refreshes on workout start, finish, discard and background.
- **Apple Watch:** a Watch that ends a workout out of range no longer leaves the iPhone stuck recording; failed Finish or Discard commands are surfaced after the workout closes and are tied to the recording they belong to, as is the final Watch summary; sending resumes after automatic reconnect; WatchConnectivity activation waits at most 5 seconds; a crash during save recovers with the real end time; a summary value outside range no longer crashes the iPhone.
- **Launch and storage:** an unreadable store shows FORMA's own message and offers export of the preserved copies before an all-or-nothing set-aside; launch while the phone is locked waits for unlock instead of failing and no longer ends the Live Activity; the app is covered in the app-switcher snapshot; hosted XCTest runs use isolated storage and an unroutable account origin in Debug only.
- **Workout engine and UI:** rest after a set follows the web (exercise rest, else session rest, without overwriting the session rest); a Lock Screen completion can no longer be undone by an in-app tap; measurement input refuses grouping separators, exponents and leading plus signs, normalises -0 and caps each side at 50 reps; the Live Activity countdown after "+15 s" and re-enabling Live Activities in Settings are fixed; rest reminders are serialised; test hooks are Debug-only; VoiceOver wording, Dynamic Type wrapping, guide Markdown rendering and media credits are corrected; Today's weekly count includes a workout as soon as it finishes.
- **Server and operations:** `/readyz` fails when the runtime role lacks a table grant; housekeeping now runs hourly so the Privacy Policy's 30-day and 2-day retention periods are enforced; failed rollbacks discard the connection and keep the original error; new tests cover the runtime role's privileges and the grant file.
- **Legal and privacy:** Privacy Policy 1.5 (coach tokens and AI tools, scope extended to the iPhone and Watch apps, Health, widgets and the Live Activity), Terms 1.1 (third-party content stays under its own licences: CC BY-SA, CC BY, CC0, the Unlicense, SIL OFL, US government works), in-app notice 1.1, accurate HealthKit purpose strings, Other User Content in the privacy manifest, and the `UserDefaults` reason `CA92.1` for the new Watch recording marker (checked with `nm -u` on a Release build; only the widget uses the file-timestamp API). 61 exercise guides lost medical, rehab, fat-burn and calorie claims or gained missing steps and water-safety notes; credits are intact. The web app's legal pages and a new `#support` page render even when the session check fails.
- **Release configuration:** build number 2 on every target; extension `Info.plist` keys completed; `scripts/check-ios-widget-bundle.py` now checks the Watch app, companion ID, privacy manifests, version parity, debug entitlements and Required Reason symbols per target, with explicit failures instead of `assert`.
- **Files:** 146 files changed across `server/`, `src/`, `worker/tests/`, `ios/`, `scripts/`, `unit/`, `tests/`, `docs/`, `.claude/agents/`, plus regenerated `ios/FORMA/Resources/` and catalogue data; the full list is in the release ledger and `git diff --stat origin/main`. Also `CHANGELOG.md` and `AGENT.md`.
- **Verification:** baseline on unmodified `main`: lint, format, typecheck, docs, both builds, `test:unit` 165/165, `test:worker` 44/44, `test:operations`, `test:server` 104/104 (disposable PostgreSQL 18.7, Homebrew, port 55432), `swift test` 196, contract checks, `test:browser` 561/561 and `test:browser:production` 175/175 all passed. On the integrated tree before the review-round fixes, every non-browser check passed (`test:server` and the rest), plus `test:browser` 561/561 and `test:browser:production` 175/175. That run's account suites are void: the Mac slept overnight mid-test and the run was stopped. On the final tree (`030ca7e`): `test:unit` 185/185 and `swift test` 223/223 passed; the full gauntlet including both account suites was re-run under `caffeinate` (results in the release ledger). The iOS app compiled for Debug testing, Release and watchOS; FORMAAppTests and FORMAUITests were not run (no simulator by owner rule, and device runs are pending).
- **Not run or not done:** no physical-device test (the Apple Watch Ultra 3 was unavailable; the iPhone Air is connected but the device plan has not been executed); no signed Release archive, export or Apple validation (no Apple Distribution certificate in the local keychain; no App Store Connect record); no staging or production deploy; nothing pushed or merged.
- **Follow-ups and owner decisions:** release the API (sync flags, coach boundary, readiness, housekeeping) to production before the 1.0.0 (2) app, after a verified backup; set Privacy Policy 1.5's effective date at deploy after notifying members; counsel review of the CC BY-SA guides, US state age-assurance laws, the OAIC Children's Online Privacy Code (due 10 December 2026), EU trader status and the new policy wording; the native "re-tick keeps the running rest" difference from the web (deliberate, R-01) and the rest-ring span with out-of-order sets (needs a schema field, R-03); main's CI is red on an intermittent `tests/routine-preview.spec.js:271` failure that passed locally; the iOS workflow does not run on pushes to `main` or build Release; the hosted XCTest suites must not run on the owner's iPhone until the device plan's preconditions are met. CLAUDE.md still says "Not an App Store release" and describes staging, which was retired on 18 November (the owner's branch holds that record). Not deployed.


### Raouf: 2026-11-14 — Dependency updates merged

- Scope: `ops/Dockerfile`, `package.json`, `package-lock.json`, `server/tests/auth.test.ts`.
- Summary: Merged Dependabot PR #40 (API image base `node:26.12.1-bookworm-slim` to `node:26.13.0-bookworm-slim`, digest-pinned) and PR #46 (`better-auth` 1.7.12 to 1.7.20, `fastify` 5.12.7 to 5.12.8, `lucide-react` 1.61.0 to 1.71.0, `motion` 14.6.0 to 14.12.0). Better Auth after 1.7.12 reports a replayed email-change link as `error=INVALID_TOKEN` rather than `USER_NOT_FOUND`; the auth test now expects the new code.
- Verification: every CI check passed on both PRs before merge. The native iOS job needed reruns on PRs #46 and #50 and the development browser suite one rerun on #40; the failures were in different simulator and browser tests each time, in code the PRs did not change.
- Not done: no staging or production deploy. Better Auth 1.7.20 adds a runtime schema check (`advanced.database.validateSchema`); confirm sign-in works on staging under the restricted database role before the next API release.
- Open: PR #47 (development dependencies, including Playwright 1.65.0) stays unmerged; `tests/accounts-ui.spec.js:19` crashes the page in Firefox in two runs.

### Raouf: 2026-11-14 — Documentation audit and branch clean-up

- **Scope:** the owner asked for every finished branch to be merged or removed safely and for the documentation to be audited so an outside technical reviewer can read the repository cold.
- **Summary:** added a documentation index (`docs/README.md`) that separates reference pages from dated records, and rewrote the top of `README.md` around a status table, the architecture and what CI checks. Corrected statements that had drifted from the code: the coach-token step-up and the native iOS request path in the API reference, the Worker running first for every request, twelve responsive widths, EDGE-09, the missing `typecheck`, `test:operations` and `test:accounts:production` commands, the animation count wording, and the six migrations. Marked the browser-only October records and the first native milestone records as historical, replaced "this branch" wording, and removed notes that only made sense inside an agent sandbox. The hand-kept `native-privacy.md` said Watch heart rate and energy never enter FORMA records; the app's notice in `legal.json` and the code have saved a per-workout summary since 2 November, so the copy now carries the generator's wording. The native README states the 1.0 status and the release bundle identifier. An unfilled `FINAL_DEVICE_OUTCOME_PENDING` marker in the 5 November entry now says the outcome was not recorded.
- **Repository:** 25 local branches, 10 merged remote branches and 25 worktrees were removed after checking each against `main`. Six `fix/ios-audit-*` slice branches and `backup/ios-audit-integration-wip` were not ancestors of `main`; each slice diff matched its squash commit and the backup tip tree equals `81ee7e0` on the merged integration branch. A bundle of every ref was written outside the repository first. PR #49's Security scans failed on one gitleaks false positive (an API image tag in the release record); its exact fingerprint is in `.gitleaksignore`. The repository description, homepage and topics are set.
- **Reviewer-facing additions:** `README.md` carries CI badges and a tracked screenshot from the 5 November release evidence. `.github/` gains a pull request template and a bug report template with a private security contact link. Private vulnerability reporting is now enabled on the repository, so `SECURITY.md` and `CONTRIBUTING.md` name that route directly.
- **Repository settings:** Dependabot alerts and security updates are on; secret scanning and push protection were already on. A ruleset blocks deletion of and force pushes to `main`. Merged branches are deleted automatically, and the unused wiki and projects tabs are off. `CODE_OF_CONDUCT.md` adopts the Contributor Covenant 2.1 by reference and `.github/CODEOWNERS` names the maintainer. The workflows already pinned actions by commit and ran with read-only permissions, so they were not changed.
- **Files:** `README.md`, `SECURITY.md`, `LICENSE`, `CODE_OF_CONDUCT.md`, `.github/CODEOWNERS`, `CONTRIBUTING.md`, `.github/PULL_REQUEST_TEMPLATE.md`, `.github/ISSUE_TEMPLATE/`, `docs/README.md` (new), `docs/qa/README.md`, `docs/architecture.md`, `docs/testing.md`, `docs/getting-started.md`, `docs/deployment.md`, `docs/user-guide.md`, `docs/verification.md`, `docs/audit-fixes.md`, `docs/backend-audit.md`, `docs/frontend-design-audit.md`, `docs/research.md`, `docs/live-catalog-release.md`, `docs/accounts/README.md`, `docs/accounts/api.md`, `docs/accounts/release-readiness.md`, `docs/legal/README.md`, `docs/security/README.md`, `ios/README.md`, `ios/FORMA/Resources/native-privacy.md`, `ios/docs/app-store-submission.md`, `ios/docs/apple-watch.md`, `ios/docs/app-review-matrix.md`, `ios/docs/privacy-inventory.md`, `ios/docs/verification.md`, `.gitleaksignore`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** `npm run docs:check` passed (196 Markdown files); a separate script checked 3,524 relative links and anchors with none broken; `npm run test:unit` passed 165 of 165; `node scripts/build-ios-resources.mjs --check` verified six native resources; gitleaks over all history found no leaks. Prettier was run on the Markdown files that were already formatted. Not run locally: lint, typecheck, server, Worker, browser and iOS suites, because no code changed; CI runs them on the pull request. External links were not fetched.
- **Follow-ups:** the owner chose an all-rights-reserved notice, added as `LICENSE`; third-party material keeps its own licences. `docs/legal/README.md` now says that no lawyer's review is recorded and that one is due, since accounts are already public. `ios/FORMA/Resources/README.md` no longer says "development build"; it and `native-privacy.md` are still copied into the app bundle by the `FORMA/Resources` resources phase, which is harmless but could be excluded in `ios/project.yml` with a device build to confirm. Two rule-of-thumb notes for later sessions: audit folders with a `MODIFIED_FILES.json` pin file checksums, so their files are not edited; and the secret scan reads every branch, so a false positive on one open branch fails the scan on all open pull requests until its fingerprint reaches `main`. Dependabot PR #46 fails `test:server` with a Better Auth schema mismatch and needs a migration, not a merge. Not deployed; documentation only.

### Raouf: 2026-11-13 — Release the 1.0 back end to staging and production

- **Scope:** owner authorised merging PR #48 and releasing to production
  after green CI, staging first.
- **Summary:** PR #48 merged as `3a2f2fc`. API image
  `forma-api:app-store-20261113-191b4a7` and the matching website are live in
  both environments. The API now accepts an Apple Watch summary on a finished
  workout, which the iOS 1.0 build sends. Production had been on
  `reconcile-20261109-8d0244e`, not the 5 November image an earlier note in
  this session assumed, so the PR #44 hardening was already live.
- **Files:** `docs/qa/app-store-1.0-2026-11-13/README.md`,
  `ios/docs/app-store-submission.md`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** see the release record: green CI on `b659ad6`, backups
  before and after in each environment, unchanged row counts and unrelated
  containers, healthy monitors, a no-write schema probe inside each API
  container, and byte-identical production assets. No signed-in hosted
  journey, restore drill or alert test was run.
- **Follow-ups:** **do not roll the API back** once a member has synced a
  Watch summary; older images reject the field. Open: hands-on Watch checks,
  the App Store Connect record, screenshots and upload. PRs #43 and #37 were
  marked merged by GitHub; #38 was closed as superseded (its commits reached
  `main` through #48). This record is PR #49. The iPhone Air and the Apple
  Watch Ultra 3 both run 1.0.0 (1) built from `integ/app-store-1.0`; the
  Watch was re-paired in Xcode after RemotePairing 1035, and the
  `app-store-connect` export created the distribution certificate and store
  profiles for all four bundles.
- **Durable rules from this release:** check the image tag on the host
  before describing a release's size (the logs lagged the host by one image);
  after merging branches that both changed the tab bar or accessibility
  roles, run the account and UI suites before trusting unit results; a run
  cancelled at the job limit is not a pass, so raise the limit and rerun.

### Raouf: 2026-11-13 — Give the Verify job 100 minutes

- **Scope:** both CI runs of `191b4a7` were cancelled at the 70-minute limit.
- **Summary:** every step passed up to the last one, the production-built
  account browser suite, which was still running when the job hit its limit
  (dev browser suite 27 minutes, production smoke 8, account suite 18). The
  merged branches added tests; the limit is now 100 minutes. This supersedes
  the 70-minute note in the 2026-10-2x entries. No assertion, retry or timeout
  inside a test changed.
- **Files:** `.github/workflows/ci.yml`, `CLAUDE.md`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** Native iOS run 43326656468 passed on `191b4a7`, including
  the offline delete UI test fixed in the previous entry. The Verify job has
  not passed yet; a cancelled run is not a pass.
- **Follow-ups:** not merged, not deployed.

### Raouf: 2026-11-13 — Fix two tests the 1.0 merge left out of step

- **Scope:** CI on PR #48 failed in three places.
- **Summary:** two were tests written against one side of the merge. The
  coach-token step-up test (from PR #43) looked for the issued token as a
  `status`; the 5 November audit made it a named `group`, so the token was
  issued and the test could not see it. The offline delete UI test (from the
  5 November audit) scrolled with bare swipes; with PR #43's floating tab bar
  the tap did not open the alert, so it now uses `revealTrainingControl`, which
  keeps a row clear of the bar. The third, a Firefox `routine-preview`
  reduced-motion test, failed in one of two runs of the same commit.
- **Files:** `tests/accounts-sign-out.spec.js`,
  `ios/FORMAUITests/OfflineWorkoutTests.swift`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** the account test reproduced and then passed locally on
  PostgreSQL 18.4, `accounts-chromium` 42/42; `test:server` 104/104; dev
  browser suite on Chromium 187/187; `build-for-testing` succeeds. The UI test
  change is not run locally (no simulator use); CI decides it.
- **Follow-ups:** not merged, not deployed. Durable rule: after merging
  branches that both touched the tab bar or status roles, run the account and
  UI suites before trusting unit results.

### Raouf: 2026-11-13 — Merge PR #43 into the 1.0 branch and export for the App Store

- **Scope:** owner asked for the open iOS PRs (#43, which contains #37 and
  #38) to be in the first App Store build, and for a distribution export.
- **Summary:** `integ/app-store-1.0` merges `integ/audit-2026-11-02` into
  `fix/app-store-readiness`. Fifteen conflicts with the 5 November audit are
  listed in the merge commit. The app privacy manifest now declares Health
  data, because a finished workout's Apple Watch summary syncs to the account.
  `check-ios-widget-bundle.py` takes the expected required-reason APIs per
  extension (the widget declares `C617.1`, the Live Activity none).
- **Files:** the merge, `ios/FORMA/Resources/PrivacyInfo.xcprivacy`,
  `ios/FORMAAppTests/{WatchWorkoutCoordinatorTests,AccountLifecycleTests}.swift`,
  `scripts/check-ios-widget-bundle.py`, `ios/docs/app-store-submission.md`,
  `AGENT.md`, `CHANGELOG.md`.
- **Verification:** lint, `format:check`, typecheck, `docs:check`, build,
  `test:unit` 165/165, `test:worker` 44/44, `swift test` 156 core tests,
  `build-for-testing` for the app and every test target, signed Release
  archive on Xcode 27.2, `check-ios-widget-bundle.py` on the archive, and an
  `app-store-connect` export (distribution-signed `.ipa`, not uploaded).
  Installed on the iPhone Air. Not run: `test:server`, `test:accounts` and
  browser suites (no local PostgreSQL), `test:operations`, simulator app and
  UI tests, anything on the Watch (RemotePairing 1035).
- **Follow-ups:** not pushed, not deployed. **Release order:** the app now
  sends the `watch` summary, which `main`'s `src/storage.js` does not accept,
  so the API and Worker from this branch must reach staging and production
  before the app goes to review; that also publishes Privacy Policy 1.4. The
  account verdict has been GO since 13 October 2026
  (`docs/security/release-security-verdict.md`); the older no-go note is
  superseded.

### Raouf: 2026-11-13 — App Store readiness fixes

- **Scope:** native app submission audit against Apple's pages as read on
  13 November 2026; code-side fixes only. Nothing uploaded or declared to Apple.
- **Summary:** the in-app privacy notice no longer calls itself a development
  build or prototype (App Review 2.2) and is version 1.0; the app declares
  `ITSAppUsesNonExemptEncryption` false; the marketing version is 1.0.0. A
  unit test rejects unfinished-build wording in the notice.
- **Files:** `scripts/build-ios-resources.mjs`, `unit/ios-resources.test.js`,
  `ios/FORMA/Resources/{legal.json,native-privacy.md,resource-manifest.json}`,
  `ios/FORMA/Info.plist`, `ios/FORMA/Features/YouView.swift`, `ios/project.yml`,
  `ios/docs/app-store-submission.md`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** `unit/ios-resources.test.js` 14/14, `docs:check`,
  `swift test` 146 core tests, signed Release archive on Xcode 27.2 inspected
  (key, version, wording, manifests, Watch architectures) and installed on the
  iPhone Air. App and UI test targets not run. Watch install blocked by
  RemotePairing 1035.
- **Follow-ups:** `ios/docs/app-store-submission.md` lists what remains: Watch
  hardware checks, the accounts go or no-go, PRs #43, #37 and #38, distribution
  export and the App Store Connect entries.

### Raouf: 2026-11-09 — Reconcile the 5 November release with main

- **Scope:** before redeploying `main` after PR #44, the hosts were checked
  read-only. Both environments run frontend `af8f476` and API image
  `2127081`, commits on `fix/tunnel-monitor-readiness` that were pushed after
  PR #39 merged and never reached `main`. Deploying `main` would have rolled
  them back.
- **Summary:** merged that branch into `main`'s tip. Seven code conflicts
  were resolved keeping both audits' fixes (the merge commit lists each), and
  the 5 November release entry and its evidence folder
  (`docs/qa/frontend-audit-2026-11-05/`) were committed from the local
  checkout. One gitleaks false positive (a commit hash under
  `apiImageSource`) gets an exact fingerprint.
- **Files:** `src/account.css`, `src/styles.css`,
  `src/components/{Account,HistoryEditor,Library,Routines,Workout}.jsx`,
  `docs/qa/frontend-audit-2026-11-05/`, `.gitleaksignore`, `AGENT.md`,
  `CHANGELOG.md`.
- **Verification:** lint, `format:check`, typecheck, `docs:check`, build,
  `test:unit` and `test:worker` pass locally. The first CI run failed one
  5 November test on all three browsers: `hold-owner-lifecycle.spec.js`
  matched the picker button by its old exact name, and PR #44 had appended
  muscle and equipment to those names. The test now uses PR #44's
  `/^Replace with <name>,/` pattern. Then, locally on PostgreSQL 18.4:
  `test:server` 102/102, `accounts-chromium` 41/41, and the ten test files
  that came only from the 5 November branch (Chromium) pass.
- **Rule learned:** when two branches each touch shared UI, also grep the
  other side's tests for accessible names this side renamed. CI stops at the
  first failing browser step, so a stale locator hides every later suite.
- **Rule learned:** before any deploy, compare the hosts' `IMAGE_TAG` and the
  live Worker source with `main`. A release pushed to an already-merged branch
  is invisible from `main`.
- **Follow-ups:** not deployed yet. The release is an API image and Worker
  release, staging first, per `docs/audits/backend-2026-11/CHANGE_SUMMARY.md`.

### Raouf: 2026-11-09 — Backend audit and hardening

- **Scope:** audit of `server/`, `worker/`, `ops/` and the backend tests by six
  parallel auditors, with lead verification, four implementation agents and
  two independent reviewers. Report pack: `docs/audits/backend-2026-11/`.
- **Summary:** no P0 and no authentication bypass was found. Fixed:
  - **Outages:** a session-store outage is now 503, not a sign-out 401.
  - **Coach data:** coach edits must confirm discarding a workout in progress
    (`removesActive`). A token revoked mid-upload cannot commit.
  - **Credential lifecycle:** password reset or change and sign-out-everywhere
    revoke coach tokens and trusted devices.
  - **Auth mail:** it runs in the background in production (removing the
    timing oracle), and a failed send refunds the mail budget.
  - **Throttle:** a reserved sign-in is refunded if the handler throws.
  - **Monitoring:** `/readyz` checks the database, and the monitor probes it.
    A wedged API no longer blinds the monitor, and alert failures keep state.
  - **Migrations:** they fail fast on lock waits and refuse missing or
    misordered files.
  - **Export:** it returns the stored copy.
  - **Performance:** the save fingerprint is canonical JSON (concurrent saves
    p95 −27–30% and throughput +37–39% in the benchmark).
  - **Config:** production refuses placeholder, reused or low-entropy secrets.
  - **Gateway:** anonymous large bodies are capped and the link exemption
    needs a navigation. Untyped bodies, upstream 5xx details and nameless
    cookies are refused, `/api` matching is exact and aborts propagate.
- **Files:** `server/{app,auth,throttle,config,index,schema,workspace,workspaceRoutes,migrate,coachTokens,coachRoutes}.ts`,
  `worker/index.ts`, `wrangler.jsonc`,
  `ops/{account-operations.py,edge-monitor.mjs,restore-postgres.sh}` and
  their tests (three new server test files, one new Worker file).
  `scripts/bench-workspace.ts`, `src/components/Account.jsx` (copy),
  `docs/accounts/api.md`, `docs/security/authentication.md`, `CLAUDE.md`,
  `CHANGELOG.md`, `AGENT.md`, and `docs/audits/backend-2026-11/*`.
- **Verification:**
  - Static checks: lint, format, types, docs, `build:server` and
    `git diff --check` pass.
  - Backend suites: server 101/101 on PostgreSQL 18.4 (baseline 76), Worker
    43/43 (baseline 35), operations 14 Python + 9 Node, unit 160/160.
  - Account journeys: 110/110 and 110/110.
  - API image: builds, runs as UID 10001, and every module loads.
  - Regressions: new tests fail on the baseline (9 of 10 eligible server
    cases; all 8 Worker cases).
  - Not run: Semgrep, gitleaks and OSV (CI), and iOS tests (no iOS change).
- **Rules learned:**
  - Test schemas must apply every migration production has (0005/0006
    included), or cross-table hooks fail only in tests.
  - Coach `429` bodies are pinned to `{ "error": "rate_limited" }`.
  - `/readyz`, not `/healthz`, is the readiness signal. The container
    healthcheck stays on liveness.
  - The member-save fingerprint relies on zod emitting keys in schema order;
    keep `dataSchema` free of record and passthrough types, or revisit it.
- **Follow-ups:**
  - Not deployed. This is an API image and Worker release, staging first. Run
    the ledger and `.env` checks in `CHANGE_SUMMARY.md` first, then install
    the monitor script after the API.
  - Open items D-01 to D-17, notably: 2FA disable and email change need
    step-up UI on web and iOS; per-table runtime grants; and the shell
    restore helper's signature check.

### Raouf: 2026-11-09 — Web frontend audit and remediation

- **Scope:** audit of the whole web app (`src/`, `index.html`, Vite config,
  browser tests), fixing verified defects without changing the visual identity,
  data formats, the API or `ios/`. Report pack:
  `docs/audits/web-frontend-2026-11/`.
- **Summary:**
  - **Data safety:** a running timed hold survives leaving the workout screen,
    and a second hold cannot replace it. Session notes save after a 700 ms
    pause, on blur and on unmount, not once per keystroke (one cloud PUT per
    character in account mode).
  - **Cloud sync:** cloud requests time out after 45 s, including the body read.
    A stalled save becomes a retryable offline state with the same operation
    ID. "Retry" re-reads the cloud when nothing is queued.
  - **Sign-out and dialogs:** every sign-out entry point warns while edits are
    unsynced. Dialogs no longer close when a text selection ends on the
    backdrop.
  - **Coach tokens:** the plaintext is cleared on leaving Security and is not
    announced.
  - **Accessibility and layout:** set rows fit at 320 px. Accessible names
    contain their visible text. Field borders and focus rings reach 3:1.
  - **Bundle:** the startup bundle drops exercise `description` previews
    through a browser-only Vite transform: 560.3 to 443.8 KB gzip.
- **Files:**
  - Components: `src/App.jsx`, `src/components/{Account,ActionsMenu,ErrorBoundary,ExercisePicker,GuideInstructions,HistoryEditor,HoldTimer,Library,Navigation,Overview,RoutineCardOrder,RoutinePrescription,RoutinePrescriptions,Routines,SavedField,UI,Workout}.jsx`.
  - Modules: `src/account/{cloudRepository,signOutGuard}.js`,
    `src/fieldNames.js`, `src/progressSummary.js`.
  - Styles: `src/styles.css`, `src/account.css`, `src/workout-history.css`.
  - Build: `scripts/vite-lean-catalog.mjs`, `vite.config.js`.
  - Unit tests: `unit/{cloud-repository,progress-summary,lean-catalog,sign-out-guard}.test.js`.
  - Browser tests: `tests/web-audit-2026-11.spec.js`, plus accessible-name
    updates in existing specs.
  - Docs: `docs/audits/web-frontend-2026-11/*`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** lint, format, types, docs and the build pass, and unit tests pass
  160/160.
  - Dev browser suite: Chromium and Firefox are complete and green after the
    rest-bar fix. WebKit is 173/174, with the failure passing 9/9 on rerun.
  - Production smoke: 175/175. Account suites: 110/110 and 110/110, at
    `b880d05` and again on the final branch.
  - The 5 browser and 5 unit regressions fail on the baseline.
  - Lab startup: throttled LCP 5,212 → 4,736 ms and JS transfer 561,573 →
    446,053 B, which is still above the 2.5 s LCP target.

  Details are in `docs/audits/web-frontend-2026-11/`.
- **Rules learned:**
  - `src/exerciseLoad.js` and `src/routineProgramming.js` are inputs to
    `ios/FORMA/Resources/resource-manifest.json`, so editing them means
    regenerating native resources. Put UI-only helpers in UI modules such as
    `src/fieldNames.js`.
  - In the browser bundle, catalogue rows have no `description`; read
    technique text from `instructions.json` through `GuideInstructions`.
  - Keep axe's `wcag21a` tag in accessibility specs; without it, 2.5.3 is
    never checked.
  - Sign-out goes through `confirmUnsyncedSignOut`.
- **Follow-ups:** not deployed. This is a frontend-only release (staging Worker,
  then production Worker); no API image or migration. Open items D-01 to D-11
  are in `docs/audits/web-frontend-2026-11/AUDIT.md`. The most valuable are
  keeping unsaved edits across a session expiry, a mid-size WebP tier for guide
  images, and startup LCP under throttling.

### Raouf: 2026-11-05 — Hosted release and final verification

- **Release:** owner-authorized deployment of staging and production account websites/APIs, the operations dashboard and scheduled edge monitor is complete. Frontend source is `af8f476420e2e4451c03ae0537e936eba457c2c7`; both APIs use the verified `2127081` image because backend inputs are unchanged. All four expected Worker versions serve 100%; both APIs and private Tunnel readiness are healthy. Host monitoring/configuration already matched source.
- **Verification:** [CI 41906385541](https://github.com/Raoof128/forma-workout-planner/actions/runs/41906385541) passed 1,404 executions, including 1,125 browser executions, with zero failures/skips/interruption. The narrow-copy regression reproduced 5/5 failures before the fix, passed 5/5 afterward, and the complete account-design suite passed 40/40. Staging and production each passed 44/44 hosted HTTP checks. The release evidence adds 63 reviewed browser screenshots and 21 actual production before/after pairs; six live width checks pass in each deployed environment. Counts include repeated profiles, not unique journeys.
- **Preservation and security:** each API has checksum/signature-verified encrypted off-host backups before and after release, four total; no new restore drill. Existing secrets, row counts, private ports, resource policies, unrelated containers and database volumes are preserved. Temporary deployment tokens and staging Access resources are removed. CI gitleaks/Semgrep found no issues; OSV scanned 498 packages and found no issues in this run, with the existing ignore reported unused. No new dependency, schema migration, production account/training-record mutation or security exception.
- **Physical iPhone:** the outcome was not recorded in this entry.
- **Evidence and delivery boundary:** [release report](docs/qa/frontend-audit-2026-11-05/README.md) and portable receipts retain the failed initial asset probe, disk interruption and source distinctions. The earlier full audit remains a historical snapshot. App Store/TestFlight distribution, physical Watch/Health, minimum-OS runtime and remaining manual/field checks are unverified; no native distribution, merge or release tag. Final delivery changes only project logs and release evidence, with unchanged application/test/configuration inputs.

### Raouf: 2026-11-05 — Narrow account introduction release correction

- **Scope and fix:** live staging review reproduced the decorative F covering two supporting-copy lines at 320 px. `src/account.css` reserves paragraph space only through 540 px; the full wording, emblem, headline, form controls and desktop presentation remain.
- **Regression:** `tests/accounts-design.spec.js` checks loaded-font text-line rectangles against the actual emblem at six phone widths, plus copy and control containment. All five profiles failed on the original CSS, then passed after the correction; the complete account-design suite passed 40/40 in 61.8 seconds. Existing assertions and timeouts are retained.
- **Release state:** initial source `2127081` passed complete CI and was deployed to the staging API/Worker with verified signed backups and 44 HTTPS checks. The additional CSS correction needs its own committed-source CI and staging verification before production. Backend image inputs, schema, secrets and production records are unchanged; final deployment evidence will be recorded separately.

### Raouf: 2026-11-05 — Completed website audit verification

- **Implementation and provenance:** website changes are in `cc771830b92929485dae5f4fe8297a49df9fa394`; `c247e9e705b462ff9771f5442d17efc0955a22d8` corrects report portability without changing application, test or configuration sources. The final evidence update preserves those tested hashes. Earlier checkpoint notes remain historical.
- **Complete CI:** [run 41840783732](https://github.com/Raoof128/forma-workout-planner/actions/runs/41840783732) passed both jobs and every stage on `c247e9e`: 540 guest development, 175 production smoke, 200 development account and 200 production account browser checks; 151 unit, 35 Worker, 77 PostgreSQL and 8 Python + 8 Node operational tests. Final browser summaries have zero failures, skips or interruptions. CI used Node 24.22.1/npm 11.19.1, Ubuntu 24.04.5 and PostgreSQL 18.4.
- **Local verification:** development and production account matrices each passed 200/200 across five profiles, with zero failures/skips/retries; the separate current WebKit gate passed 40/40. All 188 scoped account inputs remained unchanged. Local PostgreSQL 18.6 passed 77/77, and the canonical 193 application/test/configuration inputs match the tested code. The six ignored report-log links were replaced with tracked, sanitized result receipts; an index-only check reproduced the six missing targets and then passed all 166 Markdown files.
- **Security and integrity:** CI gitleaks found no leaks; Semgrep reported zero findings from 226 rules over 128 files. OSV used the existing single-advisory exception, not an unfiltered zero-vulnerability result. No new dependency, exception, schema migration, historical ID or unit change was introduced. The ledger reconciles 1,214 inputs and 243 complete authored reviews, with 627 full raster decodes and 22 full video decodes/6,924 frames; generated evidence and source review are distinguished.
- **Visual and measured results:** 318 primary product screenshots and 30 comparison sheets support the final critique; 88 account width/internal-bound states pass. The final committed-source lab uses 20 production journeys and six React profiles without browser errors. Median mobile lab LCP is 3.92 seconds in both builds; main JavaScript grows by 2,229 bytes. No speedup, field INP, FPS, energy or leak claim is made; the large payload remains a documented performance concern.
- **Physical iPhone completion:** the separately signed, isolated iPhone Air suite passed 164 tests with two intentional personal-device safety skips and no failures, plus three Light tours. There are 32 matched Light/Dark screenshot pairs and actual CPU/memory/clock samples. Ordinary app/widget/Watch compilation passed unsigned. Original phone applications, records, accounts and security/settings were preserved. Physical Watch/Health/system placement, minimum-OS runtime, complete assistive technology and distribution gates remain documented; App Store release remains NO-GO.
- **Cleanup and delivery boundary:** the exact private PostgreSQL cluster and all owned browser/API/preview services are stopped. Docker's API remains unavailable, so cleanup of the earlier known audit container is unverified; no global process or unrelated service was forced. No merge, deployment, Store action, production-member mutation or real training-record overwrite occurred. Final reports retain failed/interrupted attempts and distinguish code verification from unperformed production/physical-web acceptance.

### Raouf: 2026-11-05 — Website implementation checkpoint

- **Scope:** continued the supplied FORMA website audit and preserved the completed native iPhone evidence from 4 November. The user explicitly authorized committing and pushing all task changes; this checkpoint does not merge or deploy.
- **Implementation:** retained account drafts and explicit conflict intent; correct read/write retries; protected pending routine/history/order changes; Unicode-safe first workspace; delayed and explicit Skip focus; Safari dialog/drawer focus; live reduced motion; readable narrow measurements, Security controls and tablet authentication. Existing training IDs, schema, units, fonts, artwork, drag behavior and security boundaries remain.
- **Verified:** final lint, formatting, type and documentation checks pass. Unit 151, Worker 35 and isolated PostgreSQL 18.6 server 77 pass. Narrow Security/auth regressions pass all five profiles; extended 88-state geometry passes. Latest Skip-after-retry and four-route start-readiness checks each pass all three desktop engines. Existing assertions/timeouts were retained; the old start case gained an explicit ready-heading wait before its unchanged persisted-data assertion.
- **Broad test checkpoint:** the first complete guest attempt was 512/519. A later 540-case attempt stopped at 271 passes, one confirmed test-readiness failure, one interruption and 267 unrun before the final Skip correction; it is not a full current-source pass. The earlier account development attempt was 189/190. Repository CI and final local 200-case development/built account matrices remain to be completed and recorded.
- **Evidence:** 1,214 scoped inputs, 243 complete authored reviews, 627 raster decodes and 22 complete video decodes. The visual package contains 318 product screenshots plus separate comparison sheets/intermediate frames. Complete paired performance samples exist for the CSS freeze; a final bundle measurement follows the last focus callback change. No speedup, physical Safari or production-release claim follows.
- **Physical iPhone completion:** isolated signed iPhone Air build: 164 passes, two intentional safety skips, zero failures; 32 matched Light/Dark screenshot pairs. Ordinary app/widget/Watch compilation passed unsigned. Existing phone data/settings remain untouched; device, launch-metric and distribution limits remain documented.

### Raouf: 2026-11-04 — Website frontend audit and completed iPhone evidence

- **Scope:** execute the supplied website master audit with the existing FORMA design, training contracts and account security. The earlier native checkpoint was committed and pushed as `3c27308`; this follow-up records the completed physical evidence and website work.
- **Changes:** preserve profile drafts during acknowledgements and refresh; distinguish read reconnection from exact pending-write retry; protect submitted routine/history drafts; confirm routine order only after persistence; make initial workspace names Unicode-safe. Improve delayed heading focus, live reduced motion, phone workout rows, account typography/tablet layout and storage copy. No new dependency, schema migration, exercise-ID/unit change or deployment.
- **Native completion:** the isolated iPhone Air run finished with 164 passes, two intentional personal-device skips and zero failures. There are 32 matched Light/Dark screenshot pairs with metadata removed without changing pixels, plus measured metrics. The ordinary app, widget and Watch compile passed unsigned. Incomplete launch measurements, existing keyboard frame warnings and untested device surfaces remain documented.
- **Website verification checkpoint:** clean pinned install, static checks, 151 baseline unit tests, 35 Worker tests, 77 final PostgreSQL tests and 30 new cross-engine browser checks pass. Full final browser/account matrices, paired performance, final visual critique and inventory reconciliation are in progress and are not claimed complete here.
- **Evidence and boundaries:** `docs/audits/forma-web-frontend-2026-11/` and `ios/docs/audits/native-frontend-2026-11/`. All account data is synthetic and isolated. Production member data, original iPhone application data and device security/settings remain untouched. Commit/push is explicitly authorized; no merge, deployment or Store action.

### Raouf: 2026-11-04 — Native audit and isolated iPhone verification

- **Scope:** read the supplied native master prompt, add physical testing authorization,
  reconcile 384 baseline scoped paths (372 native) and three added native source/test
  files, preserving existing logs and all guest/member training contracts.
- **Changes:** owner-bound and duplicate-safe Live Activity actions; post-queue account
  removal checks and exact damaged/recovery artifact cleanup; retained profile drafts
  and correct retries during account updates; truthful sync/haptic, motion, week-boundary,
  Watch/Health and privacy-manifest behavior. Device fixtures preserve the paired Watch,
  active keyboard and personal Home Screen/settings. No new runtime dependency.
- **Verification:** 146 core + 38 surfaces package tests; 1711 fresh Swift exports;
  151 JS + 35 Worker tests, resource/build/static checks pass. Separately signed iPhone
  Air audit build and bundle checks pass; all 139 final hosted app tests pass. Initial
  baseline selected run was 129/130; the keyboard fixture was diagnosed and then passed
  unchanged product validation. The final 27 UI cases and matching Light/Dark captures
  are still running at this owner-requested commit checkpoint, not claimed green.
- **Evidence:** `ios/docs/audits/native-frontend-2026-11/` contains source ledger,
  reviewed synthetic physical screenshots, performance samples, prompt and explicit
  runtime limits. Original app data/Keychain/App Group and device settings untouched.
- **Follow-ups:** record final physical UI/appearance results; iOS 17, physical Watch,
  actual locked ActivityKit/Health/privacy/assistive-technology/energy and distribution
  gates remain. Owner separately authorized commit/push on 4 November; no merge,
  deployment, TestFlight or App Store action.

### Raouf: 2026-11-04 — iOS and watchOS front-end audit fixes

- **Scope:** fix the 2 November front-end audit
  (`ios/docs/audits/frontend-2026-11-02/`, 14 high, 51 medium, 93 low) in eight
  slices, merged on `integ/audit-2026-11-02`.
- **Summary:** Today and start sheet (VoiceOver focus and announcements, Watch
  strip says "Paused"); Plan (an untouched routine no longer asks to discard,
  refused swipes explained, row management); Watch (Health prompt before the
  countdown, session prepared during 3-2-1, summary visible on a dimmed wrist,
  battery fixes); Progress, You and media (3:1 chart contrast, Audio Graph
  descriptor, empty state); workout (Finish as a lime circle with a flag,
  receipt toolbar Done); shell (tab bar steps aside for the keyboard, glass label
  contrast); widgets and Live Activity (deep link into the workout, separate data
  protection); account (`webcredentials` entitlement plus the Worker's
  `apple-app-site-association`, coach-token step-up).
- **Files:** `ios/` app, Watch, widget and package sources and tests;
  `worker/` (AASA route), `server/` (coach-token step-up accepts the password in
  the same request) and the website's account screens; audit reports.
- **Verification:** each slice built for device; package and device test builds
  pass on the merged branch. Not run on the iPhone or Watch yet.
- **Follow-ups:** device checks marked "device" in the reports; Password AutoFill
  and the coach-token step-up need a Worker and API release; a Watch "Now Playing" page was added without being asked
  for (keep or drop); owner decisions in the audit README.

### Raouf: 2026-11-02 — Even workout buttons and Watch animation

- **Scope:** owner said the workout page's Done button was still bigger than the
  others, and the Watch app was too plain and needed animation.
- **Summary:** the workout toolbar is one size again. After merging PR #37/#38's
  work (`feat/ios-site-assets`) into this branch, the toolbar is #37's
  `WorkoutToolbar`; its Finish dropped `.glassProminent` (a larger lime capsule) for
  the standard glass size with a lime label, and the pre-iOS 26 Finish left
  `.confirmationAction`. The keyboard Done is a plain toolbar button; the Watch
  summary's Done is back to the shared 48 pt. The earlier phone build lacked #37/#38
  because this branch started from `main`; they are now merged in, so this PR
  includes them.
  This supersedes the earlier "keep Done large" reading of the ask. New
  `FORMAWatch/WatchMotion.swift`: a lime start disc with rippling rings, a 3-2-1
  countdown (draining ring, a wrist tap per count, tap to skip), a spinning ring round
  the loading heart, a heart that beats at the live heart rate, a flame that jumps when
  energy rises, a breathing pause icon, and a summary seal that draws closed with the
  stats rising in one by one.
- **Rules:** every Watch animation goes through `MotionGate`: none with Reduce Motion
  or on a dimmed (Always On) wrist. The heartbeat is a sleeping loop at the measured
  rate (30–220 bpm) that stops with the view; it runs only while the wrist is raised.
- **Files:** `ios/FORMA/Features/WorkoutView.swift`, `ios/FORMAWatch/WatchMotion.swift`,
  `ios/FORMAWatch/WatchViews.swift`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** iPhone + Watch device build with no warnings; `FORMAAppTests`
  125/125 on the iPhone Air. The Watch animations are not seen on the Watch yet (the
  Mac cannot reach it); battery effect not measured.
- **Follow-ups:** look at the start disc, countdown, heartbeat and seal on the Watch;
  confirm the toolbar on the iPhone.

### Raouf: 2026-11-02 — Apple Watch battery and practice audit

- **Scope:** owner asked for a full audit of the Watch app against 2026 battery and
  watchOS practice. Report: `ios/docs/audits/watch-battery-audit-2026-11-02.md`.
- **Summary:** fixed a real bug in today's summary feature (the final snapshot was
  sent after `session.end()` and could be dropped by the iPhone), added `sentAt` to
  `WatchMetrics` with late/out-of-order handling on the iPhone, cut ordinary sends to
  at least 2 s apart and 2 bpm changes, added a real 20 s heartbeat, removed the unused
  basal-energy read, capped the measuring pulse at 15 s, kept a start-time failure on
  screen, fixed the "ended from iPhone" race, guarded Pause/Resume and refreshed the
  Health-off flags on recovery.
- **Rules:** the Watch must deliver its final snapshot before ending the mirrored
  session (awaited, at most 2 s); the iPhone keeps the just-ended session only to
  accept that snapshot. Freshness is judged from `sentAt`, never arrival time.
  `FORMAAppTests` can run on the iPhone Air with
  `-destination 'id=<iPhone UDID>' -only-testing:FORMAAppTests` (no simulator); it
  caught a missing `import FORMACore` in today's coordinator tests.
- **Files:** `ios/FORMAWatch/{WorkoutManager,WatchViews}.swift`,
  `ios/Shared/WatchWorkout.swift`, `ios/FORMA/App/WatchWorkoutCoordinator.swift`,
  `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`,
  `ios/docs/audits/watch-battery-audit-2026-11-02.md`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** device build (iPhone + Watch) with no warnings; `FORMAAppTests`
  125/125 on the iPhone Air; `swift test` 154/154; `docs:check`. Not measured: battery
  effect and end-of-workout delivery on the Watch.
- **Follow-ups:** device experiment with `prepare()`; on-Watch check of the Stop
  dialog, pulse cap and final summary. No API or website change, so nothing to deploy
  beyond the iPhone app.

### Raouf: 2026-11-02 — Apple Watch collected data deployed

- **Scope:** owner asked to push, redeploy the site and release the API ("you do
  all") for `feat/watch-collected-data` at `55d6dc1`.
- **Summary:** API image `forma-api:watch-summary-20261102-55d6dc1` (linux/amd64,
  user `forma`, archive SHA-256 `1ae08a56…ca06`) built on the Mac and released with
  `docs/qa/holds-timer/api-release.sh`, staging then production; both replace
  `native-ios-20261028-c0883a3` (native iPhone support was already live). No new
  migration (schema still `0006`). Workers: staging `3e2aef47-…`, production
  `ed075a4c-…`. Production now runs a branch that is not merged into `main`.
- **Rules:** the host is reachable as `root` with Sentinel's key
  (`~/.config/sentinel-ssh/keys/portfolio-droplet-root`, host id
  `portfolio-droplet`, pinned host key in Sentinel's config); the `eoiadmin` key is
  not on this Mac. Sentinel itself is read-only and cannot transfer or run a
  release. Rolling back to `native-ios-20261028-c0883a3` is safe only until a
  member's workspace holds a Watch summary: that image rejects the `watch` field.
- **Files:** `AGENT.md`, `CHANGELOG.md`.
- **Verification:** release script on each host: archive hash OK, encrypted signed
  off-host backups before and after, migration no-op, `health=healthy`, counts and
  unrelated containers unchanged, zero API error lines. The staging container's
  validator accepts a `watch` summary in strict mode. Production: site 200,
  `/api/health` 200, anonymous `/api/workspace` 401; the live bundle
  `index-Bq03_fMW.js` contains Privacy Policy 1.4 and the Watch panels. Staging is
  behind Access (anonymous 302, as before). The Watch flow on the owner's iPhone
  and Watch is not yet verified.
- **Follow-ups:** open and merge the PR so `main` matches production; device check
  of the Watch flow while signed in; App Store Connect Health category decision.

### Raouf: 2026-11-02 — Apple Watch collected data, Watch stop choice and loading state

- **Scope:** four owner asks: show what the Watch collected next to the finished
  workout and in Progress, on the iPhone and the website; polish the Watch-connected
  workout screens and keep Done large; one Watch control to pause the recording or
  end the workout; a loading animation while the Watch starts. The owner skipped
  the design questions ("start integrating") and said the Watch must not control
  everything, so it controls only its own recording. Design note:
  `docs/superpowers/specs/2026-11-02-watch-collected-data-design.md`.
- **Summary:** finished workouts gain an optional `watch` summary
  (`elapsedSeconds`, `averageHeartRate`, `maxHeartRate`, `activeEnergyKcal`, whole
  and bounded) in `src/storage.js` and FORMACore, checked by one shared corpus
  (`ios/Fixtures/validation-boundaries.json`, `watchSummaries`). The iPhone stores
  the latest Watch reading at Finish and replaces it with the Watch's final one
  (state `ended`) if that arrives later; a discarded recording (new `discarded`
  flag on `WatchMetrics`) keeps none. The receipt, workout details and Progress show
  it (`WatchSummaryCard.swift`); the website shows it in workout details, journal
  rows and Progress (`WatchSummary.jsx`, `src/watchSummary.js`). Watch: max heart
  rate, a Stop button on the numbers page that asks Pause/Resume or End, a pulsing
  heart while HealthKit starts, restores or saves and "Measuring…" until the first
  heart-rate reading, and Done pinned full width (52 pt) on the summary. iPhone: the
  recording strip is a card that offers Finish once the Watch has ended; the
  keyboard Done is a full 44 pt bold target. Privacy Policy 1.4 and native notice
  0.4 disclose the summary.
- **Rules (supersede the 2026-10-26 Watch entry):** the Watch summary is part of
  the workout record, exports and account sync; individual readings stay in Apple
  Health only. **Release order: API, then Worker, then any iPhone build that sends
  it.** `server/schema.ts` validates strictly, so an older API rejects a workspace
  with `watch` (unknown field) and the iPhone's sync would keep failing; an older
  web bundle validates loosely and would strip it on its next save. The Watch never
  controls iPhone sets, holds or rest timers. Watch summaries are written only by the
  iPhone; the web never creates one.
- **Files:** `src/storage.js`, `src/watchSummary.js`, `src/watch-summary.css`,
  `src/components/WatchSummary.jsx`, `src/components/Insights.jsx`,
  `src/legal/content.js`, `scripts/build-ios-resources.mjs`,
  `ios/FORMA/Resources/legal.json`, `ios/FORMA/Resources/resource-manifest.json`,
  `ios/Sources/FORMACore/{WatchSummary,Models,WorkoutEngine}.swift`,
  `ios/Shared/WatchWorkout.swift`, `ios/FORMAWatch/{WatchViews,WorkoutManager}.swift`,
  `ios/FORMA/App/{AppModel,WatchWorkoutCoordinator}.swift`,
  `ios/FORMA/Features/{WatchSummaryCard,ProgressView,StartWorkoutSheet,WorkoutView}.swift`,
  tests (`unit/watch-summary.test.js`, `unit/ios-validation-boundaries.test.js`,
  `unit/ios-resources.test.js`, `tests/watch-summary.spec.js`,
  `server/tests/workspace.test.ts`, `ios/Tests/FORMACoreTests/WatchSummaryTests.swift`,
  `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`), docs
  (`docs/data-model.md`, `docs/legal/README.md`, `ios/docs/apple-watch.md`,
  `ios/docs/privacy-inventory.md`, `ios/docs/app-review-matrix.md`, `ios/README.md`,
  `ios/FORMA/Resources/README.md`), `CHANGELOG.md`, `AGENT.md`.
- **Verification:** lint, `format:check`, `typecheck`, `docs:check`, `build` pass;
  `test:unit` 156/156; `swift test` 154/154;
  `build-ios-resources --check` and the native contract probe pass; Playwright
  `watch-summary` and `legal` specs pass in Chromium and WebKit (Firefox does not
  launch in this sandbox: not run); `server/tests/workspace.test.ts` 3/3 on a
  disposable local PostgreSQL 15 (the rest of `test:server` needs PostgreSQL 18:
  not run here; Docker was off). iPhone + Watch Debug device build
  (`generic/platform=iOS`) succeeded with no warnings. Browser check in guest mode
  at desktop and 320 px: detail card, journal badge and Progress panel render, no
  horizontal scroll, no console errors. Simulator not used (owner's instruction);
  `FORMAAppTests` were not run. On-device behaviour (Stop dialog, loading heart,
  pinned Done, max heart rate from `HKStatistics`, final-reading replacement) is
  not yet verified on the iPhone Air and Watch.
- **Follow-ups:** owner approval of Privacy Policy 1.4 before any deploy; release
  API then Worker (staging first) before relying on an iPhone build that syncs a
  Watch summary; App Store Connect Health category decision; device checks above;
  PR #37 also edits `ProgressView.swift` and `WorkoutView.swift`, so expect small
  merge conflicts. Not deployed.
### Raouf: 2026-11-04 — OSV exception for a dev-only minimatch advisory

- **Scope:** CI "Security scans" failed on every branch after
  GHSA-g3hv-75wg-m249 (published 2026-10-30) flagged `minimatch` 3.1.5.
- **Summary:** fixed only in 11.0.1; the latest ESLint and its React and jsx-a11y
  plugins still require `^3` or `^10`, so no compatible upgrade exists. It is a
  dev-only lint dependency, pruned from the API image and omitted from the SBOM.
  `osv-scanner.toml` ignores it until 2027-01-04 with that reason.
- **Files:** `osv-scanner.toml`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** local `osv-scanner scan source --lockfile=package-lock.json`
  reports no issues with the exception, one medium without it.
- **Follow-ups:** before 2027-01-04, re-check ESLint's minimatch range and
  remove the exception once 11.0.1+ is reachable.

### Raouf: 2026-11-02 — Tunnel monitor reads cloudflared readiness

- **Scope:** the `tunnel_error` production alert of 2026-11-01 20:55 UTC.
- **Summary:** the monitor flagged any cloudflared `ERR` line in a 5-minute log
  window unless `Registered tunnel connection` was also present, a line written
  only at connect time. One log line raised the signal on three consecutive runs
  and it cleared by ageing out, not by recovery; the API, database and
  `/api/health` stayed healthy. The monitor now asks cloudflared's `/ready`
  (200 only with a registered edge connection) from the API container and
  alerts after two consecutive failures, as the runbook states. Compose pins the
  metrics server to `0.0.0.0:20241` on the internal `tunnel` network.
- **Files:** `ops/account-operations.py`, `ops/test_operations.py`,
  `ops/compose.yaml`, `CHANGELOG.md`, `AGENT.md`.
- **Verification:** ops tests 8/8. Deployed 2026-11-04: `/ready` exited 0 in both
  API containers; the script (SHA-256 `69233fd5…`) replaced the `main` copy in
  `/opt/forma-<env>/operations/` (old kept as `.bak-20261104`) and one manual
  monitor run per environment reported `healthy: true`, `tunnelFailures: 0`.
  The Compose `--metrics` pin applies at the next `cloudflared` recreate.
- **Follow-ups:** confirm `/ready` answers on both hosts before installing the new
  script; the triggering cloudflared log line was not read (container logs are
  outside the read-only observer's roots).

### Raouf: 2026-10-28 — Native account fixes and animated navigation

- **Scope:** finish the local account app review and the owner's chosen SwiftUI
  Liquid Glass bar with icon bounce and scroll collapse.
- **Summary:** preserve edits during downloads and store switches; reject old
  session replies; stop abandoned sync engines; check durable unsent data at
  sign-out; isolate account origins and restrict Debug staging credentials.
- **Files:** native account/app/core/navigation code, app/core/UI tests,
  project, CI, README and `ios/docs/account-review-and-tab-bar-2026-10-28.md`.
- **Verification:** core 138/138, hosted app 13/13, final account UI 3/3 and the
  other 13 UI journeys pass; JS 151/151, Worker 35/35, static/resource checks and
  added-line secret scan pass. Signed Release installed and launched on iPhone.
- **Follow-ups:** live staging/production tests need usable FORMA credentials;
  the Watch rejects the Mac connection and needs companion USB pairing repair.
  No push, backend deployment or store submission.

### Raouf: 2026-10-28 — iOS: native accounts and sync (app half)

- **Account screens:** You › Account offers Sign in and Create account (name,
  email, 15+ character password, the website's two consents), email
  verification with resend, two-step code or recovery code, and forgot
  password (the reset finishes on the website). Signed in: profile (name,
  weekly goal, change email), security (change password, two-step on/off with
  recovery codes, active sessions, coach access), training data and privacy &
  account (sign out, delete account by emailed link).
- **Sync:** the account's workspace downloads on sign-in; every change saves on
  the iPhone first and is then sent. Offline changes wait and retry. A change
  on another device while the iPhone holds unsent edits shows the website's two
  choices (reload cloud data, or keep this iPhone's copy).
- **Phone training:** never merged silently. "Bring your phone training" shows
  counts, requires a saved copy of the account's data, then replaces the
  account's training (the website's import).
- **Storage and privacy:** session cookies live in the Keychain
  (this device only); each member has a separate saved copy; HTTPS only. The
  bundled privacy notice, privacy inventory and privacy manifest describe the
  account data (email, name, workout records and user ID, linked, app
  functionality, no tracking).
- **Not done:** backup-file import (the app has no file reader), live end-to-end
  against production (owner to run after the server release).

### Raouf: 2026-10-27 — iOS haptics for every action that needs one

- **Coverage:** every iOS action that warrants feedback now has a haptic, each
  using the system pattern whose documented meaning fits (HIG Playing
  haptics):
  - `.start` / `.stop` for workouts, holds and rest;
  - `.increase` / `.decrease` for stepped values;
  - `.selection` for changing exercise;
  - a soft or solid impact for reopening or adding a set;
  - `.warning` when an action is refused with a visible reason;
  - `.error` when a change cannot be saved.
- **Routing:** everything goes through one relay (`FormaHaptics.swift`), so
  each haptic is gated by You › Set confirmation haptics and plays only after
  its change has saved.
- **Watch:** now also confirms pause and resume.
- **Still silent:** navigation, tabs, toggles and routine saves, as the HIG
  advises.
- **Sign-in:** native sign-in across web and app has been mapped in
  `ios/docs/native-accounts-findings.md`. Nothing was built yet: it needs a
  new native auth route on the server and owner decisions.
- **Verification:** iPhone and Watch build with no errors.

### Raouf: 2026-10-27 — iOS: purposeful motion (Commit 2)

- **Motion system:** new `FormaMotion` resolves one level (full, minimal or
  off) from You › Motion and the system's Reduce Motion. On iOS 26.4+ it also
  honours Prefer Cross-Fade Transitions. The level comes with shared timing
  tokens. The Motion setting previously changed only a 1% button scale.
- **Workout:**
  - Set completion animates in place after the save commits.
  - The keyboard no longer drops while a set saves.
  - The rest dock slides in and shows a ring counting toward the saved
    deadline. When a rest ends on screen you get one haptic and a VoiceOver
    announcement.
  - The hold bar is smooth, and its digits change once a second instead of
    four times.
  - The receipt has a one-time seal and is the only place the success haptic
    plays. A saved set now gets a light tap.
- **Today, Plan, Progress, You, Watch:**
  - Entrances play once.
  - Start and Resume cross-fade, and Start shows progress at once.
  - Newly completed days fill in the week strip, and today is marked.
  - The chart fades in without ever drawing invented values.
  - The You footer explains each setting.
  - On the Watch, haptics fire when HealthKit confirms the workout has
    started or has been saved, and screens stay still in Always On.
- **Fixes found by the tests:**
  - **Rest dock:** its controls inherited the screen's accessibility
    identifier.
  - **UI tests:** the 5 baseline failures came from a duplicate "Finish
    workout" label, lazy list rows, and dropped simulator deletes. The tests
    were corrected without weakening any assertion.
- **Verification:**
  - **Builds:** iPhone and Watch passed in Debug (simulator) and in signed
    Release (iPhone Air).
  - **FORMACore:** 76 of 76 tests pass.
  - **UI tests:** all 12 pass on the final code. Two needed a rerun after
    stalls on the loaded Mac; the baseline was 3 of 8.
  - **Screenshots:** before and after for 9 screens in light and dark.
  - **Not run:** Instruments and on-device VoiceOver. See
    `ios/docs/commit-2/`.

### Raouf: 2026-10-27 — iOS launch and smoothness audit

- **Launch:** the launch screen was an empty `UILaunchScreen`, so iOS showed
  plain white until the first frame. It now uses a `LaunchBackground` colour
  matching FORMA's canvas in light and dark. `AppModel.load()` decoded the
  3.5 MB catalogue, opened SQLite and built the exercise index on the main
  thread (about 0.5 s in a debug build); that work now runs in a
  `@concurrent` task and the results are published once, following Apple's
  "Reducing your app's launch time" guidance. A Points of Interest signpost
  ("Prepare training space") marks it in Instruments. The loading screen now
  fills the window, removing a white frame around it.
- **Audit:** every Swift file in the iPhone app, the Watch app and
  `FORMACore` was reviewed by six parallel Sonnet 5.5 auditors, each owning
  separate files, then reviewed and integrated:
  - Core: a cached exercise-metric index instead of copying the 1,711-row
    catalogue per engine call; `save` skips re-decoding its own last write;
    precomputed search keys and `Exercise.filter(_:matching:)`. Release
    timings: toggle a set 0.79 ms → 0.003 ms, save a small workspace 2.7 ms
    → 0.10 ms, search per keystroke about 7 ms → 0.3 ms.
  - App: off-main, debounced library search; narrower observation
    (`hasWorkspace`, `activeWorkoutName`, cached routines and selectable
    exercises); a fast UTC date parser checked against
    `ISO8601DateFormatter` on 300,000 strings with no mismatch; cheaper
    week, volume-chart and "last time" calculations; the rest timer stops
    ticking once a rest is paused or over.
  - Watch: the 1 s timeline now redraws only the elapsed time; heart rate
    and energy publish only when the rounded value changes; unchanged
    readings go to the iPhone every 10 s instead of every second.
  - Kept as Apple documents it: WatchConnectivity still activates at
    launch (an auditor's deferral was reverted).
- **Verification:** iPhone and Watch builds with no warnings; FORMACore
  76/76 (71 existing plus 5 new; the suite now runs in 1.8 s instead of
  246 s). UI tests: 3/8 pass on the iOS 27.0 simulator; the same 5 also fail
  on the unchanged code, so they predate this work (duplicate "Finish
  workout" matches, keyboard focus and launch timeouts on that simulator).
- **Simulator note:** cold launches on this Mac's iOS 27.0 simulator spend
  seconds in `dyld` loading system frameworks; Apple's Settings app shows
  the same, so it is the simulator, not FORMA.

### Raouf: 2026-10-27 — cloudflared 2026.10.4 security upgrade

- Upgraded the tunnel connector from 2026.9.3 to 2026.10.4 (digest-pinned) in
  response to Cloudflare's eMudhra certificate advisory; versions before
  2026.10.2 trust compromised intermediates.
- Applied to staging then production by recreating only `cloudflared`; both
  report 2026.10.4 with four registered edge connections. API and database
  containers were not restarted.

### Raouf: 2026-10-26 — Apple Watch readiness and full baseline audit

- Published the audit of all 1,471 tracked baseline files and 37 Apple Watch
  requirements, including relevant 2026 API and submission guidance.
- Recorded open runtime, operations, privacy and testing findings with explicit
  evidence limits. No native iOS/watchOS integration or application fixes added.
- See [the audit](docs/audits/apple-watch-readiness-2026-10-26/README.md).
  Baseline verification is separate from this documentation-only publication.

### Raouf: 2026-10-26 — Runtime audit deployed

- Merged PR #30 (`10942dc`) and released the audited API then account website
  to staging and production. Both APIs run Node 26.12.1/Undici 8.12.2; deployed
  HTML and all four assets match the audited account build.
- Both environments passed 38 HTTP checks and 15 responsive functional states;
  backups, health, unchanged counts/other containers and zero observed API
  error lines were recorded. The same 30 baseline accessibility node findings
  remain follow-ups, without new or changed findings.
- CI security and non-browser checks passed. At 05:50 UTC, development
  browser CI had passed and later browser suites were unfinished. Temporary
  release-access cleanup completed at 05:48:47 UTC; deployment credentials
  were revoked. See [the release record](docs/qa/runtime-quality-2026-10-26/README.md)
  for exact versions, image identity and verification limits.

### Raouf: 2026-10-26 — Release preparation and scanner false positive

- **Scope:** prepare the owner-requested commit, push and redeployment of the
  completed audit; source commit `d770a6c` is published in PR #30.
- **Change:** reword one descriptive session-lifetime ledger sentence and add
  only its exact historical fingerprint to `.gitleaksignore`. The scanner
  matched the same ordinary prose twice; no credential material was present.
  Application code, dependencies and tested build inputs are unchanged.
- **Verification:** the original redacted report identifies the single ledger
  line and fingerprint. Recheck the complete history and documentation before
  release; do not broaden the rule or path allowlist.
- **Follow-up:** release the verified API image before the account frontend,
  staging before production, and record observed hosted outcomes separately.

### Raouf: 2026-10-26 — Full runtime and file audit

- Reviewed all 550 applicable human-maintained files and individually validated
  903 generated/imported/binary files: all 1,453 baseline paths accounted for.
  Added the six requested audit reports, exhaustive file ledger and targeted
  regressions under the existing source/test conventions.
- Fixed cloud refresh/write recovery races, a conflict-reload edit window,
  late wake-lock leaks, stale import reviews, cross-tab replacement crashes,
  imported-ID focus errors, overrange per-side targets, Sydney date/week
  inconsistencies, coach unilateral strength totals and invisible export errors.
- Aggregate Progress records in one pass; cache unchanged catalog search text;
  compute the captured guest fingerprint once per mount. Established workspace
  reads use one owner-filtered SELECT while retaining validation, transactional
  first creation and revisioned writes. The API survives idle database-client
  loss, and the gateway preserves the documented bearer challenge.
- Patch four transitive fast-uri lockfile records and use a scoped Miniflare
  Undici 7.30.1 override after advisory checks. Pin Node 26.12.1 with bundled
  Undici 8.12.2 in both Docker stages; direct library pins stay unchanged.
  Correct schema/auth/operations
  documentation and unsafe rollback instructions without rewriting historical
  release receipts. No migration, visual redesign or asset-quality reduction.
- Verification: lint, formatting, types, docs and builds pass; unit 134/134,
  server 67/67 on Node 26.12.1, Worker 27/27 and operations 14/14. Full npm
  audit reports zero vulnerabilities. All 902 browser cases have passing
  coverage: the original 901-pass/1-timeout run was investigated, and the
  affected 22-case profile passed unchanged at its original budget. Matched
  performance and screenshot evidence are recorded in the audit reports.
- The training lazy-load experiment was rejected after slower first navigation
  and an offline regression. Cold startup remains a documented opportunity.
  Changes are local and uncommitted; no deployment or production data change.
  See `docs/audits/forma-runtime-quality-2026-10/` for findings, exact metrics,
  test results, screenshot evidence and release-review limits.

### Raouf: 2026-10-22 — Dependency release

- Owner-approved release of PR #27 (`main` `fb6f115`, the tree CI passed).
  API image `forma-api:deps-20261022-d05d40b` (Node 26.12.0, fastify 5.12.7,
  better-auth 1.7.10, zod 4.6.7) on staging then production with
  `docs/qa/holds-timer/api-release.sh`: backups before and after, no
  migration, health green, row counts and unrelated containers unchanged, no
  API error lines. Websites: staging `a981c1e7-…`, production `c5639ed9-…`;
  both one-hour tokens revoked.
- Production serves `index-DXbA8n3o.js`, matching the local build of `main`;
  health 200, anonymous workspace 401, unknown route 404. Rollback image:
  `forma-api:holds-timer-20261022-316c5d9` (same catalogue, so safe).

### Raouf: 2026-10-22 — Dependency updates from Dependabot #15–#17

- One branch off `main` replaces the three stale Dependabot PRs: the API's
  Node base image digest (#15); better-auth 1.7.10, fastify 5.12.7,
  lucide-react 1.58.0, react and react-dom 19.3.1, zod 4.6.7 (#16);
  @playwright/test 1.64.1 and wrangler 4.151.1 (#17). ESLint stays at 9.39.5
  (#17's ESLint 10 breaks `npm ci`), and `.github/dependabot.yml` now ignores
  ESLint major versions. Exact version pins are kept.
- Verification: unit 117/117, worker 26/26, server 63/63 on PostgreSQL 18.4,
  operations, lint, Prettier, types, docs, web and server builds, full
  Chromium suite 164/164. The API image changes, so a release needs the API
  first.
- CI: the production-dependency audit retries up to three times when npm's
  advisory service errors (it returned 503 on `main`'s run of `93ea947`); a
  reported vulnerability still fails at once. `security-release.spec.js:35`
  waits for the restore's saves to settle before reloading (a pending save
  raised the leave-page prompt in WebKit and cancelled the reload).

### Raouf: 2026-10-22 — Hold timer and timed holds released

- Owner-approved release of PRs #20–#25, merged into `main` (`c4b3b2b`).
  API image `forma-api:holds-timer-20261022-316c5d9` on staging then
  production (schema 0006, no migration), then the websites: staging Worker
  `2b97ab5f-…`, production `28ef859c-…`; both one-hour tokens revoked.
- Production serves `index-DbISlD_R.js`, matching the local build of `main`;
  health 200, anonymous workspace 401, row counts and unrelated containers
  unchanged, no API error lines.
- Incident: the first production run omitted `-p forma-production`, and since
  both `compose.yaml` files are named `forma-staging`, the staging database
  container was recreated from production's config. Data and network were
  staging's, nothing migrated, production untouched; restored from staging's
  own files within minutes. Record: `docs/qa/holds-timer/`.
- `tests/exercise-media.spec.js:16` now waits for the first guide to close
  before searching again; it timed out once in Firefox on CI.

### Raouf: 2026-10-22 — CI fixes across the open PR stack

- `tests/routine-preview.spec.js` now waits for the animation SVG to decode
  (`toHaveJSProperty("naturalWidth", 960)`) instead of reading the width once;
  it failed on #21 and #24 under CI load. Fixed on `feat/exercise-animations`
  (`ceea460`, 10/10 in Chromium and WebKit) and merged forward through #21–#24.
- PR #19 merged into `main` (`c120eda`), bringing the 70-minute Verify limit;
  PR #20 retargeted to `main`. PR #25 had been cancelled at `main`'s old
  45-minute limit, not failed. #20's earlier failure was a WebKit focus flake
  (`legal.spec.js:111`) and #23's the drag flake that #25 fixes.

### Raouf: 2026-10-21 — Switch a routine hold to its timed version

- **What changed:** a routine that still counts a hold in reps (Hollow Hold,
  the L-sits, levers, Deadhang, Wall-sit, Parallel Bar Hold, Plate Pinch and
  the other timed aliases) shows **Use the timed version** under that hold in
  the routine editor. Pressing it keeps the hold's sets, load, RPE, rest,
  note, superset and place, and gives it a 60-second target the member can
  change before saving; workouts started from the routine then use the hold
  timer. In a running workout the hold's ⋯ menu has the same option, which
  asks first if it would discard completed sets and keeps the note, RPE and
  each set's load.
  The confirmation no longer reads "Replace L-sit with L-sit?".
- **Saved data:** nothing changes until the member presses the button and
  saves. Past workouts keep the rep ID and their reps. The switched entry
  keeps its old ID as `entryId`, which the schema already allows; no schema,
  validator or API change, so this needs no API deploy beyond the hold
  migration it builds on.
- **Not offered:** the legacy plank (10-second reps with its own timer) and
  seconds-and-metres exercises such as Battle Ropes, which already log time.
- **Files:** new `src/timedHolds.js`; `src/components/RoutinePrescription.jsx`,
  `RoutinePrescriptions.jsx`, `Routines.jsx`, `Workout.jsx`;
  `src/workoutSession.js` (`replaceEntry` keeps note, RPE and set load for
  the same movement); `src/styles.css`; `docs/user-guide.md`,
  `docs/research/exercise-logging-review.md`; new
  `unit/timed-hold-switch.test.js` and `tests/timed-hold-switch.spec.js`.
- **Verification:** unit 116/116 with 6 new tests (the routine switch keeps
  every field and its key and validates, history is untouched, a weighted
  hold keeps its load on the workout card). New browser spec 4/4 in Chromium
  and WebKit. Under heavy machine load the full development suite passed
  256/320 at first; rerun serially, 58 of the 64 failures passed and the
  remaining six WebKit keyboard-focus cases fail identically on the base
  commit. Production guest build: 124/160, with 31 Firefox launch failures
  (Firefox does not start in this sandbox) and 5 timeouts that passed 8/8
  when rerun. Lint, Prettier, types, docs and worker 26/26 pass. PostgreSQL
  server and account suites not run locally (Docker off); CI runs them.
  Not deployed.

### Raouf: 2026-10-21 — More holds and balances log seconds

- **What changed:** 15 more holds, balances and isometrics that were counted
  in reps now log seconds, with the hold timer, when they are added to a
  routine or workout. Loaded holds keep **WEIGHT (KG)** beside the seconds:
  Crucifix, Axe Hold, Incline Static Hold, Hercules Pillars and Dynamic side
  hold. Hip Raise, Lying keeps **ADDED (KG)**. No load: Balance Board,
  Downward Facing Balance, Frog stand balance, Single-leg BOSU balance,
  Single-Leg Balance with Eyes Closed, Kneeling Superman, Standing Pancake,
  Recruitment Pulls and Double-Leg Abdominal Press. The timer is now on 200
  of the 213 timed exercises.
- **Kept in reps after reading the guide:** Seated Knee Extension with
  Overpressure, Chin tuck and Single-Leg Soft-Landing Holds repeat a short
  hold for reps; Back bridge pushes up and lowers without a hold;
  Estiramiento de brazos y cuello describes no position to time; "Rest (for timed workouts)" is a placeholder, not a hold.
- **Saved data:** unchanged, as in the first review: each hold gets
  `forma-<saved ID>`, and the saved ID stays an alias in reps. The five
  one-side-at-a-time holds keep their side under the new ID.
- **Deploying:** API before frontend in each environment, staging first; do
  not roll back once a timed hold is saved. Not deployed.
- **Files:** `docs/research/exercise-quality-review.json` (15 reviewed
  `measurementCorrections`, 6 exclusions); regenerated
  `src/catalog/curation.json`, `src/catalog/machine-exercises.json`,
  `docs/research/catalog-quality-summary.json`, `src/catalog/media.json` and
  `docs/research/original-art/coverage.json`; `src/catalog/logging-review.json`;
  `src/catalog/unilateral.json`; `docs/research/original-art/registry.json`;
  `docs/research/exercise-logging-review.{md,json}`,
  `docs/research/catalog-quality.md`, `docs/user-guide.md`;
  `unit/hold-metric-migration.test.js` and
  `tests/hold-metric-migration.spec.js`.
- **Verification:** unit 111/111, including the extended
  `unit/hold-metric-migration.test.js` (5 tests; the identity and timed-set
  tests fail on the base catalogue). The hold browser spec passes 6/6 in
  Chromium and WebKit, including a new loaded-hold case (weight column,
  timer, seconds). Development suite on a private port at load average ~125:
  286/318 on the first pass. 26 of the 32 failures passed on a one-worker
  rerun; the six left are WebKit keyboard-focus cases that fail the same way
  on `feat/hold-metric-migration`. Production suite on a guest build: 129/129
  on Chromium and WebKit, desktop and mobile; Firefox does not launch in this
  sandbox. Lint, Prettier, types, docs, build, server build, worker 26/26 and
  operations 14/14 pass. The equipment audit is clean, artwork coverage is
  1,411/1,411, both catalogue builders rebuild byte for byte, and the
  compiled API accepts the timed IDs and rejects rep sets on them. The
  PostgreSQL server and account suites were not run locally (Docker off); CI
  runs them. An independent review of the 21 guide calls moved Back bridge to
  reps and tightened three reasons.
- **Follow-ups:** a guide repair for Estiramiento de brazos y cuello; a
  decision on the rest placeholder; Fast Skipping, Flutter Kicks, Mountain
  Climbers, Jumping Jacks, Foam Roller Anterior tibialis and 90/90 Breathing
  are timed intervals stored as reps, not holds, and were not reviewed here.

### Raouf: 2026-10-21 — Calisthenics holds log seconds with the hold timer

- **What changed:** 15 holds that were counted in reps now log seconds, with
  the hold timer, when they are added to a routine or workout: Hollow Hold;
  L-sit and its foot-supported, straddle and tuck versions; Front Lever and
  Front lever tuck; Back Lever; Planche Lean Hold; elbow lever; Ring Support
  Hold; Handstand; Deadhang (keeps **ADDED (KG)**); Sloper hanging; Sphinx.
  Each guide was checked first. Arch Hang stays in reps because its guide
  says "Hold it for time/reps". The timer is now on 185 of the 198 timed
  exercises.
- **Saved data:** each hold gets a new timed ID, `forma-<saved ID>`, with the
  same name, guide, licence and illustration, and the saved ID becomes an
  alias that keeps its rep units (the route the 14 October timed identities
  took). Sets, routines and backups saved in reps validate, show ("12 reps")
  and count toward volume as before, and a routine that lists one of these
  holds keeps counting reps until the hold is replaced. No schema, validator
  or stored-data change. Options weighed are in
  [the logging review](docs/research/exercise-logging-review.md#hold-metric-migration).
- **Deploying:** the API bundles the catalogue and rejects exercise IDs it
  does not know, so deploy the API before the frontend in each environment,
  staging first. Once anyone has saved a timed hold, fix forward rather than
  rolling back: an older API or frontend cannot read that data. Not deployed.
- **Files:** `docs/research/exercise-quality-review.json` (15 reviewed
  `measurementCorrections`; Arch Hang under `excludedMeasurementCorrections`);
  regenerated `src/catalog/curation.json`, `src/catalog/machine-exercises.json`
  and `docs/research/catalog-quality-summary.json`;
  `src/catalog/logging-review.json`; `docs/research/original-art/registry.json`
  with regenerated `src/catalog/media.json` and `coverage.json` (assets
  unchanged); `docs/research/exercise-logging-review.{md,json}`,
  `docs/research/catalog-quality.md`, `docs/user-guide.md`; new
  `unit/hold-metric-migration.test.js` and `tests/hold-metric-migration.spec.js`;
  a comment on `guideExercise` in `src/data.js`.
- **Verification:** unit 110/110, including 4 new tests: the identity and
  timed-set tests failed on the base catalogue first, and the saved-reps test
  fails if any hold gains a programming alias. The new browser spec passes
  4/4 in Chromium and WebKit; it failed on the base catalogue first. Full
  development suite, Chromium and WebKit on a private port: 309/316. All
  seven failures were in WebKit. The concurrent-tabs case passed on rerun,
  and six keyboard-focus cases fail the same way with the base catalogue.
  Production suite on a guest build (Chromium and WebKit, desktop and mobile):
  127/129. Both failures were the drag-timing test
  `routine-library.spec.js:78`, which failed 2 of 6 runs on the base
  catalogue and passed 6/6 on this branch at the same load. Lint, Prettier,
  types, docs, build, server build, worker 26/26 and operations 14/14 pass.
  The equipment audit is clean, artwork coverage is 1,411/1,411, both
  catalogue builders rebuild byte for byte, and the compiled API validates
  the new IDs. Firefox does not launch in this sandbox, and the PostgreSQL
  server and account suites were not run locally: Docker was off and another
  session was loading the machine. CI runs them. After the review fixes
  (tests, docs and a comment), the unit suite and the new spec were run
  again.
- **Follow-ups:** a one-tap "switch to the timed version" for routines that
  list a migrated hold (it would also cover the 14 October timed identities);
  about 20 other holds flagged in `docs/research/exercise-logging-review.json`
  (Crucifix, Axe Hold, Incline Static Hold, balance holds, Back bridge and
  others) are still stored as reps and need the same review.

### Raouf: 2026-10-21 — No weight column for no-load exercises, and a hold timer

- **Load review:** all 1,411 selectable exercises were read by name,
  equipment and guide and classified (`src/catalog/logging-review.json`;
  method, counts and flags in `docs/research/exercise-logging-review.md`).
  787 log a kg load; 57 are bodyweight with an optional added load and label
  the column **ADDED (KG)**; 567 carry no external load (the ab roller, the
  plank, most push-up variations, stretches, band work) and no longer show a
  weight column in the workout, the history editor, the routine editor or the
  guide. A set that already carries weight keeps the column, so older logs
  stay visible. Timed exercises no longer show a "1 reps" target, and history
  drops "0 kg" for no-load sets.
- **Hold timer:** 170 of the 183 exercises measured in seconds (13
  rep-prescribed drills are excluded) show a settable countdown at the top
  of their card: −5/+5 s, Start, Pause/Resume, End set (logs the time held)
  and Cancel (logs nothing). At zero it logs and completes the set and starts
  the programmed rest, as ticking it would. While running it holds a screen
  wake lock (requested again when the page is shown) and it ends with the
  existing cue: a beep unless muted, and a vibration where supported. The
  starter Forearm plank keeps its units: 10-second steps, one rep for every
  full 10 seconds, at most 100 reps, and no timer while it logs each side.
- **Display only:** stored sets keep `weight` (0 when nothing is added), so
  `src/exerciseMetrics.js`, `src/storage.js`, the API and saved data are
  unchanged and no API deploy is needed. The timer is local state and is not
  saved.
- **Docs read:** MDN Screen Wake Lock API (updated 11 Sep 2026), Page
  Visibility API, Vibration API (not available on iOS Safari), WCAG 2.2
  SC 2.2.1 (a timer the member starts and can pause is not a time limit).
- **Files:** `src/exerciseLoad.js`, `src/catalog/logging-review.json`,
  `src/components/HoldTimer.jsx`, `unit/exercise-load.test.js`,
  `tests/no-load-hold-timer.spec.js` and
  `docs/research/exercise-logging-review.{md,json}` (new); `Workout.jsx`,
  `RoutinePrescription.jsx`, `HistoryEditor.jsx`, `Insights.jsx`,
  `ExerciseGuide.jsx`, `src/styles.css`, the user guide, README and AGENT.md.
- **Verification:** unit 106/106; the new spec 10/10 in Chromium and WebKit;
  full Chromium suite 155/155, then the workout, UI and workflow specs 26/26
  after the legacy-plank timer; production build in Chromium and WebKit,
  desktop and mobile, 126/129. Of the three failures, the concurrent-tabs
  test passed 3/3 on rerun, and the library drag test
  (`routine-library.spec.js:78`) is timing-flaky in Chromium mobile on the
  base commit too (2 of 6 runs fail there; its rows render unchanged). Lint,
  Prettier, types, docs and build pass; checked by hand at 375 px. Not
  deployed.
- **Follow-ups:** about 15 genuine holds are stored as reps (Hollow Hold,
  L-sits, Front and Back Lever, Handstand, Deadhang), so they get no timer
  until a reviewed metric migration; 75 equipment labels are misleading
  (mostly machine or cable lifts labelled Bodyweight).

### Raouf: 2026-10-21 — Routine-editor drag tests reliable under parallel load

- **Fix:** routine rows no longer slide back into place after you close the
  exercise library. Hiding the editor made every row spring towards an empty
  box. If you returned within about 400 ms, the rows reappeared mid-spring,
  70–220 px off, and a press could land on the header or a moving handle.
  Layout changes now settle instantly while the editor is hidden.
- **Fix:** holding a row at the top or bottom edge until the list stops
  scrolling now drops it in the first or last slot, as the preview shows.
  Scrolling moved the list away from the held pointer, and the release was
  treated as a drop outside the list and cancelled.
- **Tests:** the new case `returning from the library shows the exercise rows
at rest` failed 16/20 before the fix. The rapid-release case now waits, before
  aiming each press, until the previous drop has landed at its expected slot
  and every row is at rest. That also checks each intermediate landing. The
  edge-hold case derives the expected superset from the final order, because
  a top-edge drop can land between the superset's two entries, and it measures
  the slot reachable without scrolling before the pointer moves. New cases
  hold at each edge until scrolling stops; both failed 4/4 before the fix.
- **Root causes:** `routine-library.spec.js:78` pressed rows still sliding
  after the library closed; three of five traced failures hit the sticky
  header. The CI WebKit failure of `routine-drag.spec.js:77` aimed its third
  press before the previous drop had been committed. Motion delivers drag
  start and end on later frames, and those frames lagged about 700 ms. The CI
  failure at `:321` (now `:408`) saved the displayed order exactly; the drop at
  slot 1 correctly ungrouped the superset, which the old expectation did not
  allow. Under heavier load the same case also cancelled drops: a longer hold
  let scrolling reach the end of the list before the release.
- **Files:** `src/components/Routines.jsx`, `RoutinePrescriptions.jsx`,
  `RoutinePrescription.jsx`, `tests/routine-drag.spec.js`,
  `tests/routine-library.spec.js`, `docs/qa/routine-row-drag/README.md`,
  `AGENT.md`.
- **Verification:** 20 repeats of each of the seven affected cases, one suite
  at a time at the default two workers: 560/560 in the production Chromium
  and WebKit desktop and mobile projects, 280/280 in development Chromium and
  WebKit. Full production suite 141/141; editor-related development specs
  205/210, the five failures being WebKit focus cases that fail the same way
  on unmodified `main` on this Mac. Lint, format, types, docs and 98 unit
  tests pass. Firefox cannot launch here; CI covers it.

### Raouf: 2026-10-21 — CI time limit for the Verify job

- Raised the `Verify application` job limit from 45 to 70 minutes. The
  development browser suite now takes about 23 minutes and the account
  integration steps were being cancelled at the limit: on `main` (`307b3ea`,
  19 Oct) and on PR #19, where step 22 was cut off after the earlier suites
  passed. A cancelled step is not a pass, so PRs are merged only after a full
  green run.

### Raouf: 2026-10-21 — Card animations released

- Owner-approved deploy of `7079e21` (`feat/exercise-animations`, PR #20):
  staging Worker version `9814b283-9b12-4418-b3ad-c724ce27a4f0`, production
  `5fa82b05-afea-4dee-94f9-613a67e0f043` (68 new assets, including the 64
  animated and still SVGs); both one-hour tokens were revoked.
- **Live check on forma.raoufabedini.dev:** in the Push day template preview
  the bench press card shows the cover illustration, the video, then the
  animation, which loads at 960 px and pauses to its still; no console errors.

### Raouf: 2026-10-21 — Animated demonstrations in the exercise cards

- **What changed:** the 32 animated SVG demonstrations now appear at the top
  matching exercise cards in the routine preview, the single-exercise card
  and the exercise guide (library and active workouts). Order in a card:
  cover illustration, then the video clip when there is one, then the
  animation (directly under the illustration when there is no video). They loop with phase captions; a Play/Pause
  button below each one swaps to a still start pose, and they start paused
  when the device asks for reduced motion.
- **Files:** `src/components/ExerciseAnimation.jsx` (new),
  `RoutinePreview.jsx`, `ExerciseGuide.jsx`, `src/styles.css`,
  `src/catalog/animations.json` (new), `public/exercise-animations/` (new,
  animated and still SVGs; the duplicate copies in `assets/exercise-svg/`
  were removed, leaving the review sheets), `scripts/exercise-svg/build.py`
  and `rig.py` (still mode, ID manifest), `unit/exercise-animations.test.js`
  (new), `tests/routine-preview.spec.js`, README and user guide.
- **Verification:** unit 100/100; routine-preview spec 14/14 in Chromium and
  WebKit (playback, pause to still, keyboard focus, reduced motion);
  media, UI, accessibility, keyboard, catalog, responsive, regression,
  workflow, editing and programming specs 86/86 in Chromium; lint, Prettier,
  types, docs and build pass; checked by hand at desktop and 375 px. The
  build output is byte-stable. Not deployed.

### Raouf: 2026-10-21 — Production release of the preview and demo work

- Owner-approved production deploy of `846919b` with
  `npm run worker:deploy:production`: Worker
  `forma-workout-planner-production`, version
  `c0778873-1a38-482e-8971-0bd15b0b4231`, the same 48 new assets as staging;
  the one-hour deploy token was revoked. Frontend only; the API is unchanged.
- **Live checks on forma.raoufabedini.dev:** home 200; bundle
  `index-u60d_fDw.js` (identical to staging) contains the preview and demo
  code; the bench press clip and poster return 200 as `video/mp4` and
  `image/jpeg` under the unchanged CSP. In a browser, the Push day template
  preview opened on "1 of 4: Barbell bench press" and the clip played with
  its CC BY credit; no console errors.

### Raouf: 2026-10-21 — Staging release of the preview and demo work

- Pushed `feat/routine-preview-demos` and opened
  [PR #19](https://github.com/Raoof128/forma-workout-planner/pull/19).
- Owner-authorised staging deploy of `27a43e9` with
  `npm run worker:deploy:staging`: Worker `forma-workout-planner-staging`,
  version `85e28324-f611-487e-b9a6-773fe4dda76e`, 48 new assets including the
  22 demonstration clips; the one-hour deploy token was revoked. Frontend
  only, no API or schema change. Staging is behind Cloudflare Access, so the
  live check from the agent stopped at the Access redirect.
- **Not yet in production:** the production deploy was blocked by the agent
  session's permission policy and is waiting for the owner to run
  `npm run worker:deploy:production`. Merge PR #19 after CI so `main` matches
  what is deployed.

### Raouf: 2026-10-21 — Romanian deadlift demo polished

- The arms now stay straight and the bar position is solved where straight
  arms meet the front of the legs, so it slides down the thighs and shins to
  the knees. A dotted flat-back guide shows at the hamstring stretch, followed
  by a red rounded-back outline with a cross ("Never let the back round").
  Checked in Chromium and WebKit.

### Raouf: 2026-10-21 — Animated demos for Legs B

- Five more animated SVG demos in `assets/exercise-svg/legs-b/`: dumbbell
  goblet squat (front and side views), Romanian deadlift (soft knees, hips
  back, bar sliding down the legs to a hamstring stretch), leg press
  (standard stance, hips stay down), dumbbell reverse lunge and barbell hip
  thrust (chin tucked, one-second squeeze). The routine's seated leg curl and
  standing calf raise reuse existing demos.
- Verified by reviewing start, middle and end frames in Chromium, two demos
  in WebKit, and a byte-identical rebuild of all 33 files.

### Raouf: 2026-10-21 — Animated demos for Upper B

- Six more animated SVG demos in `assets/exercise-svg/upper-b/`: incline
  dumbbell press, wide-grip lat pulldown and face pull (front and side views
  together), seated cable row, cable rope overhead triceps extension (rope
  from the low pulley lowered behind the head to a full stretch, per the
  FORMA guide) and incline dumbbell curl. The routine's lateral raise reuses
  the existing core-set demo.
- Verified by reviewing start, middle and end frames in Chromium, the two
  dual-view demos in WebKit, and a byte-identical rebuild of all 28 files.

### Raouf: 2026-10-21 — Animated SVG exercise demonstrations

- **What changed:** 22 self-contained animated SVGs show how to perform the
  exercises in three routines (upper body, legs, core) without video: a figure
  moves through each rep at its tempo with phase captions, a progress bar,
  the bar or handle path, working-muscle highlights, and fault outlines for
  the ab roller and plank. Twisting moves use a 3D camera; the lateral raise
  shows front and side views together. About 100–160 KB each, fonts embedded.
- **Tooling:** `scripts/exercise-svg/` (Python, standard library only)
  rebuilds `assets/exercise-svg/` deterministically; see
  [the README](assets/exercise-svg/README.md).
- **Verification:** start, middle and end frames of every demo reviewed in
  Chromium, spot-checked in WebKit; all files are valid XML and a rebuild is
  byte-identical. Not shown in the app yet.

### Raouf: 2026-10-21 — Demonstration clips and single-exercise card

- **Single exercise:** selecting an exercise name in a routine overview now
  opens only that exercise's card (illustration, prescription, demonstration
  and guide) with **Back to overview**, instead of the whole workout preview.
  **Preview workout** still steps through every exercise.
- **Demonstration clips:** 22 exercises gain a short, silent, looping video in
  the preview and in the exercise library guide: barbell bench press, incline
  bench press, back squat, deadlift, trap-bar deadlift, standing military
  press, pull-up, bent-over row, 45-degree leg press, calf press on the leg
  press, seated leg curl, leg extension, machine chest press, machine shoulder
  press, seated machine row, seated back extension, dumbbell shoulder press,
  dumbbell biceps curl, superman, double kettlebell push press, knee tuck jump
  and backward medicine-ball throw. Sources: CDC and U.S. Army (public domain)
  and FitnessScape (CC BY 3.0), credited under each clip. Each was reviewed
  frame by frame against the exact FORMA variant; 16 uncertain matches are
  held back. Clips are self-hosted (5 MB in total), never autoplay and load
  only when played.
- **Tooling:** `docs/research/exercise-videos/registry.json` records every
  candidate, licence, checksum, review and trim;
  `scripts/build-exercise-demos.mjs` rebuilds `public/exercise-demos/` and
  `src/catalog/demos.json`; `unit/exercise-demos.test.js` guards them.
- **Files:** `src/components/ExerciseDemo.jsx`, `RoutinePreview.jsx`
  (`PreviewSlide`), `Routines.jsx`, `ExerciseGuide.jsx`, `UI.jsx`,
  `src/styles.css`, `src/catalog/demos.json`, `public/exercise-demos/` (new),
  `scripts/build-exercise-demos.mjs` (new), `unit/exercise-demos.test.js`
  (new), `tests/routine-preview.spec.js`, `tests/ui-controls.spec.js`,
  `docs/user-guide.md`, `docs/research/exercise-videos.md`.
- **Verification:** preview spec 10/10 in Chromium and WebKit, including clip
  playback in both and no external media requests; unit 99/99; lint,
  Prettier, type check, docs check and build pass; 15 affected Chromium specs
  94/95, the failure being the focus-trap test that assumed nothing focusable
  between Close and Got it (updated, then 49/50 across both engines for the
  UI, keyboard and accessibility specs). The remaining WebKit failure,
  account-import focus, also fails on `main`. Firefox cannot launch in this
  environment. Not committed or deployed.

### Raouf: 2026-10-21 — Preview a routine or template without starting it

- **What changed:** routines can be looked through exercise by exercise before
  training. **Preview workout** sits in the routine overview and in each
  routine card's **⋯** menu, and each exercise name in the overview opens the
  preview at that exercise. Every workout template has a **Preview** button,
  so it can be checked before **Add to my routines**. Each step shows the
  FORMA illustration, sets × reps or measurement, RPE, rest, notes, muscle and
  equipment, and the full technique guide with its credits. Previewing never
  starts a workout or changes saved data.
- **Accessibility:** follows the WAI-ARIA APG carousel pattern: labelled
  carousel and slides ("2 of 6: …"), Previous/Next keep focus and stay
  focusable at the ends, a polite one-line announcement per step, and an
  exercise strip for jumping (current item `aria-current="step"`). Focus moves
  to **Back to overview** on entry and returns to the opener on exit. On
  screens under 480 px Previous/Next show arrows only.
- **Demonstration videos:** researched, not shipped. Open-licence clips that
  can be self-hosted (CDC and US Army public domain, FitnessScape CC BY, wger
  CC BY-SA) cover roughly 2–5% of the catalogue; see
  [the research note](docs/research/exercise-videos.md). The preview has an
  empty video slot (`ExerciseDemo`, `src/catalog/demos.json`) for reviewed
  clips.
- **Files:** `src/components/RoutinePreview.jsx`, `GuideInstructions.jsx`,
  `ExerciseDemo.jsx`, `src/catalog/demos.json` (new); `Routines.jsx`,
  `RoutineCardOrder.jsx`, `ExerciseGuide.jsx`, `src/App.jsx`,
  `src/styles.css`; `tests/routine-preview.spec.js` (new);
  `docs/user-guide.md`, `docs/research/exercise-videos.md` (new).
- **Verification:** new spec 6/6 in Chromium and WebKit; preview, responsive
  and accessibility specs 62/62 across both engines after the narrow-screen
  fix; 15 affected Chromium specs 96/99 on the first run, with the three
  failures (history order, reduced-motion drag outline, personal training
  workflow) passing on rerun; unit 98/98; lint, Prettier, type check and docs
  check pass. Firefox could not launch in this environment, on any spec.
  Checked by hand in the dev preview at desktop width, 375 px and 316 px. Not
  committed or deployed.

### Raouf: 2026-10-19 — Per-exercise ⋯ menu in a running workout

- **What changed:** the single **Edit workout** dialog on the active workout
  is replaced by a **⋯** menu on each exercise card (Move up, Move down,
  Replace exercise, Remove exercise) and an **Add exercise** button below the
  last card, matching how mainstream workout loggers place these actions.
- **Replace** is new: the replacement takes the slot, superset and rest of
  the old exercise and keeps every set when both log the same fields;
  otherwise it starts the same number of fresh sets and asks first if
  completed sets would be lost.
- **Accessibility:** `ActionsMenu` follows the WAI-ARIA APG menu button
  pattern (`aria-haspopup="menu"`, `aria-expanded`, roving focus, arrows
  wrap, Home/End, Escape returns focus, Tab and outside clicks close).
  Unavailable actions stay listed with `aria-disabled`, and the menu opens on
  the first available one. After a move, add, replace or remove, focus
  returns to the affected card's ⋯ button and the change is announced. The
  confirm dialog focuses **Keep** first.
- **Files:** `src/components/ActionsMenu.jsx` and `ExercisePicker.jsx` (new),
  `WorkoutEditor.jsx` (removed), `Workout.jsx`, `src/workoutSession.js`
  (`replaceEntry`, `setsLostByReplacing`), `src/styles.css`,
  `tests/workout-editing.spec.js`, `unit/workout-session.test.js`,
  `docs/user-guide.md`.
- **Verification:** unit 98/98; the editing spec 10/10 in Chromium and WebKit
  and 15/15 over three Chromium repeats; accessibility, responsive,
  keyboard-focus, workout and regression specs 69/70 in Chromium, the one
  failure being the known intermittent empty-overview case. Checked by hand
  in the dev preview with mouse and keyboard, and at 390 px.

### Raouf: 2026-10-19 — Workout and coach release deployed

- Owner-authorised release of PR #14 (`98f853d`) to private staging and
  production: workout editing, fill-remaining-sets, left/right reps and
  full-access coach tokens.
- **Fix found while releasing:** the API image lacked the two shared
  catalogue files the server now imports, so it would not have started. CI's
  image step caught it as a build error; `98f853d` adds them to
  `ops/Dockerfile`, and CI now imports every server module inside the image.
- API image `forma-api:workout-coach-20261019-98f853d` with migration 0006 on
  both environments. Production Worker `a09aec75-…`, staging Worker
  `27deb76c-…`. Encrypted backups before and after each API switch; row
  counts and unrelated containers unchanged. Production's three existing
  coach tokens are read-only; mint a full-access token to let a coach edit.
- Live checks passed; see [the release record](docs/qa/workout-coach/README.md).

### Raouf: 2026-10-19 — Full-access coach tokens

- **What changed:** coach tokens gain a scope chosen when they are minted.
  **Read only** (the default, and every existing token) keeps the training
  summary. **Full access: read and edit** can also read the whole workspace
  and change any part of it: routines, the active workout, history, profile
  and schedule. Account › Security offers the choice, labels each token's
  scope and resets to read-only after each mint.
- **New bearer routes:** `GET /api/coach/exercises` searches the catalogue
  (IDs, logged fields, per-side defaults) for any token.
  `GET /api/coach/workspace/data` returns `{ data, revision, updatedAt }` and
  `PATCH /api/coach/workspace/data` replaces named sections, for `full`
  tokens only. The summary now reports `access` and includes per-set RPE and
  left/right `sides`.
- **Safety:** edits use the member save path (row lock, revision check,
  idempotent `operationId`, the shared strict validator) and return field
  `issues` on refusal. Removing logged workouts needs `removesSessions` equal
  to the count removed. 60 edits per token per hour. The edit needs no
  browser `Origin`, but a foreign `Origin` or a cross-site request is
  refused. No token can reach email, password, sessions, 2-step
  verification, coach tokens or account deletion. New security events:
  `coach_scope_denied`, `coach_token_rate_limited`, `coach_workspace_write`.
  Threat T-25 and coverage row API2-06 added.
- **Internals:** `putWorkspace` and the new `patchWorkspace` share one
  `writeWorkspace` transaction. Migration `0006-coach-token-scope` adds the
  checked `scope` column with default `read`; no grant change is needed.
- **Files:** `server/coachRoutes.ts`, `server/coachTokens.ts`,
  `server/workspace.ts`, `server/schema.ts`, `server/app.ts`,
  `server/securityEvents.ts`, `server/migrations/0006-coach-token-scope.sql`
  (new), `worker/index.ts`, `src/components/Account.jsx`,
  `src/account/AccountProvider.jsx`, `src/account.css`, tests in
  `server/tests/coach.test.ts`, `server/tests/coach-summary.test.ts`,
  `worker/tests/coach.test.ts`, `tests/accounts-coach.spec.js`, and the API,
  security, database and user docs.
- **Verification:** on a local PostgreSQL 18.4 container (the CI image), the
  full server suite passes 63/63, including the new full-access test; the
  account browser suite passes 18/18 in Chromium and 18/18 in WebKit,
  including the new full-access journey; Worker tests 26/26 (new COACH-05);
  type check, lint, Prettier and docs check pass. Not deployed: the API needs
  migration 0006 before the frontend and Worker ship.

### Raouf: 2026-10-19 — Edit a running workout, fill remaining sets, left/right logging

- **Edit workout (mid-session):** the active workout page gains **Edit
  workout**, a dialog that adds an exercise from the searchable library, moves
  one earlier or later, or removes one. Each change saves immediately like
  adding a set does. Removing an exercise with completed sets asks a second
  time and says how many sets it drops; the last exercise cannot be removed.
  Added exercises get a fresh `entryId`, so the same movement can appear twice.
  An unfinished last set can now be removed with **Remove set**.
- **Fill remaining sets:** a weight, rep, time or distance typed into a set
  also fills the later unfinished sets of that exercise that still show the
  value just replaced; a set changed on purpose, or already completed, keeps
  its value. The profile preference `fillSets` (default on) controls it from
  the workout side panel and Settings.
- **Left and right reps:** all 1,681 catalogue rows were reviewed one by one
  for one-side-at-a-time movements. `src/catalog/unilateral.json` records 408
  of them with the limb they are logged per (177 arm, 158 leg, 73 side);
  alias rows inherit their canonical verdict. Those exercises default to
  **Reps per leg/arm/side**, and a per-side load/reps entry logs **Left** and
  **Right** fields; the set's `reps` holds the total (each side 1–50) and
  volume counts it, while personal-best estimates use the reps one side
  performed. History shows `10 kg × 12 L / 9 R` and the history editor
  corrects each side. Sets logged before this change stay valid as they are.
  The three starter routines now mark their lunge, one-arm row and dead bug
  per side.
- **Files:** `src/components/WorkoutEditor.jsx` and `src/workoutSession.js`
  (new), `src/catalog/unilateral.json` (new), `src/components/Workout.jsx`,
  `HistoryEditor.jsx`, `Insights.jsx`, `Preferences.jsx`,
  `RoutinePrescription.jsx`, `src/App.jsx`, `src/data.js`,
  `src/exerciseMetrics.js`, `src/routineProgramming.js`, `src/storage.js`,
  `src/styles.css`, `unit/workout-session.test.js` (new),
  `tests/workout-editing.spec.js` (new), `server/tests/programming.test.ts`,
  `docs/user-guide.md`, `docs/routine-programming-v2.md`.
- **Verification:** lint, Prettier, `tsc`, docs check and the production
  build pass. Unit 97/97 (8 new). `server/tests/programming.test.ts` 2/2 with
  the new `sides` and `fillSets` assertions; worker tests pass. Chromium:
  137/143 on the first full run, then the 6 failures triaged: two Settings
  profile snapshots and the duplicate-routine count now expect `fillSets` and
  the one-arm row's "per arm" text; the alias-editor save and the rest-timer
  deadline were read before the storage lock's checkpoints wrote them and now
  poll (they failed 1-in-3 and 2-in-3 here against 0 on the untouched tree,
  with the same 20–70 ms click-to-write window on both); the empty-overview
  case is the known intermittent one and fails on the untouched tree too.
  After the fixes the touched specs passed 24/24 over four Chromium
  repetitions and 16/16 in WebKit. The new browser spec `workout-editing`
  covers fill, left/right logging through history, the editor and starting a
  per-side routine. `server/tests/programming-migration.test.ts` needs
  PostgreSQL and was not run; Firefox was not run. Live checks in the dev
  preview: fill propagation, left/right completion and total volume, the
  editor's add/move/remove flow, and a 540 px layout for three-field rows.
- **Known, pre-existing:** at 540 px the bilateral set row's 34 px done column
  holds a 44 px button, so each row reports 10 px of horizontal overflow; the
  new three-field rows fit. Not changed here.

### Raouf: 2026-10-18 — Operations dashboard runbook link

- The private operations dashboard linked its recovery runbook through the
  deleted `release/complete-live-catalog` branch (404). It now links to
  `main`. Every other link to this repository or the FORMA sites was checked:
  all resolve (the API origin's 403 is expected).
- `npm run worker:deploy:dashboard` builds and deploys the dashboard Worker with
  the same one-hour scoped token flow as the site (`deploy-public.mjs
--dashboard`). Deployed as version `b2911e08-…`; Access still guards it.

### Raouf: 2026-10-18 — Sign-out release deployed

- Owner-authorised release of PR #11 (`746fdf8`) to private staging and
  production: working "Sign out everywhere", password step-up for signing out
  other devices, and the sidebar account menu.
- API image `forma-api:signout-20261018-ea2dc4b` on both environments; staging
  also received migration 0005 and the current runtime grants. Production
  Worker `4b87caa9-…`, staging Worker `712219ca-…`. Encrypted backups before
  and after each API switch; row counts and unrelated containers unchanged.
- Live checks passed; see [the release record](docs/qa/sign-out/README.md).

### Raouf: 2026-10-18 — Sidebar sign out and working session sign-out

- **Fix:** "Sign out everywhere" failed for anyone who had signed in more
  than 5 minutes earlier. The API returned `403 reauthentication_required`,
  and the screen showed that raw code. It now works at any time, because it
  also ends the session that asks, so a stolen session cannot use it to keep
  access.
- **Step-up:** "Sign out other devices" and revoking one device keep the
  5-minute rule. An older sign-in now confirms the password, plus the 2-step
  code when enabled, in a prompt in the sessions panel. The server checks them
  in the same request using the existing password-check throttle and TOTP
  replay table. No session or cookie changes. Their errors now appear in the
  sessions panel in plain words; previously some went to the password form.
- **Sidebar:** the signed-in profile row opens an account menu with
  **Manage account** and **Sign out**. It follows the WAI-ARIA menu button
  pattern (arrow keys, Home/End, Escape returns focus) and works in the phone
  drawer. Guests keep the direct link to Account.
- **Toasts:** messages raised while signing in or out, such as "You’ve signed
  out.", were lost when the workspace remounted for the new account. Toasts
  now live above that boundary.
- **Row overflow:** the editor-row drag surface (from the 2026-10-17 drag
  animation) extended 10px past each row, so every row reported 6px of
  horizontal overflow. The responsive guard caught this only when it measured
  after rows loaded. The side bleed is now a shadow spread, which adds no
  overflow; the lifted look is unchanged.
- **Files:** `server/app.ts`, `src/App.jsx`, `src/account/AccountProvider.jsx`,
  `src/components/Account.jsx`, `src/components/Navigation.jsx`,
  `src/styles.css`, `server/tests/session-step-up.test.ts`,
  `tests/accounts-sign-out.spec.js`, `docs/security/*`.

### Raouf: 2026-10-18 — Coach tokens deployed to production

- Owner-authorised production release of the read-only coach token API on top
  of routine programming v2. API image `forma-api:coach-20261018-a831507`
  (source tree identical to `25154af`, Node 26.11.1, amd64), built on the
  owner's Mac, transferred as a checksum-verified archive and loaded on the
  host. Migration `0005-coach-tokens.sql` applied through the one-shot migrate
  service; `ops/grant-runtime-access.sql` updated on the host and re-run, so
  `forma_runtime` has DML on `member_coach_token`. API recreated and healthy;
  database, connector and every unrelated container kept their IDs.
- Production Worker version `4005f27c-03ea-427c-b087-7173d62c804b` deployed
  with the one-hour scoped-token helper (`npm run worker:deploy:production`).
  Live checks: home 200 with `no-transform`, CSP and HSTS; health 200;
  anonymous workspace 401; `/api/coach/workspace` 401 JSON without and with an
  invalid bearer; session null; unknown route 404 JSON. Live HTML and JS hashes
  match the local account build.
- Encrypted, signed off-host backups before (`…20261018T021730Z`) and after
  (`…20261018T022111Z`) migration; row counts unchanged (1 user, 1 workspace,
  21 operations, 2 sessions, 0 coach tokens). Rollback targets: Worker
  `64806558-cb0d-40dc-a029-3767586b456b`, API image
  `forma-api:routine-v2-20261017-cca9b07`. Private staging was not updated.
  See [the deployment record](docs/qa/coach-tokens/README.md).

### Raouf: 2026-10-18 — Read-only coach access tokens

- Members can mint up to five read-only coach tokens in Account › Security.
  `GET /api/coach/workspace` accepts `Authorization: Bearer forma_coach_…` and
  returns routines, recent sessions, personal bests and weekly totals for the
  token's owner only, without email, member reference, revision or operation
  data. Tokens expire after 90 days and can be revoked; minting requires a
  session less than five minutes old.
- Migration `0005-coach-tokens` stores HMAC-SHA-256 digests only; the runtime
  role gains DML on `member_coach_token`. Bearer failures are budgeted per
  client (20 per 15 minutes) and reads per token (120 per hour), with
  `coach_token_failure` and `coach_token_lockout` security events.
- The Worker forwards `Authorization` only to `/api/coach/workspace` and
  withholds cookies and the member reference there. New Worker and real
  PostgreSQL regressions cover isolation, revocation, expiry, cascade and
  budgets; documentation, threat model (T-24) and coverage matrix updated.

### Raouf: 2026-10-18 — Drag animation deployed

- Owner-authorised frontend-only redeploy of `57bd68d` (routine row and card
  drag animation). API, database and Worker secrets unchanged.
- Production Worker version `64806558-cb0d-40dc-a029-3767586b456b`; staging
  `c299adb6-8e4d-4dcb-9e39-9e6a13eb5716`. Live `index-Cdbv3-NY.js` matches the
  local account-mode build and contains the new drag code.
- Live checks: home 200 with `no-transform` and no beacon, health 200,
  anonymous workspace 401, session null, staging Access 302. A headless drag
  on the live guest workspace lifted and reordered a card; no member data used.
- Deployed with the owner's local Wrangler login rather than the one-hour
  token script (no management token on this host). See AGENT.md.

### Raouf: 2026-10-17 — Professional drag animation for routine rows and cards

- **Scope:** routine editor exercise rows (existing drag) and the My routines
  card grid (new drag to reorder), on `feat/routine-programming-v2`.
- **Motion:** a dragged item lifts on a raised surface with a two-layer shadow
  and lime outline, springs in with the Material 3 Expressive fast-spatial
  curve, stays raised until it lands, then shows a 700 ms lime confirmation
  (Atlassian drop pattern). No tilt. Neighbours slide with the existing layout
  spring. Reduced motion keeps the shadow/outline but drops scale and flash.
- **Cards:** mouse/pen drags after 6 px; touch needs a 400 ms hold so swipes
  still scroll; the page auto-scrolls near the edges and Escape cancels.
  **Move earlier / Move later** in each card's ⋯ menu give a single-pointer,
  keyboard-friendly alternative (WCAG 2.2 SC 2.5.7) with spoken position.
  Order saves through the normal workspace change; archived routines keep
  their slots, and clicking a card without dragging still opens it.
- **Files:** `src/components/RoutineCardOrder.jsx` (new), `Routines.jsx`,
  `RoutinePrescription(s).jsx`, `src/App.jsx`, `src/styles.css`,
  `tests/routine-card-drag.*`, `tests/routine-drag*.spec.js`,
  `docs/user-guide.md`.
- **Verification:** 3 new row and 5 new card tests failed first, then passed
  in Chromium and WebKit; 2 new touch tests pass on mobile Chromium. Lint,
  format, types, docs, build and 89 unit tests pass. The full Chromium+WebKit
  run matches an untouched checkout of the branch except for fixes made here.
  Remaining failures also occur on that checkout: 7 WebKit focus cases, one
  routine-library case and an intermittent empty-overview case. Firefox
  Nightly does not start on this Mac and was not run.

### Raouf: 2026-10-14 — Artwork deployment and edge privacy

- Owner authorised deploying the completed 1,414-exercise artwork and site fixes.
  Public and private staging frontends retain account mode and the existing API.
- Live browser verification caught an automatically injected Cloudflare beacon
  blocked by CSP. HTML now sets `Cache-Control: no-transform`, preventing edge
  injection while retaining cache directives and the existing security policy.
  A regression checks HTML defaults, existing directives and unchanged JS caching.
- All 21 Worker tests and live desktop/mobile checks pass. Both targets are
  redeployed, temporary tokens revoked, and deployment receipts/screenshots pushed.
  Anonymous gateway boundaries and private staging Access remain verified.

### Raouf: 2026-10-14 — Complete artwork and whole-site review

- Completed and pushed reviewed original illustrations for all 1,414 selectable
  exercises, preserving historical identities and measurement units. Replaced
  unusable movement sources with clearly attributed, independently authored
  guides as requested; archived source text and review decisions.
- Whole-site review covers desktop/mobile routes and workflows using current
  React, Vite, MDN and WCAG documentation. Fixes add compact artwork previews,
  keyboard focus and reduced-motion support for legal navigation, and visible
  account backup-import focus. Exercise counts now use the singular when needed.
- Registration, recovery and MFA mode changes now focus their visible form
  heading. Four regressions failed before the correction; desktop/mobile
  real-app checks pass. Authentication methods and data ownership are unchanged.
- Original generated hero and routine photography replace images whose
  redistribution terms were undocumented. Sources and prompts are preserved.
  Phone legal headings also remain visible below the sticky navigation header.
- Verified 62 unit cases, all 112 unique guest cases across the full run and
  failed-case replay, 18 isolated account journeys plus four form-focus checks,
  and 40 production cases across Chromium, Firefox and WebKit. Strict artwork
  coverage, lint, formatting, types, docs and build pass. See
  [the completed site review](docs/qa/site-sweep/README.md). Subsequent owner-authorised
  deployment is recorded above.

### Raouf: 2026-10-14 — Roman-chair guide correction

- Replaced a selectable save-error placeholder with a clear secured-foot
  dumbbell hip-hinge guide. Preserved its saved identity, measurement units
  and searchable earlier name; all 1,414 movements remain selectable.
- Added a regression for imported save-error text. Both targeted checks
  failed before the correction, and all 61 unit tests passed afterward.
  Artwork review and the whole-site sweep remain in progress.

### Raouf: 2026-10-14 — Original exercise illustrations in progress

- Building original AI-assisted FORMA artwork for all 1,414 selectable movements,
  with individual pose/equipment reviews and a strict complete-coverage gate.
  Progress and held corrections are recorded in
  [the original-art registry](docs/research/original-art/README.md).
- Added local library thumbnails and guide imagery with lazy loading, preserved
  proportions, readable attribution and an image-error fallback. Six focused
  Chromium cases passed. Full generation/review and release remain pending;
  existing live accounts and backend data are unchanged.
- Corrected clipping on uneven atlas rows using reviewed pixel bounds. Fifteen
  focused browser cases passed across Chromium, Firefox and WebKit. Archived
  generated source sheets in the repository for recovery after session loss;
  unreviewed sheets remain outside runtime mappings.

### Raouf: 2026-10-14 — More exercise photo sources

- Found 25 freely offered exercise demonstrations with photo thumbnail URLs and
  inspected 12 Commons files. Twenty thumbnails were visually reviewed, yielding
  preferred candidates for 10 distinct exercise IDs without publication approval.
- Recorded per-file credits, licence conflicts and equipment/variation mismatches;
  documented further commercial sources. No media was deployed or subscription
  purchased. See [expanded photo research](docs/research/exercise-photos-more.md).

### Raouf: 2026-10-14 — Exercise photo research and live catalog record

- Recorded live API/frontend versions and public/private catalog checks. Removed
  an internal ID from the fan-bike guide note without changing logging units.
- Audited photo candidates for every selectable exercise; linked images cover
  205 movements, with 106 attributed non-AI-flagged declared-photo candidates.
  Visual checks caught mislabelled drawings and mismatched variations. No exercise
  photos were deployed or automatically approved.
- Documented asset-specific rights, Free Exercise DB's unresolved photo provenance
  and current AscendAPI subscription/caching/weekly URL-rotation requirements.
  See [photo research](docs/research/exercise-photos.md).

### Raouf: 2026-10-14 — Exercise duplicates and machine coverage

- Consolidated 240 duplicate entries in 180 reviewed groups, with aliases in
  browsing and routine selection. The library offers 1,414 usable movements;
  all 1,661 existing IDs and historical measurements remain compatible.
- Added 15 distinct machine movements, six original guide repairs and five new
  timed identities. Fixed machine/cable metadata, ambiguous Air Bike naming and
  boilerplate guide admission. Archived entries stay outside browsing.
- Reviewed all 76 earlier equipment families plus five additional machine
  families. Preserved meaningful variants and documented unsupported specialty
  measurements. See [catalog evidence](docs/research/catalog-quality.md).
- Preserved all alias prescriptions when toggling an existing routine group;
  corrected overbroad machine inference for barbell, band and floor movements.
- Validation: 60 unit, 46 API, 20 gateway tests and 57 affected browser cases
  across three engines passed; compiled non-root Node 26 image passed new-ID
  validation. Existing member data remains on its private host.

### Raouf: 2026-10-13 — Consolidate release branches

- Integrated the production release and all five Dependabot branches into main.
  Updated pinned checkout/setup-node/upload-artifact actions and the pinned
  Node 26 API container base.
- Retained ESLint and `@eslint/js` 9.39.5: the proposed ESLint 10 update fails
  clean installation because the latest React/accessibility plugins exclude it
  from their peer ranges. Do not bypass dependency checks to install that update.
  The Dependabot commit remains in history with this compatibility correction.
- Classified the scanner's exact historical dashboard audience finding as a
  public JWT application identifier. Added its single fingerprint exception;
  credentials and all other history continue to be scanned.
- Replaced offline exercise-measurement regex classification with string
  matching; regression checks preserve all 1,645 published imported labels and
  timed/carry/plank precedence. The generated catalog and live data are unchanged.
- Validation: 51 unit and 46 API tests under Node 26, 20 gateway tests and 14
  operations checks passed. Browser matrix: 256 passed; the two cases interrupted
  by sandbox network changes passed three repetitions each after container setup.
  The Node 26 image built and passed a read-only, non-root health check.
- Pinned CI scanners passed: gitleaks history scan, OSV lockfile scan and
  Semgrep (226 rules, 81 files, zero findings). Formatting, type checks and
  documentation checks passed before publishing the combined main branch.

### Raouf: 2026-10-13 — Brand, loading motion and journals

- After final hosted checks, cleared all production accounts and linked data at
  the owner's explicit request; verified all nine tables empty and rotated the
  signing secret. Staging and unrelated services stayed unchanged. Registration
  is ready; no replacement test account was created. Existing encrypted backups
  retain their 34-day expiry.

- Added an original FORMA mark and coordinated accessible loading animation to
  real pending states, with stable action labels and reduced-motion support.
- Refined workout history with actual totals, grouped entries and unit preserving
  details. Added an owner-only dashboard for sanitized health/backup observations.
- Fixed standard JWT audience-string handling and unsupported Workers redirect
  mode; signatures and exact scope remain required. Removed diagnostics and QA
  access after live verification.
- Validation: 258 development and 40 production guest browser cases; 40 account
  cases plus all five affected migration rechecks; 18 history cases across three
  engines. Live public/staging/dashboard checks passed, with zero dashboard axe
  violations or mobile overflow. Operations checks passed 6 Python and 8 Node
  tests. See [the launch record](docs/accounts/production-launch.md).

### Raouf: 2026-10-13 — Public account launch controls

- Provisioned a separate production account backend with bounded containers,
  private database roles, independent credentials and an Access-protected Tunnel.
  No backend ports were published; unrelated containers retained their IDs.
- Added separate private R2 buckets, bucket-scoped credentials, daily signed and
  encrypted backups, verified off-host restores and 34-day lifecycle deletion.
  Recovery keys stay off-host in envelopes encrypted to the operator's SSH key.
- Added host monitoring, bounded security-event logs and an independent edge
  health/backup monitor. The approved owner inbox received provider-accepted
  delivery tests; synthetic staging records verified the threshold pipeline.
  Rotated staging Access credentials and revoked the old token.
- Updated Privacy Policy 1.2 to disclose encrypted Cloudflare backups. Production
  deployment now builds account assets and uses its real protected origin.
  See [launch evidence and remaining limits](docs/accounts/production-launch.md).
- Validation: 46 server, 49 unit, 20 Worker, 4 Python operations, 2 edge-monitor
  tests and 9 legal browser checks passed. Final operations checks increased to
  6 Python and 5 edge cases after independent review; both environments restored
  successfully without a live database, using signed backup-time snapshots.
- Public accounts are deployed and the real owner-confirmed canary passed
  verified sign-in, private timed workout saves, reload/two-session persistence,
  export and owner-binding denial. Corrected non-root Tunnel token ownership
  discovered during activation. The test's synthetic workout was removed.

### Raouf: 2026-10-13 — Expanded catalog and public planner

- Added 1,645 sourced exercises to the 16 existing movements, with individual
  licence attribution, full text guides, alias search and paginated browsing.
  Current wger API coverage and excluded incomplete descriptions are recorded
  in [catalog research](docs/research/runtime-catalog.md).
- Added 12 editable workout templates and validated time/distance/carry logging,
  history corrections and backups without counting these units as lifting volume.
  Preserved legacy exercise IDs, plank units and aggregate workspace bounds.
- Replaced the fake guest name and unavailable public account forms with working
  local workspace controls; removed the fake production backend hostname.
- Fixed rest timer deadlines beginning late in an asynchronous save queue.
  Fixed URL hash changes missed between initial render and listener setup,
  verified with a deterministic browser regression in three engines.
  Updated Privacy Policy to version 1.1 for time and distance fields.
- Included the shared catalog and measurement helper in the API image build.
  Added a short-lived Cloudflare deployment-token helper and reusable environment
  startup/networking instructions. Private staging remains unchanged while
  sandbox SSH is unavailable; public accounts retain their release gates.
  Published network version 5 and the official 2026 Cloudflare Access SSH method
  now permit secured maintenance. An encrypted on-host staging backup and isolated
  restore were verified before updating the API; no member data was exported.
- Validation and live deployment evidence: [release record](docs/live-catalog-release.md).
- Released source `d821632` to the public guest Worker and matching private
  staging API/frontend. Live checks verified the 1,661-entry catalog, guides,
  time/distance history, backup download, mobile layout and account gateway.
  Every unrelated running container retained its ID. Final production browser
  matrices passed 40 guest and 45 member cases; all deployment and maintenance
  credentials were short-lived and revoked after use.
- Deployment npm commands now force the correct guest/account build and use
  the scoped one-hour token helper; unsupported flags fail before any API call.

### Raouf: 2026-10-13 — Privacy Policy and Terms of Use

- **Scope:** professional legal pages for FORMA, drafted from official sources (OAIC APP guidelines, Privacy Act, Australian Consumer Law, GDPR/EDPB, Cloudflare and DigitalOcean DPAs). Not legal advice; recommend lawyer review before accounts open to the public.
- **Summary:** in-app `#privacy` and `#terms` pages rendered from a single source (`src/legal/content.js`), linked from every page and the sign-up form. Sign-up now requires agreement to the Terms (16+, or 13–15 with permission) and separate express consent for workout data that may be health information, with an APP 5 collection notice. Liability wording keeps all Australian Consumer Law rights (no void s 64A cap). Fixed a date-dependent calendar test that failed every Tuesday.
- **Files:** `src/legal/content.js`, `src/components/Legal.jsx`, `src/App.jsx`, `src/hooks/useNavigation.js`, `src/components/Navigation.jsx`, `src/components/Account.jsx`, `src/styles.css`, `src/account.css`, `tests/legal.spec.js`, `tests/accounts-*.spec.js`, `tests/ui-controls.spec.js`, `docs/legal/README.md`.
- **Verification:** legal page tests 9/9 (Chromium, Firefox, WebKit, axe WCAG 2.2 AA), account browser suite 45/45, unit 43/43, lint and format clean; CI green on `9031373` (sidebar legal links laid out in a row). Deployed to both Workers on 2026-10-13 and checked live in a headless browser (both pages render, 360 px without overflow).
- **Follow-ups:** lawyer review; keep the operational commitments listed in `docs/legal/README.md` (30-day responses, 35-day backup deletion, 14 days' notice of changes).

### Raouf: 2026-10-13 — Safe deployment: public guest site and private account staging

- **Scope:** first deployment of FORMA on Cloudflare and the shared DigitalOcean Droplet.
- **Summary:** public guest-mode Worker at `forma.raoufabedini.dev` with no API credentials (all `/api` fail closed); private account staging at `forma-staging.raoufabedini.dev` behind Cloudflare Access (owner email via one-time PIN), with the API on the Droplet reachable only through an Access-protected Tunnel and strict service tokens. The Worker now forwards only FORMA cookies upstream (EDGE-09). Added `ops/compose.small-host.yaml` for the shared 2 GB host. Short-lived scoped API tokens were used for deployment and revoked afterwards.
- **Files:** `worker/index.ts`, `worker/tests/redteam.test.ts`, `worker/tests/gateway.test.ts`, `wrangler.jsonc`, `ops/compose.small-host.yaml`, `docs/security/deployment-record.md`, `docs/security/release-security-verdict.md`, `docs/security/README.md`, `AGENT.md`.
- **Verification:** live Access/Tunnel probes (S09), no host listeners (S10), full member lifecycle with real email delivery through the deployed chain (S18), isolated restore drill (S14 partial); Worker tests 20/20. Verdict remains NO-GO for real members (S16 alerting, off-host backups).
- **Follow-ups:** off-host backups, alerting, DigitalOcean firewall review, Droplet maintenance window, remove stale password from the Portfolio `.env`.

### Raouf: 2026-10-12 — Red-team security hardening

- **Scope:** authorised red-team assessment of the account stack (API, Worker gateway, frontend sync, PostgreSQL roles, ops, CI) with independent reviewers and two independent retests of the fixes. Local environment only. Commits `6f26a09` and `2f8407c`.
- **Summary:** fixed 27 findings (1 High, 11 Medium, 14 Low, 1 Info). Highlights: deny-by-default API gateway check; Better Auth endpoint allowlist and JSON-only bodies; same-origin auth redirects; atomic per-account and per-member password-attempt limits; per-recipient mail and per-member write budgets; 30-day absolute sessions; no sessions minted from email links; workspace size bounds checked before parsing; Worker header, cookie and body allowlists with API security headers; data-loss fixes in sync and restore; tighter database role; pinned images; fail-closed CI security scans. Verdict: **NO-GO for real members** until live Cloudflare/Droplet checks, restore drill and alerting are done.
- **Files:** `server/app.ts`, `server/auth.ts`, `server/throttle.ts`, `server/workspace.ts`, `server/workspaceRoutes.ts`, `server/migrations/0003-security-throttle.sql`, `worker/index.ts`, `src/storage.js`, `src/App.jsx`, `src/account/AccountProvider.jsx`, `src/account/cloudRepository.js`, `src/components/Account.jsx`, `ops/*`, `wrangler.jsonc`, `.github/workflows/ci.yml`, `.github/dependabot.yml`, new tests (`server/tests/redteam.test.ts`, `worker/tests/redteam.test.ts`, `unit/redteam-release.test.js`), `docs/security/*`, `AGENT.md`.
- **Verification:** server 44/44 (real PostgreSQL), Worker 19/19, unit 43/43, guest production browsers 20/20, account production browsers 45/45; npm audit, OSV, gitleaks and Semgrep clean; each behavioural regression fails on the baseline. Details and exceptions in [the release verdict](docs/security/release-security-verdict.md).
- **Follow-ups:** sign backups and run a restore drill; security alerting; breached-password blocklist; MFA and recovery-code policy; live Access/Tunnel/Droplet verification; branch protection for `main`; independent human penetration test.

- Added an initial self-hosted account implementation with Better Auth, PostgreSQL member workspaces, optimistic revision sync, account management UI, and a Cloudflare Worker API gateway. This work remains a release candidate: real Cloudflare/DigitalOcean staging, provider email, and off-host backup/restore are not verified. See [account release readiness](docs/accounts/release-readiness.md) before treating it as deployable.
- Added private-host Compose configuration, database role and migration tooling, encrypted backup/isolated-restore scripts, and account operations/API/source documentation. These scripts are implemented but production infrastructure and recovery drills remain owner tasks.

- Add development/production browser matrices, focused interaction/domain/security regressions, release traceability, and a pinned least-privilege CI workflow.
- Validate local documentation links and npm commands, including inline-code heading anchors.

- Added sourced gym-equipment and workout research: 76 equipment families, 236 exercise candidates, workout formats, content-rights review, and a migration-first implementation roadmap. These are planning documents; the runtime library remains 16 exercises.

- Added setup, user, architecture, data-model, deployment, testing, and contribution documentation.
- Extracted a directly testable persistence repository and added data-layer unit tests.
- Added task boundaries within storage locks to address an intermittent Firefox cross-tab lost-update failure.
- Fixed rejected Web Locks, temporary-state revisions, stale recovery, preservation of unsaved originals, and recovery-key collisions.
- Validated backup size, timestamp bounds, completed-history invariants, and active/history ID conflicts.
- Added an ID fallback for temporary use on HTTP origins, stale-routine start protection, fractional-weight editing, and bounded paused rest timers.
- Ignore stale asynchronous backup reads when a newer file has been selected, preserving the latest preview and suppressing errors from an older invalid file.

## 2026-10-12 — Frontend audit and polish

- Added original athletic editorial typography with locally served fonts.
- Consolidated responsive styles and improved phone inputs and landscape navigation.
- Fixed imported-history ordering, storage-failure feedback, and recovery errors.
- Added Chromium and Firefox regression coverage, responsive checks, and accessibility scans.

## 2026-10-12 — Initial public implementation

- Added routine planning, exercise library, workout logging, rest timers, history, progress, and preferences.
- Added browser-local persistence, cross-tab coordination, validated backup restore, and corrupt-data recovery.
- Published the personal-use application and reference research.

## 2026-10-14 — Workout artwork cloud recovery

- Fetched and restored the pushed 1,341-match checkpoint after the cloud restored an older 958-match checkout.
- Preserved new original sheets, full prompts and cell reviews; only newly covered IDs replace pending mappings.
- Clarified standing hip raise, band-guide hip abduction, supine rotation, neutral-grip pulldown and bodyweight lateral-step identities without changing saved IDs or units.
- Keep pushing complete assets and recovery logs after each reviewed batch; consult `docs/research/original-art/recovery-state.json` before resuming.

### Raouf: 2026-10-17 — Routine programming v2

- **Scope:** all requested routine programming features in one PR, including
  supersets, duplication, drag handles and accessible arrow reordering.
- **Summary:** schema v2 adds rep ranges, target/actual RPE, exercise rest,
  per-side targets and plain-text cues. Timestamp timers support automatic rest,
  skip, pause/resume, ±15 seconds, vibration and mute-aware sound. Picker and
  saved metadata agree; 24 equipment corrections and incline press/fly aliases
  preserve separate prescription/history rows and original measurement units.
- **Files:** `src/storage.js`, `src/routineProgramming.js`, routine/workout/history
  and preferences components, catalog metadata/audit, shared API validation,
  `ops/Dockerfile`, tests and data/API/migration documentation. Privacy Policy
  1.3 discloses the optional programming and exertion fields.
- **Migration:** `server/migrations/0004-routine-programming.sql`; back up and
  pause old API writers, then run `npm run server:migrate` with migration-role
  `DATABASE_URL` and deploy the matching API before the v2 frontend. Browser
  `forma-v1` data and v1 imports migrate idempotently; invalid old unfinished
  numeric drafts retain their original values for correction and export.
- **Verification:** 88 unit, 49 API, 21 Worker, 14 operations, 348 development,
  55 account and 45 production browser cases pass; lint, formatting, types, docs,
  server/frontend builds, equipment audit and strict 1,411-exercise artwork
  coverage pass. Browser results include exact replays after a test-server exit
  and an isolated 4.4-second performance check with its 10-second limit unchanged.
- **Follow-ups:** coordinated deployment, backup and any privacy notice required
  before rollout. No requested feature is deferred; no deployment or merge here.

### Raouf: 2026-10-17 — Deployment packaging verification

- **Scope:** owner requested full E2E verification, commit, push and redeploy in
  the existing routine programming PR.
- **Summary:** CI exposed the Dockerfile-specific build-context allowlist
  excluding the new shared routine helper and alias JSON. Added both explicit
  inclusions; no application behavior or security boundary changes.
- **Files:** `ops/Dockerfile.dockerignore`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** the previous CI image build failed at COPY with the helper
  missing. Rebuilding the actual pinned Node 26 image and rerunning CI before
  deployment; existing complete local browser matrices remain recorded above.
- **Follow-ups:** staging/production backups, v2 migration, API/frontend rollout
  and hosted verification under the owner's current deployment authorization.

### Raouf: 2026-10-17 — Hosted and responsive routine verification

- **Scope:** full E2E verification for the owner-authorised routine deployment.
- **Summary:** hosted latency exposed a transitional duplicate-heading selector;
  target the active workout h1. Phone journeys open their rest panel and accept
  the card's responsive separator. Add routine programming to the production
  browser matrix; retain exact saved-data, timer and independence assertions.
- **Files:** `tests/routine-programming.spec.js`,
  `playwright.production.config.js`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** 12 focused desktop cases pass across three engines; the
  expanded production suite passes 65 cases across five desktop/phone projects.
  Hosted staging passes all 12 Chromium/WebKit desktop/phone programming cases.
  Staging backups/migration and stored-v2 validation pass; other container IDs
  are unchanged. Firefox hosted TLS was blocked by proxy certificate trust;
  local Firefox production coverage passes with certificate checks unchanged.
- **Follow-ups:** complete CI and the production rollout, then record final
  versions and hosted evidence. Runtime application source remains `c491889`.

### Raouf: 2026-10-17 — Preserve live routine archive compatibility

- **Scope:** production validation during the owner-authorised v2 rollout found
  existing routine `archivedAt` timestamps absent from this checkout's schema.
- **Summary:** retain the bounded optional timestamp in strict validation and
  backups; keep archived routines out of overview/start defaults, with Active /
  Archived views and stale-checked restore/archive actions. Editing preserves the
  timestamp; duplication creates an active copy. Stack the card actions visibly.
- **Files:** shared storage/programming helpers, `App.jsx`, `Routines.jsx`,
  `styles.css`, unit/API/SQL parity and archive browser regressions, production
  browser configuration, data/migration/release documentation and both logs.
- **Verification:** regression failed before the schema correction; 89 unit,
  49 real-PostgreSQL API and 15 focused development browser cases pass. The new
  image validates every stored production workspace on the private host with
  archive metadata intact. All 70 unique production cases are verified, including
  25 programming/archive replays after fixing two menu-interception failures.
  The API matrix also passes under Node 26. Applied migration 0004 is unchanged.
- **Follow-ups:** deploy the matching compatibility image/frontends, verify
  hosted archive/programming journeys and retain the final deployment receipts.
  Production writers remain paused until the coordinated release is ready.

### Raouf: 2026-10-17 — Guard private workspace initialization

- **Scope:** final production-built account verification after archive support.
- **Summary:** account/legal routes intentionally render before the private
  workspace arrives. Derive active routines from an empty list while data is
  null, preserving those routes and the existing private loading boundary.
- **Files:** `src/App.jsx`, `AGENT.md`, `CHANGELOG.md`.
- **Verification:** the existing real-account control and conflict journeys
  exposed the null read before this fix; both now pass against production-built
  assets. Lint, formatting and type checks pass. Backend schema/image is unchanged.
- **Follow-ups:** deploy the frontend correction and complete the full account
  matrix plus final hosted verification; retain failed traces in private scratch.

### Raouf: 2026-10-17 — Verified routine v2 redeployment

- **Scope:** completed owner-authorised commit/push/redeployment in PR #9.
- **Summary:** production and staging serve frontend `27e3728` with matching API
  `cca9b07`. Verified encrypted signed backups bracket SQL 0004; stored workspaces
  and legacy archive timestamps validate, with record counts preserved. No member
  data was exported/deleted and no applied migration or unrelated service changed.
- **Files:** `scripts/deploy-public.mjs`, deployment/gateway/asset/layout receipts
  under `docs/qa/routine-programming-v2`, this log and `CHANGELOG.md`. Control-plane
  requests use `no-store` after a stale/transient permission lookup failed; the
  fresh lookup and final staging deployment succeeded without widening access.
- **Verification:** 89 unit, 49 Node 26 API, 21 Worker, 14 operations, 70 unique
  production browser cases and a fresh 55-case production account matrix pass.
  Hosted production and staging each pass 15 programming/archive journeys. Live
  assets match the build; desktop/phone layouts have no overflow/browser errors.
  Health/anonymous boundaries, private ports and existing memory limits pass.
- **Release:** production `e6ea40f3-dbc8-46ee-a7d6-5fc9eb5205ce`; staging
  `29a7cfc6-0caf-428f-9ba8-58803b287573`. Temporary maintenance access and scoped
  deploy credentials were removed/revoked. Both APIs are healthy.
- **Follow-ups:** preflight candidate validators against live workspace shapes
  on the host before future schema migrations; keep nullable account-loading
  routes covered. Full CI reruns on pushed commits; no requested feature remains
  deferred, and the PR is not merged by this deployment.

### Raouf: 2026-10-17 — Review deployment-label scan findings

- **Scope:** complete the final-head security checks for PR #9.
- **Finding:** the pinned history scanner classified the public deployment image
  label as a generic key in two release receipts. Neither value authenticates
  a request or grants access. The findings were reproduced locally.
- **Files:** `.gitleaksignore` records only the two exact commit/path/rule/line
  fingerprints; this log and `CHANGELOG.md` document the review. No general rule
  or path exception was added, and no credential material was exempted.
- **Verification:** rerun the unchanged pinned full-history scan, docs and patch
  checks before push; final GitHub security/application matrices remain required.
  Deployed frontend/API bundles and saved member data are unchanged.

### Raouf: 2026-10-17 — Await archive edit save acknowledgement

- **Scope:** resolve the final CI production browser failure in PR #9.
- **Evidence:** both runs passed 351 development cases and both 55-case account
  matrices; production passed 69/70. The Chromium trace shows reload while
  `data-saving` is true and the editor displays its busy Save control, before
  the pending browser write completes. A fresh local 70-case matrix passed.
- **Change:** `tests/routine-archive.spec.js` now waits for the editor to close
  after the successful save before reloading. All range/archive persistence and
  duplicate assertions remain, with no sleep, retry or larger timeout added.
- **Verification:** the full 70-case production matrix and nine archive replays
  across three engines pass; final CI remains required. Runtime sources and deployed
  versions remain unchanged; no further member-data operation is needed.

### Raouf: 2026-10-17 — Animate complete routine rows and restore draft selection

- **Scope:** owner-approved follow-up in PR #9; keep the existing branch and PR.
- **Change:** pin Motion 14.3.0 and lazy-load handle-driven whole-row ordering,
  neighbor animation, bounded edge scrolling, cancel and reduced-motion support.
  Preserve editable values with stable keys and latest-state drop commits; block
  structural actions during dragging and Save until lazy fields are ready.
  Restore the routine's full exercise-library chooser with draft/focus retention
  and the lime session-loading backdrop without adding a loading delay.
- **Files:** routine/editor/library components and styles, package manifests,
  browser configurations and regression helpers/specs, the isolated account
  browser runner, `docs/qa/routine-row-drag`, this log and `CHANGELOG.md`.
- **Evidence:** current official Motion/design/accessibility documentation and
  reviewed desktop/touch recordings are linked in QA. Live assets matched the
  recorded release; reachable history did not identify a specific UI revert.
  Regressions reproduced lazy-save, delayed-note and dialog-Escape races before
  fixes. Account profiles now own fresh test servers instead of sharing a
  synthetic rate bucket; production authentication limits remain unchanged.
- **Verification:** 133 production browser cases; 18 lazy/stale-draft, 15 saved-note
  and 10 dialog-Escape checks; 89 unit, 49 API, 21 Worker and 14 operations cases
  passed, as did all 65 isolated account cases. Final CI runs 650 browser cases
  with zero retries. Final production-account, security/CI and hosted deployment
  receipts are retained in PR #9.
- **Follow-ups:** publish this frontend to staging and production only after
  final-head checks pass; verify hosted behavior/assets and remove temporary
  staging access. No API/schema/member-data change or PR merge is required.

### Raouf: 2026-10-17 — Use literal account project filtering

- **Scope:** resolve the final-head static-analysis finding in PR #9.
- **Finding:** Semgrep flagged the account runner's generated wildcard regular
  expression for possible excessive backtracking. Replace it with literal
  segment matching; only `*` is special and no dynamic regex is constructed.
- **Files:** `scripts/test-account-browsers.mjs`, this log and `CHANGELOG.md`.
- **Verification:** eight CLI discovery/selection checks pass, including exact,
  prefix/suffix/multiple wildcards, literal punctuation and mixed invalid filters.
  Lint, formatting and the unchanged pinned Semgrep scan pass with zero findings.
  Final CI reruns all checks; application sources, authentication limits and
  browser assertions are unchanged.

### Raouf: 2026-10-17 — Bind drag effects to their gesture

- **Scope:** fix the fast-release crash caught by complete development testing.
- **Evidence:** the existing duplicate/drag journey hit a null scroller reference;
  a new rapid-release regression reproduced it in both initial attempts.
- **Change:** retain the gesture object in active state and check its identity
  before installing effects, scrolling or cleanup. An ended gesture cannot read
  a cleared reference or cancel a newer gesture. Reject older queued gesture
  events by timestamp, including a release after a fast restart. Preserve exact
  saved values.
- **Files:** `src/components/RoutinePrescriptions.jsx`,
  `tests/routine-drag.spec.js`, QA notes, this log and `CHANGELOG.md`.
- **Verification:** rerun rapid-release and original duplication regressions
  across engines: all 18 repeated checks pass. Independent review has no further
  actionable finding; lint, formatting, types and docs pass. Complete the full
  matrices on the final head (658 browser cases, zero retries).
- **Follow-ups:** deploy both frontends only after final checks pass; record
  hosted verification in PR #9. API, schema and member data remain unchanged.

### Raouf: 2026-10-17 — Continue collision checks after fast pointer movement

- **Scope:** close the last issue found by the complete 390-case local run.
- **Evidence:** 389 cases passed; WebKit reached the physical two-slot target
  after a roughly 45ms move but its preview remained one slot behind for seconds.
  Motion advances one neighbor per rendered update and stops at zero velocity.
- **Change:** continue the existing RAF collision check in the last pointer
  direction while held. Update direction on reversal; actual scrolling takes
  precedence. Retain neighbor layout centers, DOM identity guards and bounded
  scrolling. Preserve the failing test and add an exact multi-slot save case.
  Guard absent boundary neighbors; every drag scenario now fails on page errors,
  exposing an exception that saved-data assertions alone had not caught.
- **Files:** both prescription components, drag regression spec, QA notes,
  this log and `CHANGELOG.md`.
- **Verification:** run repeated rapid-release, multi-slot, Escape and original
  duplication regressions across engines. Production covered 141 cases in the
  full run; two offscreen phone test drops were corrected to use a tall phone-width
  viewport, then the exact multi-slot case passed 15 repeats across five profiles.
  Final CI runs all 666 browser cases with zero retries and exact data checks.
- **Follow-ups:** deploy both frontends after final-head verification, then
  check hosted behavior and assets. No API/schema/member-data change is needed.

### Raouf: 2026-10-17 — Resolve the drop slot synchronously on release

- **Scope:** handle release before the next preview collision frame in PR #9.
- **Evidence:** the superseded CI duplicate/drag journey retained its original
  slot; six local repeats reproduced one failure before this fix.
- **Change:** save the pointer anchor and resolve valid releases against virtual
  row positions built from entry-keyed heights. Derive direction from the final
  coordinate and walk adjacent centers. Capture the anchor at pointer-down to
  account for visible spring positions. Cancelled gestures bypass resolution;
  latest-state commits continue preserving editable values and supersets.
- **Files:** `src/components/RoutinePrescriptions.jsx`, drag regression spec,
  `src/components/RoutinePrescription.jsx`, QA notes, this log and `CHANGELOG.md`.
- **Verification:** strengthen the rapid three-gesture test to an explicit known
  saved order using stable exercise identities across pending drops. Independent
  review found no actionable resolver issue. All 36 repeated regressions and
  the complete 143-case production matrix pass, with no page errors. Lint,
  formatting, types and docs pass. Final CI runs 666 browser cases without retries
  before deployment, retaining exact data and performance assertions.
- **Follow-ups:** redeploy both frontends after clean verification and retain
  hosted assets/boundary receipts in PR #9. No backend/data change is needed.

### Raouf: 2026-10-17 — Complete page-entry focus before paint

- **Scope:** resolve the remaining WebKit legal-keyboard failure in final CI.
- **Evidence:** the trace shows the legal heading without its navigation tabindex
  after load, then gaining it during the test's contents-link focus operation.
  The delayed page-entry effect stole focus before Enter could activate the link.
- **Change:** run the existing title/page-heading focus in `useLayoutEffect` so
  it completes before paint in this client-rendered app. Preserve the original
  keyboard assertion and navigation behavior; add no timer or test retry.
- **Files:** `src/hooks/useNavigation.js`, QA notes, this log and `CHANGELOG.md`.
- **Verification:** independent review found no actionable concern. Run repeated
  legal, navigation and keyboard checks: all 72 pass across three engines. Lint,
  formatting, types and docs pass. Complete final-head CI before deployment;
  browser assertions and performance budgets remain intact.
- **Follow-ups:** retain the CI trace privately, finish both frontend deployments
  and record live verification in PR #9. No backend/schema change is needed.

### Raouf: 2026-10-17 — Keep the Escape preview gesture onscreen

- **Scope:** correct the mobile fixture exposed by final CI in PR #9.
- **Evidence:** development passed 393/393; production passed 142/143. The
  failing Escape trace moved the pointer to y=790.59375 in a 664px viewport,
  then expected another in-bounds preview collision while held offscreen.
- **Change:** give this two-slot phone gesture the same 1100px height as the
  multi-slot save case and assert its held pointer is inside the viewport and
  dialog. Preserve exact preview, Escape, original-order and superset checks.
  Normal-height edge scrolling, touch tests and application code are unchanged.
- **Files:** `tests/routine-drag.spec.js`, QA notes, this log and `CHANGELOG.md`.
- **Verification:** all 25 repeated Escape cases pass across five production
  profiles, without retries. Independent review has no actionable finding;
  lint, formatting, types, documentation and whitespace checks pass. Complete
  the full production matrix and final-head CI before redeploying both frontends.
- **Follow-ups:** record final CI and hosted receipts in PR #9; no API, schema,
  member-data change or merge is required.

### Raouf: 2026-10-17 — Verify trusted presses in the rapid drag regression

- **Scope:** fix the rapid-drag driver issue exposed by final CI in PR #9.
- **Evidence:** push development passed 392/393 while independent PR development
  and production passed 393/393 and 143/143 on the same application. The failing
  trace shows Playwright pressing an animated interceptor, then retrying without
  releasing the mouse. An isolated WebKit reproduction emits no source press.
- **Change:** resolve handle hit-testing with hover, then send one trusted
  mouse-down/move/up per gesture and assert all three native handle presses.
  Retain immediate releases, no Save waits between gestures and exact saved
  order and field assertions. Application code and retry settings are unchanged.
- **Files:** `tests/routine-drag.spec.js`, QA notes, this log and `CHANGELOG.md`.
- **Verification:** all 15 repeated rapid gestures pass across three engines;
  lint and formatting pass. Independent review found no actionable concern.
  Complete full production and final-head CI before frontend deployment.
- **Follow-ups:** record CI/live receipts in PR #9; no backend, schema,
  member-data change or merge is required.

### Raouf: 2026-10-17 — Freeze drop geometry at native pointer release

- **Scope:** preserve the released slot when the next gesture scrolls immediately.
- **Evidence:** the explicit-input phone fixture first exposed offscreen target
  centers. Align the list below the header before each press, fit the phone-width
  rapid sequence onscreen and assert visible release coordinates. With all three intended
  native presses verified, the old bundle failed 11/20 valid rapid-scroll cases
  across engines, changing saved order and sometimes splitting the superset.
- **Change:** snapshot the resolved order in window pointer-up/cancel capture,
  before Motion's delayed end callback or subsequent scrolling changes geometry.
  Bind the snapshot to the native press, pointer ID and start timestamp, capture
  the visible anchor before focus and accept only one release per press. The
  eventual commit still validates cancellation, timestamp, keys and latest values.
  Preserve the current preview when stationary edge scrolling has advanced it,
  instead of resolving that release against the original pointer anchor. Clear
  this marker whenever the pointer moves, so a return does not reuse it.
  Measured visible/focused WebKit frames took roughly 200–300ms: the old 100ms
  scroll cap discarded elapsed time. Preserve elapsed time up to a bounded
  500ms and cross all reached neighbor centers in one preview commit, retaining
  DOM-key guards, speed and exact data assertions without larger test budgets.
- **Files:** both prescription components, rapid-drag regression, QA notes,
  this log and `CHANGELOG.md`.
- **Verification:** 12 repeated rapid-scroll regressions pass across three
  development engines, then all 30 rapid/top-edge repeats pass across five
  production profiles with an explicit guest build. Independent review found
  no actionable issue. Lint, formatting, types, documentation and whitespace
  checks pass. All 60 rapid, fast-multi-row and top/bottom-edge repeats then pass
  across five production profiles after elapsed-time and collision catch-up fixes.
  The complete production matrix then passes 143/143. Complete the remaining
  development matrix and final-head CI before deployment, with zero retries
  and unchanged exact data, cancellation and performance assertions.
- **Follow-ups:** publish both frontends and retain final CI/live receipts in
  PR #9; no backend, schema, member-data change or merge is required.


### Raouf: 2026-10-23 — Native iPhone offline training foundation

- **Scope:** Start the supplied iOS master/motion plans in an isolated `ios/`
  SwiftUI project. Current source wins over stale plan examples: workspace v2,
  1,711 accepted exercise IDs, 1,411 selectable movements and website policy v1.3.
- **Summary:** Added four native tabs, routine editing/search/attributed guides,
  measurement-aware set completion/undo, persistent rest, notes, receipt and real
  empty-first progress; SQLite actor transactions/recovery/revisions, explicit
  export/logical reset, protected backup-excluded storage, appearance/motion/haptic
  preferences, original decorative art/icon and pinned macOS verification workflow.
  Saved feedback follows COMMIT; unfinished numeric drafts are labelled unsaved.
  Native account transport/import, production services and publication are absent.
- **Files:** `ios/` app/core/tests/resources/project/docs/design; native resource
  generator and contract-check scripts; `unit/ios-resources.test.js`;
  `.github/workflows/ios.yml`; root README, AGENT and CHANGELOG.
- **Verification:** Swift 6.2 package 30/30; JS unit 127/127; actual Swift-generated
  workout exports 1,711/1,711 pass strict web validation; deterministic resources,
  lint, Prettier, TypeScript, docs, existing web build, native syntax/format,
  plist/JSON/YAML and whitespace pass. Restored stale installed dependencies with
  the unchanged lockfile. Native SwiftUI typecheck/simulator/device checks were
  not possible on Linux. Evidence: `ios/docs/verification.md`.
- **Follow-ups:** Build/run the native scheme on Mac; complete keyboard/accessibility,
  device interruption/protection and performance evidence, native auth/import and
  App Review/legal/rights/signing gates. No push, deployment or store submission.


### Raouf: 2026-10-23 — Apple design and Liquid Glass refinement

- **Scope:** Read the native app file by file and refine it against 52 official
  Apple text/API/session sources (including five complete WWDC26 transcripts) and three
  inspected HIG reference images. The source register distinguishes living docs,
  2026 changes and API availability; no whole-Apple-website claim is made.
- **Summary:** Added guarded native resume accessories and a single functional
  glass rest pane, semantic glass foregrounds, opaque accessibility alternatives,
  high-contrast tokens and narrow/large-text reflow. Kept data surfaces opaque.
  Added direct strict locale-aware target entry, protected profile/notes drafts,
  an in-sheet picker journey, native chart accessibility and direct Finish.
  Serialized local writes, rechecked queued session identities, preserved unequal
  side values and bounded SQLite BLOBs before Data allocation. Completed source
  provenance, reproducible unchanged icon tooling and Xcode/SDK 26.1 CI gates.
- **Files:** Native app/theme/core/tests, project/CI, generated source manifest,
  resource generator/tests, design provenance/tooling, source/file-review docs,
  README, AGENT and CHANGELOG. Per-file hashes and dispositions:
  `ios/docs/native-file-review.json` and `ios/docs/native-design-review.md`.
- **Verification:** Swift 44/44, JS 129/129 (12 resource cases), actual native export
  parity 1711/1711; deterministic resources, original icon pixels, lint, types,
  Prettier, docs, existing web build, Swift syntax/format and config parsing pass.
  Thirty-seven solid-color text/border pairs meet their 4.5:1/3:1 targets; this
  does not cover glass compositing. Five native UI journeys are authored but not
  run here. Xcode/SwiftUI compilation and rendered/device QA remain unrun on Linux.
- **Follow-ups:** Execute the enforced SDK 26.1+ native workflow on Mac and complete
  the actual narrow/large-text, keyboard, VoiceOver, motion/transparency/contrast,
  glass compositing and device matrix before visual sign-off or distribution.
  No push, deployment, TestFlight or App Store submission occurred.


### Raouf: 2026-10-23 — Full native correctness audit

- **Scope:** All 68 authored native files, eight integration files and six shared
  contract modules; preserve the loaded draft and no-publication instruction.
  Current Apple source register: 62 text/API/session sources and three inspected
  reference images. Complete source reading, all-record generated checks and
  decoded assets are distinguished in the per-file SHA-256 ledger.
- **Summary:** Fixed workout/notes acknowledgement races without dropping queued
  lifecycle saves; bound completion/add-set work to captured session/entry IDs;
  corrected duplicate-entry previous-set lookup, deleted-history detail retention,
  per-side range traps, prefix-colliding draft cleanup and duplicate routine saves.
  Kept loaded timed-distance values visible and volume units consistent. Added
  portable backup names, export snapshot cleanup and compact 20 MiB-bounded export;
  a valid 150,000-set backup now occupies 11.6 MB instead of 36.4 MB. Aligned native
  canonical validation using 38 shared boundary records; deduplicated identical
  corrupt recovery originals; strengthened actual native default/unit/completion
  comparisons. Avoid repeated history parsing on unchanged-history commits.
- **Files:** Native app/core/tests/fixtures, contract checker, resource/boundary
  unit tests and CI triggers; Apple/privacy/verification/file-review docs; README,
  AGENT and CHANGELOG. `ios/docs/native-file-review.json` lists every input hash.
- **Verification:** Fresh Swift 62/62 and JS 134/134 pass; all 1711 fresh actual
  native exports pass strict web validation and independent default-measurement
  comparisons. The session 422-input probe has no rejected native-accepted output;
  three stronger native whitespace-name rejections remain intentional. A 150,000-
  set export round-trips and passes the web backup reader. Resources/icon, lint,
  types, formatting, docs, web build, Swift syntax/format and config parsing pass.
  Linux Foundation benchmark identifies avoidable 191–341 ms history rebuild work;
  the equality guard takes 0.020–0.066 ms in that harness, not an iPhone measurement.
- **Follow-ups:** Eight authored UI journeys remain unrun on Linux. Xcode/SwiftUI
  compilation, simulator/device accessibility, keyboard, interruptions/protection,
  performance, archive/privacy/legal/rights/signing and Store gates remain open.
  No native import/account transport, server boundary or published state changed;
  no push, deployment, TestFlight upload or App Store submission occurred.


### Raouf: 2026-10-26 — First Xcode build and file-by-file native audit

- **Scope:** All 76 files from `57d685a`, on macOS with Xcode 27.1 / iOS 27.1 SDK
  for the first time; Apple Watch requirements rechecked against 2026 sources.
- **Summary:** The app did not compile: `PlanView` used a nonexistent
  `Section(title) { } footer: { }`. Native workout start now rejects per-side
  rep ranges above 50, matching `main`'s `perSideTargetError`. The receipt no
  longer blanks while dismissing; inline save errors no longer replay as stale
  root alerts; UI tests query the finish alert by label. Cached date formatters,
  indexed exercise lookup and empty-query search skip avoidable per-row work.
- **Files:** Native app (`AppModel`, `FORMAApp`, `PlanView`, `WorkoutView`,
  `YouView`), core (`WorkoutEngine`, `ExerciseSearch`), tests, UI tests;
  `ios/docs/full-audit-2026-10-26.md`, `ios/docs/verification.md`; AGENT, CHANGELOG.
- **Verification:** Swift 63/63; contract probe 1711/1711; Debug and Release
  Xcode builds without Swift warnings; swift-format clean; resources regenerate
  without diff; JS 134/134, lint, Prettier, types, docs. UI journeys not run (no
  simulator runtime installed). Watch API availability matched SDK headers.
- **Follow-ups:** Run the UI journeys on a simulator; open a PR so the Native iOS
  workflow runs for the first time (confirm `macos-15` has Xcode 26.1+); update
  the Watch matrix's current-state column for this branch; hold timer parity.
  No push, deployment or store action occurred.


### Raouf: 2026-10-26 — Native hold timer and Apple Watch workouts

- **Scope:** Close the hold-timer gap with the web (PR #20) and add an Apple Watch
  companion: a workout started on the iPhone checks for the Watch, begins when
  Start is pressed on the Watch, and the Watch records it to Apple Health.
- **Summary:** `HoldTimer.swift` ports the web rules (5 s to 60 min, unit steps,
  default from the next unfinished set, legacy plank logs a rep per 10 s, no timer
  for per-side plank) and `WorkoutEngine.logHold` completes the set with rest
  exactly as ticking does. The workout screen adds the countdown with pause, end
  early, cancel, keep-awake, haptic, tone unless muted and a VoiceOver
  announcement. `FORMAWatch` (watchOS 10) runs `HKWorkoutSession` and
  `HKLiveWorkoutBuilder`, mirrors to the iPhone, recovers after a crash and saves
  in Apple's stop/end/finish order. The iPhone checks pairing and installation
  first and starts on its own when no Watch is paired. Finish saves the Watch
  workout; discard discards it. Heart rate and energy stay in Apple Health, so
  the workspace contract is unchanged. The privacy notice, inventory and review
  matrix now describe the Health use.
- **Files:** `ios/Sources/FORMACore/{HoldTimer,Models}.swift`, `HoldTimerTests`;
  `ios/Shared/`, `ios/FORMAWatch/`, `WatchWorkoutCoordinator`,
  `StartWorkoutSheet`, `AppModel`, `FORMAApp`, `WorkoutView`, `TodayView`,
  `PlanView`, entitlements, `Info.plist`, `project.yml`;
  `scripts/build-ios-resources.mjs` and regenerated `legal.json`/manifest,
  `unit/ios-resources.test.js`; `ios/docs/apple-watch.md` and privacy docs;
  README, AGENT, CHANGELOG.
- **Verification:** Swift 71/71; contracts 1711/1711; iPhone + embedded Watch
  build (simulator Debug, device Release) and Watch scheme build without Swift
  warnings; Watch binary arm64 + arm64_32; resources check, JS 134/134, lint,
  Prettier, types, docs; swift-format clean. No simulator or device run.
- **Follow-ups:** Test on the real iPhone and Ultra 2 (detection, permissions,
  live metrics, reconnect, one Health workout per finish, none on discard,
  locked-phone save, recovery, battery, heart-rate sample density). Set up the
  team, bundle IDs and HealthKit capability for signing. Update the Watch
  matrix's current-state column. No deployment or store action occurred.
- **Release:** Committed as `718e8cf` and pushed to `origin/work` on 26 October
  2026 (no pull request yet, so the Native iOS workflow has not run). Decisions,
  15 evidence-backed claims and the new iOS docs are recorded in Zurvan.

### Raouf: 2026-10-29 — Private native widgets and training audit

- **Date/scope:** 29 October 2026, Australia/Sydney; native iPhone/Watch audit on `feat/frontend-widgets-2026-10`, preserving the existing dirty account/navigation baseline at `c0883a3`.
- **Summary:** Added six WidgetKit families with owner-scoped opt-in, protected committed snapshots and precise draft-safe links; refined Today/accessibility layouts; repaired hold retries, recovery/import ownership and Watch failure/reconnect status. Release coverage instrumentation is disabled; test coverage remains opt-in.
- **Files:** Native app/core/Watch/widget/shared-surface sources and tests, `ios/project.yml`, privacy/resources/README, generator, widget bundle validator and CI. Exact paths and 146-path baseline reconciliation: `ios/docs/audits/frontend-widget-2026-10/FILE_LEDGER.md`; ten reports and original visual evidence accompany it.
- **Verification:** 141 core + 4 surfaces, 32 hosted app, 24 UI regressions, separate real widget gallery/install/link and three dark tours passed; final focused layout/render reruns passed with 120 widget images. 151 web unit tests and 1,711 native contract cases passed. Signed Release/bundle checks and final iPhone installation passed; launch remained locked. Short Simulator trace captured; no physical performance claim.
- **Follow-ups:** Unlock/connect the companion iPhone by USB for launch and Watch pairing; verify passcode widgets, Watch/Health recovery, physical accessibility, older runtimes, live staging account deletion and Store/legal/privacy gates. Live Activity/Watch complications remain explicitly deferred. No commit, push, merge, production deployment or Store submission.

### Raouf: 2026-10-29 — Publish native account and widget checkpoint

- **Date/scope:** 29 October 2026, Australia/Sydney; owner-authorized feature-branch delivery and durable handoff.
- **Summary:** Committed native accounts/navigation, protected widgets and the audited training fixes as `076e267c6a4b3b5081348ddbd40cf53e22700ffd`; pushed `feat/frontend-widgets-2026-10` and verified the matching remote ref.
- **Files:** AGENT, CHANGELOG, root/native READMEs, account review, audit publication records and reconciled file ledger. Zurvan reference note recorded privately; source ingestion/index refresh belongs to this delivery postflight.
- **Verification:** Staged source hashes matched the settled audit; staged additions secret scan had zero findings. Existing native/web/contract test evidence retained. First-push GitHub CI was in progress, not a claimed pass.
- **Follow-ups:** Finish locked-phone/Watch, physical privacy/accessibility/performance and live staging account gates. No merge, production deployment, Store action or public Zurvan push.

### Raouf: 2026-10-29 — Prepare safe branch consolidation

- **Scope:** owner-authorized merge and cleanup of accumulated local/remote branches.
- **Summary:** preserved all 38 starting tips, combined the native work, release records, historical Watch audit and dependency updates. Resolved log conflicts without dropping entries; retained the narrow patched-Undici override for the new Miniflare version.
- **Files:** package manifest/lock, AGENT/CHANGELOG, historical audit annotations and `docs/maintenance/branch-consolidation-2026-10-29.md`.
- **Verification:** 151 unit, 35 Worker, 20 repeated WebKit journeys and 1,711 contract cases passed; static/build/resource/docs checks passed; OSV found no vulnerable lockfile packages. Combined remote CI and Native iOS CI remain separate gates.
- **Follow-ups:** merge validated integration, delete only main-contained branch tips with race checks, preserve all worktree files, and record final outcomes. No production deployment or Store action.

### Raouf: 2026-10-29 — Compile the motion resolver on older SDKs

- **Scope:** integration portability defect exposed by Native iOS CI on SDK 26.2.
- **Summary:** replaced the unavailable SwiftUI Cross-Fade environment key with UIKit's iOS 14 preference/notification at the root, initialized before first render and refreshed on foreground. Kept one resolver and existing Off/Minimal/accessibility priority.
- **Files:** `FormaMotion.swift`, hosted navigation regressions, Apple source register and consolidation record.
- **Verification:** 33 hosted app and four motion/navigation UI tests passed on local Xcode 27.1; strict Swift lint passed. Older-SDK CI rerun is still required.
- **Follow-ups:** finish combined CI/main merge and remaining branch cleanup. First safe cleanup removed 11 local/13 remote already-merged branches; worktree files and recovery refs retained. No deployment.

### Raouf: 2026-10-29 — Repair compact-phone integration journeys

- **Scope:** failures discovered while validating the all-branch consolidation on iPhone SE and the older CI SDK.
- **Summary:** keep Start above navigation at the largest accessibility size by placing metadata after it; reveal lazy account/history/profile controls; verify consent state explicitly; select the system widget provider row and leave Home-button editing correctly.
- **Files:** TodayView, account/history/navigation/widget UI journeys, Apple source register, consolidation record, AGENT and CHANGELOG.
- **Verification:** final compact account/history 5/5; preceding widget install/link, profile draft and largest-text geometry checks pass. Signed Release/widget bundle, strict Swift formatting, docs and added-line secret checks pass. Combined web/security CI at 5756291 passed, including 902 browser executions; final older-SDK CI remains the merge gate.
- **Follow-ups:** preserve all assertions and original branch ancestry; finish main merge/deletion only after final CI. Physical-device and distribution gates remain; no production deployment or Store action.

### Raouf: 2026-10-29 — Verify gallery launch and drag readiness

- **Scope:** the two remaining system/test setup failures in consolidation CI.
- **Summary:** activate the running test app through Home before widget discovery and check sharing remains enabled; wait for the real drag handle to be actionable before measuring raw pointer coordinates. Preserve all installation, routing, scroll and saved-data assertions with zero retries.
- **Files:** widget gallery UI test, routine drag test, Apple source register, consolidation record, AGENT and CHANGELOG.
- **Verification:** fresh compact simulator widget installation/link passes; 20 mobile WebKit repetitions and all 20 edge cases across five production browser/device projects pass. Lint, formatting, docs and added-line secret checks pass. Application/Watch/widget source is unchanged; final combined CI remains the merge gate.
- **Follow-ups:** merge and delete remaining branch refs only after final checks; retain all 38 original tips and existing physical-device/distribution gates.

### Raouf: 2026-10-29 — Budget both installed native runtimes

- **Scope:** measured native CI cancellation after the complete primary suite passed.
- **Summary:** increase the job limit from 35 to 65 minutes for the observed 26-minute primary build/test plus a second full iOS 26.0 suite. Keep all tests and runtime coverage enabled.
- **Files:** Native iOS workflow, consolidation record, AGENT and CHANGELOG.
- **Verification:** CI at 063abaa passed 33 hosted and all 25 UI tests on iOS 26.2, plus the protected widget check; GitHub confirmed the 35-minute job timeout during fallback. Workflow syntax/docs and secret checks pass; the rerun must establish the fallback result.
- **Follow-ups:** merge and retire remaining refs only after final validation; do not describe the interrupted fallback as a pass. Existing hardware/distribution gates remain.

### Raouf: 2026-10-29 — Isolate manual-password UI fixtures

- **Scope:** the sole remaining iOS 26.0 fallback failure in consolidation CI.
- **Summary:** configure the isolated simulator's AutoFill setting before the negative-password journey; assert it is off and retain every password-length and consent check. Keep production new-password support and prevent physical-device setting changes.
- **Files:** account UI test, Apple source register, consolidation record, AGENT and CHANGELOG.
- **Verification:** complete local signup journey passed in 92.947 seconds after switching suggestions from on to off; preceding sign-in/guest journeys passed. Strict Swift formatting, docs and added-line secret checks pass. Final combined CI remains the merge gate.
- **Follow-ups:** merge and retire remaining refs only after final checks; preserve all 38 starting tips, worktree files and physical-device/distribution gates. No production service or Store action.

### Raouf: 2026-10-29 — Handoff with native CI blocked

- **Scope:** preserve the branch consolidation work and document its unfinished validation.
- **Summary:** PR #34 remains open at `846a6fe`; main is not merged. The web/account/security run passed, while native CI still needs a clean full run. Eleven local and thirteen remote branch refs were retired in the earlier safe phase; remaining branch cleanup is pending. Original tips and worktree files are retained.
- **Defects and evidence:** native run 40800619323 attempt 1 passed 33 hosted and 25 UI tests on iOS 26.2, then stalled starting the iOS 26.0 test host and was cancelled at the 65-minute job limit. Attempt 2 passed 33 hosted tests but failed one of 25 primary UI tests: the Settings automation selected a non-interactive AUTOFILL heading at AccountExperienceTests.swift:168. The other 24 UI tests passed; fallback did not run. iOS 17 has not been verified on the hosted runner because its runtime was unavailable.
- **Fix under CI:** the Settings query now matches only rows (buttons or cells), never a same-titled section heading; password and consent assertions are unchanged. No iOS 26 simulator runtime is installed locally, so hosted native CI is the verification. Full logs and next steps are in the consolidation record.
- **Follow-ups:** validate the selector on both iOS 26.2 and 26.0, run full CI, then merge with ancestry preservation and execute guarded cleanup. Update the final records and Zurvan after actual completion. Current phone and Watch installation attempts were blocked by disconnected device services; no current installation success is claimed.

### Raouf: 2026-10-29 — Finish branch consolidation

- **Scope:** owner-authorized merge of PR #34 and retirement of every superseded branch.
- **Summary:** the Settings fixture now selects only rows (`50803a1`). Native CI passed on iOS 26.2 and 26.0 (33 hosted + 25 UI tests each) and application CI passed. PR #34 merged as `73f2e83`; main is the only remote branch and all 38 original tips have recovery refs.
- **Files:** account UI test, consolidation record, AGENT and CHANGELOG.
- **Verification:** guarded cleanup dry run, then execution: 17 local and 19 remote explicit deletions plus GitHub's automatic removal of the two Dependabot heads; main parity 0/0. iPhone Air Release install and launch succeeded.
- **Follow-ups:** the Watch install is blocked by RemotePairing 1035. The iOS 17 hosted runtime was unavailable. Physical privacy, accessibility and distribution gates remain.

### Raouf: 2026-10-29 — iOS UI/UX audit fixes

- **Scope:** native iPhone app, Apple Watch app and widgets. Six static audits (Today/Plan/Progress/You and shell, accounts, workout logging, visual system, Watch, widgets) produced 12 distinct High findings; all High and Medium findings, plus the low-risk Low findings, are fixed.
- **Summary:** rest ends reach a locked phone (screen kept awake during rest, local reminder in the background); the workout resumes on the first unfinished exercise; set errors appear on the set; dark-mode hold buttons are legible. Today and the widget offer the next routine in rotation, as the web does. Tab re-tap pops to root through value-based navigation paths, and labels stay at accessibility sizes. Forced sign-outs are explained and announced; a signed-out member can remove the saved copy, and a deleted account's synced copy is removed. Watch: separate controls page, Saving state, Paused text, minute-only Always On, Health permission checks, Retry save, disconnects and stale heart rate shown on the iPhone. Widgets: the privacy message stays readable, locked reads back off within the reload budget, labels match their destination. Design system: lime button edge (≥6:1 in light mode), boundary, radius, spacing and numeral tokens, account haptics, a 207 KB hero strip, and dark and tinted app icons. App and widget brand colours come from one `BrandPalette`.
- **Files:** `ios/FORMA` (App, Features, Account, DesignSystem, Resources), `ios/FORMAWatch`, `ios/FORMAWidgets`, `ios/WidgetPresentation`, `ios/Sources`, tests, `scripts/check-ios-widget-bundle.py`, Watch and privacy docs, AGENT and CHANGELOG.
- **Verification:** build-for-testing (app, Watch, widgets, all test targets) succeeds; `swift test` passes 144 core tests with 0 failures; 1711 Swift-generated workouts pass the web contract; resource check in sync; swift-format strict lint clean on changed files. New app-target tests run first in CI. Nothing has run on a simulator here, at the owner's request.
- **CI fixes:** the deletion-request ledger compares times in the unit it stores, so a request made this instant is no longer rejected as future-dated (failed on the iOS 26.0 run). The native job limit rises from 65 to 90 minutes: the iOS 26.2 run plus the iOS 26.0 rerun have taken up to an hour, and one run was cancelled at the limit.
- **Follow-ups:** device checks listed in the PR. Product decisions are not implemented: editing or deleting finished workouts, the fixed Sydney time zone and kg-only units, the system tab bar, syncing a Watch pause to the phone clock, the web keeping a running rest when a set is corrected, and Live Activities (see research).

### Raouf: 2026-10-30 — Workout Live Activity

- **Scope:** native iPhone Lock Screen, Dynamic Island, StandBy and (iOS 18+) Apple Watch Smart Stack/CarPlay `.small` presentation for an active workout.
- **Summary:** one `WorkoutLiveActivityController` follows the saved workspace from its single observer. It starts in the foreground when Live Activities are allowed and You › "Show workout on Lock Screen" is on (default on, local to this iPhone). It updates only when the mapped state changes (timers are system-rendered), and ends immediately on finish, discard, sign-out, account switch, reset, load failure or the switch turning off. On relaunch it adopts the matching activity and ends all others; a workspace that is still opening never ends it, and a swiped-away activity is not restarted for that workout. Lock Screen and Island show a neutral title, `privacySensitive` routine/exercise names, set position, elapsed time and the rest countdown, with Complete set and Skip rest buttons (`LiveActivityIntent`, unlock required, same engine path as the app, ignored for another session). The payload stays under 1 KB. No push tokens, notes, account data or Health metrics.
- **Files:** FORMASurfaces `WorkoutActivityState`; app controller, mapping, AppModel hook and preference, You toggle; WidgetPresentation attributes, views and intents; FORMAWidgets bundle; `NSSupportsLiveActivities`; widget bundle check; architecture, privacy and README docs; tests.
- **Verification:** build-for-testing succeeds with no function over ~0.23 s type-checking (no iOS 27-only API, for CI's iOS 26.2 SDK); `swift test` 144/144; docs and swift-format clean. Signed Release installed on the owner's iPhone Air. App-target tests compile and run first in CI.
- **Follow-ups:** physical checks: start, update and end on device, no leftover after discard, sign-out or force-quit, locked-screen redaction of names, landscape and two-activity Dynamic Island widths, StandBy, Watch Smart Stack next to FORMA's own Watch app, and both buttons from the Lock Screen.

### Raouf: 2026-10-30 — Tab bar motion, set row balance and workout toolbar

- **Scope:** native iPhone tab bar, active workout set rows and the active workout toolbar.
- **Summary:** each tab's symbol fills when chosen and plays its own SF Symbols effect: Today's sun turns (`rotate`, iOS 18), Plan's stack lifts layer by layer (`bounce.up.byLayer`), Progress's line draws itself (`drawOn` transition, SF Symbols 7 on iOS 26) and You waves (`wiggle`, iOS 18). Older systems bounce, and below full motion the symbols only change. The highlight slides on a new `tabSelection` spring (420 ms, bounce 0.28) with a selection haptic. Set rows are columns of caption over a 48 pt box: Set, the fields and a Done column whose complete button matches the fields' height and 10 pt radius, bottom-aligned, and the row now fills its card. On iOS 26 the toolbar is three Liquid Glass groups: a round close button (named "Save & close" for VoiceOver), the actions menu, and a prominent lime Finish set apart by a fixed `ToolbarSpacer`. Earlier systems keep the text buttons.
- **Files:** `ios/FORMA/DesignSystem/TrainingTabBar.swift`, `FormaMotion.swift`, `ios/FORMA/Features/WorkoutView.swift`, `ios/docs/commit-2/MOTION_SPEC.md`, AGENT and CHANGELOG.
- **Verification:** build-for-testing (app, Watch, widgets, all test targets) succeeds with no new slow type-checks and only SDK 26.x API behind availability checks; swift-format strict lint clean. Accessibility names and identifiers the UI tests use are unchanged. Nothing has run on a simulator here, at the owner's request.
- **Follow-ups:** check on device that each tab effect reads well in light and dark mode, and that the set row fits at large text sizes (it falls back to the stacked layout).

### Raouf: 2026-10-30 — Firmer tab haptics and a polished Progress chart

- **Scope:** native iPhone tab bar haptics and the Progress lifting-volume chart.
- **Summary:** changing tab now plays its own firm tap (`tabChanged`, solid impact at 0.85), stronger than the light selection tick it used before; tapping the selected tab to go back to its start plays a softer one (`tabReturned`, soft impact at 0.65). Both respect You › Haptics. The chart opens with a large readout of the latest workout's volume and a capsule showing the change from the workout before (arrow and whole percentage, never colour alone). Touching or dragging across the chart selects a bar: the readout follows it with a numeric roll between real totals, the touched bar is solid and the rest step back, and each new bar ticks the selection haptic. A dashed average line, slimmer rounded bars, dashed gridlines and compact axis values (1.2K) finish it. Bars still draw their real values at once and are never grown from zero; the value list stays for VoiceOver.
- **Files:** `ios/FORMA/DesignSystem/FormaHaptics.swift`, `TrainingTabBar.swift`, `ios/FORMA/Features/ProgressView.swift`, `ios/FORMAAppTests/FormaDesignSystemTests.swift`, AGENT and CHANGELOG.
- **Verification:** build-for-testing (app, Watch, widgets, all test targets) succeeds with no new slow type-checks; swift-format strict lint clean; a new app test pins the two tab haptics and keeps them distinct from account and set haptics. Nothing has run on a simulator here, at the owner's request.
- **Follow-ups:** feel both tab haptics on device, and check the chart readout and selection in light and dark mode with one, two and eight workouts.

### Raouf: 2026-10-30 — Tab bar collapse, page-end clearance and the Progress tab effect

- **Scope:** native iPhone floating tab bar on every tab and pushed screen, and the Progress tab symbol.
- **Summary:** verified on the owner's iPhone with an on-device UI probe (separate test storage) before and after. Three faults, each confirmed with measurements. (1) The bar never collapsed: `onScrollPhaseChange` stayed `idle` during drags on device, and the observer only acted while it reported dragging. The observer now follows position alone, and `TabBarScrollState` still ignores small moves and overscroll. (2) Pages ended under the bar: a `safeAreaInset` on the `TabView` never reached the tabs' scroll views, and a stack-level inset missed Today, which hides its navigation bar. The bar now floats as an overlay that reports its height, and every tab root and pushed screen keeps that height clear (`TrainingBarClearance`). On device, Today's last row ends 30 pt above the bar, where it used to be 32 pt under it. (3) The scroll limit subtracted `containerSize`, which already excludes the insets, so it counted them twice: the end of a page was never detected and the rubber-band settle re-opened the bar. The limit now uses `visibleRect`, which on Today gives 568 pt, matching the real maximum offset (it was 739). The Progress symbol's SF Symbols Draw On played nothing on device because the symbol has no drawing data. It now sweeps in left to right from a faint copy over 0.5 s, easing out, with a small lift, on every supported system.
- **Files:** `ios/FORMA/DesignSystem/TrainingTabBar.swift`, `ios/FORMA/App/FORMAApp.swift`, `ios/docs/commit-2/MOTION_SPEC.md`, AGENT and CHANGELOG.
- **Verification:** on device: collapses after one swipe and re-expands on a swipe down on Today, Plan and You. It stays collapsed at the end of the page. The last row of each page clears the bar. Device screenshots taken during a slowed sweep show it partly drawn, then complete. Build-for-testing succeeds and swift-format strict lint is clean. The probe test was removed afterwards.
- **Follow-ups:** none known; check Progress with real history once workouts exist.
### Raouf: 2026-10-30 — Website media and display font in the native app

- **Scope:** native iPhone technique guide and display typography.
- **Summary:** the guide now shows the website's media offline. Each of the 1,411 exercises with web media gets its cell of FORMA's illustration sheets (185 sheets, cropped off the main thread and cached). The 22 exercises with a web demo get the clip: its poster first, playing only when asked, muted, looping and mixed with other audio, with its author, licence, notice and source link. Editorial titles, the Today hero and the workout exercise name use the website's display face, Barlow Condensed Bold (SIL OFL; licence bundled), through `Font.custom(relativeTo:)`, so they scale with Dynamic Type; body text stays on the system font. `scripts/build-ios-media.py` generates everything from the web catalogues: the 1536×1024 PNG sheets become HEIC (322 MB to 15 MB, so no Background Assets download is needed), clips are copied, and the WOFF2 font becomes TTF. CI checks it with `--check`.
- **Files:** `scripts/build-ios-media.py`, `ios/FORMA/Media/` (generated), `ios/FORMA/Resources/Fonts/`, `ios/media-sources.json`, `ios/FORMA/Features/ExerciseMedia.swift`, `PlanView.swift` (GuideView), `FormaTheme.swift`, `TodayView.swift`, `WorkoutView.swift`, `ios/FORMA/Info.plist`, `ios/project.yml`, `.github/workflows/ios.yml`, `ios/FORMAAppTests/ExerciseMediaTests.swift`, `ios/README.md`, AGENT and CHANGELOG.
- **Verification:** `ExerciseMediaTests` (3) pass on the owner's iPhone: the index covers all web media, every file is bundled, a cell is cut at its catalogued size, and the font registers. An on-device UI probe showed the bench press and trap bar deadlift illustrations, the deadlift clip playing with its U.S. Army credit, and Barlow titles. The probe was removed afterwards. build-for-testing succeeds; swift-format strict lint and the media check are clean. App size grows by about 20 MB.
- **Follow-ups:** the 32 animated SVG demonstrations need a native rendering (render the "-still" frames, or record the animations to video). The website's hero and routine photos are not used yet. Add the font and demo sources to You › Exercise sources & licences.

### Raouf: 2026-10-30 — Website animations, photos and media credits in the native app

- **Scope:** native iPhone technique guide, Today, Plan, routine detail and You.
- **Summary:**
  - The website's 32 animated SVG demonstrations now play in the guide under "See the movement". iOS cannot play SMIL, so `scripts/render-ios-animations.mjs` records each one in headless Chromium, setting every frame to an exact time. That gives a silent H.264 loop at 30 fps (2.9 MB for all 32) and a still start pose.
  - The guide loops the video and shows the still when motion is reduced, with a Pause/Play control like the web's.
  - The website's photos are bundled as HEIC. The hero photo fills Today's next-session card; the old editorial art remains the fallback. The routine strip is cut into its three panels, positioned like the web's `.photo-N`, and shown on Plan rows and each routine's cover.
  - New You › Pictures, videos & font lists the FORMA originals, each demo source and licence, and the Barlow Condensed licence text.
- **Files:** `scripts/render-ios-animations.mjs`, `scripts/build-ios-media.py`, `ios/FORMA/Media/animations/`, `ios/FORMA/Media/photos/`, `ios/media-sources.json`, `ExerciseMedia.swift`, `PlanView.swift`, `TodayView.swift`, `YouView.swift`, `TrainingTabBar.swift` (`mediaCredits` route), `ExerciseMediaTests.swift`, `ios/README.md`, `ios/design/artwork-provenance.md`, AGENT and CHANGELOG.
- **Verification:**
  - `ExerciseMediaTests` (4) pass on the owner's iPhone, including every animation's video and still, and the photos with web-style index wrapping.
  - An on-device UI probe (removed afterwards) captured Today's hero photo, the routine photos on Plan and on the routine cover, two different frames of the bench press loop, and the credits screen.
  - build-for-testing succeeds; swift-format strict lint and the media check are clean.
- **Follow-ups:** none known.

### Raouf: 2026-10-30 — Decode bundled pictures fully, one at a time

- **Scope:** native iPhone Plan routine photos, Today's hero photo, guide illustrations and animation stills.
- **Summary:** CI's iPhone journeys (PR #38) timed out on every test that opened Plan. The CI screen recording showed the three routine photos never appeared, and the app stopped answering the test runner from then on. `UIImage(contentsOfFile:)` leaves a HEIC undecoded until it is drawn, and `preparingForDisplay()` may return nil, so the decode could fall to the main thread at draw time, three photos at once. A new `MediaDecoder` actor decodes each bundled HEIC with ImageIO immediately, crops it when asked, and redraws it into its own bitmap, one picture at a time, off the main thread; both image loaders use it. A cropped illustration no longer keeps its whole sheet in memory.
- **Files:** `ios/FORMA/Features/ExerciseMedia.swift`, `ios/FORMAAppTests/ExerciseMediaTests.swift`, CHANGELOG.
- **Verification:** `ExerciseMediaTests` 5/5 on the owner's iPhone, including a new test that requests every photo at once and checks each returns as a full-size bitmap; build-for-testing succeeds; swift-format strict lint clean. The device UI journeys could not be rerun because the phone was in use (locked, then Camera open); CI's simulator run is the check.
- **Follow-ups:** none known.
