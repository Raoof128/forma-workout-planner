// Real-PostgreSQL coverage for role separation (release audit OPUS12-01 and
// OPUS12-02). Server tests normally run as a schema-owning role, so a missing
// grant or a too-broad runtime role would only show up in staging. This suite
// builds a disposable database with ops/bootstrap-db-roles.sql, migrates it
// as the migration role with the real runner, applies
// ops/grant-runtime-access.sql as that role (as grant-runtime-access.sh does),
// then connects as the runtime role and checks what it can and cannot do,
// including that /readyz fails when a grant is missing.
import assert from "node:assert/strict";
import { randomBytes, randomUUID } from "node:crypto";
import { readdir, readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { after, before, test } from "node:test";
import pg from "pg";
import { createApp, RUNTIME_TABLES } from "../app.js";
import type { AppConfig } from "../config.js";
import { migrate } from "../migrate.js";

const { Pool, Client } = pg;
const databaseUrl = process.env.TEST_DATABASE_URL;
const testDir = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(testDir, "..", "..");
const id = randomUUID().replaceAll("-", "").slice(0, 12);
const database = `forma_roles_${id}`;
const runtimeRole = `forma_runtime_${id}`;
const migratorRole = `forma_migrator_${id}`;
const runtimePassword = randomBytes(32).toString("hex");
const migratorPassword = randomBytes(32).toString("hex");
const config: AppConfig = {
  environment: "test",
  appOrigin: "https://roles.forma.test",
  authSecret: `roles-auth-secret-${randomUUID()}`,
  workerSharedSecret: `roles-worker-secret-${randomUUID()}`,
  emailFrom: "FORMA <accounts@forma.test>",
  emailSinkEnabled: true,
};
const pools: pg.Pool[] = [];

function urlFor(user?: string, password?: string): string {
  assert.ok(databaseUrl);
  const url = new URL(databaseUrl);
  url.pathname = `/${database}`;
  if (user) {
    url.username = user;
    url.password = password ?? "";
  }
  return url.toString();
}

function poolFor(user?: string, password?: string) {
  const pool = new Pool({ connectionString: urlFor(user, password), max: 2 });
  pools.push(pool);
  return pool;
}

/** Point an ops script at this run's disposable database and roles. */
function localise(sql: string): string {
  return sql
    .replaceAll(/\bforma_runtime\b/g, runtimeRole)
    .replaceAll(/\bforma_migrator\b/g, migratorRole)
    .replaceAll(/\bDATABASE forma\b/g, `DATABASE ${database}`)
    .replaceAll(":'migration_password'", `'${migratorPassword}'`)
    .replaceAll(":'app_password'", `'${runtimePassword}'`);
}

/**
 * Run a psql script: statements end with ";", and a "\gexec" line runs each
 * value the preceding query returned, as psql does.
 */
async function runPsqlScript(client: pg.Client, script: string) {
  let buffer = "";
  for (const line of script.split("\n")) {
    if (line.trim() === "\\gexec") {
      const result = await client.query<Record<string, string>>(buffer);
      for (const row of result.rows)
        for (const value of Object.values(row)) await client.query(value);
      buffer = "";
      continue;
    }
    if (line.trim().startsWith("--")) continue;
    buffer += `${line}\n`;
    if (line.trim().endsWith(";")) {
      // The cluster-wide `postgres` database is shared by other suites on
      // the same test server; production hardening of it is not this test's
      // concern.
      if (!/ON DATABASE postgres\b/.test(buffer)) await client.query(buffer);
      buffer = "";
    }
  }
  assert.equal(buffer.trim(), "", "script ended mid-statement");
}

before(async () => {
  if (!databaseUrl)
    throw new Error(
      "TEST_DATABASE_URL is required; runtime role tests require real PostgreSQL.",
    );
  const admin = new Client({ connectionString: databaseUrl });
  await admin.connect();
  try {
    await admin.query(`CREATE DATABASE ${database}`);
  } finally {
    await admin.end();
  }
  const owner = new Client({ connectionString: urlFor() });
  await owner.connect();
  try {
    await runPsqlScript(
      owner,
      localise(
        await readFile(join(repoRoot, "ops", "bootstrap-db-roles.sql"), "utf8"),
      ),
    );
  } finally {
    await owner.end();
  }
  await migrate(urlFor(migratorRole, migratorPassword));
  const migrator = new Client({
    connectionString: urlFor(migratorRole, migratorPassword),
  });
  await migrator.connect();
  try {
    await runPsqlScript(
      migrator,
      localise(
        await readFile(
          join(repoRoot, "ops", "grant-runtime-access.sql"),
          "utf8",
        ),
      ),
    );
  } finally {
    await migrator.end();
  }
});

after(async () => {
  await Promise.all(pools.map((pool) => pool.end().catch(() => {})));
  if (!databaseUrl) return;
  const admin = new Client({ connectionString: databaseUrl });
  await admin.connect();
  try {
    await admin.query(`DROP DATABASE IF EXISTS ${database} WITH (FORCE)`);
    await admin.query(`DROP ROLE IF EXISTS ${runtimeRole}`);
    await admin.query(`DROP ROLE IF EXISTS ${migratorRole}`);
  } finally {
    await admin.end();
  }
});

async function expectRefused(pool: pg.Pool, sql: string) {
  await assert.rejects(
    pool.query(sql),
    (error: unknown) => (error as { code?: string }).code === "42501",
    `runtime role must not be allowed: ${sql}`,
  );
}

test("every table a migration creates is granted to the runtime role and probed by readiness", async () => {
  const migrationsDir = join(testDir, "..", "migrations");
  const created = new Set<string>();
  for (const name of (await readdir(migrationsDir)).filter((entry) =>
    entry.endsWith(".sql"),
  )) {
    const sql = await readFile(join(migrationsDir, name), "utf8");
    for (const match of sql.matchAll(
      /CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?("?)([A-Za-z_][A-Za-z0-9_]*)\1/gi,
    ))
      created.add(match[2]);
  }
  const grantSql = await readFile(
    join(repoRoot, "ops", "grant-runtime-access.sql"),
    "utf8",
  );
  const granted = new Set(
    (grantSql.match(/ON TABLE([\s\S]*?)TO forma_runtime/)?.[1] ?? "")
      .split(",")
      .map((name) => name.trim().replaceAll('"', ""))
      .filter(Boolean),
  );
  assert.ok(created.size >= 10, "the migration scan found the app tables");
  assert.deepEqual([...created].sort(), [...granted].sort());
  assert.deepEqual([...RUNTIME_TABLES].sort(), [...created].sort());
});

test("the runtime role has exactly its DML: no DDL, no TEMP, no ledger, bounded time", async () => {
  const runtime = poolFor(runtimeRole, runtimePassword);
  const attributes = await runtime.query<Record<string, boolean>>(
    `SELECT rolsuper, rolcreatedb, rolcreaterole, rolreplication, rolbypassrls
       FROM pg_roles WHERE rolname = current_user`,
  );
  assert.deepEqual(attributes.rows[0], {
    rolsuper: false,
    rolcreatedb: false,
    rolcreaterole: false,
    rolreplication: false,
    rolbypassrls: false,
  });
  await expectRefused(runtime, "CREATE TABLE public.intruder (id int)");
  await expectRefused(runtime, "CREATE TEMP TABLE scratch (id int)");
  await expectRefused(runtime, "SELECT * FROM forma_schema_migrations");
  await expectRefused(runtime, "ALTER TABLE member_workspace ADD COLUMN x int");
  await expectRefused(runtime, "TRUNCATE security_throttle");
  await expectRefused(runtime, "CREATE SCHEMA intruder");
  for (const table of RUNTIME_TABLES)
    for (const privilege of ["SELECT", "INSERT", "UPDATE", "DELETE"]) {
      const allowed = await runtime.query<{ ok: boolean }>(
        "SELECT has_table_privilege(quote_ident($1), $2) AS ok",
        [table, privilege],
      );
      assert.equal(allowed.rows[0].ok, true, `${privilege} on ${table}`);
    }
  // Real DML through the grant, not only the catalogue's answer.
  await runtime.query(
    `INSERT INTO security_throttle (scope, key_digest) VALUES ('roles', repeat('a', 64))`,
  );
  await runtime.query(`DELETE FROM security_throttle WHERE scope = 'roles'`);
  const timeouts = await runtime.query<{ name: string; setting: string }>(
    `SELECT name, setting FROM pg_settings
      WHERE name IN ('statement_timeout', 'lock_timeout', 'idle_in_transaction_session_timeout')
      ORDER BY name`,
  );
  assert.deepEqual(
    timeouts.rows.map((row) => `${row.name}=${row.setting}`),
    [
      "idle_in_transaction_session_timeout=30000",
      "lock_timeout=10000",
      "statement_timeout=15000",
    ],
  );
});

test("/readyz is ready as the runtime role and fails when the role loses a grant", async () => {
  const runtime = poolFor(runtimeRole, runtimePassword);
  const app = await createApp({ pool: runtime, config });
  await app.ready();
  const migrator = poolFor(migratorRole, migratorPassword);
  try {
    const ready = await app.inject({ method: "GET", url: "/readyz" });
    assert.equal(ready.statusCode, 200, ready.body);
    assert.deepEqual(ready.json(), { status: "ready" });

    // A table released without its grant entry: every member request would
    // fail, so readiness must say so.
    await migrator.query(
      `REVOKE DELETE ON member_coach_token FROM ${runtimeRole}`,
    );
    const lost = await app.inject({ method: "GET", url: "/readyz" });
    assert.equal(lost.statusCode, 503, lost.body);
    assert.deepEqual(lost.json(), { status: "unavailable" });
    // Liveness is about the process only.
    assert.equal(
      (await app.inject({ method: "GET", url: "/healthz" })).statusCode,
      200,
    );

    await migrator.query(
      `GRANT DELETE ON member_coach_token TO ${runtimeRole}`,
    );
    const back = await app.inject({ method: "GET", url: "/readyz" });
    assert.equal(back.statusCode, 200, back.body);
  } finally {
    await app.close();
  }
});
