# Build 3 first-party file coverage

Baseline `c7c871bcfb7c0fc86d840f7c20563c6da691c98c` has 435 eligible source, configuration and
test paths by this inventory. 238 baseline paths below have individually recorded
source-review evidence in this file. Other agent counts and test executions
are in the [agent ledger](AGENT_EXECUTION_LEDGER.md) and [test matrix](TEST_MATRIX.md).
Suite execution and path indexing do not establish line-by-line review.

The integrated source has 441 eligible files under this inventory. There
are 244 individual source attributions, including all 167 native Swift
files. An attribution can be a complete read or a review of the lines
listed. Entries marked Indexed remain to be individually verified.

Scope excludes checked-in generated catalogue/media JSON and fixtures, artwork
and other binary assets, copied dependencies, generated Xcode products and
historical QA material. Their consistency and provenance have separate checks
in the [content audit](CONTENT_LICENSING_AUDIT.md).

| Area                              | Baseline paths |
| --------------------------------- | -------------: |
| `.github`                         |              2 |
| `ios`                             |            176 |
| `ops`                             |             20 |
| `package-lock.json`               |              1 |
| `package.json`                    |              1 |
| `playwright.accounts.config.js`   |              1 |
| `playwright.config.js`            |              1 |
| `playwright.production.config.js` |              1 |
| `scripts`                         |             28 |
| `server`                          |             43 |
| `src`                             |             63 |
| `tests`                           |             55 |
| `tsconfig.json`                   |              1 |
| `tsconfig.server.json`            |              1 |
| `unit`                            |             32 |
| `vite.config.js`                  |              1 |
| `worker`                          |              7 |
| `wrangler.jsonc`                  |              1 |

## .github

| Path                        | Source review evidence |
| --------------------------- | ---------------------- |
| `.github/workflows/ci.yml`  | SOL-01                 |
| `.github/workflows/ios.yml` | SOL-01, SOL-03         |

## ios

| Path                                                            | Source review evidence                                     |
| --------------------------------------------------------------- | ---------------------------------------------------------- |
| `ios/FORMA/Account/AccountClient.swift`                         | SOL-03, baseline of final review lines 1–434.              |
| `ios/FORMA/Account/AccountModel.swift`                          | SOL-03, baseline of final review lines 1–741.              |
| `ios/FORMA/Account/AccountPrivacyView.swift`                    | SOL-03, baseline of final review lines 1–415.              |
| `ios/FORMA/Account/AccountProfileView.swift`                    | Orchestrator, lines 1–159                                  |
| `ios/FORMA/Account/AccountSection.swift`                        | Orchestrator, lines 1–315                                  |
| `ios/FORMA/Account/AccountSecurityView.swift`                   | Orchestrator, lines 1–1,035.                               |
| `ios/FORMA/Account/AccountStorage.swift`                        | SOL-03, baseline of final review lines 1–102.              |
| `ios/FORMA/Account/AccountSupport.swift`                        | Orchestrator, lines 1–345                                  |
| `ios/FORMA/Account/AuthFlowView.swift`                          | Orchestrator, lines 1–531                                  |
| `ios/FORMA/Account/ConnectivityMonitor.swift`                   | Orchestrator, lines 1–28                                   |
| `ios/FORMA/Account/CookieJar.swift`                             | SOL-03, baseline of final review lines 1–163.              |
| `ios/FORMA/Account/PhoneTraining.swift`                         | Orchestrator, lines 1–149                                  |
| `ios/FORMA/Account/SyncDetailsView.swift`                       | Orchestrator, lines 1–174                                  |
| `ios/FORMA/Account/TrainingDataView.swift`                      | Orchestrator, lines 1–317                                  |
| `ios/FORMA/App/AppModel+Account.swift`                          | SOL-05 and SOL-23, store switch and replay                 |
| `ios/FORMA/App/AppModel+LiveActivity.swift`                     | SOL-03, SOL-08                                             |
| `ios/FORMA/App/AppModel+WatchSets.swift`                        | SOL-05, SOL-09                                             |
| `ios/FORMA/App/AppModel+WidgetRouting.swift`                    | Orchestrator, lines 1–40                                   |
| `ios/FORMA/App/AppModel.swift`                                  | SOL-03, SOL-05, SOL-06, SOL-09, SOL-10                     |
| `ios/FORMA/App/FORMAApp.swift`                                  | Orchestrator, lines 1–662                                  |
| `ios/FORMA/App/RestReminder.swift`                              | Orchestrator, lines 1–151                                  |
| `ios/FORMA/App/StoreProtection.swift`                           | SOL-06, SOL-10                                             |
| `ios/FORMA/App/WatchWorkoutCoordinator.swift`                   | SOL-05, SOL-06, SOL-09                                     |
| `ios/FORMA/App/WidgetSnapshotBridge.swift`                      | SOL-07 and SOL-23, consent, publication and unlock         |
| `ios/FORMA/App/WorkoutLiveActivityController.swift`             | SOL-04 and SOL-08, activity lifecycle                      |
| `ios/FORMA/App/WorkoutLiveActivityMapping.swift`                | SOL-04 and SOL-08, activity projection                     |
| `ios/FORMA/DesignSystem/FormaComponents.swift`                  | Independent native reviewer, lines 1–55                    |
| `ios/FORMA/DesignSystem/FormaHaptics.swift`                     | Independent native reviewer, lines 1–105                   |
| `ios/FORMA/DesignSystem/FormaMotion.swift`                      | Independent native reviewer, lines 1–214                   |
| `ios/FORMA/DesignSystem/FormaTheme.swift`                       | Independent native reviewer, lines 1–291                   |
| `ios/FORMA/DesignSystem/GlassControls.swift`                    | Independent native reviewer, lines 1–133                   |
| `ios/FORMA/DesignSystem/TrainingTabBar.swift`                   | Orchestrator, Progress symbol and current Xcode diagnostic |
| `ios/FORMA/DesignSystem/WidgetNavigationGuard.swift`            | Independent native reviewer, lines 1–75                    |
| `ios/FORMA/FORMA.entitlements`                                  | Orchestrator, lines 1–18                                   |
| `ios/FORMA/Features/ExerciseLibraryView.swift`                  | SOL-03                                                     |
| `ios/FORMA/Features/ExerciseMedia.swift`                        | Independent native reviewer, lines 1–602                   |
| `ios/FORMA/Features/HoldLogState.swift`                         | Independent native reviewer, lines 1–59                    |
| `ios/FORMA/Features/PlanEditorSupport.swift`                    | Independent native reviewer, lines 1–241                   |
| `ios/FORMA/Features/PlanView.swift`                             | Independent native reviewer, lines 1–1234                  |
| `ios/FORMA/Features/ProfileEditorState.swift`                   | Independent native reviewer, lines 1–104                   |
| `ios/FORMA/Features/ProgressView.swift`                         | SOL-18 and orchestrator, spoken values and overflow        |
| `ios/FORMA/Features/StartWorkoutSheet.swift`                    | SOL-23 and orchestrator, selected recording                |
| `ios/FORMA/Features/TodayView.swift`                            | Independent native reviewer, lines 1–629                   |
| `ios/FORMA/Features/WatchSummaryCard.swift`                     | Independent native reviewer, lines 1–165                   |
| `ios/FORMA/Features/WorkoutView.swift`                          | Orchestrator, active workout set labels                    |
| `ios/FORMA/Features/YouView.swift`                              | Independent native reviewer, lines 1–469                   |
| `ios/FORMA/Info.plist`                                          | Orchestrator, lines 1–71                                   |
| `ios/FORMA/Resources/PrivacyInfo.xcprivacy`                     | Orchestrator, lines 1–108                                  |
| `ios/FORMAAppTests/AccountLifecycleTests.swift`                 | Independent hosted reviewer, lines 1–1,126.                |
| `ios/FORMAAppTests/AccountSignOutRaceTests.swift`               | Independent hosted reviewer, lines 1–123.                  |
| `ios/FORMAAppTests/ExerciseMediaTests.swift`                    | Independent hosted reviewer, lines 1–74.                   |
| `ios/FORMAAppTests/FormaDesignSystemTests.swift`                | Independent hosted reviewer, lines 1–219.                  |
| `ios/FORMAAppTests/HoldLogStateTests.swift`                     | Independent hosted reviewer, lines 1–68.                   |
| `ios/FORMAAppTests/LaunchRecoveryTests.swift`                   | SOL-05 and SOL-06, replay and receipt fixtures             |
| `ios/FORMAAppTests/NativeEngineReleaseFixTests.swift`           | Independent hosted reviewer, lines 1–249.                  |
| `ios/FORMAAppTests/PhoneTrainingLedgerTests.swift`              | Independent hosted reviewer, lines 1–187.                  |
| `ios/FORMAAppTests/PlanEditorRulesTests.swift`                  | Independent hosted reviewer, lines 1–152.                  |
| `ios/FORMAAppTests/ProfileEditorStateTests.swift`               | Independent hosted reviewer, lines 1–150.                  |
| `ios/FORMAAppTests/ProgressYouPresentationTests.swift`          | Independent hosted reviewer, lines 1–91.                   |
| `ios/FORMAAppTests/RootFailureTests.swift`                      | Independent hosted reviewer, lines 1–68.                   |
| `ios/FORMAAppTests/StoreProtectionTests.swift`                  | Independent hosted reviewer, lines 1–112.                  |
| `ios/FORMAAppTests/TodayStartPresentationTests.swift`           | Independent hosted reviewer, lines 1–96.                   |
| `ios/FORMAAppTests/TrainingNavigationTests.swift`               | Independent hosted reviewer, lines 1–202.                  |
| `ios/FORMAAppTests/WatchSetLoggingTests.swift`                  | Independent hosted reviewer, lines 1–302.                  |
| `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`          | SOL-06, confirmed receipt callback                         |
| `ios/FORMAAppTests/WidgetProjectionPerformanceTests.swift`      | Independent hosted reviewer, lines 1–80.                   |
| `ios/FORMAAppTests/WidgetProjectionTests.swift`                 | SOL-07, privacy and unlock fixtures                        |
| `ios/FORMAAppTests/WidgetRenderingTests.swift`                  | Independent hosted reviewer, lines 1–193.                  |
| `ios/FORMAAppTests/WorkoutActivityRenderingTests.swift`         | Independent hosted reviewer, lines 1–79.                   |
| `ios/FORMAAppTests/WorkoutLiveActivityTests.swift`              | Independent hosted reviewer, lines 1–808.                  |
| `ios/FORMAAppTests/WorkoutLoggingTests.swift`                   | Independent hosted reviewer, lines 1–239.                  |
| `ios/FORMAAppTests/WorkoutSetEditingTests.swift`                | Independent hosted reviewer, lines 1–164.                  |
| `ios/FORMAUITests/AccountExperienceTests.swift`                 | Independent journey reviewer, lines 1–298.                 |
| `ios/FORMAUITests/ExercisePickerTests.swift`                    | Independent journey reviewer, lines 1–177.                 |
| `ios/FORMAUITests/MotionExperienceTests.swift`                  | Independent journey reviewer, lines 1–113.                 |
| `ios/FORMAUITests/NativePerformanceTests.swift`                 | Independent journey reviewer, lines 1–46.                  |
| `ios/FORMAUITests/OfflineWorkoutTests.swift`                    | Independent journey reviewer, lines 1–317.                 |
| `ios/FORMAUITests/ReviewViewport.swift`                         | Independent journey reviewer, lines 1–69.                  |
| `ios/FORMAUITests/ScreenshotTourTests.swift`                    | Independent journey reviewer, lines 1–193.                 |
| `ios/FORMAUITests/TodayLayoutAndWidgetRoutingTests.swift`       | Independent journey reviewer, lines 1–239.                 |
| `ios/FORMAUITests/TrainingNavigationTests.swift`                | Independent journey reviewer, lines 1–91.                  |
| `ios/FORMAUITests/WidgetGalleryTests.swift`                     | Independent journey reviewer, lines 1–117.                 |
| `ios/FORMAUITests/WorkoutSetEditingUITests.swift`               | Independent journey reviewer, lines 1–80.                  |
| `ios/FORMAWatch/FORMAWatch.entitlements`                        | Independent surfaces reviewer, lines 1–10                  |
| `ios/FORMAWatch/FORMAWatchApp.swift`                            | Independent surfaces reviewer, lines 1–26                  |
| `ios/FORMAWatch/Info.plist`                                     | Independent surfaces reviewer, lines 1–36                  |
| `ios/FORMAWatch/PrivacyInfo.xcprivacy`                          | Independent surfaces reviewer, lines 1–14                  |
| `ios/FORMAWatch/WatchMotion.swift`                              | Independent surfaces reviewer, lines 1–282                 |
| `ios/FORMAWatch/WatchViews.swift`                               | Independent surfaces reviewer, lines 1–1064                |
| `ios/FORMAWatch/WorkoutManager.swift`                           | SOL-05, SOL-06, SOL-09                                     |
| `ios/FORMAWidgets/FORMAWidgetBundle.swift`                      | Independent surfaces reviewer, lines 1–12                  |
| `ios/FORMAWidgets/FORMAWidgets.entitlements`                    | Independent surfaces reviewer, lines 1–12                  |
| `ios/FORMAWidgets/Info.plist`                                   | Independent surfaces reviewer, lines 1–29                  |
| `ios/FORMAWidgets/PrivacyInfo.xcprivacy`                        | Independent surfaces reviewer, lines 1–23                  |
| `ios/FORMAWidgets/TrainingWidget.swift`                         | SOL-07 and SOL-23, timeline privacy and cache boundary     |
| `ios/FORMAWorkoutActivity/Info.plist`                           | Independent surfaces reviewer, lines 1–29                  |
| `ios/FORMAWorkoutActivity/PrivacyInfo.xcprivacy`                | Independent surfaces reviewer, lines 1–14                  |
| `ios/FORMAWorkoutActivity/WorkoutActivityBundle.swift`          | Independent surfaces reviewer, lines 1–35                  |
| `ios/FORMAWorkoutActivity/WorkoutLiveActivity.swift`            | Independent surfaces reviewer, lines 1–67                  |
| `ios/Package.swift`                                             | SOL-01, SOL-03                                             |
| `ios/Shared/WatchWorkout.swift`                                 | Independent journey reviewer, lines 1–156.                 |
| `ios/Sources/CSQLite/module.modulemap`                          | Indexed                                                    |
| `ios/Sources/CSQLite/shim.h`                                    | Indexed                                                    |
| `ios/Sources/FORMAContractProbe/main.swift`                     | Independent journey reviewer, lines 1–68.                  |
| `ios/Sources/FORMACore/AccountCookies.swift`                    | Independent core reviewer, lines 1–198 at `516a2db`.       |
| `ios/Sources/FORMACore/AccountSync.swift`                       | SOL-06, summary reconciliation and conflict behavior       |
| `ios/Sources/FORMACore/AccountWire.swift`                       | Independent core reviewer, lines 1–566 at `516a2db`.       |
| `ios/Sources/FORMACore/DraftAcknowledgement.swift`              | Independent core reviewer, lines 1–12 at `516a2db`.        |
| `ios/Sources/FORMACore/ExerciseLibrary.swift`                   | Independent core reviewer, lines 1–253 at `516a2db`.       |
| `ios/Sources/FORMACore/ExerciseSearch.swift`                    | Independent core reviewer, lines 1–84 at `516a2db`.        |
| `ios/Sources/FORMACore/GuideText.swift`                         | Independent core reviewer, lines 1–77 at `516a2db`.        |
| `ios/Sources/FORMACore/HoldTimer.swift`                         | Independent core reviewer, lines 1–97 at `516a2db`.        |
| `ios/Sources/FORMACore/LastCompletedSet.swift`                  | Independent core reviewer, lines 1–13 at `516a2db`.        |
| `ios/Sources/FORMACore/MeasurementDraft.swift`                  | Independent core reviewer, lines 1–122 at `516a2db`.       |
| `ios/Sources/FORMACore/MeasurementNumberInput.swift`            | Independent core reviewer, lines 1–85 at `516a2db`.        |
| `ios/Sources/FORMACore/MeasurementText.swift`                   | Independent core reviewer, lines 1–61 at `516a2db`.        |
| `ios/Sources/FORMACore/Models.swift`                            | Independent core reviewer, lines 1–491 at `516a2db`.       |
| `ios/Sources/FORMACore/SerializedMutationGate.swift`            | Independent core reviewer, lines 1–33 at `516a2db`.        |
| `ios/Sources/FORMACore/SetEditing.swift`                        | SOL-03                                                     |
| `ios/Sources/FORMACore/StoreSetAside.swift`                     | SOL-10                                                     |
| `ios/Sources/FORMACore/WatchDiscardNotice.swift`                | Independent core reviewer, lines 1–45 at `516a2db`.        |
| `ios/Sources/FORMACore/WatchRecordingIdentity.swift`            | SOL-05, SOL-23 and orchestrator, identity matching         |
| `ios/Sources/FORMACore/WatchSetMessage.swift`                   | SOL-05, SOL-09                                             |
| `ios/Sources/FORMACore/WatchSetProgress+Session.swift`          | SOL-05, SOL-09                                             |
| `ios/Sources/FORMACore/WatchSummary.swift`                      | Independent core reviewer, lines 1–101 at `516a2db`.       |
| `ios/Sources/FORMACore/WorkoutEngine.swift`                     | SOL-03, SOL-09                                             |
| `ios/Sources/FORMACore/WorkspaceExport.swift`                   | Independent core reviewer, lines 1–15 at `516a2db`.        |
| `ios/Sources/FORMACore/WorkspaceStore.swift`                    | SOL-10                                                     |
| `ios/Sources/FORMACore/WorkspaceTransport.swift`                | Independent core reviewer, lines 1–162 at `516a2db`.       |
| `ios/Sources/FORMASurfaces/BrandPalette.swift`                  | Independent surfaces reviewer, lines 1–34                  |
| `ios/Sources/FORMASurfaces/SnapshotFileWriter.swift`            | SOL-07 and SOL-23, ordered revocation                      |
| `ios/Sources/FORMASurfaces/SnapshotReader.swift`                | Independent surfaces reviewer, lines 1–119                 |
| `ios/Sources/FORMASurfaces/TrainingCalendar.swift`              | Independent surfaces reviewer, lines 1–69                  |
| `ios/Sources/FORMASurfaces/TrainingPresentation.swift`          | SOL-07, widget route selection                             |
| `ios/Sources/FORMASurfaces/TrainingSnapshot.swift`              | Independent surfaces reviewer, lines 1–140                 |
| `ios/Sources/FORMASurfaces/WidgetRoute.swift`                   | Independent surfaces reviewer, lines 1–66                  |
| `ios/Sources/FORMASurfaces/WorkoutActivityState.swift`          | SOL-03, SOL-08                                             |
| `ios/Tests/FORMACoreTests/AccountDeletionWireTests.swift`       | Independent package reviewer, lines 1–94.                  |
| `ios/Tests/FORMACoreTests/AccountSyncTests.swift`               | Independent package reviewer, lines 1–1,023.               |
| `ios/Tests/FORMACoreTests/AccountWireTests.swift`               | Independent package reviewer, lines 1–358.                 |
| `ios/Tests/FORMACoreTests/CoachTokenRequestTests.swift`         | Independent package reviewer, lines 1–55.                  |
| `ios/Tests/FORMACoreTests/DraftAcknowledgementTests.swift`      | Independent package reviewer, lines 1–29.                  |
| `ios/Tests/FORMACoreTests/ExerciseLibraryTests.swift`           | Independent package reviewer, lines 1–258.                 |
| `ios/Tests/FORMACoreTests/ExerciseSearchTests.swift`            | Independent package reviewer, lines 1–79.                  |
| `ios/Tests/FORMACoreTests/GoldenParityTests.swift`              | Independent package reviewer, lines 1–94.                  |
| `ios/Tests/FORMACoreTests/GuideTextTests.swift`                 | Independent package reviewer, lines 1–85.                  |
| `ios/Tests/FORMACoreTests/HoldTimerTests.swift`                 | Independent package reviewer, lines 1–151.                 |
| `ios/Tests/FORMACoreTests/LastCompletedSetTests.swift`          | Independent package reviewer, lines 1–43.                  |
| `ios/Tests/FORMACoreTests/LightSyncTests.swift`                 | Independent package reviewer, lines 1–647.                 |
| `ios/Tests/FORMACoreTests/MeasurementDraftTests.swift`          | Independent package reviewer, lines 1–202.                 |
| `ios/Tests/FORMACoreTests/MeasurementInputHardeningTests.swift` | Independent package reviewer, lines 1–125.                 |
| `ios/Tests/FORMACoreTests/MeasurementNumberInputTests.swift`    | Independent package reviewer, lines 1–58.                  |
| `ios/Tests/FORMACoreTests/MeasurementTextTests.swift`           | Independent package reviewer, lines 1–78.                  |
| `ios/Tests/FORMACoreTests/RestParityTests.swift`                | Independent package reviewer, lines 1–205.                 |
| `ios/Tests/FORMACoreTests/SerializedMutationGateTests.swift`    | Independent package reviewer, lines 1–110.                 |
| `ios/Tests/FORMACoreTests/SetEditingTests.swift`                | Independent package reviewer, lines 1–327.                 |
| `ios/Tests/FORMACoreTests/SpokenMeasurementTests.swift`         | Independent package reviewer, lines 1–65.                  |
| `ios/Tests/FORMACoreTests/ValidationBoundaryTests.swift`        | Independent package reviewer, lines 1–83.                  |
| `ios/Tests/FORMACoreTests/WatchDiscardNoticeTests.swift`        | Independent package reviewer, lines 1–40.                  |
| `ios/Tests/FORMACoreTests/WatchRecordingAndSetAsideTests.swift` | Independent package reviewer, lines 1–377.                 |
| `ios/Tests/FORMACoreTests/WatchSetMessageTests.swift`           | Independent package reviewer, lines 1–311.                 |
| `ios/Tests/FORMACoreTests/WatchSummaryTests.swift`              | Independent package reviewer, lines 1–220.                 |
| `ios/Tests/FORMACoreTests/WorkoutEngineTests.swift`             | Independent package reviewer, lines 1–299.                 |
| `ios/Tests/FORMACoreTests/WorkspaceExportTests.swift`           | Independent package reviewer, lines 1–27.                  |
| `ios/Tests/FORMACoreTests/WorkspaceStoreTests.swift`            | Independent package reviewer, lines 1–747.                 |
| `ios/Tests/FORMASurfacesTests/ExtendedRestActivityTests.swift`  | Independent package reviewer, lines 1–65.                  |
| `ios/Tests/FORMASurfacesTests/SnapshotReaderTests.swift`        | Independent package reviewer, lines 1–140.                 |
| `ios/Tests/FORMASurfacesTests/TrainingPresentationTests.swift`  | Independent package reviewer, lines 1–156.                 |
| `ios/Tests/FORMASurfacesTests/TrainingSnapshotTests.swift`      | Independent package reviewer, lines 1–166.                 |
| `ios/Tests/FORMASurfacesTests/WorkoutActivityStateTests.swift`  | Independent package reviewer, lines 1–163.                 |
| `ios/WidgetPresentation/TrainingWidgetView.swift`               | Independent surfaces reviewer, lines 1–339                 |
| `ios/WidgetPresentation/WorkoutActivityAttributes.swift`        | Independent surfaces reviewer, lines 1–15                  |
| `ios/WidgetPresentation/WorkoutActivityIntents.swift`           | SOL-08                                                     |
| `ios/WidgetPresentation/WorkoutActivityViews.swift`             | SOL-03, SOL-08                                             |
| `ios/design/build-icon.py`                                      | Indexed                                                    |
| `ios/project.yml`                                               | SOL-01, SOL-02, SOL-03                                     |

## ops

| Path                               | Source review evidence                                     |
| ---------------------------------- | ---------------------------------------------------------- |
| `ops/Dockerfile`                   | Independent operations reviewer, lines 1–28 at `a4f1daf`.  |
| `ops/account-operations.py`        | Independent operations reviewer, lines 1–369 at `a4f1daf`. |
| `ops/backup-postgres.sh`           | Independent operations reviewer, lines 1–23 at `a4f1daf`.  |
| `ops/bootstrap-db-roles.sh`        | Independent operations reviewer, lines 1–21 at `a4f1daf`.  |
| `ops/bootstrap-db-roles.sql`       | Independent operations reviewer, lines 1–24 at `a4f1daf`.  |
| `ops/compose.production-host.yaml` | Independent operations reviewer, lines 1–18 at `a4f1daf`.  |
| `ops/compose.small-host.yaml`      | Independent operations reviewer, lines 1–21 at `a4f1daf`.  |
| `ops/compose.yaml`                 | Independent operations reviewer, lines 1–152 at `a4f1daf`. |
| `ops/dashboard-client.js`          | Independent operations reviewer, lines 1–115 at `a4f1daf`. |
| `ops/dashboard-page.mjs`           | Independent operations reviewer, lines 1–7 at `a4f1daf`.   |
| `ops/dashboard.mjs`                | Independent operations reviewer, lines 1–187 at `a4f1daf`. |
| `ops/dashboard.test.mjs`           | Independent operations reviewer, lines 1–121 at `a4f1daf`. |
| `ops/edge-monitor.mjs`             | Independent operations reviewer, lines 1–114 at `a4f1daf`. |
| `ops/edge-monitor.test.mjs`        | Independent operations reviewer, lines 1–156 at `a4f1daf`. |
| `ops/grant-runtime-access.sh`      | Independent operations reviewer, lines 1–13 at `a4f1daf`.  |
| `ops/grant-runtime-access.sql`     | Independent backend reviewer, lines 1–5                    |
| `ops/restore-postgres.sh`          | Independent operations reviewer, lines 1–38 at `a4f1daf`.  |
| `ops/test_operations.py`           | Independent operations reviewer, lines 1–153 at `a4f1daf`. |
| `ops/wrangler.dashboard.jsonc`     | Independent operations reviewer, lines 1–31 at `a4f1daf`.  |
| `ops/wrangler.monitor.jsonc`       | Independent operations reviewer, lines 1–21 at `a4f1daf`.  |

## package-lock.json

| Path                | Source review evidence |
| ------------------- | ---------------------- |
| `package-lock.json` | SOL-01, orchestrator   |

## package.json

| Path           | Source review evidence |
| -------------- | ---------------------- |
| `package.json` | SOL-01, orchestrator   |

## playwright.accounts.config.js

| Path                            | Source review evidence |
| ------------------------------- | ---------------------- |
| `playwright.accounts.config.js` | Indexed                |

## playwright.config.js

| Path                   | Source review evidence |
| ---------------------- | ---------------------- |
| `playwright.config.js` | Indexed                |

## playwright.production.config.js

| Path                              | Source review evidence |
| --------------------------------- | ---------------------- |
| `playwright.production.config.js` | Indexed                |

## scripts

| Path                                     | Source review evidence |
| ---------------------------------------- | ---------------------- |
| `scripts/accounts-test-server.ts`        | Indexed                |
| `scripts/audit-exercise-equipment.mjs`   | Indexed                |
| `scripts/bench-workspace.ts`             | Indexed                |
| `scripts/build-catalog-curation.mjs`     | Indexed                |
| `scripts/build-dashboard.mjs`            | Indexed                |
| `scripts/build-exercise-demos.mjs`       | Indexed                |
| `scripts/build-exercise-media.mjs`       | Indexed                |
| `scripts/build-ios-media.py`             | SOL-01, orchestrator   |
| `scripts/build-ios-resources.mjs`        | Indexed                |
| `scripts/check-docs.mjs`                 | Indexed                |
| `scripts/check-exercise-media.mjs`       | Indexed                |
| `scripts/check-ios-contracts.mjs`        | Indexed                |
| `scripts/check-ios-widget-bundle.py`     | SOL-02, orchestrator   |
| `scripts/deploy-public.mjs`              | Indexed                |
| `scripts/exercise-measurement.mjs`       | Indexed                |
| `scripts/exercise-svg/build.py`          | Indexed                |
| `scripts/exercise-svg/core.py`           | Indexed                |
| `scripts/exercise-svg/exercises.py`      | Indexed                |
| `scripts/exercise-svg/legs.py`           | Indexed                |
| `scripts/exercise-svg/legs_b.py`         | Indexed                |
| `scripts/exercise-svg/rig.py`            | Indexed                |
| `scripts/exercise-svg/upper_b.py`        | Indexed                |
| `scripts/import-exercises.mjs`           | Indexed                |
| `scripts/register-exercise-atlas.mjs`    | Indexed                |
| `scripts/render-ios-animations.mjs`      | Indexed                |
| `scripts/snapshot-current-exercises.mjs` | Indexed                |
| `scripts/test-account-browsers.mjs`      | Indexed                |
| `scripts/vite-lean-catalog.mjs`          | Indexed                |

## server

| Path                                             | Source review evidence                               |
| ------------------------------------------------ | ---------------------------------------------------- |
| `server/app.ts`                                  | SOL-02, SOL-06                                       |
| `server/auth.ts`                                 | SOL-02, SOL-06                                       |
| `server/coachRoutes.ts`                          | SOL-06                                               |
| `server/coachTokens.ts`                          | Independent backend reviewer, lines 1–509            |
| `server/config.ts`                               | Independent backend reviewer, lines 1–114            |
| `server/email-template.ts`                       | Independent backend reviewer, lines 1–306            |
| `server/email.ts`                                | Independent backend reviewer, lines 1–202            |
| `server/index.ts`                                | Independent backend reviewer, lines 1–92             |
| `server/migrate.ts`                              | Independent backend reviewer, lines 1–164            |
| `server/migrations/0001-auth.sql`                | SOL-02, SOL-06                                       |
| `server/migrations/0002-workspace.sql`           | Independent backend reviewer, lines 1–22             |
| `server/migrations/0003-security-throttle.sql`   | Independent backend reviewer, lines 1–15             |
| `server/migrations/0004-routine-programming.sql` | Independent backend reviewer, lines 1–91             |
| `server/migrations/0005-coach-tokens.sql`        | Independent backend reviewer, lines 1–17             |
| `server/migrations/0006-coach-token-scope.sql`   | Independent backend reviewer, lines 1–18             |
| `server/schema.ts`                               | Independent backend reviewer, lines 1–87             |
| `server/securityEvents.ts`                       | Independent backend reviewer, lines 1–47             |
| `server/tests/auth-hardening.test.ts`            | Indexed                                              |
| `server/tests/auth.test.ts`                      | Indexed                                              |
| `server/tests/backend-hardening.test.ts`         | Indexed                                              |
| `server/tests/coach-hardening.test.ts`           | Indexed                                              |
| `server/tests/coach-health-boundary.test.ts`     | Indexed                                              |
| `server/tests/coach-summary.test.ts`             | Indexed                                              |
| `server/tests/coach.test.ts`                     | Indexed                                              |
| `server/tests/deletion-email.test.ts`            | Indexed                                              |
| `server/tests/email-template.test.ts`            | Indexed                                              |
| `server/tests/email.test.ts`                     | Indexed                                              |
| `server/tests/native-client.test.ts`             | Indexed                                              |
| `server/tests/native-deletion.test.ts`           | Indexed                                              |
| `server/tests/programming-migration.test.ts`     | Independent backend reviewer, lines 1–113            |
| `server/tests/programming.test.ts`               | Indexed                                              |
| `server/tests/redteam.test.ts`                   | Indexed                                              |
| `server/tests/runtime-role.test.ts`              | Independent backend reviewer, lines 1–266            |
| `server/tests/security-events.test.ts`           | Indexed                                              |
| `server/tests/security.test.ts`                  | Indexed                                              |
| `server/tests/server-housekeeping.test.ts`       | Independent backend reviewer, lines 1–255            |
| `server/tests/server-lifecycle.test.ts`          | Indexed                                              |
| `server/tests/session-step-up.test.ts`           | Indexed                                              |
| `server/tests/workspace-light-sync.test.ts`      | Independent backend reviewer, lines 1–355            |
| `server/tests/workspace.test.ts`                 | Indexed                                              |
| `server/throttle.ts`                             | Independent backend reviewer, lines 1–358            |
| `server/workspace.ts`                            | SOL-12 and orchestrator, coach projection and replay |
| `server/workspaceRoutes.ts`                      | SOL-06                                               |

## src

| Path                                      | Source review evidence                                      |
| ----------------------------------------- | ----------------------------------------------------------- |
| `src/App.jsx`                             | SOL-20 and orchestrator, change and workout finish          |
| `src/account.css`                         | Indexed                                                     |
| `src/account/AccountProvider.jsx`         | Independent web account reviewer, lines 1–384 at `a4f1daf`. |
| `src/account/client.js`                   | Independent web account reviewer, lines 1–22 at `a4f1daf`.  |
| `src/account/cloudRepository.js`          | Independent web account reviewer, lines 1–546 at `a4f1daf`. |
| `src/account/deletionLink.js`             | Independent web account reviewer, lines 1–111 at `a4f1daf`. |
| `src/account/signOutGuard.js`             | Independent web account reviewer, lines 1–9 at `a4f1daf`.   |
| `src/brand-motion.css`                    | Indexed                                                     |
| `src/catalog/curation.js`                 | Indexed                                                     |
| `src/catalog/search.js`                   | Indexed                                                     |
| `src/components/Account.jsx`              | Indexed                                                     |
| `src/components/ActionsMenu.jsx`          | Indexed                                                     |
| `src/components/BrandMark.jsx`            | Indexed                                                     |
| `src/components/ErrorBoundary.jsx`        | Indexed                                                     |
| `src/components/ExerciseAnimation.jsx`    | Indexed                                                     |
| `src/components/ExerciseDemo.jsx`         | Indexed                                                     |
| `src/components/ExerciseGuide.jsx`        | Indexed                                                     |
| `src/components/ExerciseMedia.jsx`        | Indexed                                                     |
| `src/components/ExercisePicker.jsx`       | Indexed                                                     |
| `src/components/GuideInstructions.jsx`    | Indexed                                                     |
| `src/components/HistoryEditor.jsx`        | Indexed                                                     |
| `src/components/HoldTimer.jsx`            | Indexed                                                     |
| `src/components/Insights.jsx`             | Indexed                                                     |
| `src/components/Legal.jsx`                | Indexed                                                     |
| `src/components/Library.jsx`              | Indexed                                                     |
| `src/components/Loading.jsx`              | Indexed                                                     |
| `src/components/Navigation.jsx`           | Indexed                                                     |
| `src/components/Notification.jsx`         | Indexed                                                     |
| `src/components/Overview.jsx`             | Indexed                                                     |
| `src/components/Preferences.jsx`          | SOL-20 and orchestrator, preferences submit                 |
| `src/components/PublicPages.jsx`          | Independent review, lines 1–490 at `b9bc162`.               |
| `src/components/Recovery.jsx`             | Indexed                                                     |
| `src/components/RoutineCardOrder.jsx`     | Indexed                                                     |
| `src/components/RoutinePrescription.jsx`  | Indexed                                                     |
| `src/components/RoutinePrescriptions.jsx` | Indexed                                                     |
| `src/components/RoutinePreview.jsx`       | Indexed                                                     |
| `src/components/Routines.jsx`             | Indexed                                                     |
| `src/components/SavedField.jsx`           | Indexed                                                     |
| `src/components/UI.jsx`                   | Indexed                                                     |
| `src/components/WatchSummary.jsx`         | Indexed                                                     |
| `src/components/Workout.jsx`              | Indexed                                                     |
| `src/data.js`                             | Indexed                                                     |
| `src/exerciseLoad.js`                     | Indexed                                                     |
| `src/exerciseMetrics.js`                  | Indexed                                                     |
| `src/fieldNames.js`                       | Indexed                                                     |
| `src/hooks/useNavigation.js`              | Indexed                                                     |
| `src/hooks/useWorkoutStore.js`            | SOL-20 and orchestrator, guest storage updates              |
| `src/legal/content.js`                    | Indexed                                                     |
| `src/main.jsx`                            | Indexed                                                     |
| `src/persistence.js`                      | SOL-20 and orchestrator, cross-tab mutations                |
| `src/progressSummary.js`                  | Indexed                                                     |
| `src/public-pages.css`                    | Indexed                                                     |
| `src/publicPages.js`                      | Indexed                                                     |
| `src/routineProgramming.js`               | Indexed                                                     |
| `src/storage.js`                          | Independent web account reviewer, lines 1–388 at `a4f1daf`. |
| `src/styles.css`                          | Indexed                                                     |
| `src/supportContact.js`                   | Indexed                                                     |
| `src/timedHolds.js`                       | Indexed                                                     |
| `src/watch-summary.css`                   | Indexed                                                     |
| `src/watchSummary.js`                     | Indexed                                                     |
| `src/workout-history.css`                 | Indexed                                                     |
| `src/workoutSession.js`                   | Indexed                                                     |
| `src/workoutTemplates.js`                 | Indexed                                                     |

## tests

| Path                                       | Source review evidence                                       |
| ------------------------------------------ | ------------------------------------------------------------ |
| `tests/accessibility.spec.js`              | Indexed                                                      |
| `tests/accounts-audit-regressions.spec.js` | Indexed                                                      |
| `tests/accounts-auth-controls.spec.js`     | Indexed                                                      |
| `tests/accounts-auth-focus.spec.js`        | Indexed                                                      |
| `tests/accounts-coach.spec.js`             | Indexed                                                      |
| `tests/accounts-conflicts.spec.js`         | Indexed                                                      |
| `tests/accounts-design.spec.js`            | Indexed                                                      |
| `tests/accounts-editor-audit.spec.js`      | Indexed                                                      |
| `tests/accounts-frontend-audit.helpers.js` | Indexed                                                      |
| `tests/accounts-frontend-audit.spec.js`    | Indexed                                                      |
| `tests/accounts-lifecycle.spec.js`         | Indexed                                                      |
| `tests/accounts-loading.spec.js`           | Indexed                                                      |
| `tests/accounts-public-pages.spec.js`      | Independent review, lines 1–448 at `b9bc162`.                |
| `tests/accounts-security.spec.js`          | Indexed                                                      |
| `tests/accounts-sign-out.spec.js`          | Indexed                                                      |
| `tests/accounts-ui.spec.js`                | Indexed                                                      |
| `tests/accounts-workouts.spec.js`          | Indexed                                                      |
| `tests/catalog-alias-editor.spec.js`       | Indexed                                                      |
| `tests/catalog-quality.spec.js`            | Indexed                                                      |
| `tests/catalog.spec.js`                    | Indexed                                                      |
| `tests/exercise-media.spec.js`             | Indexed                                                      |
| `tests/helpers.js`                         | Indexed                                                      |
| `tests/hold-metric-migration.spec.js`      | Indexed                                                      |
| `tests/hold-owner-lifecycle.spec.js`       | Indexed                                                      |
| `tests/keyboard-focus.spec.js`             | Indexed                                                      |
| `tests/legal.spec.js`                      | Indexed                                                      |
| `tests/navigation-release.spec.js`         | Indexed                                                      |
| `tests/no-load-hold-timer.spec.js`         | Indexed                                                      |
| `tests/per-side-targets.spec.js`           | Indexed                                                      |
| `tests/persistence-release.spec.js`        | Indexed                                                      |
| `tests/persistence.spec.js`                | Indexed                                                      |
| `tests/production.spec.js`                 | Indexed                                                      |
| `tests/regressions.spec.js`                | SOL-20 and orchestrator, concurrent workout and profile case |
| `tests/responsive-numeric.spec.js`         | Indexed                                                      |
| `tests/responsive.spec.js`                 | Indexed                                                      |
| `tests/routine-archive.spec.js`            | Indexed                                                      |
| `tests/routine-card-drag.helpers.js`       | Indexed                                                      |
| `tests/routine-card-drag.spec.js`          | Indexed                                                      |
| `tests/routine-drag-touch.spec.js`         | Indexed                                                      |
| `tests/routine-drag.helpers.js`            | Indexed                                                      |
| `tests/routine-drag.spec.js`               | Indexed                                                      |
| `tests/routine-library.spec.js`            | Indexed                                                      |
| `tests/routine-preview.spec.js`            | Indexed                                                      |
| `tests/routine-programming.spec.js`        | Indexed                                                      |
| `tests/security-release.spec.js`           | Indexed                                                      |
| `tests/timed-hold-switch.spec.js`          | Indexed                                                      |
| `tests/ui-audit-edge-cases.spec.js`        | Indexed                                                      |
| `tests/ui-controls.spec.js`                | Indexed                                                      |
| `tests/ui-coverage-gaps.spec.js`           | Indexed                                                      |
| `tests/wake-lock-lifecycle.spec.js`        | Indexed                                                      |
| `tests/watch-summary.spec.js`              | Indexed                                                      |
| `tests/web-audit-2026-11.spec.js`          | Indexed                                                      |
| `tests/workflows.spec.js`                  | Indexed                                                      |
| `tests/workout-editing.spec.js`            | Indexed                                                      |
| `tests/workout-release.spec.js`            | Indexed                                                      |

## tsconfig.json

| Path            | Source review evidence |
| --------------- | ---------------------- |
| `tsconfig.json` | Indexed                |

## tsconfig.server.json

| Path                   | Source review evidence |
| ---------------------- | ---------------------- |
| `tsconfig.server.json` | Indexed                |

## unit

| Path                                     | Source review evidence |
| ---------------------------------------- | ---------------------- |
| `unit/catalog-curation.test.js`          | Indexed                |
| `unit/catalog-search.test.js`            | Indexed                |
| `unit/catalog.test.js`                   | Indexed                |
| `unit/cloud-export.test.js`              | Indexed                |
| `unit/cloud-refresh-races.test.js`       | Indexed                |
| `unit/cloud-repository.test.js`          | Indexed                |
| `unit/docs-check.test.js`                | Indexed                |
| `unit/domain-release.test.js`            | Indexed                |
| `unit/exercise-animations.test.js`       | Indexed                |
| `unit/exercise-demos.test.js`            | Indexed                |
| `unit/exercise-import.test.js`           | Indexed                |
| `unit/exercise-load.test.js`             | Indexed                |
| `unit/exercise-previews.test.js`         | Indexed                |
| `unit/hold-metric-migration.test.js`     | Indexed                |
| `unit/ios-resources.test.js`             | Indexed                |
| `unit/ios-validation-boundaries.test.js` | Indexed                |
| `unit/lean-catalog.test.js`              | Indexed                |
| `unit/legal-release.test.js`             | Indexed                |
| `unit/per-side-targets.test.js`          | Indexed                |
| `unit/persistence-release.test.js`       | Indexed                |
| `unit/persistence.test.js`               | Indexed                |
| `unit/progress-summary.test.js`          | Indexed                |
| `unit/public-pages.test.js`              | Indexed                |
| `unit/redteam-release.test.js`           | Indexed                |
| `unit/routine-programming.test.js`       | Indexed                |
| `unit/runtime-grants.test.js`            | Indexed                |
| `unit/security-release.test.js`          | Indexed                |
| `unit/sign-out-guard.test.js`            | Indexed                |
| `unit/storage.test.js`                   | Indexed                |
| `unit/timed-hold-switch.test.js`         | Indexed                |
| `unit/watch-summary.test.js`             | Indexed                |
| `unit/workout-session.test.js`           | Indexed                |

## vite.config.js

| Path             | Source review evidence |
| ---------------- | ---------------------- |
| `vite.config.js` | Indexed                |

## worker

| Path                              | Source review evidence                    |
| --------------------------------- | ----------------------------------------- |
| `worker/index.ts`                 | Independent backend reviewer, lines 1–718 |
| `worker/tests/coach.test.ts`      | Indexed                                   |
| `worker/tests/gateway.test.ts`    | Indexed                                   |
| `worker/tests/hardening.test.ts`  | Indexed                                   |
| `worker/tests/light-sync.test.ts` | Indexed                                   |
| `worker/tests/native.test.ts`     | Indexed                                   |
| `worker/tests/redteam.test.ts`    | Indexed                                   |

## wrangler.jsonc

| Path             | Source review evidence                   |
| ---------------- | ---------------------------------------- |
| `wrangler.jsonc` | Independent backend reviewer, lines 1–52 |

## First-party files introduced after the baseline

| Path                                                   | Source review evidence                                                                |
| ------------------------------------------------------ | ------------------------------------------------------------------------------------- |
| `ios/FORMA/App/AppModel+WatchEnd.swift`                | SOL-05, SOL-06 and SOL-23, bound active-workout notices                               |
| `ios/FORMAAppTests/WatchEndFinishTests.swift`          | SOL-05, SOL-06 and orchestrator, recording identity and confirmed receipt regressions |
| `ios/FORMAAppTests/WatchSyncTests.swift`               | SOL-05, cross-transport and terminal receipt coverage                                 |
| `ios/Sources/FORMACore/WatchEndMessages.swift`         | SOL-05, SOL-23 and orchestrator, modern wire compatibility and protected intent       |
| `ios/Sources/FORMACore/WatchSaveVetoStore.swift`       | SOL-05 and SOL-23, local recording-key persistence, restart and fail-closed behavior  |
| `ios/Tests/FORMACoreTests/WatchEndMessagesTests.swift` | SOL-05, codec and backward field handling                                             |

The attributed entries identify observed source-review scope. Completion of
every eligible file's line-by-line review remains unverified.
