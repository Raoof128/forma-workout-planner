# App Store submission checklist

This is the canonical submission runbook for FORMA 1.0.0 (3). The
[4 December release evidence](../../docs/qa/release-readiness-2026-12-04/RELEASE_READINESS.md)
records qualification of the current candidate. The
[build 2 signing record](../../docs/qa/release-readiness-2026-11-30/SIGNING_AND_RELEASE.md)
records its separate archive and upload on 1 December 2026.

## Open before submission

The iPhone Air follow-up verified the local hosted suite and manual guest
workouts. The signed build 3 is processed and attached to the App Store
Connect draft with manual release selected. Use the evidence index for
the pending physical and screenshot gates.
[Physical test record](../../docs/qa/release-readiness-2026-12-04/DEVICE_TEST_RESULTS.md#physical-iphone-air-recheck-on-4-december-2026) ·
[Apple distribution evidence](../../docs/qa/release-readiness-2026-12-04/SIGNING_AND_RELEASE.md#app-store-distribution-on-4-december-2026)

1. Qualify the integrated build on iPhone and the paired Apple Watch. Check
   finish and discard, locked progress and actions, offline sync, account
   deletion and HealthKit grant, denial and revocation with isolated data.
2. Confirm backend availability and the v2 workspace and coach-token boundaries.
   The [1 December deployment receipt](../../docs/qa/release-readiness-2026-11-30/DEPLOYMENT_AND_ROLLBACK.md)
   records the API and Worker release that supplied those changes.
3. Verify the attached build, its release provenance and the App Privacy
   answers below. The owner attests to the updated privacy declaration
   and authorises App Review after the release gates pass.
4. Verify the disposable review account and a separate deletion journey. Record
   the owner's review contact privately and use the
   [reviewer instructions](../../docs/qa/release-readiness-2026-12-04/REVIEWER_INSTRUCTIONS.md).
5. Capture the required screen sizes from the final running app using synthetic
   training data. Verify accessibility support against actual journeys.
6. Resolve the owner and counsel items below and verify App Store Connect
   eligibility, compliance and storefront choices on the day of submission.

## App Store Connect entries

| Item                     | Answer or asset                                                                                                                                                                                                                            |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Bundle IDs               | `dev.raoufabedini.forma`, `.watchkitapp`, `.widgets`, `.workoutactivity`; app group `group.dev.raoufabedini.forma`                                                                                                                         |
| Category                 | Health & Fitness                                                                                                                                                                                                                           |
| Privacy policy URL       | `https://forma.raoufabedini.dev/#privacy`; renders signed out. Verify the published Policy 1.5 before review                                                                                                                               |
| Support URL              | `https://forma.raoufabedini.dev/#support` (verify the published page before review)                                                                                                                                                        |
| App Privacy              | See [App Privacy answers](#app-privacy-answers) below                                                                                                                                                                                      |
| Age rating               | 9+; see [Age rating](#age-rating) below                                                                                                                                                                                                    |
| Regulated medical device | **Mandatory** for Health & Fitness apps in the EEA, UK and US. Answer **No** (App Information, App Store Regulations & Permits)                                                                                                            |
| EU trader status         | Owner declares status at submission. Verified trader details are public in the EU                                                                                                                                                          |
| Export compliance        | Answered by the Info.plist key                                                                                                                                                                                                             |
| iPhone screenshots       | Required Dynamic Island medium set at 1206×2622 or 1179×2556. Air large set 1260×2736                                                                                                                                                      |
| Apple Watch screenshots  | One size; 422×514 from the owner's Apple Watch Ultra 3 (416×496 if taken on Series 10 to 12)                                                                                                                                               |
| Review notes             | Guest use needs no account. Accounts ship in 1.0: a demo account with two-step verification off, and how to reach Apple Watch features. Text: [reviewer instructions](../../docs/qa/release-readiness-2026-12-04/REVIEWER_INSTRUCTIONS.md) |
| Description              | Must name the Apple Health integration (guideline 2.5.1): FORMA saves Apple Watch workouts to Apple Health and reads heart rate and active energy                                                                                          |
| Sign in with Apple       | Not required: only FORMA's own email sign-up is offered (4.8)                                                                                                                                                                              |

## App Privacy answers

Data is collected (signed-in members only). Tracking: **No**; no data is used to
track. Every type below is **linked to the user**, used for **App
Functionality** only, and matches `ios/FORMA/Resources/PrivacyInfo.xcprivacy`
(`check-ios-widget-bundle.py` verifies the declaration in the built app).

| Category         | Type               | What it is in FORMA                                                                     |
| ---------------- | ------------------ | --------------------------------------------------------------------------------------- |
| Contact Info     | Name               | Display name on the account                                                             |
| Contact Info     | Email Address      | Sign-in and essential account email                                                     |
| Health & Fitness | Health             | Apple Watch summary saved with a workout: average and highest heart rate, active energy |
| Health & Fitness | Fitness            | Routines, sets, weights, durations, distances, schedule and goal                        |
| User Content     | Other User Content | Free-text workout notes and routine names                                               |
| Identifiers      | User ID            | The account's member reference and session                                              |
| Other Data       | Other Data Types   | Session IP address and user agent, retained for account security and session review     |

- Not collected: location, contacts, financial or purchase data, browsing or
  search history, device ID, usage data, diagnostics, photos, audio, customer
  support content and sensitive info beyond Health.
- **Session metadata.** The retained IP address and user agent are linked to the
  account and support security and session review. FORMA uses Other Data Types
  because it derives no location or persistent device identifier and uses
  neither value to measure app diagnostics. Update and verify the live label
  against the archive before submission.
  [Apple App Privacy details](https://developer.apple.com/app-store/app-privacy-details/#additional-guidance)
- **Coach tokens.** Sharing with a coaching tool or AI assistant happens only
  when the member creates a token and gives it to that tool, and never includes
  the Apple Watch health summary. It is disclosed in Privacy Policy 1.5.

## Age rating

Expect **9+**. Health or Wellness Topics: **Yes** (exercise guidance), which
gives 9+. Medical or Treatment Information: **None**: the app gives general
technique and safety guidance, calculates no diagnosis or readiness score, and
the bundled guides were edited on 30 November 2026 to remove disease,
rehabilitation, weight-loss and calorie claims ("Infrequent" would give 13+).
User-generated content shared with others, messaging, social media, shared
location, dating, gambling and unrestricted web access: **No** (coach tokens are
not user-to-user). The account age floor (16+, or 13 to 15 with a parent's
permission) is a Terms matter and separate from this rating.

## Counsel and owner items

These need a lawyer or the owner before submission. None is settled here.

1. **CC BY-SA exercise guides.** The owner has decided they ship in 1.0. About
   500 selectable guides are CC BY-SA 3.0 or 4.0 adaptations from wger. Counsel
   should confirm that App Store distribution (Apple's DRM and standard licence)
   is compatible with share-alike, and the Terms 1.1 carve-out wording.
2. **Age-assurance laws.** Whether the Texas, Utah and Louisiana laws (Declared
   Age Range API) and the Australian age-assurance rules apply to a non-social
   fitness app rated below 18+.
3. **OAIC Children's Online Privacy Code.** Due to be registered by
   10 December 2026; reassess the 13 to 15 account rule once its text is final.
4. **EU trader status.** A DSA declaration is required even without EU sales.
   Either leave all EU storefronts off and declare non-trader, or assess trader
   status with counsel first (an individual trader's address, phone and email
   are published).
5. **Policy notice.** Privacy Policy 1.5 and Terms 1.1 took effect on
   1 December 2026. Confirm whether members received the notice promised for
   Policies 1.4 and 1.5. The publication date provides no delivery evidence.
   Establish the scope of HealthKit sync consent for prior members with the
   owner and counsel before treating the gate as verified.
6. **Consent record.** Whether the account service should store when each member
   agreed and to which policy version (it stores neither today).

## Not established

Whether age-assurance laws (Texas, Utah, Louisiana, Australia) apply to a
non-social fitness app rated below 18+ is not stated on Apple's pages. Content
rights for the bundled exercise guides (share-alike) still need the owner's
review; see `app-review-matrix.md`.
