# App Store metadata: FORMA 1.0.0 (2)

Draft App Store Connect metadata for the first submission of FORMA for iPhone and
Apple Watch (no iPad). Written on 1 December 2026 against branch
`release/app-store-hardening-2026-11-30` at `a397d62` and checked again against the
final native tree `fb065e1` (rounds 3 to 8 changed no feature named in the copy
below; `a8c328f` edited three guide texts but no catalogue count). Nothing here has been
entered in App Store Connect: no app record exists, no build has been uploaded,
and FORMA has not been submitted to or approved by Apple. The customer-facing copy
is in Australian English, as the brief asks; every claim maps to code. Apple's
field limits and screenshot sizes were last read by the OPUS-22 audit on
30 November 2026 and must be rechecked on the day of entry.

Related records: [reviewer instructions](REVIEWER_INSTRUCTIONS.md),
[submission checklist](SUBMISSION_CHECKLIST.md), the canonical
[submission runbook](../../../ios/docs/app-store-submission.md) and the
[privacy inventory](../../../ios/docs/privacy-inventory.md).

## Status

| Item                                     | State   | Evidence or reason                                                                                                                      |
| ---------------------------------------- | ------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| Text fields drafted within Apple limits  | PASS    | Lengths measured with Python on 1 December 2026 (table below)                                                                           |
| Claims match the 1.0.0 (2) code          | PASS    | Claim-to-code table below; catalogue counts from `ios/FORMA/Resources/catalog.json` (1,711 entries, 1,411 selectable, all with a guide) |
| App name available in App Store Connect  | NOT RUN | Needs the App Store Connect record (owner)                                                                                              |
| Support URL serves a support page        | BLOCKED | `#support` exists on this branch only; production still runs the 13 November web app until the Worker is released (owner approval)      |
| Privacy Policy URL serves Policy 1.5     | BLOCKED | Same Worker release; effective date still to be set at deploy ([deployment plan](DEPLOYMENT_AND_ROLLBACK.md))                           |
| App Privacy answers match the manifest   | PASS    | Six types in `ios/FORMA/Resources/PrivacyInfo.xcprivacy`; `check-ios-widget-bundle.py` fails on drift                                   |
| Content rights declaration can be made   | BLOCKED | CC BY-SA guides await counsel ([counsel items](../../../ios/docs/app-store-submission.md#counsel-and-owner-items))                      |
| iPhone screenshots from the final binary | NOT RUN | None exist for 1.0.0 (2); see [Screenshots](#screenshots)                                                                               |
| Apple Watch screenshots                  | BLOCKED | None exist in the repository; the Apple Watch Ultra 3 is unavailable to `devicectl`                                                     |

## App information

| Field                    | Value                                                                         | Notes                                                                                                                     |
| ------------------------ | ----------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| Name                     | `FORMA: Workout Planner`                                                      | 22 of 30. Fallbacks if taken: `FORMA Workout Planner` (21), `FORMA: Gym Workout Planner` (26)                             |
| Subtitle                 | `Plan routines. Log every set.`                                               | 29 of 30. Alternative: `Routines, sets and rest timers` (30)                                                              |
| Primary category         | Health & Fitness                                                              |                                                                                                                           |
| Secondary category       | Lifestyle (optional; owner choice)                                            |                                                                                                                           |
| Copyright                | `2026` followed by the operator name in `src/legal/content.js`                | Apple adds the © sign                                                                                                     |
| Bundle IDs               | `dev.raoufabedini.forma`, `.watchkitapp`, `.widgets`, `.workoutactivity`      | From `ios/project.yml`. Permanent once the record exists; the owner confirms they are final                               |
| SKU                      | Owner's choice (for example `forma-ios`)                                      | Not shown to customers                                                                                                    |
| Price                    | Free; no in-app purchases                                                     | No StoreKit code in the app                                                                                               |
| Support URL              | `https://forma.raoufabedini.dev/#support`                                     | Rendered by `src/components/PublicPages.jsx` (`Support`), outside the session check. Live only after the Worker release   |
| Marketing URL (optional) | `https://forma.raoufabedini.dev/`                                             |                                                                                                                           |
| Privacy Policy URL       | `https://forma.raoufabedini.dev/#privacy`                                     | Policy 1.5 on this branch, which covers the iPhone and Watch apps. Production serves 1.4 until the Worker release         |
| Regulated medical device | **No** (mandatory answer for Health & Fitness apps in the EEA, UK and US)     | FORMA gives general training guidance; guides carry a "not medical advice" note                                           |
| Export compliance        | Answered by `ITSAppUsesNonExemptEncryption = false` in `ios/FORMA/Info.plist` | HTTPS, CryptoKit SHA-256 and the Keychain only. Owner confirms                                                            |
| Sign in with Apple       | Not required                                                                  | Only FORMA's own email account is offered (guideline 4.8)                                                                 |
| EU trader status (DSA)   | Owner and counsel decide                                                      | Declaring trader status publishes the operator's address, phone and email; the alternative is to leave EU storefronts off |
| Availability             | Owner's choice of storefronts                                                 | Australia is the operator's home market; see EU trader status                                                             |
| Release option           | **Manually release this version**                                             | So the app cannot go live before the production API release is verified ([deployment plan](DEPLOYMENT_AND_ROLLBACK.md))   |

## Promotional text (161 of 170 characters)

```text
Plan your week, log every set and keep your rest timer on the Lock Screen. Train as a guest, or sign in to sync your routines and history with the FORMA website.
```

## Keywords (97 of 100 bytes)

No word repeats the name or subtitle, and no trademark is used.

```text
gym,strength,training,tracker,weightlifting,exercise,fitness,reps,rest timer,journal,bodybuilding
```

## Description (2,203 of 4,000 characters)

```text
FORMA is a focused workout planner for strength training. Build your routines, log every set as you train and see your progress week by week.

PLAN YOUR TRAINING
• Build routines from more than 1,400 exercises, each with a written technique guide.
• Set targets for sets, reps, load, time or distance, with per-side reps and short training cues.
• Choose your training days and a weekly goal, and see them on the Today screen.

LOG AS YOU TRAIN
• Tick off each set and adjust the weight (in kilograms), reps, time or distance.
• A rest timer starts when you complete a set. Add 15 seconds, or skip it when you're ready.
• Timed holds, such as planks, have their own hold timer.
• Add session notes, then finish and save the workout.

STAY ON TRACK AWAY FROM THE APP
• A Live Activity shows your current exercise and rest countdown on the Lock Screen and in the Dynamic Island, with buttons to complete a set or skip rest.
• With your permission, a reminder tells you when rest is over while FORMA is in the background.
• Home Screen and Lock Screen widgets show your next routine and this week's workouts once you turn on widget sharing.

SEE YOUR PROGRESS
• Look back at every completed workout and its sets.
• A lifting-volume chart compares your recent sessions.
• A week strip shows your planned days and completed workouts.

APPLE WATCH AND APPLE HEALTH
• Start a workout with Apple Watch and see your heart rate and active energy live on your iPhone.
• With your permission, FORMA saves workouts recorded on Apple Watch, with their heart rate and active energy, to Apple Health.
• Each finished workout keeps a short summary: time recorded, average and highest heart rate, and active energy.

YOUR DATA, YOUR CHOICE
• Use FORMA as a guest with no account. Your training stays on your iPhone.
• Or create a FORMA account to sync your routines and history between your iPhone and the FORMA website, with optional two-step verification.
• Export a backup of your training at any time, and delete your account from within the app.
• No ads, no analytics and no tracking.

FORMA is a training planner and log, not medical advice. Check with a health professional before starting a new exercise routine.
```

The description names the Apple Health integration, which guideline 2.5.1 requires.
It makes no claim the app cannot back: iOS shows supersets but only the website
creates them, iOS Progress has no one-rep maximum or personal records, and the
Watch records heart rate and energy but does not log sets.

### Claim-to-code evidence

| Claim                                                   | Evidence                                                                                                                                      |
| ------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| More than 1,400 exercises, each with a technique guide  | `ios/FORMA/Resources/catalog.json`: 1,411 selectable entries, all with a non-empty `guide` (counted 1 December 2026)                          |
| Targets for sets, reps, load, time, distance; per side  | Exercise target editor in `ios/FORMA/Features/PlanView.swift`                                                                                 |
| Training days and weekly goal on Today                  | `ios/FORMA/Features/YouView.swift` (Profile & weekly goal), week strip in `ios/FORMA/Features/TodayView.swift`                                |
| Rest timer on completion; +15; Skip; hold timer         | `ios/Sources/FORMACore/WorkoutEngine.swift`; `ios/FORMA/Features/WorkoutView.swift` (`+15`, `Skip`, hold timer)                               |
| Live Activity with Complete set and Skip rest           | `ios/FORMAWorkoutActivity/WorkoutLiveActivity.swift`, `ios/WidgetPresentation/WorkoutActivityIntents.swift`                                   |
| Rest-over reminder with permission                      | `ios/FORMA/App/RestReminder.swift`                                                                                                            |
| Home Screen and Lock Screen widgets, opt-in             | `ios/FORMAWidgets/TrainingWidget.swift`; `YouView.swift` (Share training with widgets)                                                        |
| History and lifting-volume chart                        | `ios/FORMA/Features/ProgressView.swift`                                                                                                       |
| Watch heart rate and energy live on iPhone; Health save | `ios/FORMA/Features/StartWorkoutSheet.swift` (Recording on Apple Watch); `ios/Shared/WatchWorkout.swift`; Health purpose strings on both apps |
| Watch summary fields                                    | `ios/Sources/FORMACore/WatchSummary.swift`                                                                                                    |
| Guest use, local only                                   | `ios/FORMA/Resources/seed-workspace.json` (three starter routines, no history)                                                                |
| Account sync with the website; optional two-step        | `ios/FORMA/Account/SyncDetailsView.swift`, `ios/FORMA/Account/AccountSecurityView.swift`                                                      |
| Export; deletion inside the app                         | Export in `TrainingDataView.swift`; Review account deletion and Finish deletion from email in `ios/FORMA/Account/AccountPrivacyView.swift`    |
| No ads, analytics or tracking                           | No third-party SDKs; manifest `NSPrivacyTracking` false; Privacy Policy 1.5                                                                   |

## What's New

Apple offers no "What's New" field for a first version. Keep this text for the
TestFlight "What to Test" field:

```text
Welcome to FORMA 1.0 for iPhone and Apple Watch.
• Plan routines from more than 1,400 exercises, each with a technique guide.
• Log sets with rest and hold timers, and follow your rest on the Lock Screen and in the Dynamic Island.
• Review your workouts, weekly progress and lifting volume.
• Record heart rate and active energy on Apple Watch and save the workout to Apple Health.
• Train as a guest, or sign in to sync with your FORMA account.
```

## Age rating

Expected result **9+**. The answers follow the code and the OPUS-22 audit.

| Section             | Item                                                  | Answer     | Reason                                                                                                                  |
| ------------------- | ----------------------------------------------------- | ---------- | ----------------------------------------------------------------------------------------------------------------------- |
| In-app controls     | Parental controls                                     | No         | None in code                                                                                                            |
|                     | Age assurance                                         | No         | Sign-up has a self-declared age confirmation only                                                                       |
| Capabilities        | Unrestricted web access                               | No         | No `WKWebView` or `SFSafariViewController`; links open Safari                                                           |
|                     | User-generated content shared with others             | No         | Notes and routines are private to the member; coach tokens grant a chosen tool API access and publish nothing           |
|                     | Social media, messaging, shared location, advertising | No         | None in code                                                                                                            |
| Mature themes       | Profanity, horror, alcohol, tobacco or drugs, dating  | None or No |                                                                                                                         |
| Medical or wellness | Medical or treatment information                      | None       | Guides are exercise technique; disease, rehabilitation, weight-loss and calorie claims were removed on 30 November 2026 |
|                     | Health or wellness topics                             | Yes        | Apple's definition includes exercise recommendations, which gives 9+                                                    |
| Sexuality or nudity | All items                                             | None       |                                                                                                                         |
| Violence            | All items, including weapons                          | None       |                                                                                                                         |
| Chance-based        | Gambling, simulated gambling, contests, loot boxes    | None or No |                                                                                                                         |
| Made for Kids       |                                                       | No         | Accounts are 16+, or 13 to 15 with a parent's permission (Terms)                                                        |

Whether US state age-assurance laws or the OAIC Children's Online Privacy Code
change this is a counsel item, not settled here.

## App Privacy

The answers, their reasoning and the IP-address note are kept in one place: the
[App Privacy answers](../../../ios/docs/app-store-submission.md#app-privacy-answers)
in the runbook, which match the shipped manifest. The per-target manifest and
required-reason API record is the
[privacy inventory](../../../ios/docs/privacy-inventory.md#privacy-manifest). In
short: Name, Email Address, Health, Fitness, Other User Content and User ID, each
linked to the user, for App Functionality only, none used for tracking.

## Screenshots

### What exists in the repository today

Checked on 1 December 2026 with `git ls-files` and `sips`.

| Location                                                  | Size        | Suitable for App Store? | Why not                                                                       |
| --------------------------------------------------------- | ----------- | ----------------------- | ----------------------------------------------------------------------------- |
| `ios/docs/audits/frontend-widget-2026-10/screenshots/`    | 1206 × 2622 | No                      | Simulator captures of an October 2026 build for audit evidence, not 1.0.0 (2) |
| `ios/docs/audits/frontend-widget-2026-10/widgets/system/` | 1206 × 2622 | No                      | Same: simulator, earlier build                                                |
| `ios/docs/audits/native-frontend-2026-11/screenshots/`    | 1124 × 2436 | No                      | Not an accepted App Store size, and has an alpha channel                      |
| `ios/docs/commit-2/screenshots/`                          | 744 × 783   | No                      | Cropped review images                                                         |
| Apple Watch                                               | none        | Not applicable          | No Watch screenshot is committed                                              |

Screenshots must come from the final binary with synthetic data, so none of these
can be used.

### Required sets

Sizes as read from Apple's screenshot specification by OPUS-22 on 30 November 2026.
Apple now names iPhone slots by display class rather than by inch; the older
inch names are given for reference.

| Set                                                               | Accepted sizes (portrait)                                             | Source                                               | Required                                                                                    | State                            |
| ----------------------------------------------------------------- | --------------------------------------------------------------------- | ---------------------------------------------------- | ------------------------------------------------------------------------------------------- | -------------------------------- |
| iPhone, Dynamic Island large display (formerly the 6.9-inch slot) | 1260 × 2736 (iPhone Air), 1290 × 2796, 1320 × 2868                    | Native capture on the owner's iPhone Air             | Optional, but it is what the Air produces                                                   | NOT RUN                          |
| iPhone, Dynamic Island medium display                             | 1206 × 2622 or 1179 × 2556                                            | Uniform downscale of the Air captures (recipe below) | **Required**: Apple asks for at least one                                                   | NOT RUN                          |
| iPhone 6.5-inch (1242 × 2688 or 1284 × 2778)                      | as listed                                                             | Not planned                                          | Not listed as required in OPUS-22's reading; recheck in App Store Connect on the day        | NOT RUN                          |
| Apple Watch                                                       | 422 × 514 (Ultra 3), 416 × 496 (Series 10 to 12), 410 × 502 (Ultra 2) | Native capture on the owner's Apple Watch Ultra 3    | **Required** for an app with a Watch app; one size for all localisations                    | NOT RUN                          |
| iPhone Duo (outer 1398 × 2034, inner 2007 × 2853)                 | as listed                                                             | A Duo device                                         | Required from April 2027 for builds made with the iOS 27.1 SDK or later; submit 1.0 earlier | NOT APPLICABLE before April 2027 |
| iPad                                                              |                                                                       |                                                      | `TARGETED_DEVICE_FAMILY` is `1`                                                             | NOT APPLICABLE                   |

General rules: 1 to 10 per set, PNG or JPEG, no alpha channel; show the app in
use, not a splash or sign-in screen (guideline 2.3.3). The first three appear in
search results.

### Planned sequence (iPhone, 8 shots, synthetic data)

| #   | Screen                                                        | How to reach it                                                   |
| --- | ------------------------------------------------------------- | ----------------------------------------------------------------- |
| 1   | Today dashboard with the next routine and week strip          | Today tab                                                         |
| 2   | Routine planning                                              | Plan > a routine > edit > tap an exercise                         |
| 3   | Live logging, two sets ticked and the third half entered      | Start workout, log sets                                           |
| 4   | Technique guide with media                                    | Plan > Exercise library > an exercise with photos or animation    |
| 5   | Rest countdown or Plank hold timer                            | Complete a set                                                    |
| 6   | Progress with the lifting-volume chart                        | Progress tab                                                      |
| 7   | Apple Watch recording on iPhone, or a finished Watch summary  | Start workout > Open FORMA on Apple Watch > Start on the Watch    |
| 8   | Lock Screen Live Activity during rest, or Home Screen widgets | Lock during rest; widgets after You > Share training with widgets |

Apple Watch set (3 to 5 shots): start screen, live metrics, controls and the
finished summary. Any heart rate shown is a real reading; use it only if the
owner is happy to publish it.

Captions are optional overlays. Under the owner's publishing rule, the owner signs
off on every frame and every caption before upload, because burnt-in text cannot be
edited afterwards.

### Capture recipe (no simulator)

1. Install the Release build of the final commit (or its TestFlight build) on the
   iPhone Air. Never use the Debug `--ui-testing` argument: it silences rest
   notifications and Live Activities.
2. Load synthetic data through the disposable review account: restore a synthetic
   version 2 backup on the website (Settings > Import backup), then sign in on the
   iPhone and let it sync. Keep the file outside the repository.
3. Use a Focus to hide notifications, a plain wallpaper, a full battery, one
   appearance for the whole set and the default text size. Capture Lock Screen
   widgets after Face ID has unlocked the padlock; a locked iPhone shows
   placeholders by design.
4. iPhone: side button and volume up. Watch: enable screenshots in the iPhone Watch
   app (General), then press the Digital Crown and side button together. AirDrop
   originals to the Mac.
5. Verify and derive the medium set:

   ```sh
   sips -g pixelWidth -g pixelHeight -g hasAlpha *.png   # 1260×2736 or 422×514, hasAlpha: no
   sips --resampleHeight 2622 in.png --out tmp.png
   sips --cropToHeightWidth 2622 1206 tmp.png --out out-1206x2622.png
   ```

   This is a uniform scale with a centre crop of about one pixel, so nothing is
   distorted. If `hasAlpha` is yes, re-export as JPEG. Do not recompress for size.

6. Owner approval of every frame, then upload in App Store Connect (owner).
