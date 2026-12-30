import { test, expect } from "@playwright/test";
import { audit } from "./studio-audit.js";
import animations from "../src/catalog/animations.json" with { type: "json" };

const button = (where, name) =>
  where.getByRole("button", { name, exact: true });
const exercise = "Barbell back squat";

async function openGuide(page, name = exercise) {
  await page.goto("/#library");
  await page.getByLabel("Search exercise library").fill(name);
  await page
    .locator(".library-card")
    .filter({
      has: page.getByRole("heading", { name, exact: true }),
    })
    .click();
  return page.getByRole("dialog", { name, exact: true });
}

test("rewritten and substituted guides distinguish the original exercise entry", async ({
  page,
}) => {
  await page.setViewportSize({ width: 320, height: 680 });
  for (const [name, id] of [
    ["Frog stand balance", "1238"],
    ["Nordic Curl", "910"],
  ]) {
    const dialog = await openGuide(page, name);
    const sources = dialog.locator(".guide-technique .exercise-attribution");
    const original = sources.filter({ hasText: "Original exercise entry" });
    const link = original.getByRole("link", { name: "wger", exact: true });
    await expect(link).toHaveAttribute(
      "href",
      "https://wger.de/en/exercise/" + id + "/view/",
    );
    await expect(link).toHaveAttribute("rel", "noopener noreferrer");
    await expect(original).toContainText("CC-BY-SA 4");
    await expect(original).toContainText("HTML removed");
    if (name === "Nordic Curl") {
      const guide = sources.filter({ hasText: "Instructions" });
      await expect(guide).toContainText("Free Exercise DB");
      await expect(guide).toContainText("Unlicense");
    } else {
      await expect(sources.filter({ hasText: "Instructions" })).toHaveCount(0);
      await expect(
        sources.filter({ hasText: "Additional references" }),
      ).toBeVisible();
    }
    await expect
      .poll(() => dialog.evaluate((el) => el.scrollWidth - el.clientWidth))
      .toBeLessThanOrEqual(1);
    await button(dialog, "Got it").click();
  }
});

test("a guide can be studied in both directions without playing a video", async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  const requested = [];
  page.on("request", (request) => {
    const path = new URL(request.url()).pathname;
    if (path.startsWith("/exercise-")) requested.push(path);
  });
  const dialog = await openGuide(page);
  const photo = dialog.locator(".exercise-animation img:visible");
  const guide = animations.squat;
  const next = button(dialog, "Next step");
  const back = button(dialog, "Previous step");
  const play = button(dialog, "Play demonstration of " + exercise);
  await expect(dialog.locator("video")).toHaveCount(0);
  await expect(photo).toHaveAttribute("src", guide.still);
  await button(dialog, "Study " + exercise + " step by step").press("Enter");
  await expect(next).toBeFocused();
  await expect(back).toBeDisabled();
  for (const [index, pose] of guide.steps.entries()) {
    if (index) await next.press("Enter");
    await expect(dialog.getByText(pose.cue, { exact: true })).toBeVisible();
    await expect(photo).toHaveAttribute("src", pose.src);
    await expect
      .poll(() => photo.evaluate((image) => image.naturalWidth))
      .toBe(960);
  }
  await expect(next).toBeDisabled();
  await next.press("Enter");
  await expect(photo).toHaveAttribute("src", guide.steps.at(-1).src);
  await back.press("Enter");
  await expect(photo).toHaveAttribute("src", guide.steps.at(-2).src);
  await page.emulateMedia({ reducedMotion: "no-preference" });
  await expect(photo).toHaveAttribute("src", guide.steps.at(-2).src);
  expect(requested).not.toContain(guide.src);
  expect(requested.some((path) => path.startsWith("/exercise-demos/"))).toBe(
    false,
  );
  await audit(page);
  await play.press("Enter");
  await expect(photo).toHaveAttribute("src", guide.src);
  const pause = button(dialog, "Pause demonstration of " + exercise);
  await expect(pause).toBeFocused();
  await pause.press("Enter");
  await expect(photo).toHaveAttribute("src", guide.still);
});

for (const motion of ["reduce", "no-preference"]) {
  test(
    "study keeps adjacent frames ready on the first paint in both directions with " +
      motion,
    async ({ page }) => {
      await page.emulateMedia({ reducedMotion: motion });
      const dialog = await openGuide(page);
      const { steps } = animations.squat;
      const frame = dialog.locator(".exercise-step-frame");
      await expect(frame).toHaveCount(0);
      await button(dialog, "Study 4 steps").click();
      const visible = frame.locator("img:visible");
      await expect(visible).toHaveCount(1);
      for (const [i, action] of [
        [1, "Next step"],
        [2, "Next step"],
        [3, "Next step"],
        [2, "Previous step"],
        [1, "Previous step"],
        [0, "Previous step"],
      ]) {
        // A normal Playwright assertion retries. Sample the first paint instead
        // so a blank frame that disappears on the next tick fails this test.
        const target = frame.locator('img[src="' + steps[i].src + '"]');
        await expect(target).toHaveCount(1);
        await expect(target).toBeHidden();
        await expect
          .poll(() => target.evaluate((n) => n.naturalWidth))
          .toBe(960);
        await expect(target).not.toHaveAttribute("data-loading");
        const firstFrame = await button(dialog, action).evaluate(
          async (control) => {
            const root = control.closest(".exercise-animation");
            control.click();
            await new Promise((resolve) => requestAnimationFrame(resolve));
            const poses = [...root.querySelectorAll("img")];
            return {
              total: poses.length,
              current: poses
                .filter(
                  (n) =>
                    n.getClientRects().length > 0 &&
                    Number(getComputedStyle(n).opacity) === 1,
                )
                .map((n) => [n.getAttribute("src"), n.naturalWidth]),
              cue: root.querySelector(".exercise-step-cue p").textContent,
              loading: Boolean(
                root.querySelector(".exercise-step-frame > span"),
              ),
            };
          },
        );
        expect(firstFrame).toEqual({
          total: i === 0 || i === steps.length - 1 ? 2 : 3,
          current: [[steps[i].src, 960]],
          cue: steps[i].cue,
          loading: false,
        });
        await expect(frame.getByRole("img")).toHaveCount(1);
        await expect(visible).toHaveAccessibleName(
          "How to perform " +
            exercise +
            ": step " +
            (i + 1) +
            " of " +
            steps.length,
        );
      }
      await button(dialog, "Back to guide").click();
      await expect(frame).toHaveCount(0);
    },
  );
}

test("slow and failed study loads never show a previous pose or lose the new cue", async ({
  page,
}) => {
  const { steps } = animations.squat;
  let release;
  const pending = new Promise((resolve) => {
    release = resolve;
  });
  let requests = 0;
  await page.route("**/exercise-steps/squat-1.png", async (route) => {
    if (++requests === 1) {
      await pending;
      await route.abort();
      return;
    }
    await route.continue();
  });
  const dialog = await openGuide(page);
  const frame = dialog.locator(".exercise-step-frame");
  await button(dialog, "Study 4 steps").click();
  try {
    await expect.poll(() => requests).toBe(1);
    await expect(frame.locator("img:visible")).toHaveAttribute(
      "src",
      steps[0].src,
    );
    await button(dialog, "Next step").click();
    await expect(frame.getByText("Loading step…")).toBeVisible();
    await expect(frame.locator("img:visible")).toHaveAttribute(
      "src",
      steps[1].src,
    );
    await expect(frame.locator("img:visible")).toHaveCSS("opacity", "0");
    await expect(dialog.getByText(steps[1].cue, { exact: true })).toBeVisible();
    await button(dialog, "Previous step").click();
  } finally {
    release();
  }
  await expect(frame.locator('img[src="' + steps[1].src + '"]')).toHaveCount(0);
  await expect(frame.getByText(/unavailable/)).toHaveCount(0);
  await expect(frame.locator("img:visible")).toHaveAttribute(
    "src",
    steps[0].src,
  );
  await button(dialog, "Next step").click();
  await expect.poll(() => requests).toBe(2);
  await expect(frame.locator("img:visible")).toHaveAttribute(
    "src",
    steps[1].src,
  );
  await expect(frame.locator("img:visible")).toHaveCSS("opacity", "1");
  await expect(dialog.getByText(steps[1].cue, { exact: true })).toBeVisible();
});

test("study requests just the selected frame when data saving is enabled", async ({
  page,
}) => {
  await page.addInitScript(() =>
    Object.defineProperty(navigator, "connection", {
      configurable: true,
      value: { saveData: true },
    }),
  );
  const requested = new Set();
  page.on("request", (r) => {
    const path = new URL(r.url()).pathname;
    if (path.startsWith("/exercise-steps/")) requested.add(path);
  });
  const dialog = await openGuide(page);
  const frame = dialog.locator(".exercise-step-frame");
  await button(dialog, "Study 4 steps").click();
  for (const i of [0, 1]) {
    if (i) await button(dialog, "Next step").click();
    await expect(frame.locator("img")).toHaveCount(1);
    await expect(frame.locator("img")).toHaveCSS("opacity", "1");
    expect([...requested]).toEqual(
      animations.squat.steps.slice(0, i + 1).map((s) => s.src),
    );
  }
});

test("a missing study pose keeps the cue and other steps available at 320px", async ({
  page,
}) => {
  await page.setViewportSize({ width: 320, height: 690 });
  await page.route("**/exercise-steps/squat-0.png", (route) => route.abort());
  const dialog = await openGuide(page);
  await button(dialog, "Study " + exercise + " step by step").click();
  await expect(dialog.getByText(/Step image unavailable/)).toBeVisible();
  await expect(
    dialog.getByText(animations.squat.steps[0].cue, { exact: true }),
  ).toBeVisible();
  await button(dialog, "Next step").click();
  await expect(
    dialog.locator(".exercise-animation img:visible"),
  ).toHaveAttribute("src", animations.squat.steps[1].src);
  await expect(dialog.getByText(/Step image unavailable/)).toHaveCount(0);
  const layout = await dialog.evaluate((root) => {
    const player = root.querySelector(".exercise-animation");
    return [root, player].map((node) => node.scrollWidth - node.clientWidth);
  });
  expect(Math.max(...layout)).toBeLessThanOrEqual(1);
});

test("the quick study view fits the pose and controls and can return without autoplay", async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  for (const [width, height] of [
    [320, 680],
    [390, 844],
    [1360, 820],
  ]) {
    await page.setViewportSize({ width, height });
    const dialog = await openGuide(page);
    const sequence = animations.squat;
    const enter = button(dialog, "Study " + sequence.steps.length + " steps");
    await expect(enter).toBeInViewport();
    await enter.click();
    const back = button(dialog, "Back to guide");
    const next = button(dialog, "Next step");
    await expect(next).toBeFocused();
    await expect(back).toBeVisible();
    await expect(dialog.locator(".guide-overview")).toBeHidden();
    await expect(
      dialog.locator(".exercise-step-frame img:visible"),
    ).toHaveAttribute("src", sequence.steps[0].src);
    await next.press("Enter");
    await expect(
      dialog.locator(".exercise-step-frame img:visible"),
    ).toHaveAttribute("src", sequence.steps[1].src);
    const state = await dialog.evaluate((root) => {
      const box = (selector) =>
        root.querySelector(selector).getBoundingClientRect();
      const frame = box(".exercise-step-frame");
      const controls = box(".exercise-animation-controls");
      return {
        inset: frame.top - box(".modal-header").bottom,
        bottom: root.getBoundingClientRect().bottom - controls.bottom,
        overflow: root.scrollWidth - root.clientWidth,
        animated: getComputedStyle(
          root.querySelector(".exercise-step-frame img:not([hidden])"),
        ).animationName,
      };
    });
    expect(state.inset).toBeGreaterThanOrEqual(-1);
    expect(state.bottom).toBeGreaterThanOrEqual(-1);
    expect(state.overflow).toBeLessThanOrEqual(1);
    expect(state.animated).toBe("none");
    await back.click();
    await expect(enter).toBeFocused();
    await expect(dialog.locator(".guide-overview")).toBeVisible();
    await expect(
      dialog.locator(".exercise-animation img:visible"),
    ).toHaveAttribute("src", sequence.still);
    await page.keyboard.press("Escape");
    await expect(dialog).toHaveCount(0);
  }
});

test("formatted instructions preserve the detailed exercise and attribution", async ({
  page,
}) => {
  await page.setViewportSize({ width: 390, height: 844 });
  const dialog = await openGuide(page, "Incline Static Hold");
  const technique = dialog.locator(".guide-technique");
  const instructions = technique.locator(".instruction");
  await expect(instructions.locator("strong").first()).toHaveText("Execution");
  await expect(instructions).toContainText("20–45 seconds");
  await expect(instructions).toHaveText(/1\. Hold Position:\n• Lower/);
  await expect(instructions).not.toContainText("**");
  await expect(
    technique.locator(".exercise-attribution").first(),
  ).toContainText("wger");
  await expect(instructions.locator("a, img, video, iframe")).toHaveCount(0);
});

test("both study shortcuts return to a still and leave playback under user control", async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: "no-preference" });
  const dialog = await openGuide(page);
  const player = dialog.locator(".exercise-animation");
  const { src, still } = animations.squat;
  const image = player.getByRole("img");
  for (const action of [
    "Study 4 steps",
    "Study " + exercise + " step by step",
  ]) {
    await expect(image).toHaveAttribute("src", src);
    await button(dialog, action).click();
    await expect(player.locator(".exercise-step-frame")).toBeVisible();
    await button(dialog, "Back to guide").click();
    const play = button(dialog, "Play demonstration of " + exercise);
    await expect(play).toBeVisible();
    await expect(image).toHaveAttribute("src", still);
    await play.click();
    await expect(image).toHaveAttribute("src", src);
  }
});

test("a failed loop and a missing still can be retried without disabling study", async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: "no-preference" });
  const { src, still, steps } = animations.squat;
  let loops = 0,
    stills = 0;
  await page.route("**" + src, (r) =>
    ++loops === 1 ? r.abort() : r.continue(),
  );
  await page.route("**" + still, (r) =>
    ++stills === 1 ? r.abort() : r.continue(),
  );
  const dialog = await openGuide(page);
  const player = dialog.locator(".exercise-animation");
  await player.scrollIntoViewIfNeeded();
  await expect(player.getByText("Start position unavailable.")).toBeVisible();
  await expect(
    button(dialog, "Play demonstration of " + exercise),
  ).toBeEnabled();
  await button(dialog, "Retry still image").click();
  const image = player.getByRole("img");
  await expect(image).toHaveAttribute("src", still);
  await expect
    .poll(() => image.evaluate((n) => n.naturalWidth))
    .toBeGreaterThan(0);
  await button(dialog, "Study 4 steps").click();
  await expect(image).toHaveAttribute("src", steps[0].src);
  await button(dialog, "Play demonstration of " + exercise).click();
  await expect(image).toHaveAttribute("src", src);
  await expect
    .poll(() => image.evaluate((n) => n.naturalWidth))
    .toBeGreaterThan(0);
  await expect(player.getByText(/unavailable/)).toHaveCount(0);
  await expect(
    button(dialog, "Pause demonstration of " + exercise),
  ).toBeVisible();
});

test("a failed animation falls back to the start pose with a working Play retry", async ({
  page,
}) => {
  await page.emulateMedia({ reducedMotion: "no-preference" });
  const { src, still } = animations.squat;
  let loops = 0;
  await page.route("**" + src, (r) =>
    ++loops === 1 ? r.abort() : r.continue(),
  );
  const dialog = await openGuide(page);
  const player = dialog.locator(".exercise-animation");
  await player.scrollIntoViewIfNeeded();
  await expect(player.getByText(/Animation unavailable/)).toBeVisible();
  const image = player.getByRole("img");
  await expect(image).toHaveAttribute("src", still);
  await button(dialog, "Play demonstration of " + exercise).click();
  await expect(image).toHaveAttribute("src", src);
  await expect
    .poll(() => image.evaluate((n) => n.naturalWidth))
    .toBeGreaterThan(0);
  await expect(player.getByText(/unavailable/)).toHaveCount(0);
});
