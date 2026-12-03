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
