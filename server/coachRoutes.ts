import type { FastifyInstance, FastifyReply, FastifyRequest } from "fastify";
import type { Pool, PoolClient } from "pg";
import {
  bearerCoachToken,
  coachSummary,
  assertCoachTokenActive,
  CoachTokenInactive,
  CoachTokenLimit,
  InvalidCoachTokenLabel,
  InvalidCoachTokenScope,
  isCoachTokenId,
  issueCoachToken,
  listCoachTokens,
  normaliseCoachLabel,
  normaliseCoachScope,
  parseSummaryDays,
  resolveCoachToken,
  revokeCoachToken,
  touchCoachToken,
} from "./coachTokens.js";
import type { CoachScope } from "./coachTokens.js";
import { consumeBudget, throttleKey } from "./throttle.js";
import {
  getWorkspace,
  InvalidWorkspace,
  patchWorkspace,
  UnconfirmedActiveRemoval,
  UnconfirmedHistoryRemoval,
  WorkspaceConflict,
} from "./workspace.js";
import type { RequireMember } from "./workspaceRoutes.js";
import { selectableExercises } from "../src/data.js";
import { matchesExercise } from "../src/catalog/search.js";
import { metricFields } from "../src/exerciseMetrics.js";
import { defaultPerSide, sideLabel } from "../src/routineProgramming.js";

/** Failed bearer presentations tolerated per client IP in a 15-minute window. */
export const COACH_FAILURE_LIMIT = 20;
export const COACH_FAILURE_SCOPE = "coach-token-failure";
/** Successful reads allowed per token per hour; a coach polls, it does not stream. */
export const COACH_READ_LIMIT = 120;
export const COACH_READ_SCOPE = "coach-token-read";
/** Edits allowed per full-access token per hour. */
export const COACH_WRITE_LIMIT = 60;
export const COACH_WRITE_SCOPE = "coach-token-write";
/**
 * Edits allowed across all of one member's tokens per hour. Below five tokens
 * x 60, on purpose: extra tokens must not multiply a member's write budget.
 */
export const COACH_MEMBER_WRITE_LIMIT = 120;
export const COACH_MEMBER_WRITE_SCOPE = "coach-member-write";
/** Well-formed mint attempts per member per hour, refused or not. */
export const COACH_MINT_LIMIT = 10;
export const COACH_MINT_SCOPE = "coach-token-mint";
export const COACH_DATA_PATH = "/api/coach/workspace/data";
const MAX_EXERCISE_RESULTS = 100;

// --- Health-data boundary --------------------------------------------------
//
// A history entry's `watch` field is what an Apple Watch measured during that
// workout (heart rate, active energy), derived from HealthKit. It is health
// information: no coach token, read or full, may read it, and a coach edit may
// never add, change, remove or move it (onto another workout, or by re-timing
// its workout). Deleting the whole workout, confirmed, removes it with the
// workout. Only the member's own app writes it.

type HistoryEntry = Record<string, unknown> & { id?: unknown; watch?: unknown };

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}

/** A copy of one history entry without its Watch summary. */
function withoutWatch(entry: unknown): unknown {
  if (!isRecord(entry) || !Object.hasOwn(entry, "watch")) return entry;
  const copy: HistoryEntry = { ...entry };
  delete copy.watch;
  return copy;
}

/**
 * A coach edit body with every client-supplied Watch summary removed from
 * `changes.history`. Entries are copied, so the parsed request body is left
 * alone; `history` is that copied array (or null when the edit does not
 * replace history), into which `restoreStoredWatch` puts the stored ones back.
 * The idempotency fingerprint is taken from this body, so a retry hashes the
 * same whatever summaries the tool sent or the store holds.
 */
function withoutCoachWatch(body: unknown): {
  body: unknown;
  history: unknown[] | null;
} {
  if (!isRecord(body) || !isRecord(body.changes))
    return { body, history: null };
  const changes = body.changes;
  if (!Object.hasOwn(changes, "history") || !Array.isArray(changes.history))
    return { body, history: null };
  const history = changes.history.map((entry: unknown) =>
    isRecord(entry) ? withoutWatch({ ...entry }) : entry,
  );
  return { body: { ...body, changes: { ...changes, history } }, history };
}

/**
 * A coach edit keeps the id of a workout that carries Apple Watch
 * measurements but changes when it happened. The summary describes one
 * measured window, so moving the workout (or swapping ids, which gives one
 * id another workout's times) would attribute real heart-rate data to a
 * workout the Watch never recorded. Refused whole, nothing is written.
 */
export class WatchSessionChanged extends Error {
  constructor(readonly sessions: string[]) {
    super(
      "This edit changes when a workout recorded with an Apple Watch happened; a coach tool cannot change the start time, date or duration of such a workout.",
    );
    this.name = "WatchSessionChanged";
  }
}

/** The fields that place a finished workout in time (see sessionSchema). */
const WATCH_WINDOW_FIELDS = ["startedAt", "date", "duration"] as const;

/** Same number, or the same instant for an ISO date string. */
function sameValue(stored: unknown, incoming: unknown): boolean {
  if (typeof stored === "number") return incoming === stored;
  if (typeof stored === "string" && typeof incoming === "string") {
    const a = Date.parse(stored);
    return (
      incoming === stored || (!Number.isNaN(a) && a === Date.parse(incoming))
    );
  }
  return false;
}

/**
 * Re-attach the stored Watch summary to each incoming history entry with the
 * same session id, after checking that the entry still describes the same
 * measured workout (start time, date, duration); otherwise throws
 * WatchSessionChanged. Runs as the write guard: inside the write transaction,
 * after the member's workspace row is locked `FOR UPDATE`, and before the
 * edit is merged, so the summaries read here are exactly those of the version
 * being replaced. `patchWorkspace` passes `changes.history` through
 * (`z.unknown()`) by reference, so these entries are the ones it merges.
 * `server/tests/coach-health-boundary.test.ts` pins that end to end.
 */
async function restoreStoredWatch(
  client: PoolClient,
  userId: string,
  history: unknown[],
): Promise<void> {
  const stored = await client.query<{
    id: string;
    watch: unknown;
    startedAt: unknown;
    date: unknown;
    duration: unknown;
  }>(
    `SELECT entry->>'id' AS id, entry->'watch' AS watch,
            entry->'startedAt' AS "startedAt", entry->'date' AS date,
            entry->'duration' AS duration
       FROM member_workspace,
            jsonb_array_elements(
              CASE WHEN jsonb_typeof(data->'history') = 'array'
                   THEN data->'history' ELSE '[]'::jsonb END) AS entry
      WHERE owner_id = $1
        AND jsonb_typeof(entry) = 'object'
        AND entry ? 'watch'`,
    [userId],
  );
  const measured = new Map(stored.rows.map((row) => [row.id, row]));
  const changed: string[] = [];
  for (const entry of history) {
    if (!isRecord(entry) || typeof entry.id !== "string") continue;
    const row = measured.get(entry.id);
    if (!row) continue;
    if (
      WATCH_WINDOW_FIELDS.some((field) => !sameValue(row[field], entry[field]))
    )
      changed.push(entry.id);
    else entry.watch = row.watch;
  }
  if (changed.length) throw new WatchSessionChanged(changed);
}

/** The workspace a full-access coach may read: everything but Watch summaries. */
export function coachWorkspaceView<T extends { data: { history: unknown[] } }>(
  workspace: T,
): T {
  return {
    ...workspace,
    data: {
      ...workspace.data,
      history: workspace.data.history.map(withoutWatch),
    },
  };
}
export function registerCoachRoutes(
  app: FastifyInstance,
  options: {
    pool: Pool;
    authSecret: string;
    requireMember: RequireMember;
    /**
     * Minting a credential is a step-up action, like removing other sessions:
     * a sign-in from the last five minutes, or the password (plus an unused
     * authenticator code when two-step is on) in the same request. Sends the
     * refusal itself and resolves false when the caller has not stepped up.
     */
    confirmStepUp: (
      request: FastifyRequest,
      reply: FastifyReply,
      userId: string,
    ) => Promise<boolean>;
    failureLimit?: number;
    readLimit?: number;
    writeLimit?: number;
  },
) {
  const {
    pool,
    authSecret,
    requireMember,
    confirmStepUp,
    failureLimit = COACH_FAILURE_LIMIT,
    readLimit = COACH_READ_LIMIT,
    writeLimit = COACH_WRITE_LIMIT,
  } = options;
  const noStore = { "cache-control": "private, no-store, max-age=0" };

  function clientIp(request: FastifyRequest): string {
    const header = request.headers["x-forma-client-ip"];
    const value = Array.isArray(header) ? header[0] : header;
    return value || request.ip;
  }

  async function requireFreshMember(
    request: FastifyRequest,
    reply: FastifyReply,
  ) {
    const member = await requireMember(request, reply);
    if (!member) return null;
    // Every step-up refusal (reauthentication, wrong password or code,
    // throttled) is as uncacheable as the token it guards.
    reply.headers(noStore);
    if (!(await confirmStepUp(request, reply, member.userId))) return null;
    return member;
  }

  // --- Member-session management routes (cookie + member reference) -------

  app.get("/api/account/coach-tokens", async (request, reply) => {
    const member = await requireMember(request, reply);
    if (!member) return reply;
    return reply
      .headers(noStore)
      .send(await listCoachTokens(pool, member.userId));
  });

  app.post("/api/account/coach-tokens", async (request, reply) => {
    const member = await requireFreshMember(request, reply);
    if (!member) return reply;
    const body = request.body;
    if (!body || typeof body !== "object" || Array.isArray(body))
      return reply.code(400).headers(noStore).send({ error: "bad_request" });
    try {
      const label = (body as { label?: unknown }).label;
      const scope = (body as { scope?: unknown }).scope;
      // Only well-formed attempts spend the mint budget; a bad label is a 400.
      normaliseCoachLabel(label);
      normaliseCoachScope(scope);
      if (!(await spend(COACH_MINT_SCOPE, COACH_MINT_LIMIT, member.userId)))
        return rateLimited(reply);
      const issued = await issueCoachToken(
        pool,
        authSecret,
        member.userId,
        label,
        scope,
      );
      return reply.code(201).headers(noStore).send(issued);
    } catch (error) {
      if (error instanceof InvalidCoachTokenLabel)
        return reply
          .code(400)
          .headers(noStore)
          .send({ error: "invalid_label" });
      if (error instanceof InvalidCoachTokenScope)
        return reply
          .code(400)
          .headers(noStore)
          .send({ error: "invalid_scope" });
      if (error instanceof CoachTokenLimit)
        return reply.code(409).headers(noStore).send({ error: "token_limit" });
      throw error;
    }
  });

  app.delete<{ Params: { id: string } }>(
    "/api/account/coach-tokens/:id",
    async (request, reply) => {
      const member = await requireMember(request, reply);
      if (!member) return reply;
      if (!isCoachTokenId(request.params.id))
        return reply
          .code(404)
          .headers(noStore)
          .send({ error: "token_not_found" });
      const revoked = await revokeCoachToken(
        pool,
        member.userId,
        request.params.id,
      );
      if (!revoked)
        return reply
          .code(404)
          .headers(noStore)
          .send({ error: "token_not_found" });
      return reply.headers(noStore).send({ status: true });
    },
  );

  // --- Bearer-token routes (no cookie, no member reference) --------------

  type Resolved = NonNullable<Awaited<ReturnType<typeof resolveCoachToken>>>;
  const coaches = new WeakMap<FastifyRequest, Resolved>();

  function rateLimited(reply: FastifyReply) {
    return reply
      .code(429)
      .headers({ ...noStore, "retry-after": "3600" })
      .send({ error: "rate_limited" });
  }

  /** Spends one unit of a per-member, one-hour budget. */
  function spend(scope: string, limit: number, userId: string) {
    return consumeBudget(
      pool,
      scope,
      throttleKey(authSecret, scope, userId),
      limit,
      60 * 60,
    );
  }

  /**
   * Authenticates a bearer token, checks its scope, then spends its budgets.
   * Every failure is answered here; null means the reply has been sent. Use is
   * recorded last, so a refused or rate-limited request leaves `last_used_at` alone.
   */
  async function authenticateCoach(
    request: FastifyRequest,
    reply: FastifyReply,
    need: CoachScope,
    budget: { scope: string; limit: number },
    memberBudget?: { scope: string; limit: number },
  ): Promise<Resolved | null> {
    const token = bearerCoachToken(request.headers.authorization);
    // The token is looked up first (a malformed one never reaches the
    // database) and only a miss spends the per-IP failure budget, so a flood
    // of guesses, well-formed or not, is capped at 429. An IP already over
    // its budget still costs one indexed digest lookup per request; with
    // 256-bit tokens that lookup cannot succeed by guessing.
    const resolved = token
      ? await resolveCoachToken(pool, authSecret, token)
      : null;
    if (!resolved) {
      const allowed = await consumeBudget(
        pool,
        COACH_FAILURE_SCOPE,
        throttleKey(authSecret, COACH_FAILURE_SCOPE, clientIp(request)),
        failureLimit,
        15 * 60,
      );
      reply
        .code(allowed ? 401 : 429)
        .headers({
          ...noStore,
          "www-authenticate": 'Bearer realm="forma-coach"',
        })
        .send({ error: allowed ? "unauthorized" : "too_many_attempts" });
      return null;
    }
    if (need === "full" && resolved.scope !== "full") {
      reply
        .code(403)
        .headers({
          ...noStore,
          "www-authenticate":
            'Bearer realm="forma-coach", error="insufficient_scope"',
        })
        .send({
          error: "insufficient_scope",
          message:
            "This token is read-only. Create a full-access token in Account › Security to edit.",
        });
      return null;
    }
    const withinBudget = await consumeBudget(
      pool,
      budget.scope,
      throttleKey(authSecret, budget.scope, resolved.tokenId),
      budget.limit,
      60 * 60,
    );
    if (!withinBudget) {
      rateLimited(reply);
      return null;
    }
    if (
      memberBudget &&
      !(await spend(memberBudget.scope, memberBudget.limit, resolved.userId))
    ) {
      rateLimited(reply);
      return null;
    }
    await touchCoachToken(pool, resolved.tokenId);
    return resolved;
  }
  const readBudget = { scope: COACH_READ_SCOPE, limit: readLimit };
  const writeBudget = { scope: COACH_WRITE_SCOPE, limit: writeLimit };
  const memberWriteBudget = {
    scope: COACH_MEMBER_WRITE_SCOPE,
    limit: COACH_MEMBER_WRITE_LIMIT,
  };

  app.get<{ Querystring: Record<string, unknown> }>(
    "/api/coach/workspace",
    async (request, reply) => {
      const days = parseSummaryDays(request.query?.days);
      const resolved = await authenticateCoach(
        request,
        reply,
        "read",
        readBudget,
      );
      if (!resolved) return reply;
      if (days === null)
        return reply.code(400).headers(noStore).send({ error: "invalid_days" });
      try {
        const workspace = await getWorkspace(
          pool,
          resolved.userId,
          resolved.memberName,
        );
        return reply.headers(noStore).send({
          ...coachSummary(workspace.data, days),
          access: resolved.scope,
        });
      } catch {
        return reply
          .code(500)
          .headers(noStore)
          .send({ error: "workspace_unavailable" });
      }
    },
  );

  // Exercise IDs a coach needs to write routines and workouts. Public catalogue
  // data, but still behind a token so the bearer routes stay one model.
  app.get<{ Querystring: Record<string, unknown> }>(
    "/api/coach/exercises",
    async (request, reply) => {
      const resolved = await authenticateCoach(
        request,
        reply,
        "read",
        readBudget,
      );
      if (!resolved) return reply;
      const q = request.query?.q;
      const limitText = request.query?.limit;
      if (
        (q !== undefined && (typeof q !== "string" || q.length > 100)) ||
        (limitText !== undefined &&
          (typeof limitText !== "string" ||
            !/^\d{1,3}$/.test(limitText) ||
            Number(limitText) < 1 ||
            Number(limitText) > MAX_EXERCISE_RESULTS))
      )
        return reply
          .code(400)
          .headers(noStore)
          .send({ error: "invalid_query" });
      const limit = limitText === undefined ? 25 : Number(limitText);
      type CatalogRow = {
        id: string;
        name: string;
        muscle: string;
        equipment: string;
        metric?: string;
      };
      const catalog = selectableExercises as CatalogRow[];
      const matches = catalog.filter((exercise) =>
        typeof q === "string" && q.trim() ? matchesExercise(exercise, q) : true,
      );
      return reply.headers(noStore).send({
        total: matches.length,
        exercises: matches.slice(0, limit).map((exercise) => ({
          id: exercise.id,
          name: exercise.name,
          muscle: exercise.muscle,
          equipment: exercise.equipment,
          metric: exercise.metric ?? "load_reps",
          logs: metricFields(exercise).map((field) => field.key),
          perSideByDefault: defaultPerSide(exercise),
          ...(defaultPerSide(exercise) ? { side: sideLabel(exercise) } : {}),
        })),
      });
    },
  );

  // Full workspace for full-access tokens: everything the app stores for the
  // member except Apple Watch health summaries, plus the revision a write
  // must name.
  app.get(COACH_DATA_PATH, async (request, reply) => {
    const resolved = await authenticateCoach(
      request,
      reply,
      "full",
      readBudget,
    );
    if (!resolved) return reply;
    try {
      const workspace = await getWorkspace(
        pool,
        resolved.userId,
        resolved.memberName,
      );
      return reply.headers(noStore).send(coachWorkspaceView(workspace));
    } catch {
      return reply
        .code(500)
        .headers(noStore)
        .send({ error: "workspace_unavailable" });
    }
  });

  app.patch(
    COACH_DATA_PATH,
    {
      bodyLimit: 20 * 1024 * 1024 + 16 * 1024,
      // Authenticate and spend the budget before Fastify buffers the body.
      async onRequest(request, reply) {
        const resolved = await authenticateCoach(
          request,
          reply,
          "full",
          writeBudget,
          memberWriteBudget,
        );
        if (!resolved) return reply;
        coaches.set(request, resolved);
      },
    },
    async (request, reply) => {
      const resolved = coaches.get(request);
      if (!resolved)
        return reply.code(401).headers(noStore).send({ error: "unauthorized" });
      try {
        // A coach never writes Watch summaries: drop any it sent, and put the
        // stored ones back under the write lock (see restoreStoredWatch).
        const edit = withoutCoachWatch(request.body);
        const saved = await patchWorkspace(
          pool,
          resolved.userId,
          resolved.memberName,
          edit.body,
          async (client) => {
            // Re-check the token inside the write transaction: one revoked or
            // expired while this body was uploading cannot commit.
            await assertCoachTokenActive(
              client,
              resolved.userId,
              resolved.tokenId,
            );
            if (edit.history)
              await restoreStoredWatch(client, resolved.userId, edit.history);
          },
        );
        // Answer with the acknowledgement fields only, never anything that
        // could carry workspace data (and so a Watch summary) if the write
        // path's return value grows later.
        return reply.headers(noStore).send({
          revision: saved.revision,
          updatedAt: saved.updatedAt,
          replayed: saved.replayed,
        });
      } catch (error) {
        if (error instanceof CoachTokenInactive)
          return reply
            .code(401)
            .headers({
              ...noStore,
              "www-authenticate": 'Bearer realm="forma-coach"',
            })
            .send({ error: "unauthorized" });
        if (error instanceof WorkspaceConflict)
          return reply.code(409).headers(noStore).send({
            error: error.code,
            message: error.message,
            revision: error.latest.revision,
            updatedAt: error.latest.updatedAt,
          });
        if (error instanceof WatchSessionChanged)
          // No session list: naming the workouts that carry Watch data would
          // let one probing edit map every Apple Watch workout.
          return reply.code(400).headers(noStore).send({
            error: "watch_session_changed",
            message: error.message,
          });
        if (error instanceof UnconfirmedActiveRemoval)
          return reply.code(400).headers(noStore).send({
            error: "active_removal_unconfirmed",
            message: error.message,
          });
        if (error instanceof UnconfirmedHistoryRemoval)
          return reply.code(400).headers(noStore).send({
            error: "history_removal_unconfirmed",
            message: error.message,
            removedSessions: error.removed,
          });
        if (error instanceof InvalidWorkspace)
          return reply.code(400).headers(noStore).send({
            error: "invalid_workspace",
            message: error.message,
            issues: error.issues,
          });
        return reply
          .code(500)
          .headers(noStore)
          .send({ error: "workspace_unavailable" });
      }
    },
  );
}
