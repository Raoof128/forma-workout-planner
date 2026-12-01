# Reviewer instructions: FORMA 1.0.0 (2)

App Review notes, demo-account approach and the reviewer journeys for the first
App Store submission of FORMA for iPhone and Apple Watch. Written on
1 December 2026 against branch `release/app-store-hardening-2026-11-30` at
`a397d62`, and checked again against the final native tree `fb065e1`. Nothing has been entered in App Store Connect, no demo account has been
created for review, and FORMA has not been submitted to Apple. Every label quoted
below was checked against the SwiftUI source on that date.

Related records: [App Store metadata](APP_STORE_METADATA.md),
[submission checklist](SUBMISSION_CHECKLIST.md),
[deployment plan](DEPLOYMENT_AND_ROLLBACK.md) and the
[App Review matrix](../../../ios/docs/app-review-matrix.md).

## Status

| Item                                                       | State   | Evidence or reason                                                                                                                                                                                |
| ---------------------------------------------------------- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Review notes drafted, under 4,000 bytes, ASCII             | PASS    | 3,115 bytes, measured with Python on 1 December 2026                                                                                                                                              |
| UI labels in the notes exist in the code                   | PASS    | `TodayView.swift`, `StartWorkoutSheet.swift`, `WorkoutView.swift`, `YouView.swift`, `PlanView.swift`, `AccountSection.swift`, `AccountPrivacyView.swift`, `SyncDetailsView.swift`                 |
| Demo account created, verified and seeded                  | NOT RUN | Owner action; needs the production API release first so the account runs on the reviewed back end                                                                                                 |
| Reviewer journeys run on the 1.0.0 (2) binary              | NOT RUN | The manual device checklist has not been run; see [DEVICE_TEST_RESULTS.md](DEVICE_TEST_RESULTS.md). Hosted XCTest on the iPhone Air (Debug, `fb065e1`) is not a reviewer journey                  |
| Apple Watch and Health screen recording                    | BLOCKED | Needs the Apple Watch Ultra 3, which is unavailable to `devicectl`                                                                                                                                |
| In-app deletion completes end to end on the production API | NOT RUN | Covered by `server/tests/native-deletion.test.ts` (real PostgreSQL) and hosted `AccountLifecycleTests` 34/34 on the iPhone Air (`fb065e1`); not yet run against production or by hand on a device |
| Production back end serves the reviewed behaviour          | BLOCKED | The API and Worker release needs owner approval ([deployment plan](DEPLOYMENT_AND_ROLLBACK.md))                                                                                                   |

## Rules for the review account

- **Credentials live only in App Store Connect** (App Review Information > Sign-in
  required). They are never written in this repository, a commit message, a pull
  request, a log or a chat transcript. The same applies to the review contact's
  name, email and phone number.
- **Synthetic data only.** Routines and workouts are invented; no heart-rate
  reading from a real person unless the owner chooses to publish it.
- **No bypass.** The account is an ordinary member account. There is no review
  flag, no special server path and no weakened check.
- Requirements from the code (`server/auth.ts`, `server/throttle.ts`):
  - a verified email address in a mailbox the owner controls
    (`requireEmailVerification: true`);
  - a password of at least 15 characters (`minPasswordLength: 15`);
  - two-step verification **off**, so the reviewer is not asked for a code;
  - it must not expire or be deleted during review. Sessions end after at most
    30 days and expired sessions are pruned hourly, which signs the reviewer in
    afresh but does not touch the account;
  - 10 wrong passwords in 15 minutes lock sign-in for 15 minutes, and 100
    consecutive failures lock it until the owner clears it
    (`docs/security/incident-response.md`). The owner watches the monitor mail
    during review.
- **Seeding.** Restore a synthetic version 2 backup on the website (Settings >
  Import backup > Restore backup) while signed in as the review account, then sign
  in on an iPhone and let it sync. The backup file stays outside the repository.
- **Deletion test.** The reviewer must not delete the demo account, because its
  mailbox is the owner's. The notes ask the reviewer to create a separate account
  with an email they can receive and delete that one. This is the guideline
  5.1.1(v) path: deletion starts and finishes inside the app.

## App Review notes (paste into App Store Connect)

```text
FORMA is a free workout planner for iPhone with an Apple Watch companion. No purchases. Every step except 8 works on an iPhone alone; step 8 needs a paired Apple Watch.

1. Guest workout (no account, works offline): open FORMA. Guest mode has three starter routines. On Today tap Start workout. If a Watch is paired, choose Start on iPhone only.
2. Log a set: enter weight (kg) and reps, then tap the check mark at the end of the set row. Finish (top right) saves the session to Progress; the close button (Save & close) keeps it to resume; the ... menu (Workout actions) has Discard workout.
3. Rest timer and Live Activity: completing a set starts the rest countdown (90 s by default; You > Profile & weekly goal > Default rest). Use +15 or Skip. The first rest asks for notification permission for a rest-over reminder while FORMA is in the background; declining changes nothing in the app. With You > Show workout on Lock Screen on, lock the iPhone during rest: the Live Activity shows the countdown with Complete set and Skip rest. Timed exercises such as Plank use a hold timer.
4. Create a routine: Plan > Create a routine, name it, Add exercise, search, add, then tap the exercise to set sets, reps and load. Save. The info button opens each exercise's technique guide.
5. Progress: the Progress tab lists finished workouts with a lifting-volume chart; tap a workout for its sets and notes.
6. Widgets: You > Share training with widgets (off by default), then add the FORMA widget to the Home or Lock Screen.
7. Account and sync: You > Account > Sign in with the demo account (two-step verification is off). Its synthetic training loads. Edits sync to the account and appear on https://forma.raoufabedini.dev when signed in there. You > Account > Sync shows status and Sync now. Ten wrong passwords in 15 minutes locks sign-in for 15 minutes, so please paste the password.
8. Apple Watch and Apple Health: Health access is requested only when a workout is started with Apple Watch. With FORMA on a paired Watch, tap Start workout > Open FORMA on Apple Watch, allow Health access, then press Start on the Watch. Heart rate and active energy appear live on the iPhone; ending saves the workout to Apple Health and the finished FORMA workout keeps a summary. Sets are logged on the iPhone only. Without a Watch, FORMA never asks for Health access.
9. Account deletion: signed in, You > Account > Privacy & account > Review account deletion. Enter the password, type DELETE, tap Email deletion link. The account stays active until the emailed code or link is used: copy it, then choose Finish deletion from email in the same screen, paste and confirm. The demo account's mailbox belongs to the developer, so please do not delete it; to test deletion end to end, create a new account with an email you can receive (Create account, verify by email, sign in), then delete that one.

Demo account: in the Sign-in fields above; synthetic data only. Support: https://forma.raoufabedini.dev/#support. Privacy Policy: https://forma.raoufabedini.dev/#privacy. FORMA gives general fitness information, not medical advice.
```

Before pasting: confirm the production Worker serves `#support` and Policy 1.5, the
demo account signs in on the production API, and remove nothing from step 8 unless
the Watch recording is not attached (then keep the sentence that says Health access
is asked for only with a Watch).

Attachment (optional, recommended): a screen recording of step 8 on the owner's
iPhone and Apple Watch, made with synthetic training and approved by the owner.
Under guideline 2.5.1 the reviewer must be able to see the HealthKit use; a
reviewer without a Watch never sees the Health permission.

## Journey detail for the reviewer and for the owner's rehearsal

| Journey                   | Where                                                                                        | What should happen                                                                                                                                                                                                                                                                            | Code                                                                                      |
| ------------------------- | -------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------- |
| Guest workout             | Today > Start workout                                                                        | No account or network needed; three starter routines from `seed-workspace.json`                                                                                                                                                                                                               | `TodayView.swift`, `StartWorkoutSheet.swift`                                              |
| Create a routine          | Plan > Create a routine > Add exercise                                                       | Saved routine appears in Plan and on Today                                                                                                                                                                                                                                                    | `PlanView.swift`                                                                          |
| Log a set                 | Set row check mark                                                                           | Set marked done; the rest timer starts                                                                                                                                                                                                                                                        | `WorkoutView.swift`, `WorkoutEngine.swift`                                                |
| Rest timer                | `+15`, `Skip` (VoiceOver: Skip rest)                                                         | Countdown extends or ends; the Live Activity follows                                                                                                                                                                                                                                          | `WorkoutView.swift`, `WorkoutActivityState.swift`                                         |
| Live Activity             | You > Show workout on Lock Screen (on by default); lock the iPhone during rest               | Lock Screen and Dynamic Island show exercise and rest; Complete set and Skip rest work from the Lock Screen                                                                                                                                                                                   | `FORMAWorkoutActivity/`, `WorkoutActivityIntents.swift`                                   |
| Rest-over reminder        | First rest                                                                                   | One notification permission prompt; denial changes nothing in the app                                                                                                                                                                                                                         | `RestReminder.swift`                                                                      |
| Widgets                   | You > Share training with widgets (off by default)                                           | Home Screen and Lock Screen widgets show the next routine and the week. A locked iPhone shows placeholders by design (Complete data protection)                                                                                                                                               | `FORMAWidgets/TrainingWidget.swift`                                                       |
| Progress                  | Progress tab                                                                                 | Finished workouts and the lifting-volume chart                                                                                                                                                                                                                                                | `ProgressView.swift`                                                                      |
| Sign in and sync          | You > Account > Sign in; You > Account > Sync > Sync now                                     | Account training loads; edits appear on the website. Guest training is merged only through Bring your phone training                                                                                                                                                                          | `AccountSection.swift`, `SyncDetailsView.swift`, `TrainingDataView.swift`                 |
| Apple Watch and HealthKit | Start workout > Open FORMA on Apple Watch; Start on the Watch                                | Health permission asked only here; heart rate and energy live on the iPhone; workout saved to Apple Health; summary kept on the finished workout. If workout sharing is denied, the Watch is not opened and the sheet explains how to turn Health access on; Start on iPhone only still works | `WatchWorkoutCoordinator.swift` (`requestAuthorization`), `ios/Shared/WatchWorkout.swift` |
| Account deletion          | You > Account > Privacy & account > Review account deletion, then Finish deletion from email | Password, type DELETE, Email deletion link. The email carries a code and a link valid for one hour. Pasting either in Finish deletion from email and confirming deletes the account and removes the local copy only on the server's exact confirmation                                        | `AccountPrivacyView.swift`, `AccountModel.swift`, `server/email-template.ts`              |

What the reviewer cannot see and the notes therefore explain:

- HealthKit without a Watch (step 8 and the recording).
- The deletion mailbox of the demo account (step 9 asks for a separate account).
- Deletion on the website: a signed-out browser that opens the emailed link is
  asked to sign in first and then confirms; this page exists only once the new
  Worker is live.
- Deletion scope: Privacy Policy 1.5 says the account, sessions, sign-in methods
  and workout data are deleted from live systems at once and from backups when
  they expire (within 35 days). Workouts already saved to Apple Health and backup
  files the member exported are outside FORMA's systems. A gap found on
  1 December 2026 (HK-G1) is fixed in code (`796e207`): the in-app deletion screen
  (`DeletionConsequences.kept` in `AccountPrivacyView.swift`) and Privacy Policy 1.5
  (`src/legal/content.js`) now say that workouts already saved to Apple Health stay
  there until deleted in the Health app, and that exported backup files are not
  deleted. Counsel review of the wording remains, as listed in the
  [checklist](SUBMISSION_CHECKLIST.md).
