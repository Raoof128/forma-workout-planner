# FORMA for iPhone

A native SwiftUI app for **offline guest training and optional FORMA accounts**,
with an iOS 17 deployment target. It shares the web app's version 2 data model.

**30 December 2026 · 1.0.0 (4) is a new local candidate only.** Apple
rejected build 3 under Guideline 4.3(a), citing similarity in the binary,
metadata or concept without identifying a comparison app. Build 4 has
not been uploaded or submitted. See the
[build 4 review record](../docs/qa/review-upgrade-2026-12-30/README.md)
and [submission checklist](docs/app-store-submission.md).

The SwiftUI screens live in `FORMA/`. The training logic and SQLite storage
live in `Sources/`. The resource generator uses the web catalogue, starter
workspace and policy text alongside the native notice.

## Try the guest workflow

1. From **Today**, open **Session Cut** for **Upper body strength**.
   With the starter routine and default rests, choose 20 minutes and pin
   **Barbell bench press**. The preview keeps 10 of 18 sets. Mark
   **Barbell** unavailable to see why the pinned movement prevents a start.
   Restore it to continue. Times are estimates and exclude setup.
2. Start on iPhone. Use **Set Map** to jump between movements. Filled
   marks in the preview count retained sets. During logging they count
   saved completions. Finish after recording at least one set.
3. Open **Session Replay** to see completed and unfinished sets, with
   earlier comparisons when matching history exists. **Session Print**
   renders a still image from the counts on this iPhone. Choose Lime, Ice
   or Ember. Sharing the image is optional.
4. Return to **Plan** to see the original 18 sets. To try **Movement Match**,
   open a routine editor, tap **Add exercise** and open a movement's guide.
   **Explore other equipment** compares up to three options when available.
   **Choose** adds one to the pending selection. **Add** applies it to the
   draft. Set targets independently for each movement.

The [design notes](../docs/qa/review-upgrade-2026-12-30/DESIGN_RESEARCH.md)
explain the visual choices. The [review walkthrough](../docs/qa/review-upgrade-2026-12-30/APP_REVIEW.md)
is an unsent draft for the existing App Store record.

## Run on a Mac

Use Xcode **26.1 or later**, the **iOS 26.1 or later SDK**, an installed iPhone
simulator and XcodeGen 2.44.1 or later. The SDK requirement allows the
conditional tab accessory to compile while supporting iOS 17. Run these
commands from the repository root.

```sh
npm ci
node scripts/build-ios-resources.mjs
cd ios
swift test
xcodegen generate
open FORMA.xcodeproj
```

Select the `FORMA` scheme and an installed iPhone simulator, then Run. The project
uses two libraries, `FORMACore` and `FORMASurfaces`, from the local Swift package.
The release bundle identifier is `dev.raoufabedini.forma` with suffixes
`.watchkitapp`, `.widgets` and `.workoutactivity` for the companion and
extensions. Device signing requires the configured team's App Group assignment
for both the app and widget extension.

Run the native UI suite from `ios/` with an installed iPhone simulator.

```sh
xcodebuild test -project FORMA.xcodeproj -scheme FORMA \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=3L5A4R7JNY
```

Replace the example device name with a simulator actually installed in Xcode.
The hosted account tests exercise Keychain storage. Ad hoc signing (`-`)
allows the simulator to write Keychain fixtures without a signing certificate
or provisioning profile.
The CI workflow requires an iOS 26.1+ primary simulator and separately runs iOS 17
compatibility and iOS 26.0 fallback journeys when those runtimes are installed.
Report missing optional runtimes as **not run**. The Xcode project is
generated from [project.yml](project.yml).

## Apple Watch

The iPhone app embeds a watchOS 10+ companion (`FORMAWatch/`). Training on
iPhone alone needs no Health access. When starting with a paired Watch,
review where the summary will go before opening the companion or linking an
existing recording. The choice applies to this workout. Apple Health
permissions are separate. A matching confirmed Health save can add duration,
average and highest heart rate, and active energy to workout history.
Signed-in history syncs to the member's FORMA account.

Run the `FORMAWatch` scheme on a paired Watch simulator or device. Verify
HealthKit sensing and Watch-to-iPhone mirroring on physical devices.
See [Apple Watch workouts](docs/apple-watch.md).

## Home Screen and Lock Screen widgets

The Training widget (`FORMAWidgets.appex`) and workout Live Activity
(`FORMAWorkoutActivity.appex`) use separate extensions. This keeps the
widget's Complete data protection from hiding the Live Activity on a locked
iPhone. In **You → Widgets**, turn on
**Share training with widgets**, then add **Training at a glance** from the system widget gallery.
Small, medium and large Home Screen layouts and circular, rectangular and inline
Lock Screen layouts are supported. Edit the widget to choose Next session or This week.
Tap **View routine** to review the plan or **Resume** to open the saved workout.
Widgets do not start workouts, log sets, run account requests or read Health.

Sharing starts off for each training space. The app writes a minimal
snapshot into `group.dev.raoufabedini.forma`. The widget receives no SQLite
database, credentials, notes or full history. Complete protection hides
locked-device content and prevents iPhone-widget mirroring to Mac. Updates are
system scheduled, so removal/reset/revocation can leave a cached view visible
until WidgetKit updates. Remove a widget for immediate screen withdrawal.
Widget links wait for explicit Save/Cancel when an editor/workout has drafts.

The [29 October 2026 frontend and widget audit](docs/audits/frontend-widget-2026-10/CHANGE_SUMMARY_AND_NEXT_GATES.md)
records that pass's file ledger, screenshots and tests. Its pairing and Live
Activity gates are superseded by the [submission checklist](docs/app-store-submission.md).
The shared widget view renderer exports visual evidence separately from real
SpringBoard placement. Run the bundle check from the repository root with
the path to the signed app.

```sh
python3 scripts/check-ios-widget-bundle.py /path/to/FORMA.app
```

This checks extension embedding, manifests, signatures, entitlements and
the absence of SQLite and HealthKit linkage. Only the widget gets the App
Group and Complete protection. The check also covers `NSSupportsLiveActivities`,
the workout link and local-only requests. Locked-device privacy and the
distribution archive need independent verification. The workout Live Activity
(Lock Screen, Dynamic Island, StandBy, Watch Smart Stack) and its remaining device
gates, and the deferred Watch complications, are in
[the architecture decision](docs/audits/frontend-widget-2026-10/WIDGETKIT_ARCHITECTURE.md).

## Offline media and display font

Today and Plan use three [AI-assisted studio covers](design/studio-artwork.md)
made for the native app. The chosen cover uses the existing routine image
index. The website displays its own pictures for those positions.

All 1,411 selectable movements have an illustration of a movement or its
equipment. The guide loads its cell from an HEIC sheet off the main thread.
The app includes 39 animated demonstrations recorded from FORMA's SVG
drawings with still frames for reduced motion. **Steps** lets a person study
each movement at their own pace. The 178 poses use the captions from the
same timeline and have Previous, Next and Play controls. The app also includes 13 credited
demo clips with posters, nine from the CDC and four from the U.S. Army.
They play muted on request. Build 4 excludes the nine FitnessScape clips
and their posters from the native bundle. All nine affected exercises have
written guides, artwork, original animations and a pose sequence.

After changing a movement, run `python3 scripts/exercise-svg/build.py`
and `node scripts/render-exercise-steps.mjs` with the project's Chromium
installed. Each step is checked against the visible caption before export.
Regenerate the native media next. The app loads a single 960 × 576 pose
at a time, so following the steps does not require playing a video.

From the repository root, run `python3 scripts/build-ios-media.py --check`
to verify the native selection and detect stale files before packaging.
Review unexpected files in `ios/FORMA/Media/demos/` individually. After
intentional changes, regenerate with `python3 scripts/build-ios-media.py`
on macOS using `sips` and fontTools. The
[media generator](../scripts/build-ios-media.py) documents the derived files.
Barlow Condensed Bold ships with its SIL Open Font License.
See **You → Pictures, videos & font** for the media credits and font terms.

## Hold timer

Use the countdown above a timed set to adjust the length, start, pause,
end early or cancel. Finishing records seconds in the next unfinished set
and starts rest. The legacy plank records one rep per 10 seconds. A failed
write preserves the duration for **Retry save** or **Cancel timed set**.
The [hold timer](Sources/FORMACore/HoldTimer.swift) allows one save per hold.

## Scope and verification boundaries

The earlier [Apple design research](docs/apple-design-2026.md) and
[file review](docs/native-design-review.md) document the initial design pass.

Guest training stays out of account sync. Optional email/password accounts use the
website's existing account service, with verification, two-step sign-in, account
management and a separate member cache that syncs routines and workouts.
Bringing guest training into an account replaces its training after review,
backup and confirmation. If the guest copy contains Watch summaries, the
person must also approve sending those summaries to the specified account.
That approval applies only to the reviewed copy and signed-in session.
See [the account review and tab bar report](docs/account-review-and-tab-bar-2026-10-28.md)
for validation and hosted-test boundaries. The app can export a JSON backup
and import this phone's guest training. It cannot restore a JSON backup file.

Guest progress begins empty. The starter routines are editable examples.
Session Print omits names, dates, notes, measurements and Watch readings.
A shared image reveals exercise and set counts. Full training exports can
include personal details and Watch summaries. See the
[native privacy notice](FORMA/Resources/native-privacy.md).

The Swift package tests can exercise the training logic and SQLite on
Linux with a compatible compiler and SQLite development headers. Use
macOS and Xcode for SwiftUI, XCUITest and archive verification. Check device
protection, VoiceOver, Dynamic Type, sunlight readability and energy use
on physical devices.

The UI suite uses the DEBUG-only `--ui-testing` partition and
`--reset-workspace` launch arguments. A production workspace must never be
deleted by a test launch argument. Tests relaunch without reset to check actual
process-interruption recovery.

Before distribution, work through the [submission checklist](docs/app-store-submission.md)
and review the [privacy inventory](docs/privacy-inventory.md). The
[App Review matrix](docs/app-review-matrix.md), [baseline](docs/baseline-evidence.md)
and [implementation plan](docs/implementation-plan.md) are records from the first
native milestone in October 2026.

## Verify native exports against the web contract

Run these checks from the repository root with Swift and Node available.

```sh
node scripts/build-ios-resources.mjs --check
swift test --package-path ios
swift run --package-path ios FORMAContractProbe . /tmp/forma-native-contracts.json
node scripts/check-ios-contracts.mjs /tmp/forma-native-contracts.json
```

The development probe runs separately from the iPhone binary. It starts,
completes and finishes one fictional native workout for every accepted exercise
ID. The final command checks the actual Swift-encoded output through
`src/storage.js` with strict field validation. This establishes the emitted slice's
contract compatibility. Web imports and account sync need their own tests.

Numeric edits stay explicitly **unsaved** until a local transaction completes.
The keyboard's Done action, set completion and Save & close persist valid values.
An incomplete numeric draft can be lost on process termination. SQLite keeps
acknowledged sets and committed rest state. Physical-device
interruption and keyboard tests remain required.

### History

The account, navigation and widget work of 29 October 2026 was committed as
[076e267](https://github.com/Raoof128/forma-workout-planner/commit/076e267c6a4b3b5081348ddbd40cf53e22700ffd)
and has since been merged into `main`. Its
[delivery handoff](docs/audits/frontend-widget-2026-10/CHANGE_SUMMARY_AND_NEXT_GATES.md)
keeps the source and visual evidence from that date.
