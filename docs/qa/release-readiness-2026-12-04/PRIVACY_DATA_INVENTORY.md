# Build 3 privacy data inventory

The [native privacy inventory](../../../ios/docs/privacy-inventory.md) is the
canonical detailed source. The privacy manifest and submission draft cover
name, email, user ID, fitness, HealthKit summaries, other user content and
other data types for retained session IP and user agent. The records are
linked for app functionality with tracking set to No.

Session identifiers and secrets stay in their server-side store or native
Keychain as appropriate. Guest records remain local unless the member adopts
them into an account. Protected snapshots carry minimum widget state, and the
Live Activity carries its workout state without health measurements. See the
[health flow](HEALTH_DATA_FLOW.md).

The separate coach purpose, encrypted backup retention, first-unlock
workspace access, user-controlled destination of exports and deletion
survivors are part of the disclosure. Reconcile the owner-controlled live
App Privacy record against the final archive.
[Apple App Privacy details](https://developer.apple.com/app-store/app-privacy-details/)
