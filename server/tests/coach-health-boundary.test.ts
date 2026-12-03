import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
import { readdir, readFile } from "node:fs/promises";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { after, before, test } from "node:test";
import pg from "pg";
import { createApp } from "../app.js";
import { coachSummary } from "../coachTokens.js";
import { clearEmailSink, inspectEmailSink } from "../email.js";
import type { AppConfig } from "../config.js";
import type { WorkspaceData } from "../schema.js";

// Real-PostgreSQL regressions for the health-data boundary of coach tokens
// (release audit H-01, H-02, H-05). Apple Watch summaries are derived from
// HealthKit: no coach token, read or full, may read them, and a full-access
// edit may never add, change or remove them.

const { Pool } = pg;
const databaseUrl = process.env.TEST_DATABASE_URL;
const testDir = dirname(fileURLToPath(import.meta.url));
const suffix = randomUUID().replaceAll("-", "");
const schema = `forma_coach_health_${suffix}`;
const appOrigin = "https://coach-health.forma.test";
const workerSecret = `coach-health-worker-secret-${suffix}`;
const config: AppConfig = {
  environment: "test",
  appOrigin,
  authSecret: `coach-health-auth-secret-${suffix}`,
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

/** Every key a Watch summary can carry, and the summary key itself. */
const HEALTH_KEYS = [
  "watch",
  "elapsedSeconds",
  "averageHeartRate",
  "maxHeartRate",
  "activeEnergyKcal",
];

const gateway = (ip = "203.0.113.9") => ({
  "x-forma-worker-secret": workerSecret,
  "x-forma-client-ip": ip,
});

before(async () => {
  if (!databaseUrl || !adminPool || !pool)
    throw new Error(
      "TEST_DATABASE_URL is required; coach health tests require real PostgreSQL.",
    );
  await adminPool.query(`CREATE SCHEMA ${schema}`);
  const migrationsDir = join(testDir, "..", "migrations");
  for (const name of (await readdir(migrationsDir))
    .filter((entry) => entry.endsWith(".sql"))
    .sort())
    await pool.query(await readFile(join(migrationsDir, name), "utf8"));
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

type Member = { cookie: string; memberRef: string };
type Ack = { data: WorkspaceData; revision: number; updatedAt: string };

async function registerMember(name: string): Promise<Member> {
  assert.ok(app);
  const email = `${name.toLowerCase()}-${suffix}@example.test`;
  const ip = `198.51.100.${(ipCounter += 1)}`;
  const headers = {
    ...gateway(ip),
    origin: appOrigin,
    "content-type": "application/json",
  };
  const signup = await app.inject({
    method: "POST",
    url: "/api/auth/sign-up/email",
    headers,
    payload: { name, email, password },
  });
  assert.ok([200, 201].includes(signup.statusCode), signup.body);
  const message = inspectEmailSink()
    .filter((item) => item.kind === "verify-email" && item.email === email)
    .at(-1);
  assert.ok(message);
  const link = new URL(message.url);
  const verified = await app.inject({
    method: "GET",
    url: `${link.pathname}${link.search}`,
    headers: gateway(ip),
  });
  assert.ok([200, 302].includes(verified.statusCode), verified.body);
  const signin = await app.inject({
    method: "POST",
    url: "/api/auth/sign-in/email",
    headers,
    payload: { email, password, rememberMe: true },
  });
  assert.equal(signin.statusCode, 200, signin.body);
  const setCookie = signin.headers["set-cookie"];
  const cookie = (Array.isArray(setCookie) ? setCookie : [setCookie])
    .filter((value): value is string => typeof value === "string")
    .find((value) => /session_token=/i.test(value))!
    .split(";", 1)[0];
  const session = await app.inject({
    method: "GET",
    url: "/api/auth/get-session",
    headers: { ...gateway(ip), cookie },
  });
  assert.equal(session.statusCode, 200, session.body);
  return { cookie, memberRef: session.json().user.id as string };
}

const asMember = (member: Member) => ({
  ...gateway(),
  origin: appOrigin,
  cookie: member.cookie,
  "x-forma-member": member.memberRef,
});

async function mint(member: Member, scope: "read" | "full") {
  assert.ok(app);
  const response = await app.inject({
    method: "POST",
    url: "/api/account/coach-tokens",
    headers: { ...asMember(member), "content-type": "application/json" },
    payload: { label: `Health ${scope}`, scope },
  });
  assert.equal(response.statusCode, 201, response.body);
  return `Bearer ${(response.json() as { token: string }).token}`;
}

async function ownWorkspace(member: Member): Promise<Ack> {
  assert.ok(app);
  const response = await app.inject({
    method: "GET",
    url: "/api/workspace",
    headers: asMember(member),
  });
  assert.equal(response.statusCode, 200, response.body);
  return response.json() as Ack;
}

async function saveWorkspace(member: Member, payload: object): Promise<Ack> {
  assert.ok(app);
  const response = await app.inject({
    method: "PUT",
    url: "/api/workspace",
    headers: { ...asMember(member), "content-type": "application/json" },
    payload,
  });
  assert.equal(response.statusCode, 200, response.body);
  return response.json() as Ack;
}

async function coach(
  authorization: string,
  url: string,
  method: "GET" | "PATCH" = "GET",
  payload?: unknown,
) {
  assert.ok(app);
  return app.inject({
    method,
    url,
    headers: {
      ...gateway("203.0.113.150"),
      authorization,
      ...(payload === undefined ? {} : { "content-type": "application/json" }),
    },
    ...(payload === undefined ? {} : { payload: payload as object }),
  });
}

/** Fails if any health key appears anywhere in a JSON response body. */
function assertNoHealth(body: string, label: string) {
  for (const key of HEALTH_KEYS)
    assert.equal(
      body.includes(`"${key}"`),
      false,
      `${label} must not carry ${key}`,
    );
}

function finishedSession(id: string, minutesAgo: number, notes: string) {
  const now = Date.now();
  return {
    id,
    name: "Watch legs",
    startedAt: now - minutesAgo * 60_000 - 3_600_000,
    notes,
    restSeconds: 90,
    restEnd: null,
    restPaused: null,
    date: new Date(now - minutesAgo * 60_000).toISOString(),
    duration: 3_000,
    exercises: [
      {
        exerciseId: "lunge",
        perSide: true,
        sets: [
          {
            weight: 12,
            reps: 18,
            sides: { left: 8, right: 10 },
            rpe: 8,
            done: true,
          },
        ],
      },
    ],
  };
}

const watch = {
  elapsedSeconds: 2_950,
  averageHeartRate: 131,
  maxHeartRate: 172,
  activeEnergyKcal: 412,
};

test("the coach summary never serialises a Watch summary or its fields", () => {
  const data = {
    version: 2,
    revision: 0,
    routines: [],
    history: [
      { ...finishedSession("summary-watch", 30, "note"), watch },
    ] as unknown as WorkspaceData["history"],
    active: null,
    profile: {
      name: "Member",
      goal: 3,
      restSeconds: 90,
      muted: false,
      fillSets: true,
    },
    schedule: [],
  } as unknown as WorkspaceData;
  const summary = JSON.stringify(coachSummary(data, 28));
  assert.ok(summary.includes("summary-watch"));
  assertNoHealth(summary, "coach summary");
});

test("no coach token reads Watch summaries, and a full-access edit keeps stored ones exactly", async () => {
  assert.ok(app && pool);
  clearEmailSink();
  const member = await registerMember("Heart");
  const full = await mint(member, "full");
  const reader = await mint(member, "read");

  // The member's own app saves two workouts, one with a Watch summary.
  const start = await ownWorkspace(member);
  const withWatch = {
    ...finishedSession(`heart-a-${suffix}`, 120, "Watch on"),
    watch,
  };
  const withoutWatch = finishedSession(`heart-b-${suffix}`, 60, "No watch");
  const stored = await saveWorkspace(member, {
    expectedRevision: start.revision,
    operationId: `heart-own-${suffix}`,
    data: { ...start.data, history: [withWatch, withoutWatch] },
  });
  assert.deepEqual(stored.data.history[0].watch, watch);

  // H-01: neither scope's reads carry the summary, on any bearer route.
  for (const authorization of [reader, full]) {
    const summary = await coach(authorization, "/api/coach/workspace?days=365");
    assert.equal(summary.statusCode, 200, summary.body);
    assert.equal(summary.json().sessions.length, 2);
    assertNoHealth(summary.body, "GET /api/coach/workspace");
  }
  // H-05: a read token still cannot reach the whole workspace at all.
  const readerData = await coach(reader, "/api/coach/workspace/data");
  assert.equal(readerData.statusCode, 403, readerData.body);
  assertNoHealth(readerData.body, "read-scope GET data");

  const fullRead = await coach(full, "/api/coach/workspace/data");
  assert.equal(fullRead.statusCode, 200, fullRead.body);
  assertNoHealth(fullRead.body, "GET /api/coach/workspace/data");
  const coachView = fullRead.json() as Ack;
  // Everything else is exactly what the member's app loads.
  assert.equal(coachView.revision, stored.revision);
  assert.deepEqual(coachView.data, {
    ...stored.data,
    history: stored.data.history.map((session) => {
      const copy: Record<string, unknown> = { ...session };
      delete copy.watch;
      return copy;
    }),
  });

  // H-02: GET (without summaries), edit, PATCH back: the summary survives.
  const roundTrip = {
    expectedRevision: coachView.revision,
    operationId: `heart-coach-roundtrip-${suffix}`,
    changes: {
      history: coachView.data.history.map((session) => ({
        ...session,
        notes: `${session.notes} (coach reviewed)`,
      })),
    },
  };
  const edited = await coach(
    full,
    "/api/coach/workspace/data",
    "PATCH",
    roundTrip,
  );
  assert.equal(edited.statusCode, 200, edited.body);
  assert.equal(edited.json().replayed, false);
  assertNoHealth(edited.body, "PATCH response");
  let after = await ownWorkspace(member);
  assert.deepEqual(
    after.data.history.map((session) => session.notes),
    ["Watch on (coach reviewed)", "No watch (coach reviewed)"],
  );
  assert.deepEqual(after.data.history[0].watch, watch);
  assert.equal(after.data.history[1].watch, undefined);

  // A lost acknowledgement retried with the same body replays, it does not
  // collide with its own operation id.
  const retried = await coach(
    full,
    "/api/coach/workspace/data",
    "PATCH",
    roundTrip,
  );
  assert.equal(retried.statusCode, 200, retried.body);
  assert.equal(retried.json().replayed, true);
  assert.equal(retried.json().revision, after.revision);

  // A coach cannot fabricate, change or attach summaries: supplied ones are
  // ignored and the stored ones are re-attached by session id.
  const forged = { ...watch, averageHeartRate: 60, maxHeartRate: 61 };
  const added = {
    ...finishedSession(`heart-c-${suffix}`, 10, "Coach logged"),
    watch: forged,
  };
  const forging = await coach(full, "/api/coach/workspace/data", "PATCH", {
    expectedRevision: after.revision,
    operationId: `heart-coach-forge-${suffix}`,
    changes: {
      history: [
        { ...after.data.history[0], watch: forged },
        { ...after.data.history[1], watch: forged },
        added,
      ],
    },
  });
  assert.equal(forging.statusCode, 200, forging.body);
  after = await ownWorkspace(member);
  assert.equal(after.data.history.length, 3);
  assert.deepEqual(after.data.history[0].watch, watch);
  assert.equal(after.data.history[1].watch, undefined);
  assert.equal(after.data.history[2].watch, undefined);

  // Finished workouts follow one time rule regardless of how they were logged.
  const [watched, plain, third] = after.data.history;
  const bare = (session: (typeof after.data.history)[number]) => {
    const copy: Record<string, unknown> = { ...session };
    delete copy.watch;
    return copy;
  };
  const refusals: [string, unknown[]][] = [
    [
      "id swap",
      [
        { ...bare(plain), id: watched.id },
        { ...bare(watched), id: plain.id },
        third,
      ],
    ],
    [
      "new date",
      [{ ...bare(watched), date: "2020-01-01T00:00:00.000Z" }, plain, third],
    ],
    [
      "new fractional date",
      [
        { ...bare(watched), date: watched.date.replace(/Z$/, "1Z") },
        plain,
        third,
      ],
    ],
    [
      "new start",
      [
        { ...bare(watched), startedAt: watched.startedAt - 86_400_000 },
        plain,
        third,
      ],
    ],
    ["new duration", [{ ...bare(watched), duration: 60 }, plain, third]],
    ["plain new date", [bare(watched), { ...plain, date: third.date }, third]],
    [
      "plain new start",
      [bare(watched), { ...plain, startedAt: third.startedAt }, third],
    ],
    ["plain new duration", [bare(watched), { ...plain, duration: 60 }, third]],
    [
      "rewritten workout",
      [
        {
          ...bare(watched),
          name: "Coach invented",
          date: "2020-01-01T00:00:00.000Z",
          duration: 60,
          notes: "rewritten",
        },
        plain,
        third,
      ],
    ],
  ];
  for (const [label, history] of refusals) {
    const refused = await coach(full, "/api/coach/workspace/data", "PATCH", {
      expectedRevision: after.revision,
      operationId: `heart-coach-${label.replaceAll(" ", "-")}-${suffix}`,
      changes: { history },
    });
    assert.equal(refused.statusCode, 400, `${label}: ${refused.body}`);
    assert.deepEqual(
      refused.json(),
      {
        error: "history_session_time_changed",
        message:
          "A coach tool cannot change the start time, date or duration of an existing logged workout.",
      },
      label,
    );
    assertNoHealth(refused.body, `${label} refusal`);
  }
  assert.deepEqual(await ownWorkspace(member), after, "nothing was written");

  // Name, notes and sets of a Watch workout stay editable; its summary stays.
  const retitled = await coach(full, "/api/coach/workspace/data", "PATCH", {
    expectedRevision: after.revision,
    operationId: `heart-coach-retitle-${suffix}`,
    changes: {
      history: [
        {
          ...bare(watched),
          name: "Watch legs, reviewed",
          notes: "Good",
          date: watched.date.replace(/Z$/, "0Z"),
        },
        plain,
        third,
      ],
    },
  });
  assert.equal(retitled.statusCode, 200, retitled.body);
  after = await ownWorkspace(member);
  assert.equal(after.data.history[0].name, "Watch legs, reviewed");
  assert.deepEqual(after.data.history[0].watch, watch);

  // Sections other than history leave the stored summaries untouched.
  const scheduleOnly = await coach(full, "/api/coach/workspace/data", "PATCH", {
    expectedRevision: after.revision,
    operationId: `heart-coach-schedule-${suffix}`,
    changes: { schedule: [1, 3] },
  });
  assert.equal(scheduleOnly.statusCode, 200, scheduleOnly.body);
  after = await ownWorkspace(member);
  assert.deepEqual(after.data.history[0].watch, watch);
  assert.deepEqual(after.data.schedule, [1, 3]);

  // Removing a workout (confirmed) removes its summary with it, nothing else.
  const removing = await coach(full, "/api/coach/workspace/data", "PATCH", {
    expectedRevision: after.revision,
    operationId: `heart-coach-remove-${suffix}`,
    changes: { history: after.data.history.slice(1) },
    removesSessions: 1,
  });
  assert.equal(removing.statusCode, 200, removing.body);
  after = await ownWorkspace(member);
  assert.deepEqual(
    after.data.history.map((session) => session.id),
    [`heart-b-${suffix}`, `heart-c-${suffix}`],
  );
  assert.equal(
    after.data.history.some((session) => session.watch !== undefined),
    false,
  );

  // Malformed history is still refused by the validator, not crashed on.
  const malformed = await coach(full, "/api/coach/workspace/data", "PATCH", {
    expectedRevision: after.revision,
    operationId: `heart-coach-malformed-${suffix}`,
    changes: { history: [null, 7, "x"] },
  });
  assert.equal(malformed.statusCode, 400, malformed.body);
  assert.equal(malformed.json().error, "invalid_workspace");
});

test("a coach history acknowledgement replays after a later member edit", async () => {
  const member = await registerMember("HistoryReplay");
  const full = await mint(member, "full");
  const start = await ownWorkspace(member);
  const session = finishedSession(`replay-${suffix}`, 30, "Member logged");
  const initial = await saveWorkspace(member, {
    expectedRevision: start.revision,
    operationId: `replay-start-${suffix}`,
    data: { ...start.data, history: [{ ...session, watch }] },
  });
  const edit = {
    expectedRevision: initial.revision,
    operationId: `replay-coach-${suffix}`,
    changes: { history: [{ ...session, notes: "Coach reviewed" }] },
  };
  const url = "/api/coach/workspace/data";
  const accepted = await coach(full, url, "PATCH", edit);
  assert.equal(accepted.statusCode, 200, accepted.body);
  const acknowledgement = accepted.json();
  assert.equal(acknowledgement.replayed, false);

  const reviewed = await ownWorkspace(member);
  const corrected = await saveWorkspace(member, {
    expectedRevision: reviewed.revision,
    operationId: `replay-member-correction-${suffix}`,
    data: {
      ...reviewed.data,
      history: [
        { ...reviewed.data.history[0], duration: session.duration + 60 },
      ],
    },
  });
  const retried = await coach(full, url, "PATCH", edit);
  assert.equal(retried.statusCode, 200, retried.body);
  assert.deepEqual(retried.json(), { ...acknowledgement, replayed: true });
  assertNoHealth(retried.body, "replayed acknowledgement");

  const stale = await coach(full, url, "PATCH", {
    ...edit,
    operationId: `replay-new-op-${suffix}`,
  });
  assert.equal(stale.statusCode, 409, stale.body);
  assert.equal(stale.json().error, "stale_revision");
  assertNoHealth(stale.body, "stale acknowledgement");
  assert.deepEqual(await ownWorkspace(member), corrected);
});
