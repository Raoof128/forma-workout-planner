import assert from "node:assert/strict";
import { test } from "node:test";
import monitor, { inspectHealth } from "./edge-monitor.mjs";

test("an unreachable gateway and a missing remote backup are both detected", async () => {
  const env = {
    APP_ORIGIN: "https://forma.test",
    BACKUPS: { get: async () => null },
  };
  const signals = await inspectHealth(env, async () => {
    throw new Error("offline");
  });
  assert.deepEqual(signals, [
    "public_account_gateway_unreachable",
    "off_host_backup_missing",
  ]);
  assert.equal(monitor.fetch().status, 404);
});

function backupManifest(date = new Date()) {
  const createdAt = date
    .toISOString()
    .replace(/[-:]/g, "")
    .replace(/\.\d+Z$/, "Z");
  return {
    createdAt,
    archive: `archives/forma-production-${createdAt}.dump.age`,
    project: "forma-production",
    sha256: "a".repeat(64),
    databaseFingerprint: "b".repeat(64),
  };
}

test("a fresh remote backup and successful gateway return healthy", async () => {
  const manifest = backupManifest();
  const checked = [];
  const env = {
    APP_ORIGIN: "https://forma.test",
    BACKUPS: {
      get: async (key) => {
        assert.equal(key, "latest.json");
        return { json: async () => manifest };
      },
      head: async (key) => {
        checked.push(key);
        return {};
      },
    },
  };
  assert.deepEqual(
    await inspectHealth(env, async (_url, init) => {
      assert.equal(init.redirect, "manual");
      return new globalThis.Response("ok");
    }),
    [],
  );
  assert.deepEqual(checked, [
    manifest.archive,
    manifest.archive + ".json",
    manifest.archive + ".sig",
  ]);
});

test("a fresh pointer is unhealthy if any referenced backup object is missing", async () => {
  const manifest = backupManifest();
  for (const suffix of ["", ".json", ".sig"]) {
    const env = {
      APP_ORIGIN: "https://forma.test",
      BACKUPS: {
        get: async () => ({ json: async () => manifest }),
        head: async (key) => (key === manifest.archive + suffix ? null : {}),
      },
    };
    assert.deepEqual(
      await inspectHealth(env, async () => new globalThis.Response("ok")),
      ["off_host_backup_missing"],
    );
  }
});

test("future, overdue and impossible backup dates are rejected before checking objects", async () => {
  for (const manifest of [
    backupManifest(new Date(Date.now() + 2 * 3600000)),
    backupManifest(new Date(Date.now() - 27 * 3600000)),
    { ...backupManifest(), createdAt: "20261131T000000Z" },
  ]) {
    let reads = 0;
    const env = {
      APP_ORIGIN: "https://forma.test",
      BACKUPS: {
        get: async () => ({ json: async () => manifest }),
        head: async () => {
          reads++;
        },
      },
    };
    assert.deepEqual(
      await inspectHealth(env, async () => new globalThis.Response("ok")),
      ["off_host_backup_overdue"],
    );
    assert.equal(reads, 0);
  }
});

test("manifest project, archive name and digest fields must bind to the production backup", async () => {
  for (const override of [
    { project: "forma-staging" },
    { archive: "archives/unrelated.dump.age" },
    { sha256: "invalid" },
    { databaseFingerprint: null },
  ]) {
    let reads = 0;
    const env = {
      APP_ORIGIN: "https://forma.test",
      BACKUPS: {
        get: async () => ({
          json: async () => ({ ...backupManifest(), ...override }),
        }),
        head: async () => {
          reads++;
        },
      },
    };
    assert.deepEqual(
      await inspectHealth(env, async () => new globalThis.Response("ok")),
      ["off_host_backup_unavailable"],
    );
    assert.equal(reads, 0);
  }
});

test("R2 outage still yields an actionable signal alongside gateway failure", async () => {
  const env = {
    APP_ORIGIN: "https://forma.test",
    BACKUPS: {
      get: async () => {
        throw new Error("R2 unavailable");
      },
    },
  };
  assert.deepEqual(
    await inspectHealth(
      env,
      async () => new globalThis.Response("offline", { status: 503 }),
    ),
    ["public_account_gateway_unhealthy", "off_host_backup_unavailable"],
  );
});

test("malformed remote manifests are reported instead of disabling alerts", async () => {
  const env = {
    APP_ORIGIN: "https://forma.test",
    BACKUPS: {
      get: async () => ({
        json: async () => {
          throw new Error("invalid JSON");
        },
      }),
    },
  };
  assert.deepEqual(
    await inspectHealth(env, async () => new globalThis.Response("ok")),
    ["off_host_backup_unavailable"],
  );
});

test("an R2 failure reaches alerts after two checks using independent state", async () => {
  const original = globalThis.fetch;
  const state = new Map();
  let messages = 0;
  const env = {
    APP_ORIGIN: "https://forma.test",
    CLOUDFLARE_ACCOUNT_ID: "test",
    EMAIL_TOKEN: "test",
    EMAIL_FROM: "ops@example.test",
    ALERT_TO: "operator@example.test",
    BACKUPS: {
      get: async () => {
        throw new Error("R2 unavailable");
      },
    },
    STATE: {
      get: async (key) => (state.has(key) ? JSON.parse(state.get(key)) : null),
      put: async (key, value) => state.set(key, value),
    },
  };
  globalThis.fetch = async (url) => {
    if (url.startsWith(env.APP_ORIGIN))
      return new globalThis.Response("healthy");
    messages++;
    return globalThis.Response.json({
      success: true,
      result: { queued: [env.ALERT_TO] },
    });
  };
  try {
    await monitor.scheduled(null, env);
    assert.equal(messages, 0);
    await monitor.scheduled(null, env);
    assert.equal(messages, 1);
    await monitor.scheduled(null, env);
    assert.equal(messages, 1);
  } finally {
    globalThis.fetch = original;
  }
});

test("a failed alert send still persists the failure count and journal row", async () => {
  const original = globalThis.fetch;
  const state = new Map([
    ["edge-state", JSON.stringify({ failures: 1, alertedAt: 0, journal: [] })],
  ]);
  const env = {
    APP_ORIGIN: "https://forma.test",
    CLOUDFLARE_ACCOUNT_ID: "test",
    EMAIL_TOKEN: "test",
    EMAIL_FROM: "ops@example.test",
    ALERT_TO: "operator@example.test",
    BACKUPS: {
      get: async () => {
        throw new Error("R2 unavailable");
      },
    },
    STATE: {
      get: async (key) => (state.has(key) ? JSON.parse(state.get(key)) : null),
      put: async (key, value) => state.set(key, value),
    },
  };
  globalThis.fetch = async (url) => {
    if (url.startsWith(env.APP_ORIGIN))
      return new globalThis.Response("healthy");
    return globalThis.Response.json({ success: false, result: {} });
  };
  try {
    await assert.rejects(
      monitor.scheduled(null, env),
      /Operations alert delivery was not accepted/,
    );
    const saved = JSON.parse(state.get("edge-state"));
    assert.equal(saved.failures, 2);
    assert.equal(saved.alertedAt, 0);
    assert.equal(saved.journal.length, 1);
    assert.equal(saved.journal[0].event, "attention");
    assert.equal(saved.journal[0].alertSent, false);
  } finally {
    globalThis.fetch = original;
  }
});
