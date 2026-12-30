import { test, expect } from "@playwright/test";
import { readFile } from "node:fs/promises";
import { audit } from "./studio-audit.js";

const button = (page, name) => page.getByRole("button", { name, exact: true });
const chapter = (page, name) => page.getByRole("main", { name, exact: true });

test("the interactive tour keeps sample state local and exports the selected angle", async ({
  page,
  baseURL,
}, info) => {
  const unexpected = [];
  const storageAccess = [];
  const allowed = new URL(baseURL).origin;
  page.on("request", (request) => {
    const address = new URL(request.url());
    if (
      ["http:", "https:"].includes(address.protocol) &&
      (address.origin !== allowed ||
        address.pathname.startsWith("/api/") ||
        request.method() !== "GET")
    )
      unexpected.push(address.pathname);
  });
  await page.addInitScript(() => {
    // A visitor can already have an active workout in this browser.
    localStorage.setItem("forma-v1", "untouched");
    for (const key of ["getItem", "setItem", "removeItem", "clear"]) {
      const original = Storage.prototype[key];
      Storage.prototype[key] = function (...args) {
        if (args[0] === "forma-v1" || key === "clear")
          console.info("WORKSPACE-" + key);
        return original.apply(this, args);
      };
    }
  });
  page.on("console", (entry) => {
    if (entry.text().startsWith("WORKSPACE-")) storageAccess.push(entry.text());
  });
  const response = await page.goto("/tour/");
  expect(response?.ok()).toBe(true);
  await expect(chapter(page, "Session Cut")).toBeVisible();
  await expect(button(page, "20 min")).toHaveAttribute("aria-pressed", "true");
  const counter = page.locator(".tour-count");
  await expect(counter).toContainText("10 of 18 sets");
  for (const [minutes, retained] of [
    [10, 5],
    [30, 15],
    [20, 10],
  ]) {
    await button(page, minutes + " min").click();
    await expect(counter).toContainText(retained + " of 18 sets");
    await expect(page.locator("[data-kept=true]")).toHaveCount(retained);
  }
  await audit(page);
  await button(page, "Try Set Map").click();
  await expect(chapter(page, "Set Map")).toBeVisible();
  await expect(page.getByRole("heading", { level: 1 })).toBeFocused();
  await expect(counter).toContainText("6 of 10 sets");
  await expect(page.locator(".tour-movement button")).toHaveCount(10);
  await button(page, "Lat pulldown, set 2").click();
  await expect(counter).toContainText("7 of 10 sets");
  await audit(page);
  await button(page, "See Session Print").click();
  const art = page.getByRole("img", { name: /Sample Session Print/ });
  await expect(art).toHaveAccessibleName(
    /7 of 10 sets completed across 6 exercises.*View 1 of 8/,
  );
  await button(page, "Ember").click();
  await button(page, "Turn sculpture clockwise").press("ArrowLeft");
  await expect(art).toHaveAccessibleName(/Ember.*View 8 of 8/);
  const save = button(page, "Save sample print");
  await expect(save).toBeEnabled();
  await audit(page);
  const [download] = await Promise.all([
    page.waitForEvent("download"),
    save.click(),
  ]);
  expect(download.suggestedFilename()).toBe("forma-sample-print.png");
  const path = info.outputPath("sample.png");
  await download.saveAs(path);
  const png = await readFile(path);
  expect(png.toString("ascii", 1, 4)).toBe("PNG");
  expect([png.readUInt32BE(16), png.readUInt32BE(20)]).toEqual([1080, 1350]);
  await button(page, "Set Map").click();
  await expect(button(page, "Lat pulldown, set 2")).toHaveAttribute(
    "aria-pressed",
    "true",
  );
  await button(page, "Start over").click();
  await expect(chapter(page, "Session Cut")).toBeVisible();
  await button(page, "Set Map").click();
  await expect(counter).toContainText("6 of 10 sets");
  await expect(page.getByRole("link", { name: "Open FORMA" })).toHaveAttribute(
    "href",
    "/#overview",
  );
  expect(unexpected).toEqual([]);
  expect(storageAccess).toEqual([]);
  expect(await page.evaluate(() => localStorage["forma-v1"])).toBe("untouched");
});

test("tour fits narrow screens, respects reduced motion and offers a way back from zero checks", async ({
  page,
}) => {
  await page.setViewportSize({ width: 320, height: 667 });
  await page.emulateMedia({ reducedMotion: "reduce" });
  await page.goto("/tour/");
  async function checkScreen() {
    expect(
      await page.evaluate(() => document.documentElement.scrollWidth),
    ).toBe(320);
    expect(await page.evaluate(() => document.getAnimations().length)).toBe(0);
    const undersized = await page.locator("button,a").evaluateAll((controls) =>
      controls
        .filter((control) => {
          const box = control.getBoundingClientRect();
          return box.width && (box.height < 43.9 || box.width < 43.9);
        })
        .map(
          (control) =>
            control.getAttribute("aria-label") || control.textContent,
        ),
    );
    expect(undersized).toEqual([]);
  }
  await expect(chapter(page, "Session Cut")).toBeVisible();
  await button(page, "30 min").click();
  await checkScreen();
  await button(page, "Try Set Map").click();
  await checkScreen();
  await expect(page.locator(".tour-movement button")).toHaveCount(15);
  const checks = page.locator(".tour-movement button[aria-pressed=true]");
  const initiallyChecked = await checks.count();
  for (let i = 0; i < initiallyChecked; i++) await checks.first().click();
  await expect(
    page.getByText("Check a set to see your Session Print."),
  ).toBeVisible();
  await expect(button(page, "Session Print")).toBeDisabled();
  await button(page, "Barbell bench press, set 2").click();
  await button(page, "Session Print").click();
  await expect(button(page, "Save sample print")).toBeEnabled();
  await checkScreen();
  await button(page, "Turn sculpture counterclockwise").click();
  await expect(page.locator("canvas")).toHaveAccessibleName(/View 8 of 8/);
  await expect(button(page, "Save sample print")).toBeEnabled();
  await button(page, "Start over").click();
  await expect(button(page, "20 min")).toHaveAttribute("aria-pressed", "true");
});
