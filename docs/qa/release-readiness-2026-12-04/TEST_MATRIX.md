# Build 3 test matrix

The baseline is `c7c871b` with Node 24.21.0, PostgreSQL 18.7, Xcode 27.2 and
XcodeGen 2.49.0. DB suites use a dedicated loopback-only cluster with synthetic
members and the harness's in-memory email sink. Counts below are executions.

| Suite or checks                                                                  | Baseline result                                                                                                                 |
| -------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| npm ci, lint, format, typecheck, docs, web build, server build, git diff --check | PASS                                                                                                                            |
| Unit                                                                             | 188 pass, 1 fail, 0 skipped. The version assertion still expected build 2.                                                      |
| Server with disposable PostgreSQL                                                | 121 pass, 0 fail, 0 skipped                                                                                                     |
| Worker                                                                           | 47 pass, 0 fail, 0 skipped                                                                                                      |
| Operations                                                                       | 14 Python and 9 Node tests passed                                                                                               |
| Swift package                                                                    | 329 pass (284 core and 45 surfaces), 0 fail, 0 skipped                                                                          |
| Resource and media consistency                                                   | PASS                                                                                                                            |
| Native contract round trip                                                       | 1,711 Swift-generated workouts accepted by strict web validation                                                                |
| Browser guest dev and production, accounts dev and production                    | Guest dev baseline completed 561: 547 passed, 14 failed, 0 skipped. Production and account runs follow the physical Xcode lane. |
| iPhone and Watch                                                                 | [Device results](DEVICE_TEST_RESULTS.md)                                                                                        |
| Security and supply chain                                                        | [Security audit](SECURITY_AUDIT.md)                                                                                             |

The privacy and build-3 assertion changes passed the 24-case focused unit
check with zero failures and skips. The [checkpoint](SESSION_CHECKPOINT.md)
identifies later verification and candidate source.

The integrated SwiftPM run at `5aebf02` completed 355 tests (309 core and 46
surfaces), with zero failures and skips. The follow-up `c86abbf` changes Watch
receipt handling in the hosted app. The Swift package sources are identical. Its hosted test
requires the Xcode test lane.
