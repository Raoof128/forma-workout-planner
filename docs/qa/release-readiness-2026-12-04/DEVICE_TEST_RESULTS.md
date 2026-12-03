# Build 3 physical device tests

| Device                                                       | OS             | Initial evidence                                                                                                                |
| ------------------------------------------------------------ | -------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| iPhone Air                                                   | iOS 27.2.1     | Core Device reported paired, local-network transport, and Developer Mode enabled. Installed FORMA 1.0.0 (3), source unverified. |
| Apple Watch Ultra 3                                          | watchOS 27.2.1 | Core Device reported paired, local-network transport, and Developer Mode enabled. Installed FORMA 1.0.0 (3), source unverified. |
| Compact and large iPhone, iOS 17.0 and latest iOS simulators | Pending        | No simulator runtime discovered during initial inventory.                                                                       |
| Watch simulator                                              | Pending        | No watchOS simulator runtime discovered during initial inventory.                                                               |

Use synthetic guest and member fixtures. Maintain the existing training
workspace during development installs. Capture exact candidate, test result,
evidence file and whether the harness or the owner executed the step. The
[prior manual matrix](../release-readiness-2026-11-30/DEVICE_TEST_RESULTS.md)
contains the journeys to rerun. Production member data stays outside testing.

## Build 3 additions to the manual matrix

| Journey                                 | Expected behaviour                                                                                                                                                                          |
| --------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| First unlock                            | After a reboot the phone refuses locked set changes until first unlock. After first unlock a supported locked action writes durably.                                                        |
| Active workout, Watch and Live Activity | Show the first unfinished set. A duplicate receipt or stale button leaves a later set or rest intact. Workout and owner transitions remove obsolete activities.                             |
| Discard on both devices                 | For an interrupted request, verify the exact recording after relaunch and count only the intended Apple Health writes. No test writes fabricated measurements.                              |
| Picker on iOS 17.0 and current iOS      | With the keyboard active at ordinary and accessibility sizes, select from two searches. Add follows the selection order. Keep retains the choices and Discard leaves the routine unchanged. |
| Account reconciliation                  | Register, log in, enrol MFA, sync an offline workout around a web edit, revoke the session and finish deletion with a disposable account.                                                   |

The older Face ID expectation for each Lock Screen workout button no longer
applies to the owner-approved first-unlock design. Test unlocked, locked
after first unlock, and locked immediately after restart separately.
