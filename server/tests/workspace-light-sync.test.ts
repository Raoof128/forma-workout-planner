import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { readdir, readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { after, before, test } from "node:test";
import pg from "pg";
import { createApp } from "../app.js";
import { clearEmailSink, inspectEmailSink } from "../email.js";
import type { AppConfig } from "../config.js";

// The light sync forms of the workspace API, on real PostgreSQL:
// `GET /api/workspace?view=revision` (has anything changed?) and
// `PUT /api/workspace?ack=minimal` (a save acknowledged without echoing the
// workspace back). Both are additive: a request without the flag gets exactly
// the full answer older web and iOS clients already read.

const { Pool } = pg;
const databaseUrl = process.env.TEST_DATABASE_URL;
const testDir = dirname(fileURLToPath(import.meta.url));
const suffix = randomUUID().replaceAll("-", "");
const schema = `forma_light_${suffix}`;
const appOrigin = "https://light.forma.test";
const workerSecret = `light-worker-secret-${suffix}`;
const config: AppConfig = {
  environment: "test",
  appOrigin,
  authSecret: `light-auth-secret-${suffix}`,
  workerSharedSecret: workerSecret,
  emailFrom: "FORMA <accounts@forma.test>",
  emailSinkEnabled: true,
};
const password = "a sufficiently long FORMA passphrase";
const adminPool = databaseUrl
  ? new Pool({ connectionString: databaseUrl })
  : null;
const pool = databaseUrl
  ? new Pool({
      connectionString: databaseUrl,
      options: `-c search_path=${schema}`,
      max: 8,
    })
  : null;
let app: Awaited<ReturnType<typeof createApp>> | undefined;
let ipCounter = 0;

before(async () => {
  if (!databaseUrl || !adminPool || !pool)
    throw new Error(
      "TEST_DATABASE_URL is required; light sync tests require real PostgreSQL.",
    );
  await adminPool.query(`CREATE SCHEMA ${schema}`);
  const migrationsDir = join(testDir, "..", "migrations");
  for (const name of (await readdir(migrationsDir))
    .filter((entry) => entry.endsWith(".sql"))
    .sort()) {
    await pool.query(await readFile(join(migrationsDir, name), "utf8"));
  }
  app = await createApp({ pool, config });
  await app.ready();
});

after(async () => {
  clearEmailSink();
  if (app) await app.close();
  if (pool) await pool.end();
  if (adminPool) {
    await adminPool.query(`DROP SCHEMA IF EXISTS ${schema} CASCADE`);
    await adminPool.end();
  }
});

type Json = Record<string, any>;

/** The iPhone app: no browser headers, a cookie jar and the member header. */
class Client {
  private cookies = new Map<string, string>();
  memberRef: string | undefined;
  readonly ip = `198.51.100.${(ipCounter += 1)}`;

  async call(
    method: string,
    url: string,
    body?: unknown,
    extra: Record<string, string> = {},
  ) {
    assert.ok(app);
    const headers: Record<string, string> = {
      "x-forma-worker-secret": workerSecret,
      "x-forma-client-ip": this.ip,
      "x-forma-client": "ios",
      "user-agent": "FORMA/1.0 CFNetwork/1568.200.51 Darwin/24.0.0",
      ...extra,
    };
    const cookie = [...this.cookies]
      .map(([name, value]) => `${name}=${value}`)
      .join("; ");
    if (cookie && !("cookie" in extra)) headers.cookie = cookie;
    if (this.memberRef && !("x-forma-member" in extra))
      headers["x-forma-member"] = this.memberRef;
    if (body !== undefined) headers["content-type"] = "application/json";
    const response = await app.inject({
      method: method as "GET",
      url,
      headers,
      ...(body === undefined ? {} : { payload: JSON.stringify(body) }),
    });
    const raw = response.headers["set-cookie"];
    for (const line of (Array.isArray(raw) ? raw : [raw]) as unknown[]) {
      if (typeof line !== "string") continue;
      const pair = line.split(";", 1)[0];
      const name = pair.slice(0, pair.indexOf("="));
      const value = pair.slice(pair.indexOf("=") + 1);
      if (/max-age=0/i.test(line) || value === "") this.cookies.delete(name);
      else this.cookies.set(name, value);
    }
    let json: Json | null = null;
    try {
      json = response.json();
    } catch {
      json = null;
    }
    return { response, json };
  }
}

async function member(name: string) {
  assert.ok(app);
  const client = new Client();
  const email = `${name.toLowerCase().replaceAll(" ", "-")}-${suffix}@example.test`;
  const signUp = await client.call("POST", "/api/auth/sign-up/email", {
    name,
    email,
    password,
  });
  assert.ok([200, 201].includes(signUp.response.statusCode));
  const message = inspectEmailSink()
    .filter((item) => item.kind === "verify-email" && item.email === email)
    .at(-1);
  assert.ok(message);
  const link = new URL(message.url);
  const verified = await app.inject({
    method: "GET",
    url: `${link.pathname}${link.search}`,
    headers: {
      "x-forma-worker-secret": workerSecret,
      "x-forma-client-ip": client.ip,
    },
  });
  assert.ok([200, 302].includes(verified.statusCode), verified.body);
  const signedIn = await client.call("POST", "/api/auth/sign-in/email", {
    email,
    password,
    rememberMe: true,
  });
  assert.equal(signedIn.response.statusCode, 200, signedIn.response.body);
  const session = await client.call("GET", "/api/auth/get-session");
  client.memberRef = session.json?.user?.id as string;
  assert.match(client.memberRef, /^mem_/);
  return client;
}

const keys = (value: Json | null) => Object.keys(value ?? {}).sort();

test("the revision probe answers revision and time only, for the session's own member", async () => {
  const client = await member("Probe");

  // A member with no stored workspace yet gets the same row a full read
  // creates, so the probe and the later download agree.
  const firstProbe = await client.call("GET", "/api/workspace?view=revision");
  assert.equal(firstProbe.response.statusCode, 200, firstProbe.response.body);
  assert.deepEqual(keys(firstProbe.json), ["revision", "updatedAt"]);
  assert.equal(firstProbe.json?.revision, 0);
  assert.equal(
    firstProbe.response.headers["cache-control"],
    "private, no-store, max-age=0",
  );

  const full = await client.call("GET", "/api/workspace");
  assert.equal(full.response.statusCode, 200);
  // Older clients send no flag and keep getting the full shape.
  assert.deepEqual(keys(full.json), ["data", "revision", "updatedAt"]);
  assert.equal(full.json?.revision, firstProbe.json?.revision);
  assert.equal(full.json?.updatedAt, firstProbe.json?.updatedAt);

  // Another device saves: the probe sees the new revision without the data.
  const saved = await client.call("PUT", "/api/workspace", {
    data: {
      ...full.json!.data,
      profile: { ...full.json!.data.profile, goal: 6 },
    },
    expectedRevision: 0,
    operationId: `probe-${suffix}-1`,
  });
  assert.equal(saved.response.statusCode, 200, saved.response.body);
  const moved = await client.call("GET", "/api/workspace?view=revision");
  assert.deepEqual(moved.json, {
    revision: saved.json?.revision,
    updatedAt: saved.json?.updatedAt,
  });
  assert.equal(moved.json?.revision, 1);

  // Ownership comes only from the session: another member's probe reads their
  // own row, a mismatched member header is refused, and no session is 401.
  const other = await member("Probe Other");
  const otherProbe = await other.call("GET", "/api/workspace?view=revision");
  assert.equal(otherProbe.json?.revision, 0);
  const swapped = await other.call(
    "GET",
    "/api/workspace?view=revision",
    undefined,
    { "x-forma-member": client.memberRef! },
  );
  assert.equal(swapped.response.statusCode, 409);
  assert.equal(swapped.json?.error, "account_changed");
  assert.equal(swapped.json?.revision, undefined);
  const anonymous = await client.call(
    "GET",
    "/api/workspace?view=revision",
    undefined,
    { cookie: "" },
  );
  assert.equal(anonymous.response.statusCode, 401);
  assert.equal(anonymous.json?.revision, undefined);

  // Only the one documented view exists.
  for (const query of [
    "view=full",
    "view=",
    "view=revision&view=revision",
    "view=REVISION",
  ]) {
    const refused = await client.call("GET", `/api/workspace?${query}`);
    assert.equal(refused.response.statusCode, 400, query);
    assert.equal(refused.json?.error, "invalid_request", query);
    assert.equal(refused.json?.data, undefined, query);
  }
  // An unrelated parameter changes nothing, as before.
  const unrelated = await client.call("GET", "/api/workspace?unrelated=1");
  assert.deepEqual(keys(unrelated.json), ["data", "revision", "updatedAt"]);
});

test("a minimal acknowledgement keeps revision checks and idempotent replay, and full saves are unchanged", async () => {
  const client = await member("Minimal");
  const start = await client.call("GET", "/api/workspace");
  const base = start.json!.data;
  const edit = (goal: number) => ({
    ...base,
    profile: { ...base.profile, goal },
  });

  const first = await client.call("PUT", "/api/workspace?ack=minimal", {
    data: edit(5),
    expectedRevision: 0,
    operationId: `minimal-${suffix}-1`,
  });
  assert.equal(first.response.statusCode, 200, first.response.body);
  assert.deepEqual(keys(first.json), ["revision", "updatedAt"]);
  assert.equal(first.json?.revision, 1);
  assert.match(first.json?.updatedAt, /^\d{4}-\d\d-\d\dT.*Z$/);
  const stored = await client.call("GET", "/api/workspace");
  assert.equal(stored.json?.data.profile.goal, 5);
  assert.equal(stored.json?.revision, 1);
  assert.equal(stored.json?.updatedAt, first.json?.updatedAt);

  // A lost acknowledgement: the same operation and bytes replay the original
  // revision and time, minimal or full, and nothing is written twice.
  const replay = await client.call("PUT", "/api/workspace?ack=minimal", {
    data: edit(5),
    expectedRevision: 0,
    operationId: `minimal-${suffix}-1`,
  });
  assert.deepEqual(replay.json, first.json);
  const replayFull = await client.call("PUT", "/api/workspace", {
    data: edit(5),
    expectedRevision: 0,
    operationId: `minimal-${suffix}-1`,
  });
  assert.equal(replayFull.response.statusCode, 200);
  assert.deepEqual(keys(replayFull.json), ["data", "revision", "updatedAt"]);
  assert.equal(replayFull.json?.revision, 1);
  assert.equal(replayFull.json?.data.profile.goal, 5);
  assert.equal(
    (await client.call("GET", "/api/workspace?view=revision")).json?.revision,
    1,
  );

  // The same identifier with other bytes is still refused.
  const reused = await client.call("PUT", "/api/workspace?ack=minimal", {
    data: edit(2),
    expectedRevision: 0,
    operationId: `minimal-${suffix}-1`,
  });
  assert.equal(reused.response.statusCode, 409);
  assert.equal(reused.json?.error, "operation_id_reused");

  // A stale save is a conflict that still carries the account's whole copy,
  // because the client needs it to choose.
  const stale = await client.call("PUT", "/api/workspace?ack=minimal", {
    data: edit(3),
    expectedRevision: 0,
    operationId: `minimal-${suffix}-2`,
  });
  assert.equal(stale.response.statusCode, 409);
  assert.equal(stale.json?.error, "stale_revision");
  assert.equal(stale.json?.revision, 1);
  assert.equal(stale.json?.data.profile.goal, 5);

  // A save without the flag (the web app, the shipped iPhone build) still
  // gets the full committed workspace back.
  const full = await client.call("PUT", "/api/workspace", {
    data: edit(7),
    expectedRevision: 1,
    operationId: `minimal-${suffix}-3`,
  });
  assert.equal(full.response.statusCode, 200);
  assert.deepEqual(keys(full.json), ["data", "revision", "updatedAt"]);
  assert.equal(full.json?.revision, 2);
  assert.equal(full.json?.data.revision, 2);
  assert.equal(full.json?.data.profile.goal, 7);

  // Unknown acknowledgement forms are refused before anything is written.
  for (const query of ["ack=full", "ack=", "ack=minimal&ack=minimal"]) {
    const refused = await client.call("PUT", `/api/workspace?${query}`, {
      data: edit(1),
      expectedRevision: 2,
      operationId: `minimal-${suffix}-bad-${query}`,
    });
    assert.equal(refused.response.statusCode, 400, query);
    assert.equal(refused.json?.error, "invalid_request", query);
  }
  const after = await client.call("GET", "/api/workspace");
  assert.equal(after.json?.revision, 2);
  assert.equal(after.json?.data.profile.goal, 7);

  // Ownership is never taken from the request: another member's minimal save
  // goes to their own row, and a mismatched member header writes nothing.
  const other = await member("Minimal Other");
  const hijack = await other.call(
    "PUT",
    "/api/workspace?ack=minimal",
    {
      data: edit(1),
      expectedRevision: 2,
      operationId: `minimal-${suffix}-hijack`,
    },
    { "x-forma-member": client.memberRef! },
  );
  assert.equal(hijack.response.statusCode, 409);
  assert.equal(hijack.json?.error, "account_changed");
  assert.equal(
    (await client.call("GET", "/api/workspace")).json?.data.profile.goal,
    7,
  );
});
