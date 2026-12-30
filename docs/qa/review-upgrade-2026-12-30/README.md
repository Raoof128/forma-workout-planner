# FORMA 1.0.0 (4) · Local review candidate

**Status on 30 December 2026 in Sydney.** Build 3 received a Guideline 4.3(a)
similarity rejection on 8 December. Apple identified no comparison app. The
candidate keeps the existing app record, bundle identifiers, account service
and saved workspace format. The work starts at `57697a0` on the December
release line. The signed build 3 used `5732eee`. Only documentation changed
between them. The [earlier record](../release-readiness-2026-12-04/RELEASE_READINESS.md)
describes the 4 December submission.

- [What changed and what the app already did](PROVENANCE.md)
- [Design research and December sources](DESIGN_RESEARCH.md)
- [Proposed reply, review notes and listing](APP_REVIEW.md)
- [Live support and policy check, proposed wording](PRIVACY_REVIEW.md)
- [Native source, run instructions and compatibility](../../../ios/README.md)
- [Submission runbook](../../../ios/docs/app-store-submission.md)

## Try the guest workflow

1. Start in a fresh guest workspace on an isolated development build or a
   simulator. Keep existing training intact. **Today** shows a time estimate
   for an alternate workout. The photograph and the menu both switch routines.
2. Choose **Upper body strength → Session Cut → 20**. Pin **Barbell bench press**.
   The preview keeps ten of eighteen sets, distributed 3, 2, 2, 1, 1 and 1.
   The estimate includes 360 seconds of activity and nine 90-second rests.
   Open the information sheet to inspect the timing assumptions. Setup and
   transitions take additional time.
3. Mark **Barbell** unavailable to see the conflict. Unpin the bench to remove
   the affected movement or restore the equipment to keep the pin. Restoring
   it preserves the ten-set version. Starting this copy leaves the plan intact.
4. Choose iPhone only if offered. Complete a set, open **Set Map**, jump to
   another movement, finish and open **Session Replay**. The journal shows
   actual results. **Session Print** draws its artwork from the set counts.
   No image is sent just by previewing it. Reopen the routine in **Plan**
   to confirm its original eighteen sets.
5. In a new routine, search for the bench press, inspect its information
   and explore alternatives. **Choose** stages an exercise. **Add** applies
   the staged selection to the editor. Closing an inspection changes nothing.

6. In **Plan → Exercise library**, open **Barbell back squat**. Choose
   **Steps** and move through four positions in either direction. The
   description stays beside the illustration. Use **Play** to return to
   the animated guide. The [drawing workflow](MOVEMENT_GUIDES.md) covers
   the 39 movements and the checks on their 178 positions.

## Guide attribution

Search the library for **Nordic Curl**. Its instructions and original
exercise entry have different providers. **Frog stand balance** has an
original entry credit and further references. A shared source appears
once when all attribution fields match. The same rule applies to entries
in older workouts. Before distribution, follow the
[content review](PROVENANCE.md#evidence-and-remaining-decisions).

## Validation boundary

The local package suite passed 408 tests across the two libraries. All 1,711
Swift-generated workouts passed strict JavaScript workspace validation. The
JavaScript checks passed 195 unit and 47 Worker cases. Native resource and
media checks, lint, formatting, TypeScript and documentation checks were run.
No API deployment, account mutation or production website change was made.

The physical iPhone audit uses a separately signed test app with a separate
container, keychain scope, app group and URL scheme. It uses a non-routable
account destination, has no HealthKit entitlement and excludes the real Watch
app and Live Activity extension. Test resets apply only to this isolated app.
The production archive and the isolated test installation have different
identities and capabilities. The developer device cannot establish App Store
acceptance or production account behaviour. The [verification record](VERIFICATION.md)
separates each device pass from the release checks.

## Before another submission

- Check the actual Apple Watch pairing, grant, denial, revocation, offline
  transfer, finish and discard paths on the distribution candidate. Verify
  locking, privacy redaction, widgets and Live Activity actions physically.
- Recheck the [privacy answers](../../../ios/docs/app-store-submission.md#app-privacy-answers),
  previous members’ consent for summary sync and the live public support and
  privacy pages. Check review login and account deletion using separate,
  disposable accounts. Keep credentials and contact details outside the repository.
- Keep the exercise credits. The native build excludes nine demonstration
  videos whose underlying rights were unclear. The remaining guide licensing
  and attribution review is described in the [content audit](../release-readiness-2026-12-04/CONTENT_LICENSING_AUDIT.md).
- Check current and minimum OS versions, a smaller iPhone, long names,
  VoiceOver and other assistive settings. Repeat performance profiling in
  Release. Prepare current iPhone and Watch screenshots. Verify the final
  listing, store territories and release selection on the existing record.
- Obtain owner authorization before any upload, message or resubmission.
  Only Apple can settle the similarity concern.
