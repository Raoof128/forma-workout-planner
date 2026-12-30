import { verifyAliasCollisionMigration } from "./helpers.js";
import { expect, test } from "@playwright/test";

function monitorBrowser(page) {
  const problems = [];
  const allowedOrigin = new URL(test.info().project.use.baseURL).origin;
  page.on("request", (request) => {
    const url = new URL(request.url());
    if (
      (url.protocol === "http:" || url.protocol === "https:") &&
      url.origin !== allowedOrigin
    ) {
      problems.push(`unexpected external request: ${request.url()}`);
    }
  });
  page.on("pageerror", (error) =>
    problems.push(`page error: ${error.message}`),
  );
  page.on("console", (message) => {
    if (message.type() === "error")
      problems.push(`console error: ${message.text()}`);
  });
  page.on("requestfailed", (request) => {
    const failure = request.failure()?.errorText || "unknown request failure";
    problems.push(`request failed: ${request.url()} (${failure})`);
  });
  page.on("response", (response) => {
    if (response.status() >= 400) {
      problems.push(`HTTP ${response.status()}: ${response.url()}`);
    }
  });
  return problems;
}

async function openSettings(page) {
  if (test.info().project.name.includes("mobile")) {
    await page.getByRole("button", { name: "Toggle navigation" }).click();
  }
  await page.getByRole("button", { name: "Settings", exact: true }).click();
  await expect(page.getByRole("heading", { name: "Settings" })).toBeVisible();
}

async function openPageNavigation(page, name) {
  if (test.info().project.name.includes("mobile")) {
    await page.getByRole("button", { name: "Toggle navigation" }).click();
  }
  await page.getByRole("button", { name, exact: true }).click();
}

async function verifyStarterArtwork(page) {
  await expect(page.getByRole("heading", { name: "Today" })).toBeVisible();
  const covers = page.locator(".routine-card .routine-photo img");
  await expect(covers).toHaveCount(3);
  // Restore navigates back to Today. A reload as soon as the name changes
  // can cancel WebKit's lazy cover requests before any image is displayed.
  for (const cover of await covers.all()) {
    await cover.scrollIntoViewIfNeeded();
    const width = await cover.evaluate(async (image) => {
      await image.decode();
      return image.naturalWidth;
    });
    expect(width).toBeGreaterThan(0);
  }
}

test("public link previews use fixed sample artwork and decode without the app", async ({
  request,
  page,
}) => {
  const site = "https://forma.raoufabedini.dev";
  const entries = [
    ["/", "/images/forma-strength.jpg", "10 of the 18 sets"],
    ["/tour/", "/images/forma-tour.jpg", "six bands"],
  ];
  const media = new Map([["/apple-touch-icon.png", ["image/png", 180, 180]]]);
  for (const [route, cover, description] of entries) {
    // Link unfurlers read the initial response without running React. A
    // private application route must never become part of the card data.
    const response = await request.get(route + "?preview=local-check#history");
    expect(response.status()).toBe(200);
    const head = await page.evaluate(
      (html) => {
        const doc = new DOMParser().parseFromString(html, "text/html");
        return {
          properties: Object.fromEntries(
            [...doc.head.querySelectorAll("meta[property]")].map((tag) => [
              tag.getAttribute("property"),
              tag.content,
            ]),
          ),
          icon: doc.head
            .querySelector('link[rel="apple-touch-icon"]')
            ?.getAttribute("href"),
          card: doc.head.querySelector('meta[name="twitter:card"]')?.content,
        };
      },
      await response.text(),
    );
    expect(head.icon).toBe("/apple-touch-icon.png");
    expect(head.card).toBe("summary_large_image");
    expect(head.properties).toMatchObject({
      "og:type": "website",
      "og:title": expect.stringContaining("FORMA"),
      "og:description": expect.stringMatching(/\S/),
      "og:url": site + route,
      "og:image": site + cover,
      "og:image:alt": expect.stringContaining(description),
      "og:image:type": "image/jpeg",
      "og:image:width": "1200",
      "og:image:height": "630",
    });
    expect(JSON.stringify(head.properties)).not.toMatch(/local-check|#history/);
    media.set(cover, ["image/jpeg", 1200, 630]);
  }
  // Fetch local paths only. Never follow the public metadata to a live host.
  for (const [path, [type, width, height]] of media) {
    const response = await request.get(path, { maxRedirects: 0 });
    expect(response.status()).toBe(200);
    expect(response.headers()["content-type"].split(";")[0]).toBe(type);
    const bytes = await response.body();
    expect(bytes.length).toBeLessThan(256 * 1024);
    const dimensions = await page.evaluate(
      async (url) => {
        const picture = new Image();
        picture.src = url;
        await picture.decode();
        return [picture.naturalWidth, picture.naturalHeight];
      },
      "data:" + type + ";base64," + bytes.toString("base64"),
    );
    expect(dimensions).toEqual([width, height]);
  }
});

test("workspace validation runs under the Worker's self-only script policy", async ({
  page,
}) => {
  const problems = monitorBrowser(page);
  await page.addInitScript(() => {
    window.scriptViolations = [];
    document.addEventListener("securitypolicyviolation", (event) => {
      if (event.effectiveDirective.startsWith("script-src")) {
        window.scriptViolations.push(event.blockedURI);
      }
    });
  });
  // The Vite preview normally omits the policy sent by the gateway.
  await page.route("/", async (route) => {
    const response = await route.fetch();
    await route.fulfill({
      response,
      headers: {
        ...response.headers(),
        "content-security-policy": "script-src 'self'",
      },
    });
  });
  const response = await page.goto("/");
  expect(await response.headerValue("content-security-policy")).toBe(
    "script-src 'self'",
  );
  await expect(page.getByRole("heading", { name: "Today" })).toBeVisible();
  await openSettings(page);
  await page.getByLabel("Your name").fill("Guest validation");
  await page.getByRole("button", { name: "Save preferences" }).click();
  await expect(page.locator(".profile-button")).toContainText(
    "Guest validation",
  );
  expect(
    await page.evaluate(
      () => JSON.parse(localStorage.getItem("forma-v1"))?.profile.name,
    ),
  ).toBe("Guest validation");
  expect(await page.evaluate(() => window.scriptViolations)).toEqual([]);
  expect(problems).toEqual([]);
});

test("production settings, backup restore, and saved data survive reload", async ({
  page,
}) => {
  const problems = monitorBrowser(page);
  const response = await page.goto("/");
  expect(response?.ok()).toBe(true);
  await expect(page.getByRole("heading", { name: "Today" })).toBeVisible();
  await page.evaluate(() => document.fonts.ready);
  expect(
    await page.evaluate(() => document.fonts.status),
    "production fonts should finish loading",
  ).toBe("loaded");

  await openSettings(page);
  await page.getByLabel("Your name").fill("Production smoke");
  await page.getByRole("button", { name: "Save preferences" }).click();
  await expect(page.locator(".profile-button")).toContainText(
    "Production smoke",
  );
  await page.reload();
  await expect(page.locator(".profile-button")).toContainText(
    "Production smoke",
  );
  expect(
    await page.evaluate(
      () => JSON.parse(localStorage.getItem("forma-v1"))?.profile.name,
    ),
  ).toBe("Production smoke");

  const downloadPromise = page.waitForEvent("download");
  await page.getByRole("button", { name: "Export my data" }).click();
  const backup = await downloadPromise;
  expect(backup.suggestedFilename()).toContain("forma-backup");
  const backupPath = await backup.path();

  await page.getByLabel("Your name").fill("Changed after backup");
  await page.getByRole("button", { name: "Save preferences" }).click();
  await expect(page.locator(".profile-button")).toContainText(
    "Changed after backup",
  );
  await page
    .getByLabel("Import backup", { exact: true })
    .setInputFiles(backupPath);
  await page
    .getByRole("button", { name: "Restore backup", exact: true })
    .click();
  await expect(page.locator(".profile-button")).toContainText(
    "Production smoke",
  );
  await verifyStarterArtwork(page);
  await page.reload();
  await expect(page.locator(".profile-button")).toContainText(
    "Production smoke",
  );
  await verifyStarterArtwork(page);
  expect(problems).toEqual([]);
});

test("production navigation works and the layout fits desktop and mobile viewports", async ({
  page,
}) => {
  const problems = monitorBrowser(page);
  const response = await page.goto("/");
  expect(response?.ok()).toBe(true);
  await expect(page.getByRole("heading", { name: "Today" })).toBeVisible();

  if (test.info().project.name.includes("mobile")) {
    await expect(
      page.getByRole("button", { name: "Toggle navigation" }),
    ).toBeVisible();
    await page.getByRole("button", { name: "Toggle navigation" }).click();
  }
  await page.getByRole("button", { name: "My routines", exact: true }).click();
  await expect(
    page.getByRole("heading", { name: "My routines" }),
  ).toBeVisible();
  await expect(page).toHaveURL(/#routines$/);
  expect(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth,
    ),
    "production layout should not overflow its viewport",
  ).toBe(true);
  expect(problems).toEqual([]);
});

test("production workout can be completed, saved, and restored after reload", async ({
  page,
}) => {
  const problems = monitorBrowser(page);
  const response = await page.goto("/");
  expect(response?.ok()).toBe(true);
  await openPageNavigation(page, "My routines");
  await page.locator(".routine-card").first().click();
  await page
    .getByRole("button", { name: "Start workout", exact: true })
    .click();

  const completionButton = page
    .getByRole("button", {
      name: /^Complete .+ set 1$/,
    })
    .first();
  await expect(completionButton).toBeEnabled();
  await completionButton.click();
  await expect(page.locator(".set-done")).toHaveCount(1);
  await page
    .getByRole("button", { name: "Finish workout", exact: true })
    .first()
    .click();
  await page.getByRole("button", { name: "Save workout", exact: true }).click();

  await expect(page.locator(".history-row")).toHaveCount(1);
  expect(
    await page.evaluate(() => {
      const data = JSON.parse(localStorage.getItem("forma-v1"));
      return { history: data.history.length, active: data.active };
    }),
  ).toEqual({ history: 1, active: null });
  await page.reload();
  await expect(page.locator(".history-row")).toHaveCount(1);
  expect(
    await page.evaluate(
      () => JSON.parse(localStorage.getItem("forma-v1")).history,
    ),
  ).toHaveLength(1);
  expect(problems).toEqual([]);
});

test("production writes from concurrent tabs preserve profile and active workout", async ({
  page,
  context,
}) => {
  const problems = monitorBrowser(page);
  const response = await page.goto("/");
  expect(response?.ok()).toBe(true);
  await openPageNavigation(page, "My routines");
  await page.locator(".routine-card").first().click();
  await page
    .getByRole("button", { name: "Start workout", exact: true })
    .click();

  const other = await context.newPage();
  const otherProblems = monitorBrowser(other);
  await other.goto("/#settings");
  await other.getByLabel("Your name").fill("Production concurrent");
  await Promise.all([
    page.getByLabel("Session notes").fill("Persisted across production tabs"),
    other.getByRole("button", { name: "Save preferences" }).click(),
  ]);

  await expect
    .poll(async () =>
      page.evaluate(() => {
        const data = JSON.parse(localStorage.getItem("forma-v1"));
        return {
          profile: data.profile.name,
          notes: data.active?.notes,
        };
      }),
    )
    .toEqual({
      profile: "Production concurrent",
      notes: "Persisted across production tabs",
    });
  expect(problems).toEqual([]);
  expect(otherProblems).toEqual([]);
});

test("production first migrated alias collision starts without a false conflict", async ({
  page,
}) => {
  await verifyAliasCollisionMigration(page);
});
