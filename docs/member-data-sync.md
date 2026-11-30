# Member workspace API and conflict handling

The API stores one version 2 FORMA workspace per authenticated Better Auth user
in PostgreSQL. Every workspace query is scoped by the user ID obtained from the
server-validated session. The request body cannot choose an owner. The browser
uses the same-origin `/api/workspace` endpoints; it never connects to PostgreSQL.

`GET /api/workspace` returns `{ data, revision, updatedAt }`. A new account gets
starter routines, an empty workout history, no active workout, and a profile
name derived from the account. The server assigns the authoritative integer
revision and monotonic UTC timestamp.

`GET /api/workspace?view=revision` returns only `{ revision, updatedAt }` for the
same member (creating the starter workspace first, exactly as the full read
would). A client that already holds that revision has nothing to download. Any
other `view` value is refused with HTTP 400 `invalid_request`.

`PUT /api/workspace` accepts exactly this top-level shape:

```json
{
  "data": { "version": 2 },
  "expectedRevision": 4,
  "operationId": "client-generated-unique-id"
}
```

The abbreviated `data` shown above represents the validated version 2 FORMA
backup shape. Version 1 input is migrated before storage. PUT shares the
browser backup validator, including duplicate-ID and active/history consistency
checks, but also rejects unknown fields at every level. It accepts at most
20 MiB of workspace data, 200 routines, 10,000 completed workouts and 150,000
sets across active and completed workouts. A successful response is the committed
`{ data, revision, updatedAt }` acknowledgement. Clients must use that
acknowledgement's `revision` as the `expectedRevision` of their next write.

`PUT /api/workspace?ack=minimal` is the same write (same validation, row lock,
revision check and operation ledger) acknowledged with `{ revision, updatedAt }`
only, for a client that keeps the data it just sent. A replayed operation gets
its original revision and timestamp in the same minimal form. Conflicts are not
minimal: a 409 always carries the account's latest copy. Any other `ack` value
is refused with HTTP 400 `invalid_request` before anything is written.

Both flags are additive. A request without them gets exactly the full answer,
so older web and iPhone builds are unaffected, and the Worker gateway forwards
the query string unchanged (no new path, method or header). A client meeting an
API that predates them receives the full answer, which the iPhone app accepts.

Writes use optimistic concurrency on the whole document. If `expectedRevision`
is stale, the server returns HTTP 409 with `error: "stale_revision"` and the
latest `data`, `revision`, and `updatedAt`. No client merges: changes made on
two devices since the last sync, even to different records, become one conflict
and the member chooses a whole copy. The website offers "Reload cloud data"
(after exporting the change it tried to save). The iPhone app offers "Reload
cloud data" (after exporting its unsent copy) or "Keep my version" (after
optionally exporting the account's copy), which re-sends this iPhone's copy
against the revision shown, under a new operation ID. Nothing is overwritten
until the member chooses. Reusing an operation ID with a
different normalized payload returns HTTP 409 with
`error: "operation_id_reused"`. Retrying the same operation ID and payload
returns the original acknowledgement, including its original revision and
timestamp. This makes retries safe after a request times out after commit.

For bounded storage, the idempotency ledger retains the latest 1,000 successful
operations per member and removes entries older than 30 days during writes.
The ledger stores only the request hash and acknowledgement revision/time;
the exact acknowledgement data is reconstructed from the retried payload. If
an acknowledgement has aged out, its old expected revision cannot be applied
again: the client receives a stale-revision conflict and reloads the current
workspace.

`GET /api/workspace/export` returns the authenticated member's stored workspace,
exactly as saved and deliberately not re-validated (a backup must stay
downloadable if a later release tightens a bound), as a JSON attachment. Import uses the same PUT path after explicit
confirmation in the interface. Browser backup parsing strips unknown fields
before submitting the validated data; direct API requests with unknown fields
are rejected. In both cases the authenticated account remains the only
database owner. Account deletion deletes the Better Auth user; foreign-key cascades remove its workspace and
idempotency records.

## How the iPhone app sends and receives

The app saves every change to its own SQLite copy first, marking it unsent in
the same transaction, then sends the whole workspace with an operation ID and
the last acknowledged revision. Unsent work survives a crash or a quit and is
sent on the next launch, return to the app, network change or timed retry.

- Outside a workout each change is sent at once. During a workout, sends are
  coalesced: one upload once logging pauses for 20 seconds, and at least every
  90 seconds while sets keep coming. Finishing or discarding the workout, and
  the app going to the background, send at once.
- Saves use `?ack=minimal`, so a logged set no longer downloads the workspace it
  just uploaded.
- Returning to the app asks `?view=revision` first and downloads the workspace
  only when the account's revision is newer than the one the app holds.
- A damaged member copy on the iPhone is set aside (kept, not deleted) and the
  account is downloaded again. Unsent changes in the damaged copy cannot be
  sent, and the app says so.
