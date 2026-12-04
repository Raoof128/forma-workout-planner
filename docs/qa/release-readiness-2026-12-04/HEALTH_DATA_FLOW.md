# Build 3 health data flow

| Stage                       | Observed design                                                                                                                                                                                                                                                                                                                                                        |
| --------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Watch collection and Health | HealthKit workout session and builder collect authorized values. FORMA receives HR and active energy during the session and saves a workout only on authorized finish.                                                                                                                                                                                                 |
| Phone mirroring             | The mirrored workout sends live values to the iPhone's memory. The Watch's confirmed save can supply duration, average and maximum heart rate, and active energy after a positive match to the finished workout. An ambiguous mirrored end cannot supply saved history.                                                                                                |
| SQLite                      | Finish saves sets immediately. The owning store keeps a recording-to-workout binding while a summary is pending. Named discards commit with the local removal. Those identity records and the discard request time stay outside workspace sync and export. The workspace, sidecars, recovery and preferences use first-unlock protection and are excluded from backup. |
| Watch discard recovery      | The Watch writes an atomic local intent before stopping. It holds the Watch recording ID when available, Watch start time and phone-origin flag. The intent uses first-unlock protection in the backup-excluded support directory. It carries no measurements.                                                                                                         |
| Account and web             | Member HTTPS sync sends the validated version-two workspace. PostgreSQL stores it by server-authenticated owner. The web history and member export can show summaries.                                                                                                                                                                                                 |
| Coach                       | Full view strips the Watch summary, summary view uses an allowlist, and transactions protect existing summaries on edits. A confirmed deletion of the entire workout removes its associated summary. Local test evidence and the dated deployment receipt cover these separately.                                                                                      |
| Backups and deletion        | Encrypted signed PostgreSQL backups may hold summaries through the documented retention window. Account deletion cascades workspace and token rows. Apple Health and already exported copies are independently controlled.                                                                                                                                             |

Before SQLite removal, a device-local recording key prevents an iPhone Save
after owner switch or relaunch. This first-unlock, backup-excluded file has
no workout or owner identifiers, measurements, or replay authority. The
owning SQLite store controls replay and a matching confirmed Watch result
can clear the key. Interruption before SQLite commit can leave the restriction
and an intact workout. A verified rollback clears the key newly added for
the failed attempt.

New discards keep provisional values out of history. Earlier unlinked
summaries remain as stored. A pending matching receipt gets background time
to open training. A notice that never reaches the owning store can still
leave a workout without its Watch summary. The Watch training record and
the FORMA workout have separate deletion controls.

See [findings](FINDINGS_REGISTER.md) and [device gates](DEVICE_TEST_RESULTS.md).
[Canonical privacy inventory](../../../ios/docs/privacy-inventory.md)
