# Build 3 performance

Two XCTest performance cases completed at `81bce3c` on the iPhone SE
(3rd generation) simulator, iOS 27.2, using the isolated Debug fixture.
Each metric has five samples. The private receipt is
`simulator/compact-ui-light-81bce3c.log`.

| Metric                                        | Measured average | Qualifier                                                                                               |
| --------------------------------------------- | ---------------: | ------------------------------------------------------------------------------------------------------- |
| Launch until responsive                       |         13.672 s | 4.712–31.567 s range, 74.325% relative standard deviation. The host was under disk and memory pressure. |
| Switch through four tabs                      |          5.141 s | Includes XCTest event delivery and synchronisation.                                                     |
| App CPU time during the four tabs             |          1.497 s | Five passes with the synthetic workspace.                                                               |
| App peak physical memory during the four tabs |        69,467 kB | 0.110% relative standard deviation.                                                                     |

These samples supply a constrained simulator baseline. The broad launch
spread leaves production startup and stability unverified. The historical
[iPhone performance report](../../../ios/docs/audits/native-frontend-2026-11/PERFORMANCE.md)
describes a separate earlier device run.

The exact `a4f1daf` development IPA is 27,177,906 bytes. The unpacked archive
application occupies 37,508 KiB on the Mac, including its embedded targets.
Physical installed size and the App Store's thinned download size still
require separate measurements.

Use the same physical phone, Release build and synthetic workload for cold/warm
launch and scrolling comparisons. Collect launch durations, peak and sustained
memory, CPU and energy, Watch workout energy, and sustained timer integrity.
Record package and installed sizes independently of those measurements.

## Physical iPhone Air Debug samples

Both `NativePerformanceTests` passed on the iPhone Air (iOS 27.2.1) at
`5732eee`. Xcode reported five samples per metric in the full UI result.

| Metric | Measured average | Scope |
| ------ | ---------------: | ----- |
| Launch until first responsive frame | 0.523 s | 0.453–0.579 s, five XCTest launches. |
| Four tab switches | 5.756 s | Includes XCTest event delivery and synchronisation. |
| App CPU time across the four tabs | 1.767 s | Isolated guest fixture. |
| Peak physical memory across the four tabs | 87,116 kB | Mean of the five peak samples. |

This run adds a physical Debug baseline. Release startup, extended-session
stability, Instruments profiles and Watch energy still need measurements.
[Rerun evidence](DEVICE_TEST_RESULTS.md#iphone-air-automated-rerun)
