# Final go/no-go: FORMA 1.0.0 (2), 1 December 2026

## Decision: NO-GO

**Verdict: NOT READY**, and also **BLOCKED** by external dependencies. Both are
true. FORMA 1.0.0 (2) must not be uploaded or submitted to App Review from this
state.

- **NOT READY** because mandatory gates have failed or have not run for reasons
  that are not external:
  - the final-tree browser and account suites did not pass;
  - one account spec fails for real and its web fix is pending;
  - the iPhone manual device checklist has not been run, although the iPhone is
    available;
  - iPhone screenshots do not exist.
- **BLOCKED** because these need things outside the repository:
  - the Apple Watch is unavailable to `devicectl`;
  - there is no Apple Distribution identity;
  - there is no App Store Connect record;
  - the production API and Worker release is waiting for the owner;
  - Privacy Policy 1.5 is not yet published with an effective date.

The independent final audit (OPUS-23) reached the same verdict. Its code findings
have since been fixed or recorded (see [gate 23](#gate-table)). Nothing has been
deployed, uploaded, submitted or approved.

Date: 1 December 2026 (Australia/Sydney). Branch:
`release/app-store-hardening-2026-11-30`. Native code: frozen at `fb065e1`, after
native-app review round 8 (APPROVE). Web and server code: `8ac88d5`, then a
pending web fix for the deletion-page spec. Final commit: PENDING-FINAL. The
summary of the whole release is in [release readiness](RELEASE_READINESS.md).

## Status ladder

| Stage                          | State                                                                                                                                                                                                                                                                                             |
| ------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Code implementation complete   | Yes, for every assigned finding. Native-app review round 8: APPROVE. Auth, legal and sync: approve with nits. No open critical or high finding. The O23-02 fix still needs its device checks (D1 to D3), which are BLOCKED. The pending web fix for the deletion-page spec is not yet in the tree |
| Release build verified         | Partly. `a397d62` Release: `nm -u` and the bundle check pass. `fb065e1` Release build, binary checks, install and launch: PENDING-FINAL. No distribution archive exists                                                                                                                           |
| Ready for App Store submission | No                                                                                                                                                                                                                                                                                                |
| Submitted to Apple             | No                                                                                                                                                                                                                                                                                                |
| Approved by Apple              | No                                                                                                                                                                                                                                                                                                |
| Published on the App Store     | No                                                                                                                                                                                                                                                                                                |

## Gate table

These are the mandatory release gates, with the states the release brief allows:

- **PASS:** verified by reproducible evidence.
- **FAIL:** tested and not satisfied.
- **BLOCKED:** cannot be obtained because of an external dependency.
- **NOT RUN:** not yet performed.

Any mandatory FAIL, BLOCKED or NOT RUN prevents a READY FOR SUBMISSION verdict.

The table starts from the OPUS-23 audit and is updated for review rounds 5 to 8
and the device run on `fb065e1`. Evidence paths such as `final2/` and `device/`
are logs held outside the repository; the [test matrix](TEST_MATRIX.md) explains
them.

| #   | Gate                                             | State   | Evidence and reasoning                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| --- | ------------------------------------------------ | ------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | All applicable Apple requirements verified       | BLOCKED | Source-level requirements are verified ([Apple compliance matrix](APPLE_COMPLIANCE_MATRIX.md)). Archive validation, the App Store Connect record, the policy URL serving 1.5, screenshots and the review account all depend on owner or external steps                                                                                                                                                                                                                                                                                              |
| 2   | Native iPhone support complete                   | NOT RUN | Code reviewed through native round 8 (APPROVE). Hosted tests on the iPhone Air at `fb065e1`: FORMAAppTests 270/270; FORMAUITests 24 passed, 2 skipped by design, 1 failed for an environmental reason (gate 12). The 21-row manual iPhone checklist has not been run. `fb065e1` Release install and launch: PENDING-FINAL ([iPhone readiness](IPHONE_READINESS.md))                                                                                                                                                                                 |
| 3   | Apple Watch passes physical-device testing       | BLOCKED | The Watch is unavailable to `devicectl`, so all 23 Watch rows are BLOCKED, including D1 to D3 for O23-02. No watchOS test target exists. The Watch target builds (`FORMAWatch`, generic watchOS, every native round through 8) ([Watch readiness](WATCH_READINESS.md))                                                                                                                                                                                                                                                                              |
| 4   | HealthKit privacy and consent established        | BLOCKED | Purpose strings, types, entitlements, the consent checkbox and request timing are verified in source. Prompt behaviour on a device is BLOCKED. The public Privacy Policy is still 1.4 and does not cover Watch summaries until 1.5 is published ([HealthKit compliance](HEALTHKIT_COMPLIANCE.md))                                                                                                                                                                                                                                                   |
| 5   | Coach-token health-data boundaries verified      | BLOCKED | PASS on the branch: the full coach view strips `watch`, the summary is an allowlist, writes strip and restore Watch summaries under a row lock, and `active.watch` is refused (`test:server` 121/121). Production still serves Watch summaries to full-access coach tokens until the API is released, so the boundary is not yet in effect                                                                                                                                                                                                          |
| 6   | Widgets and Live Activities work reliably        | NOT RUN | Logic and rendering tests pass: `swift test` and, on the iPhone Air at `fb065e1`, the widget projection, rendering and Live Activity classes in FORMAAppTests. Device rows for the Home Screen, Lock Screen and Live Activity have not been run ([widget and Live Activity audit](WIDGET_AND_LIVE_ACTIVITY_AUDIT.md))                                                                                                                                                                                                                               |
| 7   | Workout calculations correct                     | PASS    | `swift test` 276/276 on `19fcfba` and 279/279 on `fb065e1`; `test:unit` 189/189; `test:server` 121/121; 1,711 Swift-generated workouts pass strict web validation (`final2/contract-check.log`). Caveat: three firefox specs that touch calculations failed by 30 s timeout, not by a wrong value, and passed on chromium and webkit in the same run. If their re-run (PENDING-FINAL) shows a real defect, this gate becomes FAIL                                                                                                                   |
| 8   | Offline workouts recover correctly               | NOT RUN | `StoreSetAsideTests` (`swift test`) and LaunchRecoveryTests 25/25 on the iPhone Air at `fb065e1` pass, including the round 4 to 8 relaunch tests. Device row I-21 (store cannot open at launch) has not been run ([data integrity report](DATA_INTEGRITY_REPORT.md))                                                                                                                                                                                                                                                                                |
| 9   | Cross-platform sync preserves integrity          | NOT RUN | Native, server and Worker sync tests pass. The final-tree browser and account suites did not pass (gate 12). The webkit concurrent-tab merge assertion (`tests/regressions.spec.js:52`, expected 77, received 40) is untriaged. The firefox conflict spec failed by timeout. Re-runs: PENDING-FINAL. Device sync rows have not been run. If the webkit assertion is a real defect, this gate becomes FAIL                                                                                                                                           |
| 10  | Member and guest data isolated                   | NOT RUN | AccountLifecycleTests 34/34 on the iPhone Air at `fb065e1`, plus unit and server ownership tests, pass. `accounts-security.spec.js:134` (isolation between real members) timed out on chromium, chromium-mobile and webkit-mobile under host load; re-run PENDING-FINAL. Device rows have not been run. OPUS-23 O23-05 (low) is open                                                                                                                                                                                                                |
| 11  | Account deletion works                           | FAIL    | Server deletion tests pass on real PostgreSQL, and AccountLifecycleTests 34/34 pass on the iPhone at `fb065e1`. The new web deletion-page spec (`tests/accounts-public-pages.spec.js:230`) fails on chromium for a real reason, in both the development and production-build account runs. Its web fix is pending; the re-run is PENDING-FINAL. End-to-end deletion against production needs the API release                                                                                                                                        |
| 12  | All mandatory automated tests pass               | FAIL    | `test:browser` 554 passed, 7 failed of 561. `test:accounts` 14 failed across 5 projects. `test:accounts:production` 3 failed across 3 projects. Most are 30 s timeouts while Xcode builds loaded the Mac, but one is a real failure (gate 11) and one is untriaged (gate 9). FORMAUITests: 1 environmental failure (saved-password AutoFill covers the password field), with re-run PENDING-FINAL. CI on `main` is red (A01). Every non-browser step passes: `test:unit` 189/189, `test:worker` 47/47, `test:server` 121/121, FORMAAppTests 270/270 |
| 13  | All mandatory physical-device tests pass         | BLOCKED | All 23 Watch rows are BLOCKED. The 21 iPhone rows have not been run, although the iPhone is available ([device test results](DEVICE_TEST_RESULTS.md))                                                                                                                                                                                                                                                                                                                                                                                               |
| 14  | Zero unresolved critical/high security finds     | PASS    | Every high finding is fixed in code and re-reviewed. Scans: gitleaks over every branch commit is clean (only synthetic deletion-token fixtures, each fingerprinted exactly in `.gitleaksignore`); osv-scanner (498 packages) found no issues; semgrep has 0 findings after the O23-07 annotation. The live coach exposure is a deployment dependency, tracked under gate 5 ([security audit](SECURITY_AUDIT.md))                                                                                                                                    |
| 15  | Zero known reproducible release-blocking crashes | PASS    | None known. FORMAAppTests 270/270 and 27 UI tests ran on the iPhone Air at `fb065e1` with no crash. The Watch message paths contain no `fatalError`, `precondition`, `try!` or force unwrap. Evidence is thin: the `fb065e1` Release binary's install and launch is PENDING-FINAL, and no Watch runtime evidence exists                                                                                                                                                                                                                             |
| 16  | Accessibility gates pass                         | NOT RUN | Source review and logic tests pass. The web axe and keyboard-focus specs passed on `19fcfba`. VoiceOver and Dynamic Type device rows have not been run ([accessibility audit](ACCESSIBILITY_AUDIT.md))                                                                                                                                                                                                                                                                                                                                              |
| 17  | Exercise-content rights documented               | PASS    | [Content licensing audit](CONTENT_LICENSING_AUDIT.md). Catalogue IDs are unchanged against `origin/main` in all four catalogue files, and changed entries carry `modified` attribution. Counsel review of the CC BY-SA guides remains an owner item                                                                                                                                                                                                                                                                                                 |
| 18  | Privacy declarations match behaviour             | NOT RUN | All four privacy manifests match source and the `a397d62` `nm -u` output (UserDefaults `CA92.1`, widget `C617.1`, tracking false). The App Privacy answers are drafted, not entered. The IP-address and session question (O23-06) is an open owner decision. The public policy is not yet 1.5 ([privacy data inventory](PRIVACY_DATA_INVENTORY.md))                                                                                                                                                                                                 |
| 19  | Reviewer access verified                         | NOT RUN | No review account exists. Creating it needs the API release ([reviewer instructions](REVIEWER_INSTRUCTIONS.md))                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| 20  | Screenshots and metadata complete                | BLOCKED | Metadata is drafted ([App Store metadata](APP_STORE_METADATA.md)). iPhone screenshots have not been taken. Watch screenshots are BLOCKED                                                                                                                                                                                                                                                                                                                                                                                                            |
| 21  | Signed Release archive validated                 | BLOCKED | No Apple Distribution identity and no App Store Connect record ([signing and release](SIGNING_AND_RELEASE.md))                                                                                                                                                                                                                                                                                                                                                                                                                                      |
| 22  | App Store Connect requirements satisfied         | BLOCKED | No App Store Connect record                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| 23  | Independent release auditors approve             | BLOCKED | Code: native round 8 APPROVE; auth round 4, legal round 3 and sync round 2 approve with nits. OPUS-23 found no critical or high issue. Its findings are dealt with as follows: O23-02 (medium) fixed in code, device checks BLOCKED; O23-07 annotated; R4-01, R4-02 and R4-03 fixed; O23-03 to O23-06 open as low or owner decisions. Release approval is withheld until gates 2 to 13 and 16 to 22 close                                                                                                                                           |

**Count:** PASS 4 (gates 7, 14, 15, 17). FAIL 2 (11, 12). NOT RUN 8 (2, 6, 8, 9,
10, 16, 18, 19). BLOCKED 9 (1, 3, 4, 5, 13, 20, 21, 22, 23). READY FOR SUBMISSION
is not available.

## What would change this decision

READY FOR SUBMISSION needs every gate at PASS or NOT APPLICABLE. The code is done
for this release, so the remaining work is testing and owner steps. Gates 11 and
12 can close inside the repository: land the web fix, then get clean re-runs.
Every other gate needs a device, an Apple account step or the production release.

## Owner actions, in order

1. **Finish the final web fix and the re-runs.** Land the fix for
   `tests/accounts-public-pages.spec.js:230`, then set the final commit.
   - Read the trace of the webkit concurrent-tab assertion
     (`tests/regressions.spec.js:52`) before re-running it.
   - On the final commit, with the Mac otherwise idle and kept awake, re-run the
     non-browser gauntlet (web code changed after `19fcfba`), then
     `test:browser`, `test:browser:production`, `test:accounts` and
     `test:accounts:production`.
   - Record the results in the [test matrix](TEST_MATRIX.md), replacing each
     PENDING-FINAL.
2. **Save the `fb065e1` Release evidence:**
   - the Release build;
   - `nm -u` on the app, Watch app, widget and Live Activity;
   - `check-ios-widget-bundle.py`;
   - install and launch on the iPhone Air.

   Keep the logs outside the repository and record the results in
   [signing and release](SIGNING_AND_RELEASE.md).

3. **Re-run FORMAUITests on the iPhone Air** with AutoFill suggestions turned off
   (or the saved FORMA credential removed). Expect 25 passed and 2 skipped. The
   result bundle shows personal data: keep it outside the repository.
4. **Review the pull request and merge it** once CI is green. Fix `main`'s
   intermittent CI failure (A01) or record it.
5. **Production API, then Worker**, in the order in
   [deployment and rollback](DEPLOYMENT_AND_ROLLBACK.md).
   - Before the deploy, set the Privacy Policy 1.5 effective date and send the
     member notice.
   - After the deploy, check that `/readyz` returns 200. A 503 means a missing
     grant: roll back.
   - This closes the live Watch-summary exposure to full-access coach tokens
     (gate 5).
   - After one hour or more, remove RA-07.
   - Staging was retired on 18 November 2026. Releases go straight to production
     with the backup and rollback steps above. `CLAUDE.md` still says staging
     first; correct it (OPS-02).
6. **iPhone manual device checklist** ([device test results](DEVICE_TEST_RESULTS.md),
   21 rows, Release build of the final commit):
   - Export your real data first, then sign out.
   - Use synthetic QA data only.
   - Run end-to-end deletion with a throwaway account against production.
   - Run VoiceOver and Dynamic Type.
   - Run the Live Activity and widgets, including the locked-device placeholders.
   - Decide portrait only or landscape.
   - Save the logs.
7. **Apple Watch Ultra 3.** Make it available to `devicectl`, then run the 23
   Watch rows. They include the review device steps and D1 to D3 for O23-02:
   - **D1:** a failed save, then Discard.
   - **D2:** a Discard while `endCollection` fails.
   - **D3:** a session failure while a Discard is ending.
8. **App Store Connect record.** Confirm the bundle IDs and the app name.
9. **Distribution archive and export**, with a signed-in Xcode account or an App
   Store Connect API key.
   - Run `check-ios-widget-bundle.py --distribution` and `nm -u` on the exported
     bundles.
   - Then run Apple validation.
10. **Review account.** Create it after step 5: verified, with synthetic data and
    two-step sign-in off. Its credentials go only into App Store Connect. Enter
    the review notes from the [reviewer instructions](REVIEWER_INSTRUCTIONS.md).
11. **App Privacy.**
    - Decide O23-06 (session IP address and user agent).
    - Enter the answers so they match the privacy manifests exactly.
    - Set "regulated medical device" to No.
    - Answer the export-compliance question.
12. **Screenshots** for iPhone, and for the Watch after step 7, taken from the
    final binary. Approve each frame and caption before upload.
13. **Counsel items:**
    - the CC BY-SA exercise guides;
    - EU trader status;
    - age assurance and the OAIC Children's Online Privacy Code;
    - the wording of the policy and of the deletion copy.
14. **Upload, run an internal TestFlight test on the iPhone and Watch, then submit**
    with manual release. Each of these three steps needs a separate yes from the
    owner. Keep the back end unchanged while the app is in review.

Until step 14 is done, FORMA 1.0.0 (2) is not submitted. Until Apple approves it,
nothing may describe it as approved.
