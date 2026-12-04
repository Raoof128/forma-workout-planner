/** Runs independently of the Droplet; does not receive member data. */
export async function inspectHealth(env, request = globalThis.fetch) {
  const signals = [];
  try {
    const response = await request(env.APP_ORIGIN + "/api/health", {
      redirect: "manual",
      signal: globalThis.AbortSignal.timeout(15000),
    });
    if (!response.ok) signals.push("public_account_gateway_unhealthy");
  } catch {
    signals.push("public_account_gateway_unreachable");
  }
  try {
    const latest = await env.BACKUPS.get("latest.json");
    if (!latest) signals.push("off_host_backup_missing");
    else {
      const manifest = await latest.json();
      const stamp = manifest?.createdAt;
      const match =
        typeof stamp === "string"
          ? /^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})Z$/.exec(stamp)
          : null;
      const iso = match
        ? `${match[1]}-${match[2]}-${match[3]}T${match[4]}:${match[5]}:${match[6]}.000Z`
        : "";
      const timestamp = Date.parse(iso);
      const age = Date.now() - timestamp;
      const archive = `archives/forma-production-${stamp}.dump.age`;
      if (
        !Number.isFinite(timestamp) ||
        new Date(timestamp).toISOString() !== iso ||
        age < -5 * 60000 ||
        age > 26 * 3600000
      ) {
        signals.push("off_host_backup_overdue");
      } else if (
        manifest.project !== "forma-production" ||
        manifest.archive !== archive ||
        typeof manifest.sha256 !== "string" ||
        !/^[a-f0-9]{64}$/.test(manifest.sha256) ||
        typeof manifest.databaseFingerprint !== "string" ||
        !/^[a-f0-9]{64}$/.test(manifest.databaseFingerprint)
      ) {
        signals.push("off_host_backup_unavailable");
      } else {
        // The private host verifies the signature. Check the referenced objects
        // without reading archive contents or adding a key to this Worker.
        const objects = await Promise.all([
          env.BACKUPS.head(archive),
          env.BACKUPS.head(archive + ".json"),
          env.BACKUPS.head(archive + ".sig"),
        ]);
        if (objects.some((object) => !object))
          signals.push("off_host_backup_missing");
      }
    }
  } catch {
    signals.push("off_host_backup_unavailable");
  }
  return signals;
}

export default {
  fetch() {
    return new globalThis.Response("Not found", { status: 404 });
  },
  async scheduled(_controller, env) {
    const signals = await inspectHealth(env);
    // A separate KV namespace keeps alert suppression available during R2 failure.
    const previous = (await env.STATE.get("edge-state", "json")) ?? {
      failures: 0,
      alertedAt: 0,
    };
    const state = {
      ...previous,
      failures: signals.length ? previous.failures + 1 : 0,
      checkedAt: new Date().toISOString(),
      signals,
    };
    try {
      if (state.failures >= 2 && Date.now() - state.alertedAt > 3600000) {
        const text =
          "FORMA needs attention: " +
          signals.join(", ") +
          ". Check the private operations runbook. No member data is included.";
        const response = await globalThis.fetch(
          `https://api.cloudflare.com/client/v4/accounts/${env.CLOUDFLARE_ACCOUNT_ID}/email/sending/send`,
          {
            method: "POST",
            headers: {
              Authorization: `Bearer ${env.EMAIL_TOKEN}`,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              from: { name: "FORMA Operations", address: env.EMAIL_FROM },
              to: env.ALERT_TO,
              subject: "[FORMA OPERATIONS] Public accounts require attention",
              text,
            }),
            signal: globalThis.AbortSignal.timeout(15000),
          },
        );
        const result = await response.json();
        if (
          !response.ok ||
          !result.success ||
          !(result.result?.queued ?? [])
            .concat(result.result?.delivered ?? [])
            .includes(env.ALERT_TO)
        )
          throw new Error("Operations alert delivery was not accepted");
        state.alertedAt = Date.now();
      }
    } finally {
      // Record the failure count and journal row even when the alert send throws.
      // alertedAt only moves on delivery, so an undelivered alert is retried next run.
      state.journal = [
        {
          at: state.checkedAt,
          event: signals.length ? "attention" : "healthy",
          signals,
          alertSent: state.alertedAt !== previous.alertedAt,
        },
        ...(Array.isArray(previous.journal) ? previous.journal : []),
      ].slice(0, 40);
      await env.STATE.put("edge-state", JSON.stringify(state));
      globalThis.console.log(
        JSON.stringify({
          event: "forma_health_check",
          signals,
          consecutiveFailures: state.failures,
        }),
      );
    }
  },
};
