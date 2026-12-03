import { createHash } from "node:crypto";
import type { Pool, PoolClient } from "pg";
import { freshData } from "../src/storage.js";
import type {
  WorkspaceAcknowledgement,
  WorkspaceData,
  WorkspaceRevision,
} from "./schema.js";
import {
  coachPatchSchema,
  workspaceDataSchema,
  workspacePutSchema,
} from "./schema.js";

export class WorkspaceConflict extends Error {
  constructor(
    message: string,
    readonly latest: WorkspaceAcknowledgement,
    readonly code: "stale_revision" | "operation_id_reused" = "stale_revision",
  ) {
    super(message);
    this.name = "WorkspaceConflict";
  }
}

export type WorkspaceIssue = { path: string; message: string };

export class InvalidWorkspace extends Error {
  constructor(
    message: string,
    /** Field-level reasons, returned to coach tools so they can fix a write. */
    readonly issues: WorkspaceIssue[] = [],
  ) {
    super(message);
    this.name = "InvalidWorkspace";
  }
}

/** A coach edit would discard the member's in-progress workout. */
export class UnconfirmedActiveRemoval extends Error {
  constructor() {
    super(
      "This change discards the workout in progress; confirm with removesActive: true.",
    );
    this.name = "UnconfirmedActiveRemoval";
  }
}

/** A coach edit would delete logged workouts without saying how many. */
export class UnconfirmedHistoryRemoval extends Error {
  constructor(readonly removed: number) {
    super(
      `This change removes ${removed} logged workout(s); confirm with removesSessions.`,
    );
    this.name = "UnconfirmedHistoryRemoval";
  }
}

export class HistorySessionTimeChanged extends Error {
  constructor() {
    super(
      "A coach tool cannot change the start time, date or duration of an existing logged workout.",
    );
    this.name = "HistorySessionTimeChanged";
  }
}

const MAX_WORKSPACE_BYTES = 20 * 1024 * 1024;

type WorkspaceRow = {
  data: WorkspaceData;
  revision: number;
  updated_at: string | Date;
};

function isoTimestamp(value: string | Date): string {
  return typeof value === "string" && value.includes("T")
    ? value
    : new Date(value).toISOString();
}

function asAcknowledgement(
  row: WorkspaceRow,
  validate = true,
): WorkspaceAcknowledgement {
  const revision = Number(row.revision);
  return {
    // Rows this transaction just wrote were validated before the write; only
    // reads returned to clients re-check stored data.
    data: validate ? workspaceDataSchema.parse(row.data) : row.data,
    revision,
    updatedAt: isoTimestamp(row.updated_at),
  };
}

function initialWorkspace(name?: string): WorkspaceData {
  const data = freshData();
  let safeName = "";
  if (typeof name === "string") {
    // Account names count code points; the shared workspace keeps its existing
    // UTF-16 length limit. A partial surrogate pair cannot be stored as JSONB.
    for (const character of name.trim()) {
      if (safeName.length + character.length > 50) break;
      safeName += character;
    }
  }
  data.profile.name = safeName || "Member";
  // The initial routines are useful starter content, but no training history
  // or achievements are invented for a new account.
  data.history = [];
  data.active = null;
  data.revision = 0;
  return workspaceDataSchema.parse(data);
}

function stableJson(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(stableJson).join(",")}]`;
  if (value && typeof value === "object") {
    const object = value as Record<string, unknown>;
    return `{${Object.keys(object)
      .sort()
      .map((key) => `${JSON.stringify(key)}:${stableJson(object[key])}`)
      .join(",")}}`;
  }
  return JSON.stringify(value);
}

// The revision inside a legacy backup is informational. Only the explicit
// expectedRevision participates in optimistic concurrency.
function legacyRequestHash(
  data: WorkspaceData,
  expectedRevision: number,
): string {
  const payload = { ...data, revision: 0 };
  return createHash("sha256")
    .update(stableJson({ data: payload, expectedRevision }))
    .digest("hex");
}

/**
 * Fingerprint of a validated member save. The strict validator rebuilds every
 * object in schema order, so plain JSON of the parsed value is already
 * canonical whatever key order the client sent; the recursive key sort above
 * cost more than validation itself on large workspaces. Operations recorded
 * before this change carry the legacy fingerprint, which is still accepted.
 */
function requestHash(
  data: WorkspaceData,
  expectedRevision: number,
): Fingerprint {
  return {
    current: createHash("sha256")
      .update(
        `v2:${JSON.stringify({ data: { ...data, revision: 0 }, expectedRevision })}`,
      )
      .digest("hex"),
    legacy: () => legacyRequestHash(data, expectedRevision),
  };
}

type Fingerprint = { current: string; legacy?: () => string };

/**
 * Roll back after an error. If even that fails, the connection is in an
 * unknown state: report it so the pool destroys it instead of reusing it.
 */
async function rollback(client: PoolClient): Promise<boolean> {
  try {
    await client.query("ROLLBACK");
    return false;
  } catch {
    return true;
  }
}

async function ensureWorkspace(
  client: PoolClient,
  userId: string,
  name?: string,
): Promise<void> {
  await client.query(
    `INSERT INTO member_workspace (owner_id, data, revision, updated_at)
     VALUES ($1, $2::jsonb, 0, clock_timestamp())
     ON CONFLICT (owner_id) DO NOTHING`,
    [userId, JSON.stringify(initialWorkspace(name))],
  );
}

async function readWorkspaceRow(
  client: PoolClient | Pool,
  userId: string,
  lock = false,
): Promise<WorkspaceRow | undefined> {
  const result = await client.query<WorkspaceRow>(
    `SELECT data, revision,
            to_char(updated_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS updated_at
       FROM member_workspace
      WHERE owner_id = $1${lock ? " FOR UPDATE" : ""}`,
    [userId],
  );
  return result.rows[0];
}

async function selectWorkspace(
  client: PoolClient,
  userId: string,
  lock = false,
  validate = true,
): Promise<WorkspaceAcknowledgement> {
  const row = await readWorkspaceRow(client, userId, lock);
  if (!row) throw new Error("Workspace row was not created.");
  return asAcknowledgement(row, validate);
}

export async function getWorkspace(
  pool: Pool,
  userId: string,
  name?: string,
): Promise<WorkspaceAcknowledgement> {
  // An established workspace is a single consistent, owner-filtered row.
  // Keep initialization transactional for concurrent first visits, without
  // rebuilding starter data or issuing an INSERT on every ordinary read.
  const existing = await readWorkspaceRow(pool, userId);
  if (existing) return asAcknowledgement(existing);
  const client = await pool.connect();
  let broken = false;
  try {
    await client.query("BEGIN");
    await ensureWorkspace(client, userId, name);
    const workspace = await selectWorkspace(client, userId);
    await client.query("COMMIT");
    return workspace;
  } catch (error) {
    broken = await rollback(client);
    throw error;
  } finally {
    client.release(broken);
  }
}

/**
 * The member's current revision and save time, without the workspace. A
 * client that already holds this revision has nothing to download. A member
 * with no workspace yet gets one, exactly as a full read would create it.
 */
export async function getWorkspaceRevision(
  pool: Pool,
  userId: string,
  name?: string,
): Promise<WorkspaceRevision> {
  const result = await pool.query<Omit<WorkspaceRow, "data">>(
    `SELECT revision,
            to_char(updated_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS updated_at
       FROM member_workspace
      WHERE owner_id = $1`,
    [userId],
  );
  const row = result.rows[0];
  if (row)
    return {
      revision: Number(row.revision),
      updatedAt: isoTimestamp(row.updated_at),
    };
  const created = await getWorkspace(pool, userId, name);
  return { revision: created.revision, updatedAt: created.updatedAt };
}

type WriteRequest = {
  operationId: string;
  /** Fingerprint of the caller's payload, for idempotent retries. */
  hash: Fingerprint;
  expectedRevision: number;
  /** Produces the validated next workspace from the locked current one. */
  build: (current: WorkspaceData) => WorkspaceData;
  /** Runs inside the transaction before anything is replayed or written. */
  guard?: (client: PoolClient) => Promise<void>;
  /**
   * Read the stored data back for the acknowledgement. Callers that only need
   * the new revision skip sending up to 20 MiB back from PostgreSQL.
   */
  returnData?: boolean;
};

export type WriteGuard = (client: PoolClient) => Promise<void>;

type WriteResult =
  | {
      replayed: false;
      revision: number;
      updatedAt: string;
      /** The stored data; only read back when the caller asked for it. */
      data?: WorkspaceData;
    }
  | { replayed: true; revision: number; updatedAt: string };

/**
 * The one write path for a member workspace: lock the row, replay a repeated
 * operation, refuse a stale revision, then store the next version. Member
 * saves and coach edits both go through here.
 */
async function writeWorkspace(
  pool: Pool,
  userId: string,
  memberName: string | undefined,
  {
    operationId,
    hash,
    expectedRevision,
    build,
    guard,
    returnData = true,
  }: WriteRequest,
): Promise<WriteResult> {
  const client = await pool.connect();
  let broken = false;
  try {
    await client.query("BEGIN");
    // Lock first; the starter workspace (fresh data, validated and serialised)
    // is only built for a member's very first write, not for every save.
    if (!(await readWorkspaceRow(client, userId, true)))
      await ensureWorkspace(client, userId, memberName);
    // Validated only if it is returned to the client in a conflict below.
    const locked = await selectWorkspace(client, userId, true, false);
    // e.g. the coach token is still active, checked under this transaction.
    if (guard) await guard(client);
    const latest = () => ({
      ...locked,
      data: workspaceDataSchema.parse(locked.data),
    });

    const prior = await client.query<{
      request_hash: string;
      acknowledgement: Pick<WorkspaceAcknowledgement, "revision" | "updatedAt">;
    }>(
      `SELECT request_hash, acknowledgement
         FROM member_workspace_operations
        WHERE owner_id = $1 AND operation_id = $2`,
      [userId, operationId],
    );
    if (prior.rows[0]) {
      const recorded = prior.rows[0].request_hash;
      // nosemgrep: ajinabraham.njsscan.crypto.timing_attack_node.node_timing_attack -- idempotency hash of the member's own payload, not a secret
      if (recorded !== hash.current && recorded !== hash.legacy?.()) {
        throw new WorkspaceConflict(
          "operationId was already used for a different workspace update.",
          latest(),
          "operation_id_reused",
        );
      }
      const acknowledgement = prior.rows[0].acknowledgement;
      await client.query("COMMIT");
      return { replayed: true, ...acknowledgement };
    }

    if (locked.revision !== expectedRevision) {
      throw new WorkspaceConflict(
        "Workspace changed since it was loaded.",
        latest(),
      );
    }

    const nextRevision = locked.revision + 1;
    if (nextRevision > 2_147_483_647)
      throw new InvalidWorkspace("Workspace revision limit reached.");
    const saved: WorkspaceData = {
      ...build(locked.data),
      revision: nextRevision,
    };
    const updated = await client.query<WorkspaceRow>(
      `UPDATE member_workspace
          SET data = $2::jsonb,
              revision = $3,
              updated_at = GREATEST(clock_timestamp(), updated_at + interval '1 microsecond')
        WHERE owner_id = $1
        RETURNING ${returnData ? "data, " : ""}revision,
                  to_char(updated_at AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS.US"Z"') AS updated_at`,
      [userId, JSON.stringify(saved), nextRevision],
    );
    const row = updated.rows[0];
    const acknowledgement = {
      revision: Number(row.revision),
      updatedAt: isoTimestamp(row.updated_at),
    };
    await client.query(
      `INSERT INTO member_workspace_operations
         (owner_id, operation_id, request_hash, acknowledgement)
       VALUES ($1, $2, $3, $4::jsonb)`,
      [
        userId,
        operationId,
        hash.current,
        JSON.stringify({
          revision: acknowledgement.revision,
          updatedAt: acknowledgement.updatedAt,
        }),
      ],
    );
    // The client sends the same payload when retrying an operation, so only
    // revision/time metadata is needed to reconstruct the original response.
    // Keep a bounded retry window. An expired operation can only receive a
    // stale-revision 409; it cannot reapply to newer state.
    await client.query(
      `DELETE FROM member_workspace_operations
        WHERE owner_id = $1
          AND (
            created_at < clock_timestamp() - interval '30 days'
            OR operation_id IN (
              SELECT operation_id
                FROM member_workspace_operations
               WHERE owner_id = $1
               ORDER BY created_at DESC, operation_id DESC
               OFFSET 1000
            )
          )`,
      [userId],
    );
    await client.query("COMMIT");
    return returnData
      ? { replayed: false, ...acknowledgement, data: row.data }
      : { replayed: false, ...acknowledgement };
  } catch (error) {
    broken = await rollback(client);
    throw error;
  } finally {
    client.release(broken);
  }
}

export async function putWorkspace(
  pool: Pool,
  userId: string,
  memberName: string | undefined,
  input: unknown,
): Promise<WorkspaceAcknowledgement>;
export async function putWorkspace(
  pool: Pool,
  userId: string,
  memberName: string | undefined,
  input: unknown,
  options: { minimal: true },
): Promise<WorkspaceRevision>;
export async function putWorkspace(
  pool: Pool,
  userId: string,
  memberName: string | undefined,
  input: unknown,
  options: { minimal?: boolean } = {},
): Promise<WorkspaceAcknowledgement | WorkspaceRevision> {
  const parsed = workspacePutSchema.safeParse(input);
  if (!parsed.success)
    throw new InvalidWorkspace("Workspace payload is invalid.");

  const { expectedRevision, operationId } = parsed.data;
  // workspacePutSchema already ran the full workspace validator.
  const incoming = parsed.data.data;
  if (Buffer.byteLength(JSON.stringify(incoming), "utf8") > MAX_WORKSPACE_BYTES)
    throw new InvalidWorkspace("Workspace data exceeds 20 MiB.");
  const minimal = options.minimal === true;
  // The same locked, revision-checked, idempotent write either way; a minimal
  // acknowledgement only leaves the data the client just sent out of the reply.
  const result = await writeWorkspace(pool, userId, memberName, {
    operationId,
    hash: requestHash(incoming, expectedRevision),
    expectedRevision,
    build: () => incoming,
    returnData: !minimal,
  });
  if (minimal)
    return { revision: result.revision, updatedAt: result.updatedAt };
  if (!result.replayed && result.data !== undefined)
    return {
      data: result.data,
      revision: result.revision,
      updatedAt: result.updatedAt,
    };
  return {
    data: { ...incoming, revision: result.revision },
    revision: result.revision,
    updatedAt: result.updatedAt,
  };
}

/** The workspace sections a coach edit may replace, each as a whole. */
export const COACH_SECTIONS = [
  "routines",
  "history",
  "active",
  "profile",
  "schedule",
] as const;

type HistoryEntry = {
  id: string;
  startedAt: number;
  date: string;
  duration: number;
  watch?: unknown;
};

/** Remove a Watch summary without mutating the history entry. */
export function withoutWatch(entry: unknown): unknown {
  if (
    !entry ||
    typeof entry !== "object" ||
    Array.isArray(entry) ||
    !Object.hasOwn(entry, "watch")
  )
    return entry;
  const copy = { ...entry } as Record<string, unknown>;
  delete copy.watch;
  return copy;
}

/** The workspace validates UTC ISO dates, including fractional seconds. */
function canonicalHistoryDate(date: string): string {
  const decimal = date.indexOf(".");
  if (decimal < 0) return date;
  let end = date.length - 1;
  while (date[end - 1] === "0") end--;
  if (end === decimal + 1) end--;
  return `${date.slice(0, end)}Z`;
}

function issuesOf(error: {
  issues: { path: PropertyKey[]; message: string }[];
}) {
  return error.issues.slice(0, 10).map((issue) => ({
    path: issue.path.map(String).join("."),
    message: issue.message,
  }));
}

/**
 * Apply a coach edit: each section named in `changes` replaces the stored
 * section; everything else is kept. The merged workspace passes the same
 * strict validator as a member save. Dropping logged workouts must be
 * confirmed with their exact count, so a tool that only read the recent
 * summary cannot erase older history by accident.
 */
export async function patchWorkspace(
  pool: Pool,
  userId: string,
  memberName: string | undefined,
  input: unknown,
  guard?: WriteGuard,
): Promise<{ revision: number; updatedAt: string; replayed: boolean }> {
  const parsed = coachPatchSchema.safeParse(input);
  if (!parsed.success)
    throw new InvalidWorkspace(
      "Send expectedRevision, operationId and changes with at least one of: routines, history, active, profile, schedule.",
      issuesOf(parsed.error),
    );
  const {
    expectedRevision,
    operationId,
    changes: requestedChanges,
    removesSessions,
    removesActive,
  } = parsed.data;
  // Old acknowledgements used the submitted edit without Watch summaries as
  // their fingerprint. Keep it independent of any data on the locked row.
  const changes = Array.isArray(requestedChanges.history)
    ? {
        ...requestedChanges,
        history: requestedChanges.history.map(withoutWatch),
      }
    : requestedChanges;
  const hash = createHash("sha256")
    .update(
      stableJson({
        coach: true,
        changes,
        removesSessions: removesSessions ?? null,
        // Only part of the fingerprint when sent, so operations recorded
        // before the flag existed still replay.
        ...(removesActive === undefined ? {} : { removesActive }),
        expectedRevision,
      }),
    )
    .digest("hex");
  const result = await writeWorkspace(pool, userId, memberName, {
    operationId,
    hash: { current: hash },
    expectedRevision,
    guard,
    // A coach edit reports only the new revision.
    returnData: false,
    build(current) {
      const merged: Record<string, unknown> = { ...current };
      for (const section of COACH_SECTIONS)
        if (Object.hasOwn(changes, section)) merged[section] = changes[section];
      const checked = workspaceDataSchema.safeParse(merged);
      if (!checked.success)
        throw new InvalidWorkspace(
          "The edited workspace is invalid.",
          issuesOf(checked.error),
        );
      const next = checked.data;
      const history: HistoryEntry[] = next.history;
      const previousHistory: HistoryEntry[] = current.history;
      const kept = new Map(history.map((session) => [session.id, session]));
      if (Array.isArray(changes.history)) {
        // This only runs for a new write after the replay and revision checks.
        // Every retained workout has the same rule, so a refusal reveals no
        // information about whether a session carries a Watch summary.
        for (const previous of previousHistory) {
          const session = kept.get(previous.id);
          if (!session) continue;
          if (
            session.startedAt !== previous.startedAt ||
            session.duration !== previous.duration ||
            (session.date !== previous.date &&
              canonicalHistoryDate(session.date) !==
                canonicalHistoryDate(previous.date))
          )
            throw new HistorySessionTimeChanged();
          if (previous.watch !== undefined) session.watch = previous.watch;
        }
      }
      if (Buffer.byteLength(JSON.stringify(next), "utf8") > MAX_WORKSPACE_BYTES)
        throw new InvalidWorkspace("Workspace data exceeds 20 MiB.");
      const removed = previousHistory.filter(
        (session) => !kept.has(session.id),
      ).length;
      if (removed > 0 && removesSessions !== removed)
        throw new UnconfirmedHistoryRemoval(removed);
      // A workout in progress may hold completed sets that exist nowhere
      // else. Ending or replacing it from a tool needs explicit confirmation;
      // finishing it into history keeps its id and is not a removal.
      const discarded =
        current.active !== null &&
        next.active?.id !== current.active.id &&
        !kept.has(current.active.id);
      if (discarded && removesActive !== true)
        throw new UnconfirmedActiveRemoval();
      return next;
    },
  });
  return {
    revision: result.revision,
    updatedAt: result.updatedAt,
    replayed: result.replayed,
  };
}

export function parseWorkspace(value: unknown): WorkspaceData {
  const parsed = workspaceDataSchema.safeParse(value);
  if (!parsed.success) throw new InvalidWorkspace("Workspace data is invalid.");
  return parsed.data;
}

/**
 * The member's stored workspace exactly as saved, for export. It is not
 * re-validated: a backup must still be downloadable if a later release
 * tightens a bound that older stored data does not meet.
 */
export async function exportWorkspace(
  pool: Pool,
  userId: string,
  name?: string,
): Promise<unknown> {
  const row = await readWorkspaceRow(pool, userId);
  if (row) return row.data;
  return (await getWorkspace(pool, userId, name)).data;
}
