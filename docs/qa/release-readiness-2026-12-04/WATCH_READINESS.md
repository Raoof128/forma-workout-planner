# Apple Watch readiness

Target watchOS 10; discovered Apple Watch Ultra 3 on watchOS 27.2.1.
Initial build 3 installation was present before this run. Its source SHA was
unverified. The earlier build 2 paired Start, Finish and Discard result is
historical.

Build 3 changes the locked-phone path, set logging, rest actions, and
recording-specific termination/recovery. The [findings register](FINDINGS_REGISTER.md)
and [device results](DEVICE_TEST_RESULTS.md) carry the exact recovery, reachability
and permission evidence. The user confirmation required by Apple Health remains
on the device.

The exact build 3 source installed and presented the strength workout
start screen on an unpaired Apple Watch Ultra 3 simulator running watchOS
27.2. The cold launch and termination/relaunch captures are private QA
evidence. Paired-device mirroring, real HealthKit permissions and Watch
energy use remain open. [Device and simulator evidence](DEVICE_TEST_RESULTS.md)
