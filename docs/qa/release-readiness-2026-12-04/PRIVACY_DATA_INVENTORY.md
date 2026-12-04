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
survivors are part of the disclosure.

On 4 December 2026 the owner’s live App Privacy record showed six data
types, each linked to the user and used for app functionality. The signed
archive also declares Other Data Types for retained session IP addresses
and user agents. The Apple setup form has the seventh type selected, with
App Functionality, linkage to the user and tracking set to No. Apple’s
final Publish action requires an accuracy and compliance attestation.
Publication and prior-member consent evidence remain open.
[Apple App Privacy details](https://developer.apple.com/app-store/app-privacy-details/) ·
[Apple’s publication workflow](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)
