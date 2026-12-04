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

On 4 December 2026 the owner approved Apple’s App Privacy attestation.
The App Store Connect record showed publication and seven data types.
The added Other Data Types declaration matches the signed archive’s
retained session IP addresses and user agents. It uses App Functionality,
links the data to the user and sets tracking to No. Prior-member consent
evidence remains open. [HealthKit compliance](HEALTHKIT_COMPLIANCE.md)
[Apple App Privacy details](https://developer.apple.com/app-store/app-privacy-details/) ·
[Apple’s publication workflow](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)
