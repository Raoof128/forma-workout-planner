# App Store submission checklist

Recorded 13 November 2026 against `integ/app-store-1.0`, which was merged into
`main` the same day as `3a2f2fc` (PR #48), and updated on 30 November 2026 for
build 1.0.0 (2) (Privacy Policy 1.5, Terms 1.1, App Privacy answers, guide
editorial pass). Apple's pages were read on those dates; recheck
the [upcoming requirements](https://developer.apple.com/news/upcoming-requirements/)
and the [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
on the day of submission. Nothing here has been uploaded or declared to Apple.

## Verified in the Release archive

| Check             | Evidence                                                                                                                                                                                       |
| ----------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| SDK               | Xcode 27.2, `iphoneos27.2` and `watchos27.2`. Apple requires Xcode 26 or later now; its upcoming-requirements page (read 30 November 2026) lists no later SDK deadline                         |
| Watch 64-bit      | `FORMAWatch` contains `arm64` and `arm64_32`                                                                                                                                                   |
| Privacy manifests | One in each bundle. App: UserDefaults `CA92.1` (Watch recording marker). Widget: file timestamp `C617.1`. Watch and Live Activity: none. Matches `nm -u` on a 1.0.0 (2) Release build (30 Nov) |
| Third-party SDKs  | None                                                                                                                                                                                           |
| Icons             | 1024×1024, no alpha; dark and tinted variants for iPhone                                                                                                                                       |
| HealthKit         | Purpose strings on iPhone and Watch state that the summary is saved with the workout and synced when signed in; no Clinical Health Records entitlement                                         |
| Export compliance | `ITSAppUsesNonExemptEncryption` is `false` (HTTPS and SHA-256 only)                                                                                                                            |
| Version           | 1.0.0 (2): `CURRENT_PROJECT_VERSION` 2 for every target (build 1 was exported on 13 November and is never uploaded again)                                                                      |
| Shipped copy      | The in-app privacy notice (`legal.json`) has no "development build" or "prototype" wording; `unit/ios-resources.test.js` guards it                                                             |
| Debug hooks       | The `--ui-testing` workspace partition and reset, and the staging Access headers, are compiled out of Release. In any build the argument also silences rest notifications and Live Activities  |

## Open before submission

1. **Watch on hardware.** The Watch was re-paired and 1.0 installed on
   13 November 2026 (Apple Watch Ultra 3). Still to verify by hand: start on
   Watch, heart rate and energy on the iPhone, save to Apple Health, the Watch
   summary on the finished workout, Health permission denied and revoked, Live
   Activity start and end.
2. **Back end.** Released on 13 November 2026: the production API accepts
   the Apple Watch summary and the site serves Privacy Policy 1.4; see the
   [release record](../../docs/qa/app-store-1.0-2026-11-13/README.md). Before
   review, the 30 November server change (no Watch summary for coach tokens) and
   the Worker serving Privacy Policy 1.5 and Terms 1.1 must reach production, and
   account holders must be told about Policy 1.5 (see "Counsel and owner items").
   The back end must stay up during review.
3. **Upload.** The `app-store-connect` export succeeded on 13 November 2026
   (distribution certificate and store profiles for all four bundles) for the
   first build only; build 1.0.0 (2) needs a new archive and export. Upload needs
   the App Store Connect app record first.
4. **Simulator and server suites.** App and UI tests, `test:server` and
   `test:accounts` were not run locally. CI ran them on PR #48 and passed; see
   the [release record](../../docs/qa/app-store-1.0-2026-11-13/README.md).
5. **Screenshots.** iPhone and Apple Watch sets from the final binary, at the
   sizes in the table below. Apple's screenshot page (read 30 November 2026)
   says iPhone Duo screenshots become required from April 2027 for apps built
   with the iOS 27.1 SDK or later; submit 1.0 before then or plan that capture.
6. **Archive check.** Run
   `python3 scripts/check-ios-widget-bundle.py <archive>/Products/Applications/FORMA.app --distribution`
   on the signed archive: embedded Watch app, companion ID, privacy manifests,
   one version and build across all four bundles, no `get-task-allow`, and
   required-reason APIs that match the linked symbols.
7. **Accessibility.** VoiceOver and Dynamic Type passes on device.

## App Store Connect entries

| Item                     | Answer or asset                                                                                                                                   |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------- |
| Bundle IDs               | `dev.raoufabedini.forma`, `.watchkitapp`, `.widgets`, `.workoutactivity`; app group `group.dev.raoufabedini.forma`                                |
| Category                 | Health & Fitness                                                                                                                                  |
| Privacy policy URL       | `https://forma.raoufabedini.dev/#privacy` (confirm it renders signed out)                                                                         |
| Support URL              | A web page that offers contact; in-app support is email only                                                                                      |
| App Privacy              | See [App Privacy answers](#app-privacy-answers) below                                                                                             |
| Age rating               | 9+; see [Age rating](#age-rating) below                                                                                                           |
| Regulated medical device | **Mandatory** for Health & Fitness apps in the EEA, UK and US. Answer **No** (App Information, App Store Regulations & Permits)                   |
| EU trader status         | Required for EU storefronts and publishes contact details; otherwise leave the EU off                                                             |
| Export compliance        | Answered by the Info.plist key                                                                                                                    |
| iPhone screenshots       | At least one set at 1206×2622 or 1179×2556, from the final binary with synthetic data                                                             |
| Apple Watch screenshots  | One size; 422×514 from the owner's Apple Watch Ultra 3 (416×496 if taken on Series 10 to 12)                                                      |
| Review notes             | Guest use needs no account. Accounts ship in 1.0: a demo account with two-step verification off, and how to reach Apple Watch features            |
| Description              | Must name the Apple Health integration (guideline 2.5.1): FORMA saves Apple Watch workouts to Apple Health and reads heart rate and active energy |
| Sign in with Apple       | Not required: only FORMA's own email sign-up is offered (4.8)                                                                                     |

## App Privacy answers

Data is collected (signed-in members only). Tracking: **No**; no data is used to
track. Every type below is **linked to the user**, used for **App
Functionality** only, and matches `ios/FORMA/Resources/PrivacyInfo.xcprivacy`
(`check-ios-widget-bundle.py` fails if the two drift).

| Category         | Type               | What it is in FORMA                                                                     |
| ---------------- | ------------------ | --------------------------------------------------------------------------------------- |
| Contact Info     | Name               | Display name on the account                                                             |
| Contact Info     | Email Address      | Sign-in and essential account email                                                     |
| Health & Fitness | Health             | Apple Watch summary saved with a workout: average and highest heart rate, active energy |
| Health & Fitness | Fitness            | Routines, sets, weights, durations, distances, schedule and goal                        |
| User Content     | Other User Content | Free-text workout notes and routine names                                               |
| Identifiers      | User ID            | The account's member reference and session                                              |

- Not collected: location, contacts, financial or purchase data, browsing or
  search history, device ID, usage data, diagnostics, photos, audio, customer
  support content and sensitive info beyond Health.
- **IP address.** The account service stores the session IP address and user
  agent for account security only (session review and abuse protection); no
  location is derived and nothing is used for advertising or analytics. Apple
  has no separate IP type. The owner confirms this reading when answering.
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
5. **Policy notice.** Policy 1.4 (Apple Watch heart-rate summaries) went live on
   13 November 2026 and Policy 1.5 (coach access, iPhone and Watch scope) is new.
   The policy promises account holders notice of significant changes; confirm
   whether notice of 1.4 was sent and send notice of 1.5 before it takes effect.
   Terms 1.1 only widens members' rights over third-party material.
   **Effective date (owner):** `src/legal/content.js` says Policy 1.5 and Terms
   1.1 are effective 30 November 2026. At deploy time, set the effective date to
   the day the Worker publishes them, after account holders have been given the
   notice the policy promises and after the API with the coach-token Watch
   exclusion is in production (API before Worker).
6. **Consent record.** Whether the account service should store when each member
   agreed and to which policy version (it stores neither today).

## Not established

Whether age-assurance laws (Texas, Utah, Louisiana, Australia) apply to a
non-social fitness app rated below 18+ is not stated on Apple's pages. Content
rights for the bundled exercise guides (share-alike) still need the owner's
review; see `app-review-matrix.md`.
