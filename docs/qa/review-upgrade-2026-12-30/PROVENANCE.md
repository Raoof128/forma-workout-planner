# FORMA review evidence · 30 December 2026

**Build 4 is a new local candidate only.** On 8 December 2026 Apple rejected
build 3 under Guideline 4.3(a), citing similarity in the binary, metadata or concept.
The decision identified no comparison app. Source history alone cannot
establish what triggered the decision or prove exclusive authorship.
See the [build 4 record](README.md), [design decisions](DESIGN_RESEARCH.md)
and [unsent review draft](APP_REVIEW.md).

## What changed since build 3

The [signed archive](../release-readiness-2026-12-04/SIGNING_AND_RELEASE.md)
used `5732eee` for 1.0.0 (3). The upgrade starts from `57697a0`.
`git diff --name-only 5732eee..57697a0` lists 21 Markdown files only.
The [4 December submission record](../release-readiness-2026-12-04/FINAL_GO_NO_GO.md)
predates the review decision.

- **Session Cut** makes a one-workout copy on the device. The
  [planner](../../../ios/Sources/FORMACore/SessionCut.swift) keeps pinned
  groups, excludes unavailable equipment and allocates time across the
  remaining rows. Times are estimates. The
  [guest walkthrough test](../../../ios/FORMAUITests/ScreenshotTourTests.swift)
  checks the 20-minute preview for Upper body strength with bench press
  pinned. It expects 10 retained sets and 18 in the original.
  [Group cases](../../../ios/Tests/FORMACoreTests/SessionCutGroupTests.swift)
  check that excluding equipment needed by a pinned superset produces a
  conflict. [WorkoutStart](../../../ios/FORMA/App/WorkoutStart.swift)
  checks the copy against the source. The [start flow](../../../ios/FORMA/App/AppModel.swift)
  rechecks the owner, saved routine and default rest before committing
  the active workout.
- **Set Map and Session Replay** group sets by movement. Filled
  [marks](../../../ios/FORMA/DesignSystem/SetMap.swift) in replay count
  completed sets irrespective of log order.
  The [replay screen](../../../ios/FORMA/Features/SessionReplayView.swift)
  shows the saved session and can return to its saved routine. The
  [comparison logic](../../../ios/Sources/FORMACore/SessionReplay.swift)
  skips ambiguous repeated movements and tied timestamps. The total set
  count comes from the saved workout, which may differ from the original routine.
- **Session Print** uses [on-device drawing code](../../../ios/FORMA/DesignSystem/SessionPrintArt.swift)
  to group adjacent exercises into up to 16 bands from set and completion
  counts. The [preview](../../../ios/FORMA/Features/SessionPrintView.swift)
  offers a still image in Lime, Ice or Ember at eight camera angles. Sharing is optional. The
  image reveals exercise and set counts. Names, dates, notes, weights
  and Watch readings stay out of the renderer.
- **Movement Match** compares [up to three guides](../../../ios/Sources/FORMACore/MovementMatch.swift)
  for different equipment, checking muscle group, logging format, side
  and hold rules. In the [exercise picker](../../../ios/FORMA/Features/MovementMatchSection.swift),
  choosing a movement changes the pending selection. Each movement has
  its own targets. A match does not establish equivalent effort.
- **Training tabs** retain the destination and a shortcut to the active
  session. The [selection drawings](../../../ios/FORMA/DesignSystem/TrainingTabGlyph.swift)
  are SwiftUI Canvas geometry. The [tab bar](../../../ios/FORMA/DesignSystem/TrainingTabBar.swift)
  scopes animation to a selection, leaves screen reader and scanning
  controls expanded and keeps layout stable as a person scrolls.
- **Exercise study** adds Previous and Next controls to every animated
  movement. The [movement record](MOVEMENT_GUIDES.md) identifies all
  seven new sequences and the [technique guide](../../../ios/FORMA/Features/ExerciseMedia.swift)
  announces both the position number and its cue.

## Guest and account boundaries

Session Cut and the print preview run locally. The [Watch start sheet](../../../ios/FORMA/Features/StartWorkoutSheet.swift)
explains the destination before a person links a recording. A matching
confirmed Health save can add a summary to the workout. Signed-in history
syncs to the member's account. Guest history stays out of account sync
unless the person explicitly replaces account training with it.

The [import review](../../../ios/FORMA/Account/TrainingDataView.swift)
requires a saved account copy and confirmation. When the guest copy has
Watch summaries, it also requires separate approval for that copy and
signed-in session. The [native notice](../../../ios/FORMA/Resources/native-privacy.md)
describes optional Health, export and sharing paths. These new choices
do not establish consent for earlier account records.

## Existing implementation

Git records the planner (`3a994ab`), native offline app (`57d685a`), Watch
workouts (`718e8cf`), sync (`84b4295`) and widgets (`076e267`) in October 2026.
The [native project](../../../ios/project.yml) defines separate phone, Watch,
widget and Live Activity targets. Its [Swift package](../../../ios/Package.swift)
uses system SQLite and declares no remote packages. Existing tests cover
[per-side targets and superset rests](../../../ios/Tests/FORMACoreTests/WorkoutEngineTests.swift),
[atomic workout removal and Watch discard](../../../ios/Tests/FORMACoreTests/WorkspaceStoreTests.swift)
and [stale Lock Screen actions](../../../ios/FORMAAppTests/WorkoutLiveActivityTests.swift).

## Catalogue, artwork and media

The [catalogue](../../research/runtime-catalog.md) has 1,411 selectable
movements and 1,711 compatible IDs. All IDs match the
[native notices](../../../ios/FORMA/Resources/catalogue-notices.json).
Selectable guide sources credit Free Exercise DB on 830 rows and wger on
521. The other 60 have no primary source listed. Of the wger rows, 461
cite CC BY-SA 4.0, 47 cite CC BY-SA 3.0 and 13 cite CC0.

The [display review](../../research/catalog-display-review.json) covers 487
selectable movements. It corrects 30 names and 464 equipment labels, with
seven movements in both groups. Previous names remain searchable. This
replaces all 115 generic equipment labels and identifies required stations,
benches, training partners and accessories in other guides. A further 93
historical IDs inherit the current equipment label of their movement.
Session Cut can now omit sled work without removing jump rope. Marking a
bench unavailable in the upper-body starter removes the bench press, row
and seated shoulder press from the one-workout copy.
The [catalogue generator](../../../scripts/build-catalog-curation.mjs) reapplies
the reviewed changes after its station rules and limits these patches to names,
equipment and filter tags. The underlying import and instructions stay intact.

On a guide screen the entry and the instructions can have different
sources. A second credit appears when the original entry has a distinct
attribution. This rule covers 36 current exercises and 260 older IDs.
All six source fields count, including the author's modification notice.

The 60 guides without a current primary credit match 32 reviewed
replacements, 15 machine additions and 13 starter exercises in the
release source. The 32 retain original records from wger (29) or Free
Exercise DB (three). These checks establish the source history. Permission
and any obligations attached to the original material still need review.

The [three AI-assisted studio covers](../../../ios/design/studio-artwork.md)
reuse the routine image index. The web client also has smaller artwork for compact layouts.
The [earlier artwork records](../../../ios/design/artwork-provenance.md)
describe the original icon and editorial assets. The
[in-app credits](../../../ios/FORMA/Features/ExerciseMedia.swift)
cover the illustrations, 39 recorded SVG animations, demos and Barlow Condensed.

The [practice drawings](../../../ios/design/studio-artwork.md#practice-illustrations)
add 20 AI-assisted illustrations across five source sheets. Reframing
another 362 shared views updates 500 guides. All 1,411 selectable IDs,
logging fields and guide text hashes are unchanged. The review checked
framing and visual correspondence. Professional technique review is pending.

Build 3 included 22 third-party demonstration clips. The
[native generator](../../../scripts/build-ios-media.py) retains 13 clips
with posters, nine from the CDC and four from the U.S. Army. It excludes
the nine FitnessScape clips and posters from build 4. The shared source
tree preserves the original materials. The uploaded app and deployed
website must each be checked from their final export. The [bundle tests](../../../ios/FORMAAppTests/ExerciseMediaTests.swift)
check the native file list, guide text and artwork. A total of 39 looping
movies and 39 posters accompany 178 illustrated study steps. Checksums
establish file identity only.

## Evidence and remaining decisions

1. The [verification record](VERIFICATION.md) distinguishes the guest
   walkthrough on the isolated iPhone from the signed Release archive.
   The [old screenshots](../release-readiness-2026-12-04/APP_STORE_METADATA.md)
   predate this work. Prepare and verify new screenshot sets against the
   version actually selected for submission.
2. The [build 3 content audit](../release-readiness-2026-12-04/CONTENT_LICENSING_AUDIT.md)
   records the earlier video evidence. The separate CC BY-SA guide
   distribution review remains open. Confirm how to credit and distribute
   all 508 selectable guides with those licences.
3. Verify [prior-member consent](../release-readiness-2026-12-04/HEALTHKIT_COMPLIANCE.md)
   before enabling existing members’ health-summary transfers. Repeat
   the [release checks](../release-readiness-2026-12-04/RELEASE_GATES.md)
   for account access, Watch pairing, device privacy and accessibility
   with the final candidate. Approval and review feedback remain with Apple.
