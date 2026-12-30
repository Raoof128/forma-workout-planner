import { test, expect } from "@playwright/test";
import { audit } from "./studio-audit.js";
import { initialData } from "../src/data.js";
import { freshData, STORAGE_KEY } from "../src/storage.js";

const openToday = async (page) => {
  await page.goto("/#overview");
  await expect(page.locator("main h1")).toHaveText("Today");
};
const read = (page) =>
  page.evaluate((key) => JSON.parse(localStorage.getItem(key)), STORAGE_KEY);
const start = (locator) =>
  locator.getByRole("button", { name: "Start workout", exact: true });

test("the starter can be trained without a bench while the saved routine retains all eighteen sets", async ({
  page,
}) => {
  await openToday(page);
  await page.locator(".open-session-cut").click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Time available in minutes").fill("45");
  const bench = dialog.getByRole("switch", {
    name: "Bench unavailable",
    exact: true,
  });
  await bench.click();
  await expect(bench).toBeChecked();
  await expect(dialog.locator(".cut-summary p")).toHaveText("9 of 18 sets");
  await start(dialog).click();
  await expect(page.locator("main")).toHaveAttribute("data-page", "workout");
  const data = await read(page);
  expect(data.routines[0].exercises).toEqual(freshData().routines[0].exercises);
  expect(data.active.exercises.map((row) => row.exerciseId)).toEqual([
    "pulldown",
    "curl",
    "triceps",
  ]);
});

test("Session Cut preserves the original, guards a pinned movement and starts only the selected sets", async ({
  page,
}) => {
  await openToday(page);
  const dialog = page.getByRole("dialog");
  await page.locator(".open-session-cut").click();
  await expect(dialog).toHaveAccessibleName("Session Cut");
  await expect(dialog.locator(".cut-summary p")).toHaveText("10 of 18 sets");
  await expect(dialog.locator("[data-kept=true]")).toHaveCount(10);
  const pin = dialog.getByRole("button", {
    name: /^Pin Barbell bench press\b/,
  });
  await pin.click();
  await expect(pin).toHaveAccessibleName(/3 sets planned, 3 kept/);
  await expect(pin).toHaveAttribute("aria-pressed", "true");
  await expect(
    dialog.locator(".cut-map > span").first().locator("[data-kept=true]"),
  ).toHaveCount(3);
  const barbell = dialog.getByRole("switch", { name: "Barbell unavailable" });
  await barbell.click();
  await expect(dialog.getByRole("alert")).toContainText(
    "needs unavailable equipment",
  );
  await expect(start(dialog)).toBeDisabled();
  await barbell.click();
  await expect(dialog.getByRole("alert")).toHaveCount(0);
  await audit(page);
  await start(dialog).click();
  await expect(page.locator("main")).toHaveAttribute("data-page", "workout");
  const original = freshData().routines[0];
  const data = await read(page);
  expect(data.routines[0].exercises).toEqual(original.exercises);
  expect(data.active.exercises.map((row) => row.sets.length)).toEqual([
    3, 2, 2, 1, 1, 1,
  ]);
  expect(data.active.exercises.map((row) => row.exerciseId)).toEqual(
    original.exercises.map((row) => row.exerciseId),
  );
  expect(data.active.restSeconds).toBe(90);
  await page.reload();
  await expect(page.locator(".workout-map-group > span")).toHaveCount(10);
  await page.getByRole("button", { name: "Set Map" }).click();
  await page
    .getByRole("button", { name: /^Jump to Barbell bench press set 3,/ })
    .click();
  await expect(
    page.locator(".log-exercise").first().locator('[data-set-index="2"]'),
  ).toBeFocused();
  await page
    .getByRole("button", {
      name: "Complete Barbell bench press set 3",
      exact: true,
    })
    .click();
  await expect(page.locator(".workout-map-group .is-logged")).toHaveCount(1);
  await page.locator(".workout-back").click();
  await expect(page.locator(".hero")).toContainText("1 of 10 sets done");
  await expect(page.locator(".open-session-cut")).toHaveCount(0);
  const showTabs = await page.evaluate(
    () => matchMedia("(max-width: 700px) and (min-height: 481px)").matches,
  );
  await expect(page.locator(".quick-training")).toBeVisible({
    visible: showTabs,
  });
  await page.locator(".hero .start-session").click();
  await expect(page.locator(".workout-map-group .is-logged")).toHaveCount(1);
  expect((await read(page)).active.id).toBe(data.active.id);
});

test("a newer routine in a second tab survives a stale Session Cut preview", async ({
  page,
  context,
}) => {
  const fixture = freshData();
  await page.goto("/");
  await page.evaluate(
    ({ data, key }) => localStorage.setItem(key, JSON.stringify(data)),
    { data: fixture, key: STORAGE_KEY },
  );
  await page.reload();
  await page.locator(".open-session-cut").click();
  const other = await context.newPage();
  await other.goto("/#routines");
  await other.locator(".routine-card").first().click();
  await other
    .getByRole("button", { name: "Edit routine", exact: true })
    .click();
  await other.getByLabel("Routine name").fill("Updated in the other tab");
  await other
    .getByRole("button", { name: "Save routine", exact: true })
    .click();
  await expect(other.getByRole("dialog")).toHaveCount(0);
  const snapshot = await read(other);
  expect(snapshot.routines[0].name).toBe("Updated in the other tab");
  const preview = page.getByRole("dialog");
  await start(preview).click();
  await expect(preview.getByRole("alert")).toContainText("Close Session Cut");
  expect(await read(other)).toEqual(snapshot);
  await page.keyboard.press("Escape");
  await expect(page.locator(".hero h2")).toHaveText(snapshot.routines[0].name);
});

for (const width of [320, 390]) {
  test(
    "next routine, preview validation and quick navigation at " + width + "px",
    async ({ page }) => {
      await page.setViewportSize({ width, height: width === 320 ? 675 : 844 });
      await page.emulateMedia({ reducedMotion: "reduce" });
      const external = new Set();
      page.on("request", (request) => {
        const url = new URL(request.url());
        if (
          ["http:", "https:"].includes(url.protocol) &&
          !["localhost", "127.0.0.1"].includes(url.hostname)
        )
          external.add(url.hostname);
      });
      await openToday(page);
      const quick = page.getByRole("navigation", { name: "Quick navigation" });
      await expect(quick.getByRole("link")).toHaveCount(5);
      await expect(quick.getByRole("link", { name: "Home" })).toHaveAttribute(
        "aria-current",
        "page",
      );
      await page.getByRole("button", { name: "Previous routine" }).click();
      await expect(page.locator(".hero h2")).toHaveText(
        initialData.routines.at(-1).name,
      );
      await page.getByLabel("Choose next session").selectOption({ index: 1 });
      await expect(page.locator(".hero h2")).toHaveText(
        initialData.routines[1].name,
      );
      await expect(quick).toBeVisible();
      const opener = page.locator(".open-session-cut");
      await opener.click();
      const preview = page.getByRole("dialog");
      await expect(preview.locator(".cut-summary")).toContainText(
        initialData.routines[1].name,
      );
      const time = preview.getByRole("spinbutton");
      await time.fill("181");
      await expect(start(preview)).toBeDisabled();
      await expect(preview.getByRole("alert")).toContainText(
        "5 and 180 minutes",
      );
      await time.fill("12.5");
      await expect(start(preview)).toBeDisabled();
      await preview
        .getByRole("button", { name: "Increase time by 5 minutes" })
        .click();
      await expect(time).toHaveValue("18");
      await expect(start(preview)).toBeEnabled();
      await audit(page);
      expect(
        await preview.evaluate(
          (dialog) => dialog.scrollWidth - dialog.clientWidth,
        ),
      ).toBeLessThanOrEqual(1);
      await page.keyboard.press("Escape");
      await expect(opener).toBeFocused();
      await page.getByRole("button", { name: "Next routine" }).click();
      await expect(page.locator(".hero h2")).toHaveText(
        initialData.routines[2].name,
      );
      expect(await page.evaluate(() => document.getAnimations().length)).toBe(
        0,
      );
      for (const [label, route] of [
        ["Library", "library"],
        ["Routines", "routines"],
        ["History", "history"],
        ["Progress", "progress"],
        ["Home", "overview"],
      ]) {
        const tab = quick.getByRole("link", { name: label, exact: true });
        await tab.click();
        await expect(page.locator("main")).toHaveAttribute("data-page", route);
        await expect(tab).toHaveAttribute("aria-current", "page");
        await expect(quick.locator('[aria-current="page"]')).toHaveCount(1);
        expect(
          await page.evaluate(() => document.documentElement.scrollWidth),
        ).toBe(width);
      }
      expect([...external]).toEqual([]);
      await page.getByRole("button", { name: "Toggle navigation" }).click();
      await expect(quick).toBeHidden();
      await page.keyboard.press("Escape");
      await expect(quick).toBeVisible();
    },
  );
}

// WebKitGTK rasterizes a handful of antialiased plate edges differently
// across viewport sizes. Keep exact bytes elsewhere. In WebKit compare all
// 1,458,000 decoded pixels, with no tolerance for the labels or the alpha.
async function comparePrints(page, browserName, first, second) {
  if (browserName !== "webkit" || first.equals(second)) {
    expect(first.equals(second)).toBe(true);
    return;
  }
  const difference = await page.evaluate(
    async (urls) => {
      const pixels = [];
      for (const url of urls) {
        const image = new Image();
        image.src = url;
        await image.decode();
        const canvas = document.createElement("canvas");
        canvas.width = image.naturalWidth;
        canvas.height = image.naturalHeight;
        const ctx = canvas.getContext("2d");
        ctx.drawImage(image, 0, 0);
        pixels.push(ctx.getImageData(0, 0, canvas.width, canvas.height).data);
        canvas.width = canvas.height = 0;
      }
      let changed = 0;
      let largest = 0;
      const [a, b] = pixels;
      for (let i = 0; i < a.length; i += 4) {
        const delta = Math.max(
          Math.abs(a[i] - b[i]),
          Math.abs(a[i + 1] - b[i + 1]),
          Math.abs(a[i + 2] - b[i + 2]),
        );
        const y = Math.floor(i / (4 * 1080));
        if (a[i + 3] !== b[i + 3] || (delta && (y < 180 || y >= 1080)))
          throw new Error("Print framing, text or transparency changed");
        if (delta) changed++;
        largest = Math.max(largest, delta);
      }
      return { changed, largest };
    },
    [first, second].map(
      (png) => "data:image/png;base64," + png.toString("base64"),
    ),
  );
  expect(difference.changed).toBeLessThanOrEqual(100);
  expect(difference.largest).toBeLessThanOrEqual(16);
}

test("Session Print downloads a 1080 × 1350 local still using only checked counts", async ({
  page,
  browserName,
}, info) => {
  const data = freshData();
  const plan = data.routines[0];
  data.history = [0, 1].map((index) => ({
    id: "print-fixture-" + index,
    routineId: plan.id,
    name: "Private name " + index,
    notes: "Private note " + index,
    date: new Date(Date.UTC(2026, 0, 9 + index)).toISOString(),
    duration: 600 + index * 30,
    startedAt: Date.UTC(2026, 0, 9 + index) - 600000,
    exercises: plan.exercises.map((entry, i) => ({
      exerciseId: entry.exerciseId,
      sets: Array.from({ length: [3, 2, 2, 1, 1, 1][i] }, (_, set) => ({
        weight: 15 + index * 10,
        reps: 8 + index,
        // Same ordered counts as the iPhone's SessionPrintTests poster.
        done: set < [3, 1, 1, 0, 0, 1][i],
      })),
    })),
  }));
  await page.addInitScript(
    ({ data, key }) => localStorage.setItem(key, JSON.stringify(data)),
    { data, key: STORAGE_KEY },
  );
  await page.goto("/#history");
  await page.evaluate(() => document.fonts.ready);
  const snapshot = await read(page);
  const dialog = page.getByRole("dialog");
  const print = dialog.getByRole("button", { name: /^Session Print/ });
  const canvas = dialog.locator("canvas");
  const download = dialog.getByRole("button", { name: "Download PNG" });
  async function savePNG(file) {
    await expect(download).toBeEnabled();
    const [fileDownload] = await Promise.all([
      page.waitForEvent("download"),
      download.click(),
    ]);
    expect(fileDownload.suggestedFilename()).toBe("forma-session-print.png");
    const path = info.outputPath(file);
    await fileDownload.saveAs(path);
    const { readFile } = await import("node:fs/promises");
    const bytes = await readFile(path);
    for (const secret of ["Private name", "Private note", "print-fixture-"])
      expect(bytes.includes(secret)).toBe(false);
    expect(bytes.toString("ascii", 1, 4)).toBe("PNG");
    expect([bytes.readUInt32BE(16), bytes.readUInt32BE(20)]).toEqual([
      1080, 1350,
    ]);
    return bytes;
  }
  const images = [];
  const iceImages = [];
  for (const [i, width] of [1280, 320].entries()) {
    await page.setViewportSize({ width, height: 844 });
    await page.locator(".history-row").nth(i).click();
    await expect(canvas).toHaveCount(0);
    await print.click();
    await expect(canvas).toHaveAccessibleName(
      /6 of 10 sets completed across 6 exercises/,
    );
    expect(
      await dialog.evaluate(
        (element) => element.scrollWidth - element.clientWidth,
      ),
    ).toBeLessThanOrEqual(1);
    images.push(await savePNG("view-" + i + ".png"));
    const turn = dialog.getByRole("button", {
      name: "Turn sculpture clockwise",
      exact: true,
    });
    await turn.press("ArrowLeft");
    await expect(canvas).toHaveAccessibleName(/View 8 of 8/);
    await turn.click();
    await expect(canvas).toHaveAccessibleName(/View 1 of 8/);
    await dialog.getByRole("button", { name: "Ice", exact: true }).click();
    await expect(canvas).toHaveAccessibleName(/Ice/);
    const ice = await savePNG("ice-" + i + ".png");
    iceImages.push(ice);
    expect(ice.equals(images[i])).toBe(false);
    await audit(page);
    await print.click();
    await expect(canvas).toHaveCount(0);
    await page.keyboard.press("Escape");
  }
  await comparePrints(page, browserName, ...images);
  await comparePrints(page, browserName, ...iceImages);
  expect(await read(page)).toEqual(snapshot);
});

test("compact navigation has five labeled targets and honors motion preferences", async ({
  page,
}) => {
  await page.setViewportSize({ width: 320, height: 675 });
  await page.emulateMedia({ reducedMotion: "no-preference" });
  await openToday(page);
  const quick = page.getByRole("navigation", { name: "Quick navigation" });
  const links = quick.getByRole("link");
  const targets = await links.evaluateAll((items) =>
    items.map((item) => {
      const { left, right, width, height } = item.getBoundingClientRect();
      const hit = item.contains(
        document.elementFromPoint(
          left + width / 2,
          item.getBoundingClientRect().top + height / 2,
        ),
      );
      return { left, right, width, height, hit };
    }),
  );
  expect(targets).toHaveLength(5);
  for (const [index, target] of targets.entries()) {
    expect(target.hit).toBe(true);
    expect(target.width).toBeGreaterThanOrEqual(44);
    expect(target.height).toBeGreaterThanOrEqual(44);
    expect(target.left).toBeGreaterThanOrEqual(
      index ? targets[index - 1].right - 0.1 : 0,
    );
    expect(target.right).toBeLessThanOrEqual(320);
  }
  await links.first().focus();
  for (let i = 1; i < 5; i++) {
    await page.keyboard.press("Tab");
    await expect(links.nth(i)).toBeFocused();
  }
  const items = [
    ["Routines", "routines", ".plate-edge", "unfold-plate"],
    ["Library", "library", ".page-leaf", "unfold-page"],
    ["History", "history", ".dial-hand", "turn-dial"],
    ["Progress", "progress", ".volume-column", "raise-column"],
    ["Home", "overview", ".day-rays", "unfold-rays"],
  ];
  for (const [name, route, part, animation] of items) {
    const link = quick.getByRole("link", { name, exact: true });
    await link.press("Enter");
    await expect(page.locator("main")).toHaveAttribute("data-page", route);
    await expect(quick.locator('[aria-current="page"]')).toHaveCount(1);
    await expect(link).toHaveAttribute("aria-current", "page");
    await expect(link.locator("svg.training-glyph")).toHaveAttribute(
      "aria-hidden",
      "true",
    );
    await expect(link.locator(part).first()).toHaveCSS(
      "animation-name",
      animation,
    );
  }
  const toggle = page.getByRole("button", { name: "Toggle navigation" });
  await page.evaluate(() => window.scrollTo(0, document.body.scrollHeight));
  const before = await page.locator("main").evaluate((n) => n.scrollHeight);
  await toggle.click();
  await expect(quick).not.toBeVisible();
  await expect(page.locator("main")).toHaveJSProperty("scrollHeight", before);
  await page.keyboard.press("Escape");
  await expect(quick).toBeVisible();
  await page.emulateMedia({ reducedMotion: "reduce" });
  await quick.getByRole("link", { name: "Progress", exact: true }).click();
  await expect(quick.locator('[aria-current="page"]')).toHaveAccessibleName(
    "Progress",
  );
  await expect(quick.locator(".volume-column").first()).toHaveCSS(
    "animation-name",
    "none",
  );
  expect(
    await quick.evaluate(
      (nav) => getComputedStyle(nav, "::before").transitionDuration,
    ),
  ).toBe("0s");
});

test("routine artwork uses small local files and keeps the banner sharp", async ({
  page,
}) => {
  const requests = new Set();
  page.on("request", (request) => {
    const path = new URL(request.url()).pathname;
    if (/^\/images\/studio\/(strength|upper|lower|full)\.webp$/.test(path)) {
      requests.add(path);
    }
  });
  await openToday(page);
  const banner = page.locator(".hero picture img");
  await expect(banner).toHaveCount(1);
  await banner.evaluate((image) => image.decode());
  expect(
    await banner.evaluate((image) => image.naturalWidth),
  ).toBeGreaterThanOrEqual(1536);
  const cards = page.locator(".routine-card .routine-photo img");
  await expect(cards).toHaveCount(3);
  for (const card of await cards.all()) {
    await card.scrollIntoViewIfNeeded();
    const image = await card.evaluate(async (element) => {
      await element.decode();
      const source = new URL(element.currentSrc);
      return {
        local: source.origin === location.origin,
        path: source.pathname,
        width: element.naturalWidth,
      };
    });
    expect(image.local).toBe(true);
    expect(image.width).toBeGreaterThan(0);
    expect(image.path).toMatch(
      /^\/images\/studio\/(upper|full|lower)-(432|864)\.webp$/,
    );
  }
  const source = () =>
    banner.evaluate((image) => new URL(image.currentSrc).pathname);
  const compact = await page.evaluate(
    () => matchMedia("(max-width: 700px)").matches,
  );
  const first = "/images/studio/" + (compact ? "upper" : "strength") + ".webp";
  expect(await source()).toBe(first);
  expect([...requests]).toEqual([first]);
  await page.setViewportSize({ width: compact ? 1200 : 390, height: 844 });
  const next = "/images/studio/" + (compact ? "strength" : "upper") + ".webp";
  await expect.poll(source).toBe(next);
  await banner.evaluate((image) => image.decode());
  expect([...requests].sort()).toEqual([first, next].sort());
  await page.locator(".routine-card").first().click();
  const preview = page.locator(".routine-blueprint img");
  await expect(preview).toBeVisible();
  const ratio = await preview.evaluate(async (element) => {
    await element.decode();
    const rect = element.getBoundingClientRect();
    return rect.width / rect.height;
  });
  expect(ratio).toBeCloseTo(1.5, 1);
});
