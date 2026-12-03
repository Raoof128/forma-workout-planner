# Build 3 health data flow

| Stage                       | Observed design                                                                                                                                                                                                                                                                   |
| --------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Watch collection and Health | HealthKit workout session and builder collect authorized values. FORMA receives HR and active energy during the session and saves a workout only on authorized finish.                                                                                                            |
| Phone mirroring             | Workout session sends live metrics. Finished history stores summary duration, average/max HR and active energy. Recording IDs and action state support pairing and recovery.                                                                                                      |
| SQLite                      | The workspace, sidecars, recovery and preferences are excluded from backup and use first-unlock protection. The widget snapshot uses Complete protection. Apple Health remains in its separate system store.                                                                      |
| Account and web             | Member HTTPS sync sends the validated version-two workspace. PostgreSQL stores it by server-authenticated owner. The web history and member export can show summaries.                                                                                                            |
| Coach                       | Full view strips the Watch summary, summary view uses an allowlist, and transactions protect existing summaries on edits. A confirmed deletion of the entire workout removes its associated summary. Local test evidence and the dated deployment receipt cover these separately. |
| Backups and deletion        | Encrypted signed PostgreSQL backups may hold summaries through the documented retention window. Account deletion cascades workspace and token rows. Apple Health and already exported copies are independently controlled.                                                        |

A matching discard must remove any provisional summary and keep the Watch
from saving that recording during recovery. See
[findings](FINDINGS_REGISTER.md) and [device gates](DEVICE_TEST_RESULTS.md).
[Canonical privacy inventory](../../../ios/docs/privacy-inventory.md)
