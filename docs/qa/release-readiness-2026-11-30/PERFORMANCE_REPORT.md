# Performance report: FORMA 1.0.0 (2), 1 December 2026

This report covers launch, set logging, storage, sync traffic, widgets, the Watch
and app size for the iPhone and Apple Watch release. It separates the defects fixed
by code from the measurements that do not exist yet. Date: 1 December 2026
(Australia/Sydney). Tree: branch `release/app-store-hardening-2026-11-30`; written
against code at `030ca7e`, and checked again for the final native tree `fb065e1`.
Rounds 3 to 8 changed Watch identity, owed-end and discard handling and account
deletion; no store, sync-scheduling or widget source file changed (a `git diff
--stat` from `030ca7e` to `fb065e1`). Sources: `reports/OPUS-19.md` (audit),
`reports/IMPL-sync.md`, `reports/REVIEW-sync.md`, `reports/IMPL-native-engine.md`
and `ios/docs/verification.md`. Evidence paths are explained in the
[test matrix](TEST_MATRIX.md).

## Verdict

**No device measurement exists.** Every on-device budget below is NOT RUN: there is
no launch time, frame time, memory, network, battery or app-size figure for any
iPhone or Watch build. The two high findings, which made every logged set rewrite
and re-upload the whole training history, are mitigated in code and covered by
passing tests. Performance cannot be called verified until the budgets are run on
the iPhone Air and the Watch.

## Recorded figures (host only, not device)

These are the only numbers recorded. None was taken on an iPhone or Watch.

| Figure                                                      | Value                                                                                               | Where measured                 | Source                     |
| ----------------------------------------------------------- | --------------------------------------------------------------------------------------------------- | ------------------------------ | -------------------------- |
| Synthetic workspace size, 6 exercises × 4 sets per session  | 2,000 sessions: 5,259,197 B; 6,000: 15,771,197 B; 10,000: 26,283,197 B                              | Python on the Mac              | `reports/OPUS-19.md`       |
| Decode of a 2,000-session workspace                         | 231 ms                                                                                              | Python on the Mac (not Swift)  | `reports/OPUS-19.md`       |
| History parse and sort, 1,500 sessions                      | 191–341 ms; the equality guard 0.020–0.066 ms                                                       | Foundation on Linux            | `ios/docs/verification.md` |
| Bundled media                                               | `ios/FORMA/Media` 23 MB in 297 files (animations 2.9 MB, demos 4.9 MB, photos 172 KB, sheets 15 MB) | `du` on the Mac                | `reports/OPUS-19.md`       |
| Bundled resources                                           | `ios/FORMA/Resources` 5.3 MB: `catalog.json` 3,679,332 B, `catalogue-notices.json` 1,425,692 B      | `du` on the Mac                | `reports/OPUS-19.md`       |
| Raw bundled payload of the app target, excluding the binary | about 28.3 MB before App Store compression                                                          | sum of the above               | `reports/OPUS-19.md`       |
| Effective workspace ceiling                                 | about 8,000 typical sessions, where the 20 MiB snapshot cap is reached                              | derived from the size estimate | `reports/OPUS-19.md` P-06  |

Test-runner durations in the logs (for example `swift test` finishing in about 3.4
s) are not performance measurements and are not used here.

## Gates

| Budget (OPUS-19, owner proposals)                                                                                   | State   | Note                                                                                                                                                                                                      |
| ------------------------------------------------------------------------------------------------------------------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| B-1 Cold launch: first frame ≤ 400 ms median; interactive Today ≤ 1.0 s (seed) and ≤ 1.5 s (2,000 sessions)         | NOT RUN | `App Launch` template on a signed Release build                                                                                                                                                           |
| B-2 Set logging: no main-thread hang; commit p95 ≤ 50 ms (seed), ≤ 150 ms (2,000 sessions); ≤ 1 MiB written per set | NOT RUN | No signposts on the commit path yet (P-04)                                                                                                                                                                |
| B-3 History of 2,000 sessions: Progress ≤ 300 ms; hitch ratio < 5 ms/s; ≤ 150 MB resident                           | NOT RUN | Needs a synthetic 2,000-session workspace on the device                                                                                                                                                   |
| B-4 Network per 25-set workout, signed in: ≤ 2 MiB; nothing on an unchanged foreground                              | NOT RUN | Expected to pass after the sync change; not measured                                                                                                                                                      |
| B-5 Download ≤ 45 MB and installed ≤ 80 MB (iPhone Air)                                                             | NOT RUN | Needs an archive and the App Thinning Size Report                                                                                                                                                         |
| B-6 Watch energy: 60-minute workout ≤ 1.2× Apple's Workout app; phone wake cadence ≥ 15 s                           | BLOCKED | Watch unavailable; the phone side fails by code today (P-11)                                                                                                                                              |
| B-7 Widgets: ≤ 1 reload per visible change, ≤ 10 budgeted reloads a day                                             | NOT RUN | P-05 makes this likely to fail; not measured                                                                                                                                                              |
| Existing XCTest metrics (`NativePerformanceTests`, `WidgetProjectionPerformanceTests`)                              | NOT RUN | Both ran and passed on the iPhone Air in Debug at `fb065e1` (2/2 and 1/1), but there is no checked-in baseline (`.xcbaseline`) and the launch metric uses an empty Debug workspace, so they set no budget |

## Fixed or mitigated in this gauntlet

| Finding                                                      | Severity | Change                                                                                                                                                                                                                                               | Test and state                                                                                                                                                                                                                                                                |
| ------------------------------------------------------------ | -------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| P-02 whole workspace uploaded and downloaded after every set | high     | During a workout, uploads wait for a 20 s pause and go at least every 90 s; finish, discard and background send at once. Saves use `PUT /api/workspace?ack=minimal`, so the workspace is not echoed back. A redundant dirty-flag transaction is gone | `LightSyncTests` (`testScheduledSendsCoalesceIntoOneUpload`, `testASteadyStreamOfEditsIsStillSentByTheDeadline`, `testASaveIsAcknowledgedWithoutTheWorkspaceEchoedBack`, `testNotingACommitWritesNothingAndShowsSaving`) and server `workspace-light-sync.test.ts`: ran, pass |
| P-03 full download on every return to the app                | medium   | The app asks `GET /api/workspace?view=revision` first and downloads only when the account moved                                                                                                                                                      | `testRefreshWithNothingChangedDownloadsNothing`, `testRefreshDownloadsOnlyWhenTheAccountMoved`: ran, pass                                                                                                                                                                     |
| P-01 every set re-validated and wrote the snapshot twice     | high     | The store validates once per save and, while only the active workout changes, writes the snapshot once (the recovery copy refreshes on start, finish, discard and background)                                                                        | `testLoggingASetDoesNotRewriteTheRecoveryCopy`, `testOnlyWorkoutChangedLooksAtEverythingButTheActiveSession`, `testGoingToTheBackgroundPutsTheWorkoutsSetsIntoTheRecoveryCopy`: ran, pass                                                                                     |
| L-4 engine validated the whole workspace on each tap         | low      | Taps validate the active session; finish validates the finished one; the store stays the full gate                                                                                                                                                   | `testTapsValidateTheActiveSessionAndLeaveHistoryToTheStore` (`RestParityTests`): ran, pass                                                                                                                                                                                    |

What remains of P-01 is structural: the history is still one JSON snapshot, so
each save still encodes and writes the whole workspace once. Splitting it into
per-session rows is a storage-format change and was not done.

## Open findings

| Finding                                          | Severity        | Detail                                                                                                                              |
| ------------------------------------------------ | --------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| P-01 (structural)                                | high, mitigated | One full snapshot write per set, growing with history. Needs per-session storage.                                                   |
| P-04 no performance tests at scale               | medium          | No 2,000-session benchmark, no signposts on commit, save, sync or widget publish.                                                   |
| P-05 widget reload on every save                 | low             | Snapshot always differs by time and revision; no content comparison.                                                                |
| P-06 20 MiB ceiling                              | low             | At about 8,000 sessions every save fails, including logging a set. No warning before the cap.                                       |
| P-07 whole illustration sheet decoded per cell   | low             | Skipped: needs Instruments evidence; pre-cropping at build time is the suggested fix.                                               |
| P-08 `catalogue-notices.json` bundled but unread | low             | 1,425,692 B. Kept as a licensing record; owner and counsel decision.                                                                |
| P-09 serial launch path                          | low             | Catalogue decode and history sort grow with data; unmeasured.                                                                       |
| P-10 WAL file keeps its peak size                | low             | No `journal_size_limit`; `secure_delete` multiplies writes.                                                                         |
| P-11 iPhone wakes every 5 s while mirroring      | low             | `WatchWorkoutCoordinator.swift:407` sleeps 5 s against a 60 s staleness limit: about 720 wakes an hour.                             |
| Request compression                              | info            | Not done: the API has no request-decompression parser and the Worker would need a size cap. Coalescing removed most of the traffic. |
| Web 30 s poll downloads the full workspace       | info            | The web client does not use `?view=revision` yet; Playwright route globs need updating first (`reports/REVIEW-sync.md` I-05).       |

## How to measure (iPhone Air, signed Release build, synthetic data only)

Never measure against real training. Use a device that holds only synthetic data,
and a synthetic account for signed-in figures.

1. Build: `cd ios && xcodegen generate`, then
   `xcodebuild -project FORMA.xcodeproj -scheme FORMA -configuration Release -destination 'generic/platform=iOS' -allowProvisioningUpdates build`.
2. Launch (B-1): run the `App Launch` template ten times with
   `xcrun xctrace record --template 'App Launch' --device <device> --launch -- <FORMA.app>`;
   read the "Prepare training space" interval and the Hangs lane.
3. Set logging (B-2): attach `Time Profiler`, `Swift Concurrency` and `File Activity`
   while logging 20 sets.
4. History (B-3): `SwiftUI`, `Animation Hitches` and `Allocations` while opening
   Progress and scrolling the journal with 2,000 synthetic sessions. There is no
   native import, so seeding needs a synthetic account or a new Debug-only argument
   (owner decision).
5. Network (B-4): the `Network` template over a 25-set signed-in workout and three
   returns to the app; record request and response bytes for `/api/workspace`.
6. Energy (B-6): `Power Profiler` on the iPhone during a mirrored 60-minute workout
   with the screen locked; Settings › Battery deltas on the Watch against Apple's
   Workout app.
7. Size (B-5): archive and export for development (never upload), then read
   `App Thinning Size Report.txt` for the iPhone Air variant.

Record each figure with the build, SHA, device, OS and date in this file.
