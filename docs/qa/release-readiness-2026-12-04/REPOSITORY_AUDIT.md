# Build 3 repository audit

Baseline `c7c871b` on macOS arm64. The active release branch starts 130 commits
ahead of checked `origin/main` at `7663873`. The primary dependency checkout
has existing changes and is outside the release source.

- `ios/project.yml` generates the iPhone app, Watch app, protected training widget,
  Live Activity extension, hosted tests and UI tests. `FORMA` and `FORMAWatch` are
  the schemes. iOS 17.0 and watchOS 10.0 remain the deployment targets.
- Swift 6 uses complete strict concurrency. The local Swift package contains
  FORMACore, FORMASurfaces, the contract probe and the system CSQLite module.
  SOL-01 found no remote Swift package dependency.
- The web uses React 19 and Vite. The Cloudflare Worker serves the frontend and
  forwards allowlisted API requests through Access and Tunnel. Fastify and
  Better Auth use an owner-scoped PostgreSQL workspace and server-checked
  revisions. Node 24 is the CI/local test baseline. The API image pins Node 26.
- SOL-01 indexed 2,950 tracked paths, inspected the contents of 48 paths and
  checked 185 generated-media source digests. At baseline, 505 records in the
  npm lockfile carried registry provenance and integrity, with 25 exact
  top-level declarations. Scanner package counts are tool-specific.
- A fresh repo clone needs `npm ci`, local browsers, PostgreSQL 18 for DB
  cases, XcodeGen and Xcode, and provisioned devices. Raw build products and
  credentials stay external.

See [coverage](FILE_COVERAGE_LEDGER.md) and [findings](FINDINGS_REGISTER.md).
