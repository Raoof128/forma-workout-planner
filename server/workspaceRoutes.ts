import type { FastifyInstance, FastifyReply, FastifyRequest } from "fastify";
import type { Pool } from "pg";
import {
  exportWorkspace,
  getWorkspace,
  getWorkspaceRevision,
  InvalidWorkspace,
  putWorkspace,
  WorkspaceConflict,
} from "./workspace.js";

export type MemberIdentity = {
  userId: string;
  name?: string;
  email?: string;
};

export type RequireMember = (
  request: FastifyRequest,
  reply: FastifyReply,
) => Promise<MemberIdentity | null>;

/**
 * An optional query flag: absent, or exactly `expected`. Anything else
 * (another value, or the flag repeated) is refused, so a typo never silently
 * downloads or acknowledges more than the client asked for.
 */
function queryFlag(
  request: FastifyRequest,
  name: string,
  expected: string,
): "absent" | "set" | "invalid" {
  const query = request.query as Record<string, unknown> | undefined;
  if (!query || !Object.hasOwn(query, name)) return "absent";
  return query[name] === expected ? "set" : "invalid";
}

export function registerWorkspaceRoutes(
  app: FastifyInstance,
  options: {
    pool: Pool;
    requireMember: RequireMember;
    /** Per-member write budget; resolves false when the member is over it. */
    allowWrite?: (userId: string) => Promise<boolean>;
  },
) {
  const { pool, requireMember, allowWrite } = options;
  const noStore = { "cache-control": "private, no-store, max-age=0" };
  const bodyLimit = 20 * 1024 * 1024 + 16 * 1024;

  // `?view=revision` answers `{ revision, updatedAt }` only: a client that
  // already holds that revision has nothing to download. Older clients send no
  // query and keep receiving the full `{ data, revision, updatedAt }`.
  app.get("/api/workspace", async (request, reply) => {
    const member = await requireMember(request, reply);
    if (!member) return reply;
    const view = queryFlag(request, "view", "revision");
    if (view === "invalid")
      return reply
        .code(400)
        .headers(noStore)
        .send({ error: "invalid_request", message: "Unknown workspace view." });
    try {
      if (view === "set")
        return reply
          .headers(noStore)
          .send(await getWorkspaceRevision(pool, member.userId, member.name));
      const workspace = await getWorkspace(pool, member.userId, member.name);
      return reply.headers(noStore).send(workspace);
    } catch {
      return reply
        .code(500)
        .headers(noStore)
        .send({ error: "workspace_unavailable" });
    }
  });

  app.get("/api/workspace/export", async (request, reply) => {
    const member = await requireMember(request, reply);
    if (!member) return reply;
    try {
      // The stored copy as saved: export must keep working even if a later
      // validator would reject older stored data, so a backup is always
      // available.
      const data = await exportWorkspace(pool, member.userId, member.name);
      return (
        reply
          .headers({
            ...noStore,
            "content-type": "application/json; charset=utf-8",
            "content-disposition": 'attachment; filename="forma-backup.json"',
          })
          // Keep a valid near-limit workspace within the gateway's wire limit.
          .send(JSON.stringify(data))
      );
    } catch {
      return reply
        .code(500)
        .headers(noStore)
        .send({ error: "workspace_unavailable" });
    }
  });

  const writers = new WeakMap<FastifyRequest, MemberIdentity>();
  app.put(
    "/api/workspace",
    {
      bodyLimit,
      // Authenticate and spend the write budget before Fastify buffers and
      // parses up to 20 MiB, so anonymous or throttled callers cost little.
      async onRequest(request, reply) {
        const member = await requireMember(request, reply);
        if (!member) return reply;
        // Refused before the write budget is spent or the body is read.
        if (queryFlag(request, "ack", "minimal") === "invalid")
          return reply.code(400).headers(noStore).send({
            error: "invalid_request",
            message: "Unknown acknowledgement form.",
          });
        try {
          if (allowWrite && !(await allowWrite(member.userId))) {
            return reply
              .code(429)
              .headers({ ...noStore, "retry-after": "60" })
              .send({
                error: "rate_limited",
                message:
                  "Too many saves in a short time. Try again in a minute.",
              });
          }
        } catch {
          return reply
            .code(503)
            .headers(noStore)
            .send({ error: "workspace_unavailable" });
        }
        writers.set(request, member);
      },
    },
    async (request, reply) => {
      const member = writers.get(request);
      if (!member)
        return reply.code(401).headers(noStore).send({ error: "unauthorized" });
      try {
        // `?ack=minimal`: the client keeps the data it sent and needs only the
        // new revision, so the reply leaves out the up-to-20 MiB workspace. A
        // conflict below still carries the account's latest copy.
        const acknowledgement =
          queryFlag(request, "ack", "minimal") === "set"
            ? await putWorkspace(
                pool,
                member.userId,
                member.name,
                request.body,
                {
                  minimal: true,
                },
              )
            : await putWorkspace(
                pool,
                member.userId,
                member.name,
                request.body,
              );
        return reply.headers(noStore).send(acknowledgement);
      } catch (error) {
        if (error instanceof WorkspaceConflict) {
          return reply
            .code(409)
            .headers(noStore)
            .send({
              error: error.code,
              message: error.message,
              ...error.latest,
            });
        }
        if (error instanceof InvalidWorkspace) {
          return reply
            .code(400)
            .headers(noStore)
            .send({ error: "invalid_workspace", message: error.message });
        }
        return reply
          .code(500)
          .headers(noStore)
          .send({ error: "workspace_unavailable" });
      }
    },
  );
}
