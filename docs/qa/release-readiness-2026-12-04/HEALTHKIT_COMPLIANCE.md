# HealthKit compliance on build 3

SOL-06 traced permission and storage at the baseline. Both targets request
workout, heart-rate and active-energy writes and heart-rate and energy reads.
The phone consent path begins on the paired Watch route and the Watch prompts
at Start. The phone launches the mirroring handler without requesting access.
Guest phone-only training does not need authorization.

The system authorization prompt, persistence consent and member sync are
distinct controls. Account registration requires an express-consent checkbox,
but the registration request carries no consent version or timestamp. Confirm
when existing members gave permission for syncing Watch summaries and how
they can withdraw it before treating the consent gate as verified.

Policy 1.4 introduced signed-in summary sync. Policy 1.5 retains that
first-party purpose and excludes coach-token use. Build 3 checks the
receipt more strictly and keeps the same information and destination. The
release history establishes when the policy and purpose text changed.
Evidence still requires what prior members actually saw and accepted.
For older permissions and member accounts, obtain that evidence or record
affirmative consent for the specific summary, destination and purpose before
enabling the candidate for those members. A production rollout is held.

In build 3 a matching, confirmed Watch save can add the aggregate. A
mirrored end may also occur when HealthKit fails and does not supply saved
summary data. The phone finishes the workout with durable sets and applies
the confirmed receipt in the owning SQLite store. Previous unlinked
summaries and copies already exported are outside automatic cleanup.

Confirm D1 to D3 and grant, denial, revocation, restart and disconnect journeys
in a paired QA context. Independently verify read grants and write grants.
The display flag follows the write permission while the builder handles
statistics separately. A disabled display alone proves neither data access nor
storage behavior. A synthetic fixture can test the client flow without writing
fabricated measurements to Apple Health.

[Health data flow](HEALTH_DATA_FLOW.md) · [HealthKit](https://developer.apple.com/documentation/healthkit/) ·
[Health and fitness](https://developer.apple.com/health-fitness/) ·
[WatchKit](https://developer.apple.com/documentation/watchkit/) ·
[App Review 5.1.3](https://developer.apple.com/app-store/review/guidelines/#health-and-health-research)
