import { createHmac, randomBytes, timingSafeEqual } from "node:crypto";
import type { Pool, PoolClient } from "pg";
import { dateKey, estimatedOneRM, exerciseById } from "../src/data.js";
import { sideReps, tracksLoadReps } from "../src/exerciseMetrics.js";
import type { WorkspaceData } from "./schema.js";

/**
 * Coach tokens let a member hand a coaching tool (a script, an AI assistant)
 * a credential for their training data. A `read` token reads the training
 * summary only. A `full` token also reads the whole workspace and edits any
 * part of it (routines, workouts, history, profile, schedule). No token can
 * reach the account itself: email, password, sessions, 2-step verification,
 * other tokens and account deletion stay behind the member's own sign-in.
 * The plaintext token is shown once; PostgreSQL stores only an HMAC digest
 * under the server auth secret, so a database read yields no usable credential.
 */

export const COACH_TOKEN_PREFIX = "forma_coach_";
/** Tokens expire so a forgotten copy stops working on its own. */
export const COACH_TOKEN_LIFETIME_DAYS = 90;
/** Enough for one tool per device without becoming a token farm. */
export const MAX_ACTIVE_COACH_TOKENS = 5;
/**
 * `last_used_at` is refreshed at most once per this window. Recording every
 * request would rewrite the token row on each read; the window keeps the
 * "last used" signal accurate to a few minutes at a fraction of the writes.
 */
export const COACH_LAST_USED_INTERVAL_SECONDS = 5 * 60;
/** Default and maximum window of history returned to a coach. */
export const DEFAULT_SUMMARY_DAYS = 28;
export const MAX_SUMMARY_DAYS = 365;
export const MAX_SUMMARY_SESSIONS = 200;
export const COACH_SCOPES = ["read", "full"] as const;
export type CoachScope = (typeof COACH_SCOPES)[number];
const MAX_NOTE_CHARS = 1000;

const TOKEN_PATTERN = /^forma_coach_[A-Za-z0-9_-]{43}$/;
const ID_PATTERN = /^[A-Za-z0-9_-]{22}$/;
// Mirrors the profile-name rule: no control, format or separator characters.
const LABEL_FORBIDDEN =
  /[\p{Cc}\p{Cf}\p{Cs}\p{Co}\p{Cn}\p{Default_Ignorable_Code_Point}\u2028\u2029\u2800\u3164]/u;

export type CoachTokenRecord = {
  id: string;
  label: string;
  scope: CoachScope;
  createdAt: string;
  expiresAt: string;
  lastUsedAt: string | null;
};

export class CoachTokenLimit extends Error {
  constructor() {
    super("Too many active coach tokens.");
    this.name = "CoachTokenLimit";
  }
}

/** The token that authorised a write was revoked or expired before it committed. */
export class CoachTokenInactive extends Error {
  constructor() {
    super("Coach token is no longer active.");
    this.name = "CoachTokenInactive";
  }
}

export class InvalidCoachTokenScope extends Error {
  constructor() {
    super("Coach token scope is invalid.");
    this.name = "InvalidCoachTokenScope";
  }
}

/** Absent means read-only: widening access is always an explicit choice. */
export function normaliseCoachScope(value: unknown): CoachScope {
  if (value === undefined) return "read";
  if (value === "read" || value === "full") return value;
  throw new InvalidCoachTokenScope();
}

export class InvalidCoachTokenLabel extends Error {
  constructor() {
    super("Coach token label is invalid.");
    this.name = "InvalidCoachTokenLabel";
  }
}

export function coachTokenDigest(token: string, secret: string): string {
  return createHmac("sha256", secret)
    .update(`coach-token:${token}`)
    .digest("hex");
}

export function isCoachTokenId(value: unknown): value is string {
  return typeof value === "string" && ID_PATTERN.test(value);
}

/** Accepts only `Bearer <token>` with the FORMA token shape; anything else is unauthenticated. */
export function bearerCoachToken(header: unknown): string | null {
  const value = Array.isArray(header) ? header[0] : header;
  if (typeof value !== "string" || value.length > 120) return null;
  const match = /^Bearer\s+(\S+)$/.exec(value.trim());
  if (!match || !TOKEN_PATTERN.test(match[1])) return null;
  return match[1];
}

export function normaliseCoachLabel(value: unknown): string {
  if (typeof value !== "string") throw new InvalidCoachTokenLabel();
  const label = value.trim();
  const length = [...label].length;
  if (length < 1 || length > 60 || LABEL_FORBIDDEN.test(label))
    throw new InvalidCoachTokenLabel();
  return label;
}

type TokenRow = {
  id: string;
  label: string;
  scope: CoachScope;
  created_at: Date;
  expires_at: Date;
  last_used_at: Date | null;
};

function asRecord(row: TokenRow): CoachTokenRecord {
  return {
    id: row.id,
    label: row.label,
    scope: row.scope === "full" ? "full" : "read",
    createdAt: new Date(row.created_at).toISOString(),
    expiresAt: new Date(row.expires_at).toISOString(),
    lastUsedAt: row.last_used_at
      ? new Date(row.last_used_at).toISOString()
      : null,
  };
}

export async function listCoachTokens(
  pool: Pool,
  userId: string,
): Promise<CoachTokenRecord[]> {
  const result = await pool.query<TokenRow>(
    `SELECT id, label, scope, created_at, expires_at, last_used_at
       FROM member_coach_token
      WHERE owner_id = $1
        AND revoked_at IS NULL
        AND expires_at > clock_timestamp()
      ORDER BY created_at DESC`,
    [userId],
  );
  return result.rows.map(asRecord);
}

/**
 * Mint a token for the authenticated member. The returned `token` is the only
 * copy that will ever exist in plaintext.
 */
export async function issueCoachToken(
  pool: Pool,
  secret: string,
  userId: string,
  labelInput: unknown,
  scopeInput?: unknown,
): Promise<{ token: string; record: CoachTokenRecord }> {
  const label = normaliseCoachLabel(labelInput);
  const scope = normaliseCoachScope(scopeInput);
  const token = `${COACH_TOKEN_PREFIX}${randomBytes(32).toString("base64url")}`;
  const id = randomBytes(16).toString("base64url");
  const client = await pool.connect();
  let broken = false;
  try {
    await client.query("BEGIN");
    // Serialise per member so two concurrent requests cannot exceed the cap.
    await client.query("SELECT pg_advisory_xact_lock(hashtext($1))", [
      `coach-token:${userId}`,
    ]);
    const active = await client.query<{ count: string }>(
      `SELECT count(*)::text AS count FROM member_coach_token
        WHERE owner_id = $1 AND revoked_at IS NULL
          AND expires_at > clock_timestamp()`,
      [userId],
    );
    if (Number(active.rows[0]?.count ?? 0) >= MAX_ACTIVE_COACH_TOKENS)
      throw new CoachTokenLimit();
    const inserted = await client.query<TokenRow>(
      `INSERT INTO member_coach_token
         (id, owner_id, token_digest, label, scope, created_at, expires_at)
       VALUES ($1, $2, $3, $4, $6, clock_timestamp(),
               clock_timestamp() + make_interval(days => $5))
       RETURNING id, label, scope, created_at, expires_at, last_used_at`,
      [
        id,
        userId,
        coachTokenDigest(token, secret),
        label,
        COACH_TOKEN_LIFETIME_DAYS,
        scope,
      ],
    );
    await client.query("COMMIT");
    return { token, record: asRecord(inserted.rows[0]) };
  } catch (error) {
    // The original error is what the caller needs; a failed ROLLBACK only
    // means this connection must not go back to the pool.
    broken = await rollback(client);
    throw error;
  } finally {
    client.release(broken);
  }
}

/**
 * Roll back after an error. If even that fails, the connection is in an
 * unknown state: report it so the pool destroys it instead of reusing it
 * (the same rule as the workspace write path).
 */
async function rollback(client: PoolClient): Promise<boolean> {
  try {
    await client.query("ROLLBACK");
    return false;
  } catch {
    return true;
  }
}

/** Revokes one of the caller's own tokens; another member's ID is simply not found. */
export async function revokeCoachToken(
  pool: Pool,
  userId: string,
  id: string,
): Promise<boolean> {
  if (!isCoachTokenId(id)) return false;
  const result = await pool.query(
    `UPDATE member_coach_token
        SET revoked_at = clock_timestamp()
      WHERE owner_id = $1 AND id = $2 AND revoked_at IS NULL`,
    [userId, id],
  );
  return result.rowCount === 1;
}

/**
 * Resolve a presented token to its owner. Expired and revoked tokens resolve
 * to nothing, exactly like unknown ones. The digest lookup is an indexed
 * equality on random material; a constant-time compare of the stored digest
 * is kept anyway so the code path does not depend on index behaviour.
 *
 * This is a pure lookup: it writes nothing. The caller records use with
 * `touchCoachToken` only once the request has passed its scope and budget checks.
 */
export async function resolveCoachToken(
  pool: Pool,
  secret: string,
  token: string,
): Promise<{
  userId: string;
  memberName?: string;
  tokenId: string;
  scope: CoachScope;
} | null> {
  if (!TOKEN_PATTERN.test(token)) return null;
  const digest = coachTokenDigest(token, secret);
  const result = await pool.query<{
    id: string;
    owner_id: string;
    token_digest: string;
    scope: string;
    member_name: string | null;
  }>(
    `SELECT t.id, t.owner_id, t.token_digest, t.scope, u.name AS member_name
       FROM member_coach_token AS t
       JOIN "user" AS u ON u.id = t.owner_id
      WHERE t.token_digest = $1
        AND t.revoked_at IS NULL
        AND t.expires_at > clock_timestamp()`,
    [digest],
  );
  const row = result.rows[0];
  if (!row) return null;
  const stored = Buffer.from(row.token_digest.trim());
  const presented = Buffer.from(digest);
  if (stored.length !== presented.length || !timingSafeEqual(stored, presented))
    return null;
  return {
    userId: row.owner_id,
    memberName: row.member_name || undefined,
    tokenId: row.id,
    scope: row.scope === "full" ? "full" : "read",
  };
}

/**
 * Record that a token authorised a request. The WHERE clause is the write
 * condition: a row is rewritten only when it has never been used or was last
 * used more than COACH_LAST_USED_INTERVAL_SECONDS ago, so a burst of requests
 * leaves the row alone.
 */
export async function touchCoachToken(
  pool: Pool,
  tokenId: string,
): Promise<void> {
  await pool.query(
    `UPDATE member_coach_token
        SET last_used_at = clock_timestamp()
      WHERE id = $1
        AND (last_used_at IS NULL
             OR last_used_at < clock_timestamp() - make_interval(secs => $2))`,
    [tokenId, COACH_LAST_USED_INTERVAL_SECONDS],
  );
}

/**
 * Re-check the token's full access inside the caller's write transaction.
 * `FOR SHARE` makes a concurrent revocation (an UPDATE) wait until this
 * transaction commits, or makes this check see the revocation, so a token
 * revoked mid-upload cannot commit a write.
 */
export async function assertFullCoachTokenActive(
  client: PoolClient,
  userId: string,
  tokenId: string,
): Promise<void> {
  const result = await client.query(
    `SELECT 1 FROM member_coach_token
      WHERE id = $1 AND owner_id = $2
        AND scope = 'full'
        AND revoked_at IS NULL
        AND expires_at > clock_timestamp()
      FOR SHARE`,
    [tokenId, userId],
  );
  if (result.rowCount !== 1) throw new CoachTokenInactive();
}

const WEEKDAYS = [
  "Monday",
  "Tuesday",
  "Wednesday",
  "Thursday",
  "Friday",
  "Saturday",
  "Sunday",
];

type AnySet = {
  weight: number | "";
  reps: number | "";
  sides?: { left: number | ""; right: number | "" };
  rpe?: number | null;
  done: boolean;
  durationSeconds?: number | "";
  distanceMeters?: number | "";
};

function exerciseName(id: string): string {
  return exerciseById.get(id)?.name ?? id;
}

function compactSet(set: AnySet) {
  return {
    weight: set.weight,
    reps: set.reps,
    // Unilateral sets: reps is the total of both sides.
    ...(set.sides ? { sides: set.sides } : {}),
    ...(set.rpe != null ? { rpe: set.rpe } : {}),
    done: set.done,
    ...(set.durationSeconds !== undefined
      ? { durationSeconds: set.durationSeconds }
      : {}),
    ...(set.distanceMeters !== undefined
      ? { distanceMeters: set.distanceMeters }
      : {}),
  };
}

export function parseSummaryDays(value: unknown): number | null {
  if (value === undefined) return DEFAULT_SUMMARY_DAYS;
  if (typeof value !== "string" || !/^\d{1,3}$/.test(value)) return null;
  const days = Number(value);
  if (days < 1 || days > MAX_SUMMARY_DAYS) return null;
  return days;
}

/**
 * The coach view of a workspace: routines, recent sessions, personal bests and
 * weekly totals. It carries no email, member ID, revision or operation data.
 */
export function coachSummary(
  data: WorkspaceData,
  days = DEFAULT_SUMMARY_DAYS,
  now = Date.now(),
) {
  const since = now - days * 24 * 60 * 60 * 1000;
  const history = [...data.history].sort(
    (a, b) => Date.parse(b.date) - Date.parse(a.date),
  );
  const recent = history
    .filter((session) => Date.parse(session.date) >= since)
    .slice(0, MAX_SUMMARY_SESSIONS);

  const bests = new Map<
    string,
    { bestWeight: number; estimatedOneRM: number; lastPerformed: string }
  >();
  for (const session of history) {
    for (const entry of session.exercises) {
      const exercise = exerciseById.get(entry.exerciseId);
      if (!tracksLoadReps(exercise)) continue;
      for (const set of entry.sets as AnySet[]) {
        if (!set.done || typeof set.weight !== "number") continue;
        const reps = sideReps(set);
        const current = bests.get(entry.exerciseId) ?? {
          bestWeight: 0,
          estimatedOneRM: 0,
          lastPerformed: session.date,
        };
        current.bestWeight = Math.max(current.bestWeight, set.weight);
        if (reps >= 1 && reps <= 12)
          current.estimatedOneRM = Math.max(
            current.estimatedOneRM,
            Math.round(estimatedOneRM(set.weight, reps) * 10) / 10,
          );
        if (Date.parse(session.date) > Date.parse(current.lastPerformed))
          current.lastPerformed = session.date;
        bests.set(entry.exerciseId, current);
      }
    }
  }

  const weeks = new Map<string, { sessions: number; volume: number }>();
  for (const session of recent) {
    // Interpret the training date in the same Sydney calendar as the app.
    // UTC arithmetic on that date-only value avoids host-zone and DST shifts.
    const weekStart = new Date(`${dateKey(new Date(session.date))}T12:00:00Z`);
    weekStart.setUTCDate(
      weekStart.getUTCDate() - ((weekStart.getUTCDay() + 6) % 7),
    );
    const key = weekStart.toISOString().slice(0, 10);
    const week = weeks.get(key) ?? { sessions: 0, volume: 0 };
    week.sessions += 1;
    for (const entry of session.exercises) {
      if (!tracksLoadReps(exerciseById.get(entry.exerciseId))) continue;
      for (const set of entry.sets as AnySet[])
        if (
          set.done &&
          typeof set.weight === "number" &&
          typeof set.reps === "number"
        )
          week.volume += set.weight * set.reps;
    }
    weeks.set(key, week);
  }

  return {
    generatedAt: new Date(now).toISOString(),
    days,
    member: { name: data.profile.name, weeklyGoal: data.profile.goal },
    schedule: [...data.schedule].sort().map((day) => WEEKDAYS[day]),
    routines: data.routines.map((routine) => ({
      id: routine.id,
      name: routine.name,
      minutes: routine.minutes,
      level: routine.level,
      exercises: routine.exercises.map((item) => ({
        exerciseId: item.exerciseId,
        name: exerciseName(item.exerciseId),
        sets: item.sets,
        reps: item.reps,
        weight: item.weight,
        ...(item.durationSeconds !== undefined
          ? { durationSeconds: item.durationSeconds }
          : {}),
        ...(item.distanceMeters !== undefined
          ? { distanceMeters: item.distanceMeters }
          : {}),
      })),
    })),
    activeWorkout: data.active
      ? {
          name: data.active.name,
          startedAt: new Date(data.active.startedAt).toISOString(),
        }
      : null,
    sessions: recent.map((session) => ({
      id: session.id,
      name: session.name,
      routineId: session.routineId ?? null,
      date: session.date,
      durationSeconds: session.duration,
      notes: session.notes.slice(0, MAX_NOTE_CHARS),
      exercises: session.exercises.map((entry) => ({
        exerciseId: entry.exerciseId,
        name: exerciseName(entry.exerciseId),
        sets: (entry.sets as AnySet[]).map(compactSet),
      })),
    })),
    personalBests: [...bests.entries()]
      .map(([exerciseId, best]) => ({
        exerciseId,
        name: exerciseName(exerciseId),
        ...best,
      }))
      .sort((a, b) => a.name.localeCompare(b.name)),
    weekly: [...weeks.entries()]
      .sort(([a], [b]) => (a < b ? 1 : -1))
      .map(([weekStart, totals]) => ({ weekStart, ...totals })),
    totalSessions: history.length,
  };
}
