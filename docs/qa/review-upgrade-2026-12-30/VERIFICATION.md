# Build 4 verification record

**30 December 2026 · Sydney**

The release archive, a development installation with a different identity,
and Swift packages on macOS exercise different code. The counts below overlap.
Adding them together would overstate coverage.

## Local checks

| Check | Observed result |
| --- | --- |
| FORMACore and FORMASurfaces | 358 and 50 Swift package tests passed. |
| Native and web compatibility | All 1,711 Swift-generated workout examples passed the strict JavaScript validator. |
| Native branch JavaScript | 195 unit and 47 Worker tests passed. The website branch has additional tests. |
| Exercise animation files | 39 H.264 files at 960 × 720 and 30 fps with no audio. A full FFmpeg decode produced 5,553 frames. Every sequence contained multiple distinct frames. |
| Exercise artwork | 39 moving drawings, 39 static starts and 178 study positions. Each sampled timestamp is checked against the caption in the SVG. All 178 PNGs had at least a 26 px inset to the dark foreground at 960 × 576. |
| Practice illustrations | Apple ImageIO decoded all 1,411 frames from 190 sheets in the archive. The 20 new illustrations have at least eight pixels of inset. |
| Equipment and names | 464 selectable equipment labels and 30 names changed. Another 93 historical IDs inherit the revised labels. Guide text, logging fields and IDs match the earlier build 4 catalogue. |
| Catalogue credits | Separate entry credits for 36 selectable movements and 260 compatibility IDs. All 60 current guides without a primary source matched the reviewed files or starter text and reference lists. Catalogue and notices in the export matched the release. |
| Signing | The local archive check verifies the iPhone, Watch and two extensions against their distribution profiles and matching symbol files. The local check is independent of Apple's upload and review services. |

## Distribution evidence

The signed local archive and export use revision `9d3f232`, version
`1.0.0`, build `4`. The exported IPA was 30,375,290 bytes. Its SHA-256 was
`2d8f2778c26350646b7d8c8fb186de56e52c15128d3f39d9cd303fd01c9dd059`.
The package contained the iPhone app, Watch app, workout activity extension
and widget. All four signatures, distribution profiles, versions and dSYMs
passed the local checks. The privacy manifests and bundled resources were
checked against the intended production files. The package did not contain
the isolated QA identity. An unpacked source copy matched all 724 checked
project files. The separately signed QA app and its widget also compiled
for a generic iOS destination from the same 724 inputs. That check did
not run the new version on the phone.

Xcode reported skipped metadata extraction for a target without an
AppIntents framework dependency. Archiving and export both succeeded.
Verification here covers the local files only. A later export or Apple
processing can change the package checksum.

## Playback failure check

On macOS, the exact playback observer from
[ExerciseMedia.swift](../../../ios/FORMA/Features/ExerciseMedia.swift)
received a playable loop, a missing local file and a cancelled observation.
They produced zero, one and zero failure callbacks respectively.
The initial implementation missed the middle case. The
[looper status](https://developer.apple.com/documentation/avfoundation/avplayerlooper/status-swift.property)
had changed but the KVO change dictionary did not supply the Swift enum.
The observer now reads the status from the object. The phone build includes
a regression test. Test its VoiceOver announcement and fallback controls
on the device before release.

## Evidence from an iPhone Air

The isolated QA app has a separate container, app group, keychain access
and URL scheme. It uses synthetic data, a non-routable account service and
no Health entitlement. The tests never target the user's regular installation.
The paired Watch target and Live Activity extension are excluded from QA.
Device identifiers, provisioning material and raw system logs are omitted.

1. In an earlier development pass, all 441 hosted tests ran successfully
   on the phone. A subsequent UI phase of that invocation was interrupted.
   It produced 10 passes, 25 failures and two skips. It is a failed run.
2. A repeat of the UI phase produced 34 passes, two skips and one failure.
   A pin control could sit underneath the header. Bringing the control into
   view before tapping it fixed the automation. The conflict test and the
   complete Session Cut walkthrough both passed in a focused run.
3. A separate light appearance pass covered Today, planning, Session Cut,
   compact tabs and resume. Another pass covered widget startup, the library
   and the pinned barbell exclusion. The timed hold test was interrupted
   during rotation. Further automation lost the test app's foreground.
   The individual captures document those passes. A complete run remains open.
4. On an isolated app group, changing backup attributes on the root
   directory returned Cocoa error 513. The bridge now stages a protected
   file with its own exclusion attribute before renaming it into place.
   The phone probe verified protection, exclusion and unchanged directory
   attributes. The fresh guest warning regression test passed.

Registration validation and system widget gallery automation are
simulator-only tests. A simulator runtime was unavailable. The earlier
phone screenshots predate the latest guide controls and credit sections,
the centred compact tab button, rounded print edges, revised illustrations
and equipment filters. A full pass is still required for those changes and
the updated timed hold scenarios.

## How to repeat

In the repository root with npm dependencies and Xcode installed, run

```sh
(cd ios && swift test --jobs 1)
node scripts/build-ios-resources.mjs --check
python3 scripts/build-ios-media.py --check
npm run test:unit
npm run test:worker
node scripts/check-docs.mjs
```

Use the [guide rebuild instructions](MOVEMENT_GUIDES.md) to refresh the
drawings. Run hosted and UI tests on a fresh simulator or an isolated QA
installation only. Reset arguments erase the target app's workspace. Check
both portrait and landscape, VoiceOver, Switch Control, Reduce Motion, larger
type, dark and light appearances, the final visible row and the keyboard.

## Separate release decisions

Follow the [submission runbook](../../../ios/docs/app-store-submission.md).
Review the linked account's permissions and prior consents, the legal pages,
support contact, media rights and availability of the review account. Test
real Watch pairing, permission changes, offline recovery, lock-screen privacy,
widget installation and live workout actions. Confirm actual device performance
in Release and supply current screenshots for each family. No messages,
distribution uploads, deployment or App Review actions were made.
