import { verifyAliasCollisionMigration } from "./helpers.js";
import { test, expect } from "@playwright/test";

test("program every field, reload, overview, superset rest and actual RPE", async ({
  page,
  isMobile,
}) => {
  await page.goto("/#routines");
  await page
    .getByRole("button", { name: "Create routine", exact: true })
    .click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Routine name").fill("Program v2");
  for (const name of [
    "Incline Dumbbell Press",
    "Dumbbell reverse lunge",
    "Leg press",
  ]) {
    await dialog
      .getByRole("textbox", { name: "Search exercises for routine" })
      .fill(name);
    await dialog
      .getByRole("button")
      .filter({ hasText: name })
      .filter({ has: page.locator("small") })
      .first()
      .click();
  }
  await dialog
    .getByLabel("Incline Dumbbell Press: Reps", { exact: true })
    .fill("8–10");
  await dialog
    .getByLabel("Incline Dumbbell Press: RPE", { exact: true })
    .fill("8");
  await dialog
    .getByLabel("Incline Dumbbell Press: Rest (s)", { exact: true })
    .fill("90");
  await dialog.getByLabel("Options for Incline Dumbbell Press").click();
  await dialog
    .getByLabel("Incline Dumbbell Press: Note / variant cue", { exact: true })
    .fill("30° bench");
  await dialog
    .getByLabel("Dumbbell reverse lunge: RPE", { exact: true })
    .fill("8");
  await dialog
    .getByLabel("Dumbbell reverse lunge: Rest (s)", { exact: true })
    .fill("75");
  await dialog.getByLabel("Options for Dumbbell reverse lunge").click();
  await expect(
    dialog.getByLabel(
      "Dumbbell reverse lunge: Reps per leg · log left and right separately",
      { exact: true },
    ),
  ).toBeChecked();
  await dialog
    .getByLabel("Dumbbell reverse lunge: Superset with previous exercise", {
      exact: true,
    })
    .check();
  await dialog.getByLabel("Leg press: RPE", { exact: true }).fill("8");
  await dialog.getByLabel("Leg press: Rest (s)", { exact: true }).fill("90");
  await dialog.getByLabel("Options for Leg press").click();
  await dialog
    .getByLabel("Leg press: Note / variant cue", { exact: true })
    .fill("wide stance <b>cue</b>");
  await dialog
    .getByRole("button", { name: "Save routine", exact: true })
    .click();
  await expect(dialog).toHaveCount(0);
  await page.reload();
  await page.getByRole("button", { name: /Program v2.*3 exercises/ }).click();
  const overview = page.getByRole("dialog");
  await expect(overview.getByText("3 × 8–10 reps")).toBeVisible();
  await expect(overview.getByText("3 × 10 / leg")).toBeVisible();
  await expect(
    overview.getByText("wide stance <b>cue</b>", { exact: true }),
  ).toBeVisible();
  await expect(overview.locator("b")).toHaveCount(0);
  await expect(overview.getByText("A1", { exact: true })).toBeVisible();
  await expect(overview.getByText("A2", { exact: true })).toBeVisible();
  await overview
    .getByRole("button", { name: "Start workout", exact: true })
    .click();
  await expect(
    page.getByRole("heading", { name: "Program v2", level: 1, exact: true }),
  ).toBeVisible();
  await expect(
    page.getByText("Target: 8–10 reps", { exact: false }),
  ).toBeVisible();
  await page
    .getByLabel("Incline Dumbbell Press set 1 rpe", { exact: true })
    .fill("8.5");
  await page
    .getByRole("button", {
      name: "Complete Incline Dumbbell Press set 1",
      exact: true,
    })
    .click();
  if (isMobile)
    await page
      .getByRole("button", { name: /^Rest \d\d:\d\d\s*: open rest timer$/ })
      .click();
  await expect(page.getByRole("timer")).toHaveText("00:00");
  if (isMobile)
    await page
      .getByRole("button", { name: "Close dialog", exact: true })
      .click();
  await page
    .getByRole("button", {
      name: "Complete Dumbbell reverse lunge set 1",
      exact: true,
    })
    .click();
  if (isMobile)
    await page
      .getByRole("button", { name: /^Rest \d\d:\d\d\s*: open rest timer$/ })
      .click();
  await expect(page.getByRole("timer")).toHaveText(/01:1[0-5]/);
  await page
    .getByRole("button", { name: "+15 s: add 15 seconds", exact: true })
    .click();
  await expect(page.getByRole("timer")).toHaveText(/01:[23]\d/);
  await page.reload();
  await expect(
    page.getByLabel("Incline Dumbbell Press set 1 rpe", { exact: true }),
  ).toHaveValue("8.5");
  if (isMobile)
    await page
      .getByRole("button", { name: /^Rest \d\d:\d\d\s*: open rest timer$/ })
      .click();
  await expect(page.getByRole("timer")).toHaveText(/01:[123]\d/);
  await page.getByRole("button", { name: "Skip", exact: true }).click();
  await expect(page.getByRole("timer")).toHaveText("00:00");
});

test("duplicate routine is independent; drag and arrows preserve programming", async ({
  page,
  browserName,
}) => {
  await page.goto("/#routines");
  await page.getByLabel("Actions for Upper body strength").click();
  await page
    .getByRole("button", { name: "Duplicate routine", exact: true })
    .click();
  await expect(
    page
      .getByRole("dialog")
      .getByRole("heading", { name: "Upper body strength copy", exact: true }),
  ).toBeVisible();
  await page.getByRole("button", { name: "Edit routine", exact: true }).click();
  const dialog = page.getByRole("dialog");
  await dialog
    .getByLabel("Barbell bench press: Reps", { exact: true })
    .fill("6-8");
  await dialog
    .getByRole("button", { name: "Move Barbell bench press down", exact: true })
    .click();
  await expect(
    dialog.locator(".prescription:not(.labels)").nth(1),
  ).toContainText("Barbell bench press");
  if (browserName === "chromium") {
    await dialog
      .getByRole("button", { name: "Drag Barbell bench press", exact: true })
      .dragTo(dialog.locator(".prescription:not(.labels)").nth(0));
    await expect(
      dialog.locator(".prescription:not(.labels)").first(),
    ).toContainText("Barbell bench press");
  }
  await dialog
    .getByRole("button", { name: "Save routine", exact: true })
    .click();
  await page
    .getByRole("button", {
      name: /^Upper body strength 6 exercises (?:· )?50 min$/,
    })
    .click();
  // The one-arm row is a reviewed unilateral movement: it shows reps per arm.
  await expect(page.getByRole("dialog").getByText("3 × 10 reps")).toHaveCount(
    5,
  );
  await expect(page.getByRole("dialog").getByText("3 × 10 / arm")).toHaveCount(
    1,
  );
});

test("removing and reselecting a superset exercise leaves a saveable routine", async ({
  page,
}) => {
  await page.goto("/#routines");
  await page
    .getByRole("button", { name: "Create routine", exact: true })
    .click();
  const dialog = page.getByRole("dialog");
  await dialog.getByLabel("Routine name").fill("Restored superset");
  for (const name of ["Barbell bench press", "One-arm dumbbell row"]) {
    await dialog.getByLabel("Search exercises for routine").fill(name);
    await dialog
      .locator(".exercise-picker button")
      .filter({ hasText: name })
      .first()
      .click();
  }
  await dialog.getByLabel("Options for One-arm dumbbell row").click();
  await dialog
    .getByLabel("One-arm dumbbell row: Superset with previous exercise", {
      exact: true,
    })
    .check();
  const row = dialog
    .locator(".exercise-picker button")
    .filter({ hasText: "One-arm dumbbell row" })
    .first();
  await row.click();
  await row.click();
  await dialog
    .getByRole("button", { name: "Save routine", exact: true })
    .click();
  await expect(dialog).toHaveCount(0);
});

test("first migrated alias collision starts immediately without a false stale-routine conflict", async ({
  page,
}) => {
  await verifyAliasCollisionMigration(page);
});

test("loading the first exercise keeps the next picker target under the pointer", async ({
  page,
}) => {
  // The desktop modal has room to grow as the prescription editor loads.
  await page.setViewportSize({ width: 1536, height: 1024 });
  let release;
  const gate = new Promise((resolve) => {
    release = resolve;
  });
  await page.route(
    /RoutinePrescriptions(?:\.jsx|-[^/]+\.js)(?:\?.*)?$/,
    async (route) => {
      await gate;
      await route.continue();
    },
  );
  const dialog = page.getByRole("dialog");
  const search = dialog.getByLabel("Search exercises for routine");
  const picker = dialog.locator(".exercise-picker button");
  const second = picker.filter({ hasText: "One-arm dumbbell row" }).first();
  let before;
  try {
    await page.goto("/#routines");
    await page
      .getByRole("button", { name: "Create routine", exact: true })
      .click();
    await dialog.getByLabel("Routine name").fill("Steady selection");
    await search.fill("Barbell bench press");
    await picker.filter({ hasText: "Barbell bench press" }).first().click();
    await expect(dialog.getByText("Loading exercise order")).toBeVisible();
    await search.fill("One-arm dumbbell row");
    await expect(second).toBeVisible();
    await second.scrollIntoViewIfNeeded();
    before = await second.boundingBox();
    await page.mouse.move(
      before.x + before.width / 2,
      before.y + before.height / 2,
    );
    await page.mouse.down();
  } finally {
    release();
  }
  try {
    await expect(dialog.locator(".prescription:not(.labels)")).toHaveCount(1);
  } finally {
    await page.mouse.up();
  }
  const after = await second.boundingBox();
  expect(Math.abs(after.y - before.y)).toBeLessThanOrEqual(1);
  await expect(second).toHaveAttribute("aria-pressed", "true");
  await expect(
    dialog.getByLabel("Options for One-arm dumbbell row"),
  ).toHaveCount(1);
});
