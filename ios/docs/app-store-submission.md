# FORMA App Store submission checklist

**30 December 2026 · 1.0.0 (4) is a new local candidate only.** The
[project](../project.yml) specifies build 4. It has not been uploaded,
submitted or approved. The [build 4 review record](../../docs/qa/review-upgrade-2026-12-30/README.md)
tracks local evidence. The [reply, walkthrough and listing](../../docs/qa/review-upgrade-2026-12-30/APP_REVIEW.md)
are unsent drafts for the existing FORMA Workout Planner record.

## Submission history

The [1 December signing record](../../docs/qa/release-readiness-2026-11-30/SIGNING_AND_RELEASE.md)
covers build 2. Apple received [signed build 3](../../docs/qa/release-readiness-2026-12-04/SIGNING_AND_RELEASE.md)
on 4 December with manual release selected. The
[submission receipt](../../docs/qa/release-readiness-2026-12-04/FINAL_GO_NO_GO.md)
recorded the initial wait for review. On 8 December Apple rejected build 3
under Guideline 4.3(a), citing similarity in the binary, metadata or concept.
The decision identified no comparison app. The
[design review](../../docs/qa/review-upgrade-2026-12-30/DESIGN_RESEARCH.md)
and [source evidence](../../docs/qa/review-upgrade-2026-12-30/PROVENANCE.md)
explain the changes.

## Before responding or resubmitting

1. Rehearse the [guest walkthrough](../../docs/qa/review-upgrade-2026-12-30/APP_REVIEW.md)
   on the exact candidate with fresh starter data. Check the 20-minute
   Session Cut with bench press pinned, the equipment conflict, Set Map and
   Session Replay. Verify that the shortened workout has 10 sets and the
   saved routine still has 18. Preview Session Print in Lime, Ice and Ember.
   Check Movement Match in the exercise picker and the selected studio cover.
2. Capture the candidate in use with synthetic data. Replace stale
   [build 3 screenshots](../../docs/qa/release-readiness-2026-12-04/APP_STORE_METADATA.md).
   Record the source build. Verify contrast, VoiceOver, large text and reduced
   motion on the actual screens.
3. Qualify the iPhone, paired Watch and extensions separately. Check
   offline recovery, locked actions, widget visibility, Watch linking,
   finish and discard, Health grant, denial and revocation. Repeat the
   [physical journeys](../../docs/qa/release-readiness-2026-12-04/DEVICE_TEST_RESULTS.md)
   on the candidate.
4. Verify the live service, workspace version 2, concurrent edits and
   coach-token limits. The [4 December deployment receipt](../../docs/qa/release-readiness-2026-12-04/DEPLOYMENT_AND_ROLLBACK.md)
   records a previous rollout. Test native sign-in with the disposable
   review account. Rehearse deletion with a separate account and mailbox.
   Keep credentials and review contacts in the private submission record.
5. Reconcile the disclosures and owner decisions below. Validate all four
   signed bundles, entitlements, profiles and symbols for the chosen archive.
   Record local verification, upload, Apple processing and the selected
   build separately.
6. Confirm owner authorization before uploading, replying or submitting.
   Recheck the attached build, listing, screenshots, review access and manual
   release selection. Public release remains a separate decision after
   approval and qualification.

## App Store Connect entries

Use the existing record and confirm current values before submission.

| Item | Entry or check |
| --- | --- |
| App and bundles | FORMA Workout Planner, Health & Fitness. The iPhone identifier is `dev.raoufabedini.forma`. Companion and extension suffixes are `.watchkitapp`, `.widgets` and `.workoutactivity`. The app group is `group.dev.raoufabedini.forma`. |
| Public pages | Verify [privacy](https://forma.raoufabedini.dev/#privacy) and [support](https://forma.raoufabedini.dev/#support) while signed out. Reconcile the public policy with the [native notice](../FORMA/Resources/native-privacy.md). |
| Screenshots | Build 3 used seven 1179 × 2556 iPhone images and one 422 × 514 Watch image. Confirm the current slots and the final appearance before replacing them. |
| Review notes and description | Lead with the guest scenario. Explain optional accounts, linked Watch recording, Health permissions and account sync. Supply the private review login separately. |
| Rating and eligibility | Recheck the [age rating](#age-rating), regulated medical device declaration, regional availability and trader status. |
| Authentication and encryption | Verify email and password sign-in and two-step verification. Recheck sign-in provider answers and export compliance against the current Info.plist and executable. |

## App Privacy answers

The [build 3 privacy record](../../docs/qa/release-readiness-2026-12-04/PRIVACY_DATA_INVENTORY.md)
listed seven types linked to the user for app functionality, with tracking
set to No. Reconcile the selected archive, [manifest](../FORMA/Resources/PrivacyInfo.xcprivacy),
[privacy inventory](privacy-inventory.md) and published answers.

| Category | Type | Account data to verify |
| --- | --- | --- |
| Contact Info | Name | Display name |
| Contact Info | Email Address | Sign-in and essential account email |
| Health & Fitness | Health | Confirmed Watch summaries, including average and highest heart rate and active energy |
| Health & Fitness | Fitness | Routines, sets, weights, durations, distances, schedule and goal |
| User Content | Other User Content | Workout notes and routine names |
| Identifiers | User ID | Member and session references |
| Other Data | Other Data Types | Retained session IP address and user agent for account security and session review |

- Guest workouts stay out of account sync. Watch linking requires a
  workout-specific choice. With Health permission, a matching confirmed
  save can add a summary to guest history or to signed-in history that
  syncs to the member's account.
- Replacing account training with guest data requires review, saving
  a copy of the account data and confirmation. If Watch summaries are
  present, the [import screen](../FORMA/Account/TrainingDataView.swift)
  requires separate approval for that guest revision and signed-in session.
- Session Print creates a still image locally from exercise and set counts.
  Sharing requires a separate system action. Verify the image omits
  names, dates, notes, loads and Watch readings. A full training export
  can include personal data and summaries.
- Coach-token reads omit the structured Watch summary. Workout notes
  can still contain information a member entered. Recheck these controls
  and the [App Privacy guidance](https://developer.apple.com/app-store/app-privacy-details/#additional-guidance)
  before publication.

## Age rating

The earlier record used 9+ for general exercise guidance. Review the
questionnaire against the final guides and features, including the
optional system share action for a Session Print. The store rating
and the minimum age for creating a FORMA account are separate decisions.

## Counsel and owner items

- Confirm distribution terms for the 508 selectable CC BY-SA guide entries
  and the Terms 1.1 exception. The previous decision to retain them in 1.0
  remains documented in the [content audit](../../docs/qa/release-readiness-2026-12-04/CONTENT_LICENSING_AUDIT.md).
  Build 4 omits nine FitnessScape clips and their posters from the native
  bundle. The 13 remaining clips have credits. Check the [studio artwork](../design/studio-artwork.md)
  and other third-party materials against the final archive.
- Confirm earlier members' [Watch-summary consent](../../docs/qa/release-readiness-2026-12-04/HEALTHKIT_COMPLIANCE.md)
  or agree on a fresh consent process. New choices do not establish what
  those members saw. Check policy notice delivery, withdrawal and whether
  the account service should record the consent version and time.
- Review age-assurance requirements in applicable regions, including
  Texas, Utah, Louisiana and Australia, and the Australian Children's
  Online Privacy Code. Review the Terms' parental permission provision
  for ages 13–15 separately from the store rating. Confirm EU trader
  status, storefront choices and any public business contact details.
