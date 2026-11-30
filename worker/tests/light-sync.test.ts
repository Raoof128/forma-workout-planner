import { strict as assert } from "node:assert";
import { test } from "node:test";
import { handleApiRequest, type Env } from "../index.ts";

// The light sync forms of the workspace API are query flags on the existing
// routes, so the gateway needs no new path, method or header. These tests pin
// that the flags reach the origin untouched, with the same body limits and
// same-origin rules as before, and that no other workspace path opened up.

const env: Env = {
  BACKEND_URL: "https://api.internal.example",
  APP_ORIGIN: "https://forma.example",
  ACCESS_CLIENT_ID: "test-access-id",
  ACCESS_CLIENT_SECRET: "test-access-secret",
  FORMA_WORKER_SECRET: "test-worker-secret",
  ASSETS: { fetch: async () => new Response("asset") },
};

const SESSION_COOKIE = "__Secure-forma.session_token=light-cookie";

async function send(path: string, init: RequestInit = {}) {
  const calls: { url: URL; method?: string; headers: Headers }[] = [];
  const headers = new Headers(init.headers);
  headers.set("cf-connecting-ip", "198.51.100.43");
  const response = await handleApiRequest(
    new Request(`https://forma.example${path}`, { ...init, headers }),
    env,
    async (input, forwarded) => {
      calls.push({
        url: new URL(input.toString()),
        method: forwarded?.method,
        headers: new Headers(forwarded?.headers),
      });
      return new Response('{"revision":3,"updatedAt":"2026-11-30T00:00:00Z"}', {
        headers: { "content-type": "application/json" },
      });
    },
  );
  return { response, calls };
}

test("LIGHT-01: the revision probe reaches the origin with its query, as the app and the website send it", async () => {
  for (const headers of <Record<string, string>[]>[
    { "x-forma-client": "ios", cookie: SESSION_COOKIE },
    {
      origin: "https://forma.example",
      "sec-fetch-site": "same-origin",
      "sec-fetch-mode": "cors",
      cookie: SESSION_COOKIE,
    },
  ]) {
    const { response, calls } = await send("/api/workspace?view=revision", {
      headers,
    });
    assert.equal(response.status, 200);
    assert.equal(calls.length, 1);
    assert.equal(calls[0].method, "GET");
    assert.equal(calls[0].url.pathname, "/api/workspace");
    assert.equal(calls[0].url.search, "?view=revision");
    assert.deepEqual(await response.json(), {
      revision: 3,
      updatedAt: "2026-11-30T00:00:00Z",
    });
  }
});

test("LIGHT-02: a minimal-acknowledgement save keeps the workspace body limit and the write rules", async () => {
  const body = JSON.stringify({
    data: {},
    expectedRevision: 1,
    operationId: "x",
  });
  const native = await send("/api/workspace?ack=minimal", {
    method: "PUT",
    headers: {
      "x-forma-client": "ios",
      cookie: SESSION_COOKIE,
      "content-type": "application/json",
      // Above the small limit, within the workspace limit: still a save.
      "content-length": String(1024 * 1024),
    },
    body,
  });
  assert.equal(native.response.status, 200);
  assert.equal(native.calls.length, 1);
  assert.equal(native.calls[0].method, "PUT");
  assert.equal(native.calls[0].url.search, "?ack=minimal");

  // Without a session cookie the same request gets the small limit, as before.
  const anonymous = await send("/api/workspace?ack=minimal", {
    method: "PUT",
    headers: {
      "x-forma-client": "ios",
      "content-type": "application/json",
      "content-length": String(1024 * 1024),
    },
    body,
  });
  assert.equal(anonymous.response.status, 413);
  assert.equal(anonymous.calls.length, 0);

  // A browser write still needs the app's own Origin.
  const crossSite = await send("/api/workspace?ack=minimal", {
    method: "PUT",
    headers: {
      origin: "https://attacker.example",
      cookie: SESSION_COOKIE,
      "content-type": "application/json",
    },
    body,
  });
  assert.equal(crossSite.response.status, 403);
  assert.equal(crossSite.calls.length, 0);
});

test("LIGHT-03: no new workspace path or method is reachable", async () => {
  for (const [path, method, status] of [
    ["/api/workspace/revision", "GET", 404],
    ["/api/workspace?view=revision", "POST", 405],
    ["/api/workspace?view=revision", "PATCH", 405],
    ["/api/workspace?view=revision", "DELETE", 405],
  ] as const) {
    const { response, calls } = await send(path, {
      method,
      headers: {
        "x-forma-client": "ios",
        cookie: SESSION_COOKIE,
        "content-type": "application/json",
      },
      body: method === "GET" ? undefined : "{}",
    });
    assert.equal(response.status, status, `${method} ${path}`);
    assert.equal(calls.length, 0, `${method} ${path}`);
  }
});
