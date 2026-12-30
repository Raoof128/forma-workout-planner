# Architecture

[Back to README](../README.md)

FORMA has two workspace modes. Guest mode stores a validated version 2
workspace in the browser. Account mode authenticates with Better Auth and uses
PostgreSQL as the authoritative store. Cloudflare Workers serve static assets
and route same-origin API requests to a private Node.js API. The repository
contains the configured public domains and dated deployment receipts; those
records do not establish the current health of the running services.

```mermaid
flowchart LR
  Browser[React application]
  Browser --> Guest[Guest repository]
  Guest --> Local[(localStorage)]
  Browser --> SameOrigin[Same-origin /api]
  Native[iPhone app] --> SameOrigin
  SameOrigin --> Worker[Cloudflare Worker gateway]
  Worker -->|Access token and Worker secret| Tunnel[Protected Tunnel hostname]
  Tunnel --> API[Fastify API]
  API --> Auth[Better Auth session check]
  API -->|authenticated owner ID, revisioned query| DB[(PostgreSQL)]
  DB --> Workspace[One validated JSONB workspace per member]
```

The Access service token and Worker shared secret authenticate the Worker to
the origin. They do not identify a member. The API resolves each member from a
Better Auth session cookie, then scopes database access to that user. The
browser never connects directly to PostgreSQL and never chooses the workspace
owner.

## Workout and sample boundaries

Vite builds two HTML entries. The regular app at `/` keeps its existing
hash routes and account handling. The optional tour at `/tour/` has its
own entry in `src/tour/` and a small, checked sample in memory. The sample
never needs the exercise catalogue, workspace store or session provider.
An app link opens the tour separately so visiting it preserves a draft.

`src/sessionCut.js` computes the proposed workout locally. Starting it
checks the source routine and rest setting again, then creates an active
workout through the existing mutation handler. A Session Print is derived
from ordered set counts. The canvas draws a preview before saving the PNG
and never receives a profile, movement name, load, note or Watch reading.
The version 2 workspace schema is unchanged.

The browser configures Zod's interpreter before constructing workspace
schemas. Both the gateway and local preview disallow dynamic scripts.
The Node API uses the same schema with its default execution settings.

`scripts/vite-lean-catalog.mjs` keeps exercise IDs stable in the browser.
It replaces the internal illustration and preview keys with indices into
two arrays in the same module. These references never enter a workspace
or an API request. The source catalogue retains the original keys,
attribution and SHA-256 records for packaging and native resource checks.
An unresolved image or preview stops the build. The unit suite compares
every exercise's rendered text, artwork URLs and geometry with the source.

`scripts/vite-reviewed-demos.mjs` filters both the runtime demonstration
index and the files copied to the build output. Serve the built assets.
The source public directory also contains material excluded from release.

The Worker entry at `worker/runtime.ts` exposes the default handler only.
The implementation and constants used in tests remain in `worker/index.ts`.
The split lets the local Workers runtime load the handler without trying
to register ordinary exported constants as additional entry points.

## Responsibilities

| Area                                                            | Responsibility                                                                                                                       |
| --------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ |
| `src/App.jsx` and `src/components/`                             | Workout screens, account interface, and mutation handlers.                                                                           |
| `src/storage.js`                                                | Version 2 validation, v1 migration, guest initialization, backup parsing, and download helpers.                                      |
| `src/persistence.js`                                            | Guest-mode persistence, Web Lock coordination, revision checks, recovery, and temporary mode.                                        |
| `src/account/AccountProvider.jsx`                               | Browser account/session state and Better Auth actions.                                                                               |
| `src/account/cloudRepository.js`                                | Authenticated workspace reads, optimistic writes, retries, conflicts, and import/export.                                             |
| `server/auth.ts` and `server/app.ts`                            | Self-hosted Better Auth and HTTP authentication/session boundaries.                                                                  |
| `server/workspace.ts` and `server/workspaceRoutes.ts`           | Validated member workspace transactions, revision conflicts, and export.                                                             |
| `server/coachRoutes.ts` and `server/coachTokens.ts`             | Coach tokens: scoped bearer access for a coaching tool, stored as digests only.                                                      |
| `server/throttle.ts`                                            | Sign-in and step-up attempt throttling.                                                                                              |
| `server/migrations/`                                            | Six forward-only migrations: Better Auth, workspace, security throttle, routine programming and coach tokens.                        |
| `worker/runtime.ts`, `worker/index.ts` and `wrangler.jsonc`     | Fixed-origin Worker API gateway and static asset routing.                                                                            |
| `ops/`                                                          | Private-host Compose services, database role setup, migrations, and backup/restore scripts.                                          |
| `ios/`                                                          | Native iPhone, Apple Watch and widget app, which calls the same `/api` as the browser; see the [native app guide](../ios/README.md). |
| `server/tests/`, `worker/tests/`, and `tests/accounts*.spec.js` | Real PostgreSQL integration, gateway behavior, and account UI browser checks.                                                        |

## Member workspace writes

The workspace preserves FORMA's version 2 JSON shape while PostgreSQL owns the
member key, integer revision, and monotonic `updatedAt`. The client sends
`expectedRevision` and an operation ID. The API locks the member's row,
validates the full payload, and either commits the next revision or returns a
409 response with the latest member state. A retry with the same operation ID
and normalized payload reconstructs the original acknowledgement. Operations
are retained for at most 1,000 per member and 30 days; an aged-out retry cannot
apply because its expected revision is stale. See the
[database model](accounts/database.md) and [API reference](accounts/api.md).

The legacy browser store remains available as guest mode. Account import
requires explicit confirmation and uses the same validation and revisioned PUT
as other writes. Switching from guest mode to an account does not silently
copy browser data.

## Guest mode and recovery

Guest mode treats `localStorage` and imported JSON as untrusted. The nested Zod
schema validates before use. Exercise IDs must refer to the built-in catalog;
record IDs must be unique within their collections. User-entered text is
rendered as text, not HTML. Browser storage is not authentication or an
encryption boundary; scripts on the same origin may access it.

Guest writes use the origin-wide `forma-store-write` Web Lock where available.
Storage events refresh other same-origin tabs. Temporary mode keeps edits in
memory and warns the member when browser persistence is unavailable. Account
writes instead use server revisions and API conflict recovery.

## Deployment and operational boundaries

The deployment baseline is Worker static assets and same-origin API routes,
then a fixed HTTPS API origin protected by Cloudflare Access and Tunnel,
reaching a private Fastify host and private PostgreSQL. The Worker never accepts
an arbitrary upstream URL. The origin still validates member sessions and
ownership. A VPC-only host needs outbound connectivity for the Tunnel, updates,
email, and approved backup/deployment traffic. Cloudflare Workers VPC is beta
and is not a required production dependency.

The dated [production launch record](accounts/production-launch.md) records
the hosted origin, Access/Tunnel, scheduled backups and restore checks. It is
not a current live probe or a guaranteed recovery-time commitment. Use the
[operations guide](accounts/operations.md),
[infrastructure reference](accounts-infrastructure.md), and
[dated release records](qa/README.md#release-records) for what was deployed and
when.
