# Build 3 first-party file coverage

Baseline `c7c871bcfb7c0fc86d840f7c20563c6da691c98c` has 435 eligible source, configuration and
test paths by this inventory. 29 paths below have individually recorded
source-review evidence in this file. Other agent counts and test executions
are in the [agent ledger](AGENT_EXECUTION_LEDGER.md) and [test matrix](TEST_MATRIX.md).
Suite execution and path indexing do not establish line-by-line review.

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

| Path                                                            | Source review evidence                 |
| --------------------------------------------------------------- | -------------------------------------- |
| `ios/FORMA/Account/AccountClient.swift`                         | Indexed                                |
| `ios/FORMA/Account/AccountModel.swift`                          | Indexed                                |
| `ios/FORMA/Account/AccountPrivacyView.swift`                    | Indexed                                |
| `ios/FORMA/Account/AccountProfileView.swift`                    | Indexed                                |
| `ios/FORMA/Account/AccountSection.swift`                        | Indexed                                |
| `ios/FORMA/Account/AccountSecurityView.swift`                   | Indexed                                |
| `ios/FORMA/Account/AccountStorage.swift`                        | Indexed                                |
| `ios/FORMA/Account/AccountSupport.swift`                        | Indexed                                |
| `ios/FORMA/Account/AuthFlowView.swift`                          | Indexed                                |
| `ios/FORMA/Account/ConnectivityMonitor.swift`                   | Indexed                                |
| `ios/FORMA/Account/CookieJar.swift`                             | Indexed                                |
| `ios/FORMA/Account/PhoneTraining.swift`                         | Indexed                                |
| `ios/FORMA/Account/SyncDetailsView.swift`                       | Indexed                                |
| `ios/FORMA/Account/TrainingDataView.swift`                      | Indexed                                |
| `ios/FORMA/App/AppModel+Account.swift`                          | Indexed                                |
| `ios/FORMA/App/AppModel+LiveActivity.swift`                     | SOL-03, SOL-08                         |
| `ios/FORMA/App/AppModel+WatchSets.swift`                        | SOL-05, SOL-09                         |
| `ios/FORMA/App/AppModel+WidgetRouting.swift`                    | Indexed                                |
| `ios/FORMA/App/AppModel.swift`                                  | SOL-03, SOL-05, SOL-06, SOL-09, SOL-10 |
| `ios/FORMA/App/FORMAApp.swift`                                  | Indexed                                |
| `ios/FORMA/App/RestReminder.swift`                              | Indexed                                |
| `ios/FORMA/App/StoreProtection.swift`                           | SOL-06, SOL-10                         |
| `ios/FORMA/App/WatchWorkoutCoordinator.swift`                   | SOL-05, SOL-06, SOL-09                 |
| `ios/FORMA/App/WidgetSnapshotBridge.swift`                      | Indexed                                |
| `ios/FORMA/App/WorkoutLiveActivityController.swift`             | Indexed                                |
| `ios/FORMA/App/WorkoutLiveActivityMapping.swift`                | Indexed                                |
| `ios/FORMA/DesignSystem/FormaComponents.swift`                  | Indexed                                |
| `ios/FORMA/DesignSystem/FormaHaptics.swift`                     | Indexed                                |
| `ios/FORMA/DesignSystem/FormaMotion.swift`                      | Indexed                                |
| `ios/FORMA/DesignSystem/FormaTheme.swift`                       | Indexed                                |
| `ios/FORMA/DesignSystem/GlassControls.swift`                    | Indexed                                |
| `ios/FORMA/DesignSystem/TrainingTabBar.swift`                   | Indexed                                |
| `ios/FORMA/DesignSystem/WidgetNavigationGuard.swift`            | Indexed                                |
| `ios/FORMA/FORMA.entitlements`                                  | Indexed                                |
| `ios/FORMA/Features/ExerciseLibraryView.swift`                  | SOL-03                                 |
| `ios/FORMA/Features/ExerciseMedia.swift`                        | Indexed                                |
| `ios/FORMA/Features/HoldLogState.swift`                         | Indexed                                |
| `ios/FORMA/Features/PlanEditorSupport.swift`                    | Indexed                                |
| `ios/FORMA/Features/PlanView.swift`                             | Indexed                                |
| `ios/FORMA/Features/ProfileEditorState.swift`                   | Indexed                                |
| `ios/FORMA/Features/ProgressView.swift`                         | Indexed                                |
| `ios/FORMA/Features/StartWorkoutSheet.swift`                    | Indexed                                |
| `ios/FORMA/Features/TodayView.swift`                            | Indexed                                |
| `ios/FORMA/Features/WatchSummaryCard.swift`                     | Indexed                                |
| `ios/FORMA/Features/WorkoutView.swift`                          | Indexed                                |
| `ios/FORMA/Features/YouView.swift`                              | Indexed                                |
| `ios/FORMA/Info.plist`                                          | Indexed                                |
| `ios/FORMA/Resources/PrivacyInfo.xcprivacy`                     | Indexed                                |
| `ios/FORMAAppTests/AccountLifecycleTests.swift`                 | Indexed                                |
| `ios/FORMAAppTests/AccountSignOutRaceTests.swift`               | Indexed                                |
| `ios/FORMAAppTests/ExerciseMediaTests.swift`                    | Indexed                                |
| `ios/FORMAAppTests/FormaDesignSystemTests.swift`                | Indexed                                |
| `ios/FORMAAppTests/HoldLogStateTests.swift`                     | Indexed                                |
| `ios/FORMAAppTests/LaunchRecoveryTests.swift`                   | Indexed                                |
| `ios/FORMAAppTests/NativeEngineReleaseFixTests.swift`           | Indexed                                |
| `ios/FORMAAppTests/PhoneTrainingLedgerTests.swift`              | Indexed                                |
| `ios/FORMAAppTests/PlanEditorRulesTests.swift`                  | Indexed                                |
| `ios/FORMAAppTests/ProfileEditorStateTests.swift`               | Indexed                                |
| `ios/FORMAAppTests/ProgressYouPresentationTests.swift`          | Indexed                                |
| `ios/FORMAAppTests/RootFailureTests.swift`                      | Indexed                                |
| `ios/FORMAAppTests/StoreProtectionTests.swift`                  | Indexed                                |
| `ios/FORMAAppTests/TodayStartPresentationTests.swift`           | Indexed                                |
| `ios/FORMAAppTests/TrainingNavigationTests.swift`               | Indexed                                |
| `ios/FORMAAppTests/WatchSetLoggingTests.swift`                  | Indexed                                |
| `ios/FORMAAppTests/WatchWorkoutCoordinatorTests.swift`          | Indexed                                |
| `ios/FORMAAppTests/WidgetProjectionPerformanceTests.swift`      | Indexed                                |
| `ios/FORMAAppTests/WidgetProjectionTests.swift`                 | Indexed                                |
| `ios/FORMAAppTests/WidgetRenderingTests.swift`                  | Indexed                                |
| `ios/FORMAAppTests/WorkoutActivityRenderingTests.swift`         | Indexed                                |
| `ios/FORMAAppTests/WorkoutLiveActivityTests.swift`              | Indexed                                |
| `ios/FORMAAppTests/WorkoutLoggingTests.swift`                   | Indexed                                |
| `ios/FORMAAppTests/WorkoutSetEditingTests.swift`                | Indexed                                |
| `ios/FORMAUITests/AccountExperienceTests.swift`                 | Indexed                                |
| `ios/FORMAUITests/ExercisePickerTests.swift`                    | Indexed                                |
| `ios/FORMAUITests/MotionExperienceTests.swift`                  | Indexed                                |
| `ios/FORMAUITests/NativePerformanceTests.swift`                 | Indexed                                |
| `ios/FORMAUITests/OfflineWorkoutTests.swift`                    | Indexed                                |
| `ios/FORMAUITests/ReviewViewport.swift`                         | Indexed                                |
| `ios/FORMAUITests/ScreenshotTourTests.swift`                    | Indexed                                |
| `ios/FORMAUITests/TodayLayoutAndWidgetRoutingTests.swift`       | Indexed                                |
| `ios/FORMAUITests/TrainingNavigationTests.swift`                | Indexed                                |
| `ios/FORMAUITests/WidgetGalleryTests.swift`                     | Indexed                                |
| `ios/FORMAUITests/WorkoutSetEditingUITests.swift`               | Indexed                                |
| `ios/FORMAWatch/FORMAWatch.entitlements`                        | Indexed                                |
| `ios/FORMAWatch/FORMAWatchApp.swift`                            | Indexed                                |
| `ios/FORMAWatch/Info.plist`                                     | Indexed                                |
| `ios/FORMAWatch/PrivacyInfo.xcprivacy`                          | Indexed                                |
| `ios/FORMAWatch/WatchMotion.swift`                              | Indexed                                |
| `ios/FORMAWatch/WatchViews.swift`                               | Indexed                                |
| `ios/FORMAWatch/WorkoutManager.swift`                           | SOL-05, SOL-06, SOL-09                 |
| `ios/FORMAWidgets/FORMAWidgetBundle.swift`                      | Indexed                                |
| `ios/FORMAWidgets/FORMAWidgets.entitlements`                    | Indexed                                |
| `ios/FORMAWidgets/Info.plist`                                   | Indexed                                |
| `ios/FORMAWidgets/PrivacyInfo.xcprivacy`                        | Indexed                                |
| `ios/FORMAWidgets/TrainingWidget.swift`                         | Indexed                                |
| `ios/FORMAWorkoutActivity/Info.plist`                           | Indexed                                |
| `ios/FORMAWorkoutActivity/PrivacyInfo.xcprivacy`                | Indexed                                |
| `ios/FORMAWorkoutActivity/WorkoutActivityBundle.swift`          | Indexed                                |
| `ios/FORMAWorkoutActivity/WorkoutLiveActivity.swift`            | Indexed                                |
| `ios/Package.swift`                                             | SOL-01, SOL-03                         |
| `ios/Shared/WatchWorkout.swift`                                 | Indexed                                |
| `ios/Sources/CSQLite/module.modulemap`                          | Indexed                                |
| `ios/Sources/CSQLite/shim.h`                                    | Indexed                                |
| `ios/Sources/FORMAContractProbe/main.swift`                     | Indexed                                |
| `ios/Sources/FORMACore/AccountCookies.swift`                    | Indexed                                |
| `ios/Sources/FORMACore/AccountSync.swift`                       | Indexed                                |
| `ios/Sources/FORMACore/AccountWire.swift`                       | Indexed                                |
| `ios/Sources/FORMACore/DraftAcknowledgement.swift`              | Indexed                                |
| `ios/Sources/FORMACore/ExerciseLibrary.swift`                   | Indexed                                |
| `ios/Sources/FORMACore/ExerciseSearch.swift`                    | Indexed                                |
| `ios/Sources/FORMACore/GuideText.swift`                         | Indexed                                |
| `ios/Sources/FORMACore/HoldTimer.swift`                         | Indexed                                |
| `ios/Sources/FORMACore/LastCompletedSet.swift`                  | Indexed                                |
| `ios/Sources/FORMACore/MeasurementDraft.swift`                  | Indexed                                |
| `ios/Sources/FORMACore/MeasurementNumberInput.swift`            | Indexed                                |
| `ios/Sources/FORMACore/MeasurementText.swift`                   | Indexed                                |
| `ios/Sources/FORMACore/Models.swift`                            | Indexed                                |
| `ios/Sources/FORMACore/SerializedMutationGate.swift`            | Indexed                                |
| `ios/Sources/FORMACore/SetEditing.swift`                        | SOL-03                                 |
| `ios/Sources/FORMACore/StoreSetAside.swift`                     | SOL-10                                 |
| `ios/Sources/FORMACore/WatchDiscardNotice.swift`                | Indexed                                |
| `ios/Sources/FORMACore/WatchRecordingIdentity.swift`            | Indexed                                |
| `ios/Sources/FORMACore/WatchSetMessage.swift`                   | SOL-05, SOL-09                         |
| `ios/Sources/FORMACore/WatchSetProgress+Session.swift`          | SOL-05, SOL-09                         |
| `ios/Sources/FORMACore/WatchSummary.swift`                      | Indexed                                |
| `ios/Sources/FORMACore/WorkoutEngine.swift`                     | SOL-03, SOL-09                         |
| `ios/Sources/FORMACore/WorkspaceExport.swift`                   | Indexed                                |
| `ios/Sources/FORMACore/WorkspaceStore.swift`                    | SOL-10                                 |
| `ios/Sources/FORMACore/WorkspaceTransport.swift`                | Indexed                                |
| `ios/Sources/FORMASurfaces/BrandPalette.swift`                  | Indexed                                |
| `ios/Sources/FORMASurfaces/SnapshotFileWriter.swift`            | Indexed                                |
| `ios/Sources/FORMASurfaces/SnapshotReader.swift`                | Indexed                                |
| `ios/Sources/FORMASurfaces/TrainingCalendar.swift`              | Indexed                                |
| `ios/Sources/FORMASurfaces/TrainingPresentation.swift`          | Indexed                                |
| `ios/Sources/FORMASurfaces/TrainingSnapshot.swift`              | Indexed                                |
| `ios/Sources/FORMASurfaces/WidgetRoute.swift`                   | Indexed                                |
| `ios/Sources/FORMASurfaces/WorkoutActivityState.swift`          | SOL-03, SOL-08                         |
| `ios/Tests/FORMACoreTests/AccountDeletionWireTests.swift`       | Indexed                                |
| `ios/Tests/FORMACoreTests/AccountSyncTests.swift`               | Indexed                                |
| `ios/Tests/FORMACoreTests/AccountWireTests.swift`               | Indexed                                |
| `ios/Tests/FORMACoreTests/CoachTokenRequestTests.swift`         | Indexed                                |
| `ios/Tests/FORMACoreTests/DraftAcknowledgementTests.swift`      | Indexed                                |
| `ios/Tests/FORMACoreTests/ExerciseLibraryTests.swift`           | Indexed                                |
| `ios/Tests/FORMACoreTests/ExerciseSearchTests.swift`            | Indexed                                |
| `ios/Tests/FORMACoreTests/GoldenParityTests.swift`              | Indexed                                |
| `ios/Tests/FORMACoreTests/GuideTextTests.swift`                 | Indexed                                |
| `ios/Tests/FORMACoreTests/HoldTimerTests.swift`                 | Indexed                                |
| `ios/Tests/FORMACoreTests/LastCompletedSetTests.swift`          | Indexed                                |
| `ios/Tests/FORMACoreTests/LightSyncTests.swift`                 | Indexed                                |
| `ios/Tests/FORMACoreTests/MeasurementDraftTests.swift`          | Indexed                                |
| `ios/Tests/FORMACoreTests/MeasurementInputHardeningTests.swift` | Indexed                                |
| `ios/Tests/FORMACoreTests/MeasurementNumberInputTests.swift`    | Indexed                                |
| `ios/Tests/FORMACoreTests/MeasurementTextTests.swift`           | Indexed                                |
| `ios/Tests/FORMACoreTests/RestParityTests.swift`                | Indexed                                |
| `ios/Tests/FORMACoreTests/SerializedMutationGateTests.swift`    | Indexed                                |
| `ios/Tests/FORMACoreTests/SetEditingTests.swift`                | Indexed                                |
| `ios/Tests/FORMACoreTests/SpokenMeasurementTests.swift`         | Indexed                                |
| `ios/Tests/FORMACoreTests/ValidationBoundaryTests.swift`        | Indexed                                |
| `ios/Tests/FORMACoreTests/WatchDiscardNoticeTests.swift`        | Indexed                                |
| `ios/Tests/FORMACoreTests/WatchRecordingAndSetAsideTests.swift` | Indexed                                |
| `ios/Tests/FORMACoreTests/WatchSetMessageTests.swift`           | Indexed                                |
| `ios/Tests/FORMACoreTests/WatchSummaryTests.swift`              | Indexed                                |
| `ios/Tests/FORMACoreTests/WorkoutEngineTests.swift`             | Indexed                                |
| `ios/Tests/FORMACoreTests/WorkspaceExportTests.swift`           | Indexed                                |
| `ios/Tests/FORMACoreTests/WorkspaceStoreTests.swift`            | Indexed                                |
| `ios/Tests/FORMASurfacesTests/ExtendedRestActivityTests.swift`  | Indexed                                |
| `ios/Tests/FORMASurfacesTests/SnapshotReaderTests.swift`        | Indexed                                |
| `ios/Tests/FORMASurfacesTests/TrainingPresentationTests.swift`  | Indexed                                |
| `ios/Tests/FORMASurfacesTests/TrainingSnapshotTests.swift`      | Indexed                                |
| `ios/Tests/FORMASurfacesTests/WorkoutActivityStateTests.swift`  | Indexed                                |
| `ios/WidgetPresentation/TrainingWidgetView.swift`               | Indexed                                |
| `ios/WidgetPresentation/WorkoutActivityAttributes.swift`        | Indexed                                |
| `ios/WidgetPresentation/WorkoutActivityIntents.swift`           | SOL-08                                 |
| `ios/WidgetPresentation/WorkoutActivityViews.swift`             | SOL-03, SOL-08                         |
| `ios/design/build-icon.py`                                      | Indexed                                |
| `ios/project.yml`                                               | SOL-01, SOL-02, SOL-03                 |

## ops

| Path                               | Source review evidence |
| ---------------------------------- | ---------------------- |
| `ops/Dockerfile`                   | Indexed                |
| `ops/account-operations.py`        | Indexed                |
| `ops/backup-postgres.sh`           | Indexed                |
| `ops/bootstrap-db-roles.sh`        | Indexed                |
| `ops/bootstrap-db-roles.sql`       | Indexed                |
| `ops/compose.production-host.yaml` | Indexed                |
| `ops/compose.small-host.yaml`      | Indexed                |
| `ops/compose.yaml`                 | Indexed                |
| `ops/dashboard-client.js`          | Indexed                |
| `ops/dashboard-page.mjs`           | Indexed                |
| `ops/dashboard.mjs`                | Indexed                |
| `ops/dashboard.test.mjs`           | Indexed                |
| `ops/edge-monitor.mjs`             | Indexed                |
| `ops/edge-monitor.test.mjs`        | Indexed                |
| `ops/grant-runtime-access.sh`      | Indexed                |
| `ops/grant-runtime-access.sql`     | Indexed                |
| `ops/restore-postgres.sh`          | Indexed                |
| `ops/test_operations.py`           | Indexed                |
| `ops/wrangler.dashboard.jsonc`     | Indexed                |
| `ops/wrangler.monitor.jsonc`       | Indexed                |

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

| Path                                             | Source review evidence |
| ------------------------------------------------ | ---------------------- |
| `server/app.ts`                                  | SOL-02, SOL-06         |
| `server/auth.ts`                                 | SOL-02, SOL-06         |
| `server/coachRoutes.ts`                          | SOL-06                 |
| `server/coachTokens.ts`                          | Indexed                |
| `server/config.ts`                               | Indexed                |
| `server/email-template.ts`                       | Indexed                |
| `server/email.ts`                                | Indexed                |
| `server/index.ts`                                | Indexed                |
| `server/migrate.ts`                              | Indexed                |
| `server/migrations/0001-auth.sql`                | SOL-02, SOL-06         |
| `server/migrations/0002-workspace.sql`           | Indexed                |
| `server/migrations/0003-security-throttle.sql`   | Indexed                |
| `server/migrations/0004-routine-programming.sql` | Indexed                |
| `server/migrations/0005-coach-tokens.sql`        | Indexed                |
| `server/migrations/0006-coach-token-scope.sql`   | Indexed                |
| `server/schema.ts`                               | Indexed                |
| `server/securityEvents.ts`                       | Indexed                |
| `server/tests/auth-hardening.test.ts`            | Indexed                |
| `server/tests/auth.test.ts`                      | Indexed                |
| `server/tests/backend-hardening.test.ts`         | Indexed                |
| `server/tests/coach-hardening.test.ts`           | Indexed                |
| `server/tests/coach-health-boundary.test.ts`     | Indexed                |
| `server/tests/coach-summary.test.ts`             | Indexed                |
| `server/tests/coach.test.ts`                     | Indexed                |
| `server/tests/deletion-email.test.ts`            | Indexed                |
| `server/tests/email-template.test.ts`            | Indexed                |
| `server/tests/email.test.ts`                     | Indexed                |
| `server/tests/native-client.test.ts`             | Indexed                |
| `server/tests/native-deletion.test.ts`           | Indexed                |
| `server/tests/programming-migration.test.ts`     | Indexed                |
| `server/tests/programming.test.ts`               | Indexed                |
| `server/tests/redteam.test.ts`                   | Indexed                |
| `server/tests/runtime-role.test.ts`              | Indexed                |
| `server/tests/security-events.test.ts`           | Indexed                |
| `server/tests/security.test.ts`                  | Indexed                |
| `server/tests/server-housekeeping.test.ts`       | Indexed                |
| `server/tests/server-lifecycle.test.ts`          | Indexed                |
| `server/tests/session-step-up.test.ts`           | Indexed                |
| `server/tests/workspace-light-sync.test.ts`      | Indexed                |
| `server/tests/workspace.test.ts`                 | Indexed                |
| `server/throttle.ts`                             | Indexed                |
| `server/workspace.ts`                            | Indexed                |
| `server/workspaceRoutes.ts`                      | SOL-06                 |

## src

| Path                                      | Source review evidence |
| ----------------------------------------- | ---------------------- |
| `src/App.jsx`                             | Indexed                |
| `src/account.css`                         | Indexed                |
| `src/account/AccountProvider.jsx`         | Indexed                |
| `src/account/client.js`                   | Indexed                |
| `src/account/cloudRepository.js`          | Indexed                |
| `src/account/deletionLink.js`             | Indexed                |
| `src/account/signOutGuard.js`             | Indexed                |
| `src/brand-motion.css`                    | Indexed                |
| `src/catalog/curation.js`                 | Indexed                |
| `src/catalog/search.js`                   | Indexed                |
| `src/components/Account.jsx`              | Indexed                |
| `src/components/ActionsMenu.jsx`          | Indexed                |
| `src/components/BrandMark.jsx`            | Indexed                |
| `src/components/ErrorBoundary.jsx`        | Indexed                |
| `src/components/ExerciseAnimation.jsx`    | Indexed                |
| `src/components/ExerciseDemo.jsx`         | Indexed                |
| `src/components/ExerciseGuide.jsx`        | Indexed                |
| `src/components/ExerciseMedia.jsx`        | Indexed                |
| `src/components/ExercisePicker.jsx`       | Indexed                |
| `src/components/GuideInstructions.jsx`    | Indexed                |
| `src/components/HistoryEditor.jsx`        | Indexed                |
| `src/components/HoldTimer.jsx`            | Indexed                |
| `src/components/Insights.jsx`             | Indexed                |
| `src/components/Legal.jsx`                | Indexed                |
| `src/components/Library.jsx`              | Indexed                |
| `src/components/Loading.jsx`              | Indexed                |
| `src/components/Navigation.jsx`           | Indexed                |
| `src/components/Notification.jsx`         | Indexed                |
| `src/components/Overview.jsx`             | Indexed                |
| `src/components/Preferences.jsx`          | Indexed                |
| `src/components/PublicPages.jsx`          | Indexed                |
| `src/components/Recovery.jsx`             | Indexed                |
| `src/components/RoutineCardOrder.jsx`     | Indexed                |
| `src/components/RoutinePrescription.jsx`  | Indexed                |
| `src/components/RoutinePrescriptions.jsx` | Indexed                |
| `src/components/RoutinePreview.jsx`       | Indexed                |
| `src/components/Routines.jsx`             | Indexed                |
| `src/components/SavedField.jsx`           | Indexed                |
| `src/components/UI.jsx`                   | Indexed                |
| `src/components/WatchSummary.jsx`         | Indexed                |
| `src/components/Workout.jsx`              | Indexed                |
| `src/data.js`                             | Indexed                |
| `src/exerciseLoad.js`                     | Indexed                |
| `src/exerciseMetrics.js`                  | Indexed                |
| `src/fieldNames.js`                       | Indexed                |
| `src/hooks/useNavigation.js`              | Indexed                |
| `src/hooks/useWorkoutStore.js`            | Indexed                |
| `src/legal/content.js`                    | Indexed                |
| `src/main.jsx`                            | Indexed                |
| `src/persistence.js`                      | Indexed                |
| `src/progressSummary.js`                  | Indexed                |
| `src/public-pages.css`                    | Indexed                |
| `src/publicPages.js`                      | Indexed                |
| `src/routineProgramming.js`               | Indexed                |
| `src/storage.js`                          | Indexed                |
| `src/styles.css`                          | Indexed                |
| `src/supportContact.js`                   | Indexed                |
| `src/timedHolds.js`                       | Indexed                |
| `src/watch-summary.css`                   | Indexed                |
| `src/watchSummary.js`                     | Indexed                |
| `src/workout-history.css`                 | Indexed                |
| `src/workoutSession.js`                   | Indexed                |
| `src/workoutTemplates.js`                 | Indexed                |

## tests

| Path                                       | Source review evidence |
| ------------------------------------------ | ---------------------- |
| `tests/accessibility.spec.js`              | Indexed                |
| `tests/accounts-audit-regressions.spec.js` | Indexed                |
| `tests/accounts-auth-controls.spec.js`     | Indexed                |
| `tests/accounts-auth-focus.spec.js`        | Indexed                |
| `tests/accounts-coach.spec.js`             | Indexed                |
| `tests/accounts-conflicts.spec.js`         | Indexed                |
| `tests/accounts-design.spec.js`            | Indexed                |
| `tests/accounts-editor-audit.spec.js`      | Indexed                |
| `tests/accounts-frontend-audit.helpers.js` | Indexed                |
| `tests/accounts-frontend-audit.spec.js`    | Indexed                |
| `tests/accounts-lifecycle.spec.js`         | Indexed                |
| `tests/accounts-loading.spec.js`           | Indexed                |
| `tests/accounts-public-pages.spec.js`      | Indexed                |
| `tests/accounts-security.spec.js`          | Indexed                |
| `tests/accounts-sign-out.spec.js`          | Indexed                |
| `tests/accounts-ui.spec.js`                | Indexed                |
| `tests/accounts-workouts.spec.js`          | Indexed                |
| `tests/catalog-alias-editor.spec.js`       | Indexed                |
| `tests/catalog-quality.spec.js`            | Indexed                |
| `tests/catalog.spec.js`                    | Indexed                |
| `tests/exercise-media.spec.js`             | Indexed                |
| `tests/helpers.js`                         | Indexed                |
| `tests/hold-metric-migration.spec.js`      | Indexed                |
| `tests/hold-owner-lifecycle.spec.js`       | Indexed                |
| `tests/keyboard-focus.spec.js`             | Indexed                |
| `tests/legal.spec.js`                      | Indexed                |
| `tests/navigation-release.spec.js`         | Indexed                |
| `tests/no-load-hold-timer.spec.js`         | Indexed                |
| `tests/per-side-targets.spec.js`           | Indexed                |
| `tests/persistence-release.spec.js`        | Indexed                |
| `tests/persistence.spec.js`                | Indexed                |
| `tests/production.spec.js`                 | Indexed                |
| `tests/regressions.spec.js`                | Indexed                |
| `tests/responsive-numeric.spec.js`         | Indexed                |
| `tests/responsive.spec.js`                 | Indexed                |
| `tests/routine-archive.spec.js`            | Indexed                |
| `tests/routine-card-drag.helpers.js`       | Indexed                |
| `tests/routine-card-drag.spec.js`          | Indexed                |
| `tests/routine-drag-touch.spec.js`         | Indexed                |
| `tests/routine-drag.helpers.js`            | Indexed                |
| `tests/routine-drag.spec.js`               | Indexed                |
| `tests/routine-library.spec.js`            | Indexed                |
| `tests/routine-preview.spec.js`            | Indexed                |
| `tests/routine-programming.spec.js`        | Indexed                |
| `tests/security-release.spec.js`           | Indexed                |
| `tests/timed-hold-switch.spec.js`          | Indexed                |
| `tests/ui-audit-edge-cases.spec.js`        | Indexed                |
| `tests/ui-controls.spec.js`                | Indexed                |
| `tests/ui-coverage-gaps.spec.js`           | Indexed                |
| `tests/wake-lock-lifecycle.spec.js`        | Indexed                |
| `tests/watch-summary.spec.js`              | Indexed                |
| `tests/web-audit-2026-11.spec.js`          | Indexed                |
| `tests/workflows.spec.js`                  | Indexed                |
| `tests/workout-editing.spec.js`            | Indexed                |
| `tests/workout-release.spec.js`            | Indexed                |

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

| Path                              | Source review evidence |
| --------------------------------- | ---------------------- |
| `worker/index.ts`                 | Indexed                |
| `worker/tests/coach.test.ts`      | Indexed                |
| `worker/tests/gateway.test.ts`    | Indexed                |
| `worker/tests/hardening.test.ts`  | Indexed                |
| `worker/tests/light-sync.test.ts` | Indexed                |
| `worker/tests/native.test.ts`     | Indexed                |
| `worker/tests/redteam.test.ts`    | Indexed                |

## wrangler.jsonc

| Path             | Source review evidence |
| ---------------- | ---------------------- |
| `wrangler.jsonc` | Indexed                |
