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
