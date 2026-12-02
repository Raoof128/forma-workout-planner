# Native privacy inventory

Development scope: offline guest use plus optional FORMA account sign-in and
sync, updated 1 December 2026 for the 1.0.0 (2) build at the end of the release
gauntlet (first recorded 23 October 2026 for the offline guest slice). This is a
source-level inventory and submission draft, not a final App Privacy declaration;
the answers to enter are in
[app-store-submission.md](app-store-submission.md#app-privacy-answers). The
cross-platform reconciliation (website, account service and apps), the health data
trace and the HealthKit review are in the release evidence:
[privacy data inventory](../../docs/qa/release-readiness-2026-11-30/PRIVACY_DATA_INVENTORY.md),
[health data flow](../../docs/qa/release-readiness-2026-11-30/HEALTH_DATA_FLOW.md) and
[HealthKit compliance](../../docs/qa/release-readiness-2026-11-30/HEALTHKIT_COMPLIANCE.md).

| Data or capability                                                                                          | Where it goes                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    | Required evidence before distribution                                                                                                                                                                                                                                                             |
| ----------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Routines, sets, weights, repetitions, time/distance, history and notes                                      | Guest: local workspace only. Signed in: also the member's FORMA account (`GET`/`PUT /api/workspace` over HTTPS, `forma.raoufabedini.dev`) and a per-member saved copy on the device                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | Inspect final binary/network traffic; confirm the only destination is the account origin and nothing is sent signed out                                                                                                                                                                           |
| Display name, weekly goal, rest preferences and schedule                                                    | Same as above (they are part of the workspace); the display name is also the account name                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        | Verify export, reset, sign-out and deletion behaviour                                                                                                                                                                                                                                             |
| Email address                                                                                               | Signed in only: sent at sign-up/sign-in, change-email and reset requests; held in the Keychain session record on the device                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                      | Account deletion flow; confirm no logging of the address                                                                                                                                                                                                                                          |
| Password                                                                                                    | Sent to the account for sign-in, password change, two-step and deletion steps; never stored on the device                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        | Confirm it is not logged, cached, put in a URL or kept after the request                                                                                                                                                                                                                          |
| Session cookies (`forma.*`, `__Secure-forma.*`) and the member reference (`mem_…`, the account's opaque id) | Keychain item, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, one item for the cookies and last-known profile; cleared on sign-out, session end, and when found without the install marker (after a reinstall). The URLSession has cookies, cache and credential storage off                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                | Verify on a device: not in backups, removed on sign-out                                                                                                                                                                                                                                           |
| Two-step codes, recovery codes, coach tokens                                                                | Shown once on screen; copied only if the member asks (local-only, two-minute pasteboard expiry); never stored                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                    | Confirm the screens clear them on leaving                                                                                                                                                                                                                                                         |
| Coach-token sharing (member-created access for a coaching tool or AI assistant)                             | Server side, signed in only. The member creates a token (You, Account, Security, Coach access, or the website) and gives it to a tool of their choice. Read-only: a training summary (display name, goal, schedule, routines, workouts in a chosen window with notes, personal bests, weekly totals, total workout count). Full access: the training records, including notes, read and write. Apple Watch heart-rate and energy summaries are never returned to any token, and no token can add or change them; a full-access token that deletes a whole workout (confirmed) deletes that workout's summary with it. No token reaches email, password, sessions, 2-step verification or deletion. Tokens expire after 90 days and can be revoked at once. Disclosed in Privacy Policy 1.5 ("Coach access") and the in-app notice                                                                                                                                                                                                                                | Server tests pin the health exclusion; owner confirms the mint-time wording names AI tools before review                                                                                                                                                                                          |
| Which member brought this phone's guest training into an account                                            | `phone-training-import.json` in Application Support (opaque member reference and date), not UserDefaults                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | Verify it is excluded from backup with the directory                                                                                                                                                                                                                                              |
| Exercise queries                                                                                            | On-device catalogue search                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       | Verify no query transmission                                                                                                                                                                                                                                                                      |
| Catalogue and guide attribution                                                                             | Bundled source/licence metadata                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                  | Review source rights and rendered attribution, including share-alike obligations                                                                                                                                                                                                                  |
| Decorative generated artwork                                                                                | Bundled asset, no user imagery sent                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | Preserve original source/prompt and review the final asset                                                                                                                                                                                                                                        |
| Analytics, ads, tracking identifiers                                                                        | No SDK or native feature introduced                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              | Inspect linked frameworks, privacy report and outgoing requests                                                                                                                                                                                                                                   |
| Workout Live Activity (Lock Screen, Dynamic Island, StandBy, Watch Smart Stack)                             | Local only, started by the app while a workout is active. Shows "FORMA workout", the routine and current exercise names (marked `privacySensitive`, hidden where the system hides sensitive content), set and total counts, elapsed time and rest timers. Attributes are the session ID and an opaque per-owner token. No notes, account identity, email, Health metrics or history; no push token, server, or network. Ended at once on finish, discard, reset, sign-out, account switch and when "Show workout on Lock Screen" (You tab, on by default, a local preference that is never synced) is turned off                                                                                                                                                                                                                                                                                                                                                                                                                                                 | Physical device: nothing private on a locked screen, no activity left after discard, sign-out or force-quit, only one after relaunch                                                                                                                                                              |
| Apple Watch workout: heart rate, active energy, workout record                                              | Watch records into Apple Health after permission; iPhone shows live values via the mirrored session. From 2 November 2026 the finished workout keeps a summary (`watch`: recorded time, average and highest heart rate, active energy) that is part of the training records, exports and, signed in, the account sync and website; individual readings stay in Health; a discarded recording keeps none; no clinical inference; never sent to a coach token. Basal energy is no longer requested (`Shared/WatchWorkout.swift`). Each recording carries a random identifier the Watch makes at Start, sent to the iPhone in its snapshots and stored by HealthKit on the saved workout as `HKMetadataKeyExternalUUID`; it identifies the recording only, never the person. When the Watch discards a recording it also queues a WatchConnectivity note to the iPhone naming that identifier only (no measurement), so the iPhone removes any summary already stored from it; a sync conflict resolved by keeping the account's copy can bring such a summary back. From 2 December 2026, while the Watch records alongside a FORMA workout, the iPhone sends it over the mirrored session the current exercise name, set position and target (weight and reps, time or distance), an opaque set identity and the rest deadline, so the Watch can show the next set and rest and tick it; no notes, Health data or history, and the Watch stores none of it (`WatchSetMessage`). Since 2 December 2026 the iPhone also asks the Watch to end a recording over WatchConnectivity (the recording identifier, whether to save, and when it asked), and the Watch queues a note that a recording ended, naming the identifier and, for a recording that was kept, the same four summary numbers the mirrored session's final reading carries (none for a discarded one). These travel between the person's own paired devices only, are queued by WatchConnectivity on both until delivered, and add nothing the mirrored session did not already carry (`WatchEndRequest`, `WatchEndedNotice`) | HealthKit entitlement and purpose strings on both apps (they state that the summary is saved with the workout and synced when signed in); verify on paired hardware, Health permission revocation, that the summary leaves the device only in a signed-in sync, and that no raw readings leave it |
| Files/share export                                                                                          | User explicitly selects a destination                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            | Explain that the destination may be cloud-backed and exported copies outlive local reset, sign-out and account deletion                                                                                                                                                                           |
| External source/support/legal links                                                                         | Open only following a user action (including the website's Terms and Privacy Policy)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | Ordinary website/email handling; never attach workout contents automatically                                                                                                                                                                                                                      |
| Device diagnostics and OS services                                                                          | Platform-controlled behavior                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | Avoid absolute claims covering Apple's independent collection                                                                                                                                                                                                                                     |

## Accounts: network and storage

- **One destination.** `FORMA_ACCOUNT_ORIGIN` (project.yml, surfaced as
  `FORMAAccountOrigin` in Info.plist) is the only host the app talks to,
  `https://forma.raoufabedini.dev`. `NSAppTransportSecurity` is the default (an
  empty dictionary) with no exceptions, so HTTP is refused by the system. Redirects
  are never followed, so cookies and the member header cannot reach another host.
  The same host (`FORMA_ACCOUNT_HOST`) is the app's one Associated Domains entry,
  `webcredentials:` only, so Password AutoFill can offer and save the website's
  credentials. It adds no network request from the app; Apple's CDN reads the
  Worker's `/.well-known/apple-app-site-association` file, which names the app and
  carries no member data.
- **Native requests.** Every request sends `X-Forma-Client: ios` and, once known,
  `X-Forma-Member`. The app never sends `Origin`, `Referer` or `Sec-Fetch-*`;
  the account recognises it by their absence. No Cloudflare Access header or
  secret exists in the app.
- **Member cache.** One SQLite file per member, `member-<reference>.sqlite`, in the
  same protected, backup-excluded directory as the guest store. Signing out keeps
  it (with any unsent changes); "Sign out and remove from this iPhone" deletes it
  and is only offered when nothing is waiting. The guest store is never written
  while a member is signed in, and is never merged into a member except by the
  explicit "Bring your phone training" review.
- **Nothing is logged** that contains workout content, notes, emails, passwords,
  cookies or tokens.

## Open after the release gauntlet (1 December 2026)

- **Not deployed.** The coach-token Watch exclusion, the hourly retention
  housekeeping and Privacy Policy 1.5 exist on the release branch only. Until the API
  is released (before the Worker that serves Policy 1.5), production's full-access
  coach route still returns Watch summaries.
- **Apple Health after deletion.** Workouts the Watch saved to Apple Health stay
  there after a FORMA workout, the local copy or the account is deleted. Since
  `796e207` the deletion screen, Privacy Policy 1.5 and the notice's "Deleting your
  account" section say so (HealthKit compliance finding HK-G1, fixed in code;
  counsel review of the wording remains).
- **Watch recording marker.** Random identifiers and, for an unsent Finish or
  Discard, when it was asked; no measurements. It is in the app's `UserDefaults`,
  so unlike the training store it is in device backups (both are protected until
  the iPhone's first unlock after a restart; see Local protection).
  Sign-out clears the workout part; an unsent end is kept until it reaches its
  recording. Privacy Policy 1.5 and the in-app notice now say so (REVIEW-legal
  RL2-02, resolved on 1 December 2026).
- **Idle sessions.** An idle session's record (IP address, user agent) can live about
  8 days, against the policy's "up to 7 days of inactivity"; the 30-day maximum
  holds (open, pre-existing).
- **Owner evidence still missing:** the backup bucket's lifecycle rule and location,
  notice of Policy 1.4 and 1.5 to account holders, and whether to record consent time
  and policy version on the server.
- **Device checks:** Keychain accessibility, file protection on a locked iPhone,
  Health permission denial and revocation, and the Lock Screen surfaces are not yet
  verified on hardware (Apple Watch unavailable).

## Local protection and retention

The app's workspace directory is protected with
`FileProtectionType.completeUntilFirstUserAuthentication` (`StoreProtection`,
`FORMA/App/StoreProtection.swift`) and excluded from automatic device backups
through `URLResourceValues.isExcludedFromBackup`. Protection covers SQLite main,
write-ahead-log, shared-memory, recovery and set-aside files, member folders and
the small files beside them (presentation preferences, widget consent, account
ledgers) through the enclosing directory and an explicit pass at every launch,
which also moves files an earlier build made `complete` (best effort, logged
without paths, never fatal; an item it can't change stays `complete` and the app
then waits for unlock as before).

Owner decision, 2 December 2026: `completeUntilFirstUserAuthentication` replaced
`complete` so a set ticked on the Apple Watch or with the Live Activity's Complete
set (now `.alwaysAllowed`) is saved while the iPhone is locked. The data stays
encrypted until the first unlock after a restart; before that the app opens
nothing and the Watch says to unlock the iPhone once. Trade-off: on a locked
iPhone that has been unlocked once since restarting, the training is readable by
the app, by an attacker with code execution in its sandbox, and by forensic
extraction tools that can read an unlocked-once device's file system, as for most
apps' data. The widget snapshot in the App Group and the widget extension keep
`complete`, and exports keep `complete`. Verify actual attributes and behavior on
a passcode-protected physical device; Linux package tests cannot establish iOS
protection (hosted `StoreProtectionTests` do, on the iPhone).

Do not log raw workouts, notes, account identifiers or exported content. Keep
corrupt/unsupported workspaces intact for recovery rather than silently clearing
them. An explicit reset must explain its scope and require confirmation. It cannot
delete copies a user previously exported to Files or another destination.

## Privacy manifest

`FORMA/Resources/PrivacyInfo.xcprivacy` has tracking disabled, no tracking
domains. It declares six collected data types, all **linked to the user** and used
for **App Functionality** only (the account exists to run the app), none used for
tracking: email address, name, health (the Apple Watch heart-rate and energy
summary), fitness (workout records), other user content (free-text workout notes
and routine names) and user ID (the account's member reference and session). The
Watch, widget and Live Activity manifests declare no collected data: the Watch
sends nothing off the device itself (the iPhone syncs the summary), and the two
extensions never transmit. The manifest must be checked against the **final
binary and all linked dependencies**. An empty API list is
not evidence that an audit has passed. Add only the actual Apple-approved reasons
for APIs that the final app uses; never invent a justification to silence an
upload warning.

Required-reason APIs, per target (source grep of `FORMA`, `FORMAWatch`,
`FORMAWidgets`, `FORMAWorkoutActivity`, `Shared`, `Sources` and
`WidgetPresentation`, then `nm -u` on an unsigned Release device build of 1.0.0 (2) made from `a397d62` on 1 December 2026 with Xcode 27.2):

| Target               | API in use                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         | Imported symbol                                    | Declared                                              |
| -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------- | ----------------------------------------------------- |
| FORMA (iPhone app)   | `UserDefaults.standard`: `WatchRecordingMarker` (`FORMA/App/AppModel.swift`) keeps the active workout's session ID and the Watch recording's random identifier (its start time only from a Watch build that sends no identifier), up to four Finish or Discard requests the Watch never got, each with when it was asked, and whether a "Check Apple Health" report is unread, so a relaunch can still stop the Watch and never save a discarded recording. Since 2 December 2026 it also keeps the identifier of the Watch recording that ended (and whether it was discarded) while its workout is still open, so a relaunch does not ask a Watch that already ended. No measurements. Unlike the training store, the app's defaults are in device backups (legal review RL2-02; Privacy Policy 1.5 and the in-app notice now say so). The workout part is cleared on finish, discard, Delete local data and sign-out; an unsent end when it settles, even after Delete local data or sign-out (a discarded recording must still be discarded); the report when it is read. Only this app reads or writes it | `_OBJC_CLASS_$_NSUserDefaults`                     | `NSPrivacyAccessedAPICategoryUserDefaults`, `CA92.1`  |
| FORMAWidgets         | `SnapshotReader` reads `contentModificationDateKey` on its own App Group snapshot file                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | `URLResourceValues.contentModificationDate` getter | `NSPrivacyAccessedAPICategoryFileTimestamp`, `C617.1` |
| FORMAWorkoutActivity | None. It links `FORMASurfaces`, but a Release link dead-strips the unreferenced timestamp read                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     | none                                               | none                                                  |
| FORMAWatch           | None                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               | none                                               | none                                                  |

No other required-reason symbol (file timestamp, system boot time, disk space,
active keyboards) is imported by any of the four executables, and no
`@AppStorage`, `suiteName` or `NSUserDefaults` use exists outside `AppModel.swift`.
`python3 scripts/check-ios-widget-bundle.py <FORMA.app> --distribution` repeats
the symbol check on the archived app: it fails if an executable imports a
known required-reason symbol (the `REQUIRED_REASON_SYMBOLS` table) without
declaring that category. It cannot see selectors sent through `objc_msgSend`
(for example `systemUptime`) or calls made inside system frameworks, so source
review still covers those.

The full source audit rechecked the recovery-copy file-size/type metadata keys
against Apple's current direct required-reason API lists; those keys are absent.
This adds no reason to the draft manifest. See the
[retrieval record](apple-design-2026.md#additional-sources-for-the-full-bug-audit).
It does not replace inspection of the archive and its linked implementations.

Apart from the one `UserDefaults` value above, no defaults storage is used, and no
location, camera, microphone, contacts, Photos or advertising capability is
required. Local notifications are requested only the first time
a rest timer starts, for one purpose: a rest-end reminder while FORMA is in the
background (`App/RestReminder.swift`). Its text is generic ("Rest finished /
Ready for your next set.") so a locked screen shows nothing about the workout;
nothing is sent remotely, and denial leaves the in-app cue unchanged; the Keychain and the Network framework's
path monitor (reachability only, used to retry a waiting sync) are not
required-reason APIs. HealthKit is requested only when a
workout is started with Apple Watch, for the types listed above. The app
does not request these permissions merely because they appear in future plans.

## App Privacy and legal decisions

The app collects data when a member signs in, so “Data Not Collected” does not
apply to the build as a whole. The App Privacy answers list name, email address,
health (the Apple Watch summary), fitness (workout records), other user content
(notes and routine names) and user ID, each linked to the user, for App
Functionality, and not used for tracking; see
[app-store-submission.md](app-store-submission.md#app-privacy-answers). Account
data cannot be hidden behind the presence of guest mode.

- **IP address and user agent.** The account service records the IP address and
  browser or app user agent on each session row so members can review and end
  their sessions and so sign-in abuse can be stopped. They are used for account
  security only, never to work out a location, for advertising or for analytics.
  Privacy Policy 1.5 discloses them, and the server's hourly housekeeping (added in
  the 30 November 2026 release work) enforces the retention periods it states. Apple has no separate IP-address type; the
  owner confirms in App Store Connect that this security use needs no extra
  category (no location is derived).
- **Coach tokens.** Sharing with a coaching tool or AI assistant happens only when
  the member creates a token and gives it to that tool (Policy 1.5, "Coach
  access"). Apple Watch health measurements are never shared that way. Account deletion is available inside
  the app (guideline 5.1.1(v)): the member confirms their password and types DELETE,
  then pastes the emailed link or code into "Finish deletion from email" (You,
  Account, Privacy & account), or opens the link in a browser where they are signed
  in. Local data is removed only on the account's exact "User deleted" reply. This
  document does not submit any answer.

The app shows `legal.json`'s `nativeGuestNotice`, generated by
`scripts/build-ios-resources.mjs`; the bundled `native-privacy.md` is a
hand-kept readable copy of it. The notice (version 1.1) is separate from website
Privacy Policy 1.5, which since 30 November 2026 also covers the iPhone and Apple
Watch apps, because browser storage and an account-backed service
describe different behavior; keep the two texts in step. Have
the final native notice, operator details, support contact, age policy and
storefront commitments legally reviewed. Entity eligibility under guideline
5.1.1(ix) is an independent question, especially for a later account-backed build.

Primary references:

- [Apple App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)
- [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files)
- [Required-reason APIs](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)

No native App Privacy form, export-compliance declaration or App Store Connect
record has been created or submitted by this milestone.

## October2026 widget boundary

The app and `FORMAWidgets` share only `training-widget-v1.json` in
`group.dev.raoufabedini.forma`. It contains a random owner epoch, local revision,
generation/expiry times, next routine name/id/count/estimate, saved active set
counts and seven weekly day flags/session count/goal. No SQLite, credentials,
member reference, profile name, notes, full history or Health readings enter it.
Sharing is off by default per service origin/owner. Main app-only atomic writer;
read-only extension; complete protection and backup exclusion. Widget entitlement
`NSFileProtectionComplete` hides content while locked and disables Mac mirroring.
System-cached views may outlive app revocation/reload requests temporarily.
The workout Live Activity is a separate extension (`FORMAWorkoutActivity`) with no
App Group and no data-protection entitlement: it reads no file, draws only what the
app sends through ActivityKit, and so stays visible on a locked iPhone. Its names stay
`privacySensitive`.

The widget makes no network calls and declares no collected data or tracking.
Its `PrivacyInfo.xcprivacy` declares
`NSPrivacyAccessedAPICategoryFileTimestamp` with reason `C617.1`:
`SnapshotReader` reads `contentModificationDateKey` only on its own
`training-widget-v1.json` App Group file to back off retry requests while Complete
file protection prevents reading the content. The timestamp and derived retry
interval stay on-device; they are not used for fingerprinting. The app's writer
does not read that timestamp. Watch source does not use this API.
Apple's [required-reason API list](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)
explicitly includes `contentModificationDateKey`, and `C617.1` covers metadata
within an app or App Group container. The earlier file-size/type-only inventory
predates the reader's retry back-off and does not cover that newer call.
The new bundle validator inspects actual embedding, declarations and linkage;
final archive-linked privacy reports and device lock/cache checks remain gates.
Consent write failures are visible; failed revocation tries durable file removal
before restoring the actual prior persisted state with an explicit error.
