import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { readdir, readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { after, before, test } from "node:test";
import pg from "pg";
import { createApp } from "../app.js";
import { clearEmailSink, inspectEmailSink } from "../email.js";
import { renderAuthEmail } from "../email-template.js";
import type { AppConfig } from "../config.js";

// App Store Guideline 5.1.1(v): a member who only uses the iPhone app must be
// able to finish deleting the account. The emailed callback needs a browser
// session the app does not have, so the app pastes the link or code and posts
// it to delete-user with its own session, through the native boundary
// (X-Forma-Client: ios, no Origin). Real PostgreSQL, the real proxy rules.

const { Pool } = pg;
const databaseUrl = process.env.TEST_DATABASE_URL;
const testDir = dirname(fileURLToPath(import.meta.url));
const suffix = randomUUID().replaceAll("-", "");
const schema = `forma_native_delete_${suffix}`;
const appOrigin = "https://native-delete.forma.test";
const workerSecret = `native-delete-worker-secret-${suffix}`;
const config: AppConfig = {
  environment: "test",
  appOrigin,
  authSecret: `native-delete-auth-secret-${suffix}`,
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
      "TEST_DATABASE_URL is required; native deletion tests require real PostgreSQL.",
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

/** What the app sends: a cookie jar, the marker, no browser-only headers. */
class NativeClient {
  private cookies = new Map<string, string>();
  memberRef: string | undefined;
  readonly ip = `203.0.113.${(ipCounter += 1)}`;

  cookieHeader() {
    return [...this.cookies]
      .map(([name, value]) => `${name}=${value}`)
      .join("; ");
  }

  async call(method: string, url: string, body?: unknown) {
    assert.ok(app);
    const headers: Record<string, string> = {
      "x-forma-worker-secret": workerSecret,
      "x-forma-client-ip": this.ip,
      "x-forma-client": "ios",
      "user-agent": "FORMA/1.0 CFNetwork/1568.200.51 Darwin/24.0.0",
    };
    const cookie = this.cookieHeader();
    if (cookie) headers.cookie = cookie;
    if (this.memberRef) headers["x-forma-member"] = this.memberRef;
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
      const pair = line.split(";", 1)[0]!;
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

async function signedInMember(name: string) {
  assert.ok(app && pool);
  const client = new NativeClient();
  const email = `${name.toLowerCase()}-${suffix}@example.test`;
  const signUp = await client.call("POST", "/api/auth/sign-up/email", {
    name,
    email,
    password,
  });
  assert.ok(
    [200, 201].includes(signUp.response.statusCode),
    signUp.response.body,
  );
  const verification = inspectEmailSink()
    .filter((item) => item.kind === "verify-email" && item.email === email)
    .at(-1);
  assert.ok(verification);
  const link = new URL(verification.url);
  const verified = await app.inject({
    method: "GET",
    url: `${link.pathname}${link.search}`,
    headers: {
      "x-forma-worker-secret": workerSecret,
      "x-forma-client-ip": client.ip,
    },
  });
  assert.ok([200, 302].includes(verified.statusCode), verified.body);
  const signIn = await client.call("POST", "/api/auth/sign-in/email", {
    email,
    password,
    rememberMe: true,
  });
  assert.equal(signIn.response.statusCode, 200, signIn.response.body);
  const session = await client.call("GET", "/api/auth/get-session");
  assert.equal(session.response.statusCode, 200, session.response.body);
  client.memberRef = session.json?.user?.id as string;
  assert.match(client.memberRef, /^mem_/);
  const row = await pool.query<{ id: string }>(
    `SELECT id FROM "user" WHERE email = $1`,
    [email],
  );
  const userId = row.rows[0]!.id;
  return { client, email, userId };
}

/** Asks for deletion from the app and returns what the member pastes back. */
async function requestDeletion(client: NativeClient, email: string) {
  clearEmailSink();
  const requested = await client.call("POST", "/api/auth/delete-user", {
    password,
  });
  assert.equal(requested.response.statusCode, 200, requested.response.body);
  assert.equal(requested.json?.message, "Verification email sent");
  const message = inspectEmailSink()
    .filter((item) => item.kind === "delete-account" && item.email === email)
    .at(-1);
  assert.ok(message, "a deletion email was sent");
  const rendered = renderAuthEmail(message, appOrigin);
  const link = rendered.text.match(
    /https:\/\/\S+#delete-account\?token=([A-Za-z0-9_-]+)/,
  );
  assert.ok(link, "the email carries the website deletion link");
  const token = link[1]!;
  assert.ok(rendered.text.includes(`Confirmation code: ${token}`));
  assert.equal(new URL(message.url).searchParams.get("token"), token);
  return token;
}

async function accountRows(userId: string) {
  assert.ok(pool);
  const count = async (sql: string) =>
    (await pool.query(sql, [userId])).rowCount ?? 0;
  return {
    user: await count(`SELECT 1 FROM "user" WHERE id = $1`),
    sessions: await count(`SELECT 1 FROM "session" WHERE "userId" = $1`),
    accounts: await count(`SELECT 1 FROM account WHERE "userId" = $1`),
    workspace: await count(
      `SELECT 1 FROM member_workspace WHERE owner_id = $1`,
    ),
    deletionTokens: await count(
      `SELECT 1 FROM verification
        WHERE value = $1 AND starts_with(identifier, 'delete-account-')`,
    ),
  };
}

test("an iPhone-only member finishes deletion by posting the emailed code with the app's own session", async () => {
  const { client, email, userId } = await signedInMember("Iris");
  const workspace = await client.call("GET", "/api/workspace");
  assert.equal(workspace.response.statusCode, 200, workspace.response.body);
  const token = await requestDeletion(client, email);
  assert.equal(
    (await accountRows(userId)).user,
    1,
    "requesting deletes nothing",
  );

  const finished = await client.call("POST", "/api/auth/delete-user", {
    token,
  });
  assert.equal(finished.response.statusCode, 200, finished.response.body);
  assert.deepEqual(finished.json, { success: true, message: "User deleted" });
  // Better Auth clears the cookie on the inner callback context only, so the
  // reply may not expire it; the app forgets its session itself, and the
  // server-side session is gone (below), so the old cookie is worthless.
  assert.deepEqual(await accountRows(userId), {
    user: 0,
    sessions: 0,
    accounts: 0,
    workspace: 0,
    deletionTokens: 0,
  });

  // The account is gone for this client and for a fresh sign-in.
  const session = await client.call("GET", "/api/auth/get-session");
  assert.equal(session.json, null);
  const stranger = new NativeClient();
  const signIn = await stranger.call("POST", "/api/auth/sign-in/email", {
    email,
    password,
  });
  assert.equal(signIn.response.statusCode, 401, signIn.response.body);
});

test("the code works only with the requesting member's session, the right member header and once", async () => {
  const leaver = await signedInMember("Juno");
  const other = await signedInMember("Kato");
  const token = await requestDeletion(leaver.client, leaver.email);

  // No session: refused before the code is read, so it stays usable.
  const anonymous = new NativeClient();
  const noSession = await anonymous.call("POST", "/api/auth/delete-user", {
    token,
  });
  assert.equal(noSession.response.statusCode, 401, noSession.response.body);

  // A session whose member header names someone else.
  const realRef = leaver.client.memberRef;
  leaver.client.memberRef = other.client.memberRef;
  const wrongMember = await leaver.client.call(
    "POST",
    "/api/auth/delete-user",
    { token },
  );
  leaver.client.memberRef = realRef;
  assert.equal(wrongMember.response.statusCode, 409);
  assert.equal(wrongMember.json?.error, "account_changed");
  assert.equal((await accountRows(leaver.userId)).user, 1);
  assert.equal((await accountRows(leaver.userId)).deletionTokens, 1);

  // A different member cannot spend it on either account.
  const stolen = await other.client.call("POST", "/api/auth/delete-user", {
    token,
  });
  assert.equal(stolen.response.statusCode, 404, stolen.response.body);
  assert.equal(stolen.json?.code, "INVALID_TOKEN");
  assert.equal((await accountRows(leaver.userId)).user, 1);
  assert.equal((await accountRows(other.userId)).user, 1);

  // Better Auth consumes a token when it is presented, so the leaver asks
  // again and finishes; a second use of the spent code then fails.
  const fresh = await requestDeletion(leaver.client, leaver.email);
  const made = await leaver.client.call("POST", "/api/auth/delete-user", {
    token: fresh,
  });
  assert.equal(made.response.statusCode, 200, made.response.body);
  assert.equal((await accountRows(leaver.userId)).user, 0);
  const again = await other.client.call("POST", "/api/auth/delete-user", {
    token: fresh,
  });
  assert.equal(again.response.statusCode, 404);
  assert.equal((await accountRows(other.userId)).user, 1);
});

test("a native request with an Origin is no longer native and cannot finish deletion", async () => {
  assert.ok(app);
  const server = app;
  const { client, email, userId } = await signedInMember("Lior");
  const token = await requestDeletion(client, email);
  for (const origin of ["https://attacker.example", ""]) {
    const response = await server.inject({
      method: "POST",
      url: "/api/auth/delete-user",
      headers: {
        "x-forma-worker-secret": workerSecret,
        "x-forma-client-ip": client.ip,
        "x-forma-client": "ios",
        origin,
        cookie: client.cookieHeader(),
        "content-type": "application/json",
        "x-forma-member": client.memberRef!,
      },
      payload: JSON.stringify({ token }),
    });
    assert.equal(response.statusCode, 403, `${origin}: ${response.body}`);
  }
  assert.equal((await accountRows(userId)).user, 1);
});
