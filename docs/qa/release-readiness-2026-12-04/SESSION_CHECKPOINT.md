# Build 3 session checkpoint

4 December 2026 (Australia/Sydney). Current branch
`release/app-store-hardening-2026-12-04`. Baseline
`c7c871bcfb7c0fc86d840f7c20563c6da691c98c`, 130 commits ahead of the checked
`origin/main` at `766387340ac85e0b92a0c316bb0cd6ca20e0c2f5`. Starting worktree
was clean. The main checkout is on a separate dirty dependency branch.

- Local Codex CLI 0.173.0, Xcode 27.2 (27B52), XcodeGen 2.49.0, Node 24.21.0.
- iPhone Air and Apple Watch Ultra 3 on 27.2.1 are paired over the local
  network and report Developer Mode enabled. Simulator runtime discovery
  returned zero runtimes. Device journeys need evidence from the candidate.
- Existing Watch sync branch `release-fix/b3-sync` at `0abbd71` carries seven
  local work-in-progress modifications. They were copied into an isolated
  worktree with the original branch and changes preserved.
- Baseline checks and official source review are underway. The build-3 unit
  baseline failed one stale build-number assertion. See the findings register.
- Raw test logs, device records and the saved WIP patch are outside Git, in
  the workspace's private backup directory for this run.

## Native handoff

All 23 specialists dispatched and their first reports recorded. The baseline
guest browser suite finished 547 pass, 14 fail, 0 skip. The suite wrapper waits
between jobs while Xcode has the Mac. Resume it after the serial native lane
for production guest and both account modes.

The 329-test baseline and 355-test integrated Swift package suites passed.
The first all-target archive of `c86abbf` failed on the Watch's arm64_32
revision literal. The first full candidate server run had two obsolete GET
deletion fixtures. Both corrections were applied and the focused POST and
retention rerun passed. The first isolated QA app built and installed
successfully on iPhone Air. SpringBoard refused to open it while the device
was locked. The owner was asked to unlock the phone.

The Mac's initial disk pressure was addressed with the owner's approval by
clearing inactive Homebrew downloads and Chrome clones and pruning pnpm and uv
package caches. Free space reached about 11 GiB after the main cleanup. Source,
archives, the live Chrome clone and Xcode device support were preserved.

## Owner pause on 4 December 2026, 08:49 AEDT

The owner requested a full pause. FORMA's browser runner and descendants
were terminated, the disposable PostgreSQL cluster was shut down, and the
two active specialists were interrupted. A process check found no remaining
FORMA test or build processes. No simulator was booted. The owner checkout
and existing device app data were preserved. Test evidence and specialist
worktrees remain in place.

- Release branch `release/app-store-hardening-2026-12-04` at
  `ce0f6bb5cbb76208472f5f0f0486481443d372e0` has worktree changes to the
  checkpoint, agent ledger, hold-tone provenance and its resource. A
  provisional ChartSweep warning fix was reverted after the call-site
  type was confirmed to be a modified view. The original warning remains.
- The earlier `17a660f` Release archive and development IPA succeeded.
  Nested signature verification, the widget bundle check and the iPhone
  dSYM UUID check passed. App Store export failed with `No Accounts` and
  no usable iOS Distribution certificate. The development-signed output
  is a prior candidate and does not close G26.
- The isolated iPhone QA variant installed. Launch was refused while the
  iPhone was locked. Physical tests and screenshot capture did not start.
  iOS 27.2 simulator runtime download completed. No simulator tests ran.
- Non-browser candidate receipts include 189 unit, 122 PostgreSQL API,
  47 Worker and 23 operations checks passed. The guest development browser
  suite finished with 547 passes and 14 failures. The production guest
  suite finished with 175 passes and zero failures. Development account
  tests were stopped after 87 individual pass receipts and no failure
  receipt, without completing the suite. Production account tests
  had not started.
- The widget owner-unlock retry `0d294de` and Watch discard outbox
  `50da1c5` are in their isolated worktrees. The outbox review identified
  potentially matching unnamed Finish, duplicate legacy persistence and
  premature acknowledgement issues. Follow-up changes and confirmed-only
  Watch summaries were paused in the specialist worktrees. Preserve the
  uncommitted work and verify before integrating.
- The draft release record remains **NOT READY**. Physical-device,
  App Store distribution, privacy, rights and independent final gates
  remain open. No production rollout or App Store submission action occurred.

## Owner resumed on 4 December 2026, 10:04 AEDT

The disposable PostgreSQL cluster restarted on loopback port 55861. Both
account browser modes were started from scratch through the existing runner,
followed by a serial retry of the 14 previous guest development failures. The
account suites use fresh schemas and synthetic accounts. Resumed logs and test
artefacts are stored under the private evidence directory's `resumed-browser`.

The iPhone Air returned Core Device error 4016 with device availability
unavailable. The Watch was disconnected. The owner was asked to reconnect and
unlock them. Local signing still exposed one usable development certificate
and zero distribution certificates. iOS 27.2 runtime 24B114 is installed and
ready. The redundant task export was removed while the system runtime remained
available. Other approved cache cleanup removed inactive Edge caches and
Firefox Nightly updater files, plus completed FORMA build caches.

Release candidates now include widget unlock retry `61d85b5`, transactional
Watch discard and transport fencing `fc4f615` and `53d2c4c`, confirmed summary
handling `87507d5` and cold receipt opening `1ac3c30`, modern terminal receipts
`3059213`, lifting volume and speech `37cab21`, the hold cue `59069ee`, tab
animation typing `b42dd50` and Watch intent backup exclusion `90743fc`.
The independent reviewer found a remaining cross-owner Watch Save veto gap
and SOL-05 is working on the isolated follow-up. No build or device lane is
running concurrently with the browser suite.

## Integrated source and local packaging

The release source is `cc5dd8843fdaf27a5c55ee85af342ef9be237a2e`. Independent
review verified the staged Watch Save restriction at `76a74a3` and subsequent
account and chart changes. The current core and surface source matches the
365-test SwiftPM candidate. Both local account suites passed 235 cases each.
The 14 failed guest development cases matched the original selection and
passed their serial recheck. The disposable PostgreSQL cluster shut down after
those suites. Public homepage, health route and association file returned 200.

The all-target Release archive succeeded. Local development export, nested
signatures, four dSYM comparisons and the widget bundle check passed.
Distribution export exited 70 with no Xcode account and no distribution
identity. The two task-owned iPhone simulators are iPhone SE (3rd generation)
and iPhone 18 Pro Max, using the newly installed iOS 27.2 runtime. The larger
simulator completed first boot and is running the Xcode test lane. The compact
simulator remains shut down. Retain current raw artefacts in the private
`archive/` and `simulator/` directories.

## Hosted results and independent follow-up

The large iPhone hosted phase at `cc5dd88` completed 382 cases. It passed
371 and failed 11. Its first UI case was interrupted below 1 GiB of actual
free disk. The task-owned simulator was removed after retaining the Xcode
bundle and a genuine synthetic screenshot.

The compact iPhone hosted lane passed six of six at `6d1f879`. It covered
four Watch cases after the discard retry and fixture changes, and both
original widget rendering cases. Settled light and dark Today captures
were checked at 750 × 1334 pixels. The generated deletion confirmation
fixture in `81bce3c` passed on that simulator. The rest of the UI target
is running in the same isolated environment, with logs and live disk
measurements. A second Xcode lane must wait for it to complete.

The `6d1f879` all-target signed Release archive and development IPA passed
local signature, dSYM and widget checks. App Store export exited 70 with
no Xcode account and no usable distribution certificate. A Core Device
recheck found the enrolled iPhone unavailable and the Watch disconnected.

Fresh Sol reviewers added file-level SwiftUI, Watch, widget, ActivityKit,
Fastify and Worker coverage. They found additional scoped corrections
in the Watch controls, VoiceOver, auth session outages and Worker redirect
mapping. Backend validation uses only the previously isolated loopback
database. Implementations with shared Xcode destinations always run
serially. Production and App Store changes still require owner approval.

## Exact integrated candidate

The integrated shipping source is `a4f1dafb44821f00f41037ff3135034e95e519cd`.
Scope now includes the independently verified stopped Watch recovery choice
and lossless v2 workspace support for cleared and omitted measurements.
SwiftPM passed 325 core and 48 surface cases. The 1,711 Swift contract
workouts passed strict web validation. The independently verified API
and Worker passes were 122 and 47, using identical API and Worker inputs.

The compact `81bce3c` lane completed 16 passes with one canceled test at the
disk reserve monitor and exported 15 genuine screenshots. Both XCTest
performance cases completed and have a separate report. The exact final
development archive and IPA verified. App Store export failed with status
70 and four missing iOS Distribution signing reports. At the latest
connection check the iPhone remained unavailable and the Watch disconnected.
The final compact probe completed 48 hosted cases and one UI case at the
exact SHA. All passed. The notes UI case was canceled under disk pressure.
Its Xcode bundle is preserved. The task-created compact simulator and its
iOS 27.2 runtime were removed to recover workspace capacity.

## Additional verification and late findings

At `a4f1daf` both exact local account subsets passed eight cases each.
The disposable database shut down. The standalone Watch build, install,
launch and relaunch passed on watchOS 27.2. Two observed 422 × 514 captures
and the Watch Xcode bundle were retained before removing that task's
simulator and runtime. Both exact minimum simulator runtime downloads
remained unavailable. The latest phone and Watch check found the iPhone
unavailable and paired Watch disconnected.

Three additional Swift reviews attributed 67 previously indexed files.
Independent web account and hosted source traces established F37, when
an account refresh could attach unsaved iPhone values to another set or to
a newly created workout of the same routine. The native first correction
`5575972` was integrated as `ff8b204`. Independent review identified an
equal-draft acknowledgement path that also needs a SQLite revision check.
The iOS 27.2 runtime is being downloaded for focused hosted and UI tests.

Separate isolated implementations are in progress for the web account
deletion page's stale completion and two backup monitor defects. The
orchestrator keeps the Xcode and browser test lanes serial and retains
the prior `a4f1daf` archive with its own source receipt.

The late integrated source is `091fd8a`. It includes the native draft fix,
completion and Watch request fences, member-scoped web deletion and backup
monitoring with atomic state writes. Two production-build and two development browser project
lanes at `0229f38` passed 20 focused cases. The final member and visit repair
has independent source review and its own pending browser lane.

The second iOS download supplied an iPhone Duo variant. The combined build
and test attempt was stopped under 1.5 GiB before execution. The separate
generic `091fd8a` test compilation succeeded. Running without building
passed the 14 focused hosted cases, and the UI test process hit the same
disk reserve before a verdict. The Xcode and local PostgreSQL lanes ran
serially.

## Closeout on 4 December 2026

The exact `091fd8a` full hosted result bundle records 388 passed, six
Simulator protection failures and zero skips. Result collection hit the
disk reserve. The bundle recovered after cleanup. iPhone Duo, its task
runtime and the temporary Playwright binaries were removed. Current
browser public-page tests finished 36 of 36. The exact SwiftPM suite
passed 373, strict validation accepted 1,711 workout cases, and exact API
and Worker passes were 122 and 47. The disposable databases shut down
after their test lanes.

The final local Release archive and development IPA are pinned to the
`091fd8a` source. The independent reviewer verified nested signatures,
dSYMs, the IPA checksum and its 340 payload files. App Store export
reported four missing distribution identities. The latest physical
inventory still had both target devices unavailable for testing. The
decision is BLOCKED with six gates passed, one failed and 20 blocked.
See [decision](FINAL_GO_NO_GO.md), [gate matrix](RELEASE_GATES.md) and
[archive](SIGNING_AND_RELEASE.md) for the remaining owner actions and
external dependencies.

## iPhone Air became available on 4 December 2026

Core Device reached the unlocked iPhone Air and installed and launched the
isolated `091fd8a` FORMA QA variant. The full hosted run finished 393 passed,
one failed and zero skipped. The eight protection tests and the Keychain
origin case passed. The Watch clock spacing test failed. The new deterministic
test reproduced it, and `5732eee` corrected the timestamp floor. The focused
Watch suite, the 374-case SwiftPM suite and the 1,711 contract checks passed.
The patched QA app reinstalled and passed all 394 hosted cases with zero
failures and zero skips. `sol_watch_clock_review` approved the source fix.

Both UI attempts exited 65 before the first app case with the same XCTest
automation-mode timeout. The phone still reported unlocked. The owner was
asked to check UI Automation in Developer settings, and a direct USB
connection remains the next physical retry path. Xcode saw the paired Watch
on the network. A paired and HealthKit-capable isolated rehearsal remains
pending. The corrected Release archive and development IPA passed local
checks. App Store export exited 70 with a missing distribution identity.
Device Hub separately passed the guest workout, pause and relaunch, finish,
history, routine creation and 60-second hold journeys. Fifteen genuine
screenshots were retained privately. The submission decision remains BLOCKED.
[Device receipts](DEVICE_TEST_RESULTS.md#physical-iphone-air-recheck-on-4-december-2026) ·
[Release archive](SIGNING_AND_RELEASE.md#build-3-after-the-physical-iphone-recheck)

## 14:42 AEDT physical automation rerun

The third UI attempt started successfully on the isolated iPhone Air and
ran the full `5732eee` target. It produced 28 passes, one failure and two
Simulator-only skips. The separate hosted rerun passed all 394. A focused
retest then confirmed deletion and cleared the previously open history detail.
The initial button reachability failure remains in the full result. All
three screenshot tours and both Debug performance cases passed. See the
private test bundles, 15 additional screenshots and physical timing samples.
[Rerun proof](DEVICE_TEST_RESULTS.md#iphone-air-automated-rerun)

## Apple distribution on 4 December 2026

Xcode and App Store Connect were signed in to the owner’s enrolled team.
The team ID matched the four-target project and release archive. Xcode
exported and uploaded the `5732eee` candidate as 1.0.0 (3). Apple processed
it and the version draft retained build 3 and manual release after reload.
The published label lists six data types. The Other Data Types answers are
prepared in the privacy form awaiting owner attestation and publication.
The device inventory reports the iPhone Air and Apple Watch Ultra 3
disconnected. The version was in Prepare for Submission at this checkpoint.
[Signing and upload receipts](SIGNING_AND_RELEASE.md#app-store-distribution-on-4-december-2026) ·
[Remaining gates](RELEASE_GATES.md)

## App Review submission at 19:28 AEDT

Apple confirmed **1 Item Submitted** and displayed **Waiting for Review**
for iOS 1.0. The owner authorised submission, supplied the contact and
verified the dedicated reviewer email. A fresh live sign-in passed and
the credentials were saved privately in the review form. Apple accepted
seven iPhone screenshots and one Watch screenshot. The owner approved the
updated privacy label, and Apple showed seven published categories. The
orchestrator verified build 3 and manual release before submitting.
The private review receipt and asset checksums are in `apple-review.jrDjXc/`.
[Submission decision](FINAL_GO_NO_GO.md)

## Evening handover recheck

On 4 December App Store Connect still showed one iOS 1.0 submission in
Waiting for Review. The production API health response returned OK. The
release branch retains the exact shipping source and the device, signing,
privacy and publication evidence remains documented in the release record.
[Submission checklist](SUBMISSION_CHECKLIST.md) · [Release gates](RELEASE_GATES.md)
