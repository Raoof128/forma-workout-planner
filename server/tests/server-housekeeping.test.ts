// Real-PostgreSQL regressions for the November 2026 release audit:
// OPUS12-03 (a failed ROLLBACK must not mask the real error or return a broken
// connection to the pool) and P16-03 (the retention the Privacy Policy states
// for sign-in records and security counters is enforced on a timer, not only
// when someone happens to mistype a password).
import assert from "node:assert/strict";
import { createHash, randomUUID } from "node:crypto";
import { mkdtemp, readdir, readFile, rm, writeFile } from "node:fs/promises";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { after, before, test } from "node:test";
import pg from "pg";
import type { Pool } from "pg";
import { issueCoachToken } from "../coachTokens.js";
import { migrate } from "../migrate.js";
import {
  runHousekeeping,
  scheduleHousekeeping,
  SESSION_RECORD_MAX_DAYS,
} from "../throttle.js";

const { Pool: PgPool } = pg;
const databaseUrl = process.env.TEST_DATABASE_URL;
const testDir = dirname(fileURLToPath(import.meta.url));
const suffix = randomUUID().replaceAll("-", "");
const schema = `forma_housekeeping_${suffix}`;
const adminPool = databaseUrl
  ? new PgPool({ connectionString: databaseUrl })
  : null;
const pool = databaseUrl
  ? new PgPool({
      connectionString: databaseUrl,
      options: `-c search_path=${schema}`,
      max: 4,
    })
  : null;

before(async () => {
  if (!databaseUrl || !adminPool || !pool)
    throw new Error(
      "TEST_DATABASE_URL is required; housekeeping tests require real PostgreSQL.",
    );
  await adminPool.query(`CREATE SCHEMA ${schema}`);
  const migrationsDir = join(testDir, "..", "migrations");
  for (const name of (await readdir(migrationsDir))
    .filter((entry) => entry.endsWith(".sql"))
    .sort())
    await pool.query(await readFile(join(migrationsDir, name), "utf8"));
});

after(async () => {
  if (pool) await pool.end();
  if (adminPool) {
    await adminPool.query(`DROP SCHEMA IF EXISTS ${schema} CASCADE`);
    await adminPool.end();
  }
});

test("issueCoachToken destroys a connection whose ROLLBACK failed and reports the original error", async () => {
  const original = new Error("insert failed");
  const released: unknown[] = [];
  const client = {
    async query(text: string) {
      if (text.includes("count(*)")) return { rows: [{ count: "0" }] };
      if (text.startsWith("INSERT INTO member_coach_token")) throw original;
      if (text === "ROLLBACK") throw new Error("connection is gone");
      return { rows: [] };
    },
    release(destroy?: unknown) {
      released.push(destroy);
    },
  };
  const fakePool = { connect: async () => client } as unknown as Pool;
  await assert.rejects(
    issueCoachToken(fakePool, "secret", "owner", "Coach"),
    (error) => error === original,
  );
  assert.equal(released.length, 1);
  assert.ok(released[0], "a connection that failed ROLLBACK must be destroyed");

  // A healthy rollback keeps the connection for reuse.
  released.length = 0;
  const healthy = {
    ...client,
    async query(text: string) {
      if (text.includes("count(*)")) return { rows: [{ count: "0" }] };
      if (text.startsWith("INSERT INTO member_coach_token")) throw original;
      return { rows: [] };
    },
  };
  await assert.rejects(
    issueCoachToken(
      { connect: async () => healthy } as unknown as Pool,
      "secret",
      "owner",
      "Coach",
    ),
    (error) => error === original,
  );
  assert.deepEqual(released, [false]);
});

test("a migration whose connection dies reports that failure, not the ROLLBACK error, and does not crash the runner", async () => {
  assert.ok(adminPool && databaseUrl);
  const dir = await mkdtemp(join(tmpdir(), "forma-migrations-kill-"));
  const name = `forma_migrate_kill_${suffix}`;
  await writeFile(
    join(dir, "0001-kill.sql"),
    "SELECT pg_terminate_backend(pg_backend_pid());",
  );
  await adminPool.query(`CREATE DATABASE ${name}`);
  try {
    const url = new URL(databaseUrl);
    url.pathname = `/${name}`;
    await assert.rejects(
      migrate(url.toString(), { migrationsDir: dir }),
      (error: unknown) =>
        // 57P01: admin_shutdown, the server's own reason for ending the backend.
        (error as { code?: string }).code === "57P01",
    );
  } finally {
    await adminPool.query(`DROP DATABASE IF EXISTS ${name} WITH (FORCE)`);
    await rm(dir, { recursive: true, force: true });
  }
});

async function sessionIds(userId: string) {
  assert.ok(pool);
  const rows = await pool.query<{ id: string }>(
    `SELECT id FROM "session" WHERE "userId" = $1 ORDER BY id`,
    [userId],
  );
  return rows.rows.map((row) => row.id);
}

async function seed() {
  assert.ok(pool);
  const userId = randomUUID();
  await pool.query(
    `INSERT INTO "user" (id, name, email) VALUES ($1, 'Housekeeping', $2)`,
    [userId, `${userId}@example.test`],
  );
  // Sign-in records: one current, one past the absolute 30-day lifetime but
  // with a sliding expiry still in the future (refreshed on day 29), one
  // just inside the lifetime.
  const current = `a-current-${randomUUID()}`;
  const overAge = `b-over-age-${randomUUID()}`;
  const nearAge = `c-near-age-${randomUUID()}`;
  await pool.query(
    `INSERT INTO "session"
       (id, "expiresAt", token, "createdAt", "ipAddress", "userAgent", "userId")
     VALUES
       ($1, now() + interval '7 days', $4, now(), '192.0.2.1', 'test', $7),
       ($2, now() + interval '5 days', $5, now() - interval '31 days', '192.0.2.2', 'test', $7),
       ($3, now() + interval '5 days', $6, now() - interval '29 days', '192.0.2.3', 'test', $7)`,
    [
      current,
      overAge,
      nearAge,
      randomUUID(),
      randomUUID(),
      randomUUID(),
      userId,
    ],
  );
  // Security counters: one fresh, one older than two days, one older but
  // still locking an account (kept until the lock ends).
  const key = (label: string) =>
    createHash("sha256").update(`${label}-${randomUUID()}`).digest("hex");
  const fresh = key("fresh");
  const stale = key("stale");
  const locked = key("locked");
  await pool.query(
    `INSERT INTO security_throttle (scope, key_digest, window_started, window_count, locked_until)
     VALUES ('housekeeping', $1, now(), 1, NULL),
            ('housekeeping', $2, now() - interval '3 days', 4, NULL),
            ('housekeeping', $3, now() - interval '3 days', 9, now() + interval '1 hour')`,
    [fresh, stale, locked],
  );
  return { userId, current, overAge, nearAge, fresh, stale, locked };
}

async function throttleKeys() {
  assert.ok(pool);
  const rows = await pool.query<{ key_digest: string }>(
    `SELECT key_digest FROM security_throttle WHERE scope = 'housekeeping'`,
  );
  return new Set(rows.rows.map((row) => row.key_digest));
}

test("housekeeping removes sign-in records past the 30-day lifetime and counters older than 2 days", async () => {
  assert.ok(pool);
  assert.equal(SESSION_RECORD_MAX_DAYS, 30);
  const seeded = await seed();
  await runHousekeeping(pool);
  assert.deepEqual(
    await sessionIds(seeded.userId),
    [seeded.current, seeded.nearAge].sort(),
  );
  const keys = await throttleKeys();
  assert.ok(keys.has(seeded.fresh));
  assert.ok(keys.has(seeded.locked));
  assert.equal(keys.has(seeded.stale), false);
  await pool.query(
    `DELETE FROM security_throttle WHERE scope = 'housekeeping'`,
  );
});

test("scheduled housekeeping runs without any sign-in traffic, survives a failed run, and stops cleanly", async () => {
  assert.ok(pool);
  const seeded = await seed();
  const failures: unknown[] = [];
  let calls = 0;
  // The first run fails (a database blip); the timer must keep going.
  const flaky = new Proxy(pool, {
    get(target, property) {
      if (property === "query")
        return (...args: Parameters<Pool["query"]>) => {
          calls += 1;
          if (calls === 1) return Promise.reject(new Error("blip"));
          return (target.query as (...a: unknown[]) => unknown)(...args);
        };
      const value = Reflect.get(target, property);
      return typeof value === "function" ? value.bind(target) : value;
    },
  }) as Pool;
  const stop = scheduleHousekeeping(flaky, {
    firstRunMs: 0,
    intervalMs: 50,
    onError: (error) => failures.push(error),
  });
  try {
    for (let attempt = 0; attempt < 100; attempt += 1) {
      if (!(await sessionIds(seeded.userId)).includes(seeded.overAge)) break;
      await new Promise((resolve) => setTimeout(resolve, 50));
    }
  } finally {
    await stop();
  }
  assert.equal(failures.length, 1);
  assert.equal((failures[0] as Error).message, "blip");
  assert.equal(
    (await sessionIds(seeded.userId)).includes(seeded.overAge),
    false,
  );
  assert.equal((await throttleKeys()).has(seeded.stale), false);
  // Stopped means stopped: no further runs.
  const settled = calls;
  await new Promise((resolve) => setTimeout(resolve, 200));
  assert.equal(calls, settled);
  await pool.query(
    `DELETE FROM security_throttle WHERE scope = 'housekeeping'`,
  );
});
