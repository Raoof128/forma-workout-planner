/**
 * Run after scripts/exercise-svg/build.py. Each guide's spoken instructions
 * and pose come from the same timed rig. Only the drawing is captured.
 * The app renders the cue as accessible, scalable text in both clients.
 */
import { chromium } from "playwright";
import { lstat, mkdir, rename, writeFile } from "node:fs/promises";
import path from "node:path";
import process from "node:process";
import console from "node:console";
import { fileURLToPath, URL } from "node:url";
import { animations, drawing, makeStage } from "./exercise-stage.mjs";

const folder = fileURLToPath(
  new URL("../public/exercise-steps", import.meta.url),
);
await mkdir(folder, { recursive: true });
if (!(await lstat(folder)).isDirectory())
  throw new Error("Unexpected exercise step directory");
const inputs = process.argv.slice(2);
const ids = inputs.length ? inputs : Object.keys(animations);
const browser = await chromium.launch();
let count = 0;
try {
  const { page, load, seek } = await makeStage(browser);
  for (const id of ids) {
    const { steps, seconds } = drawing(id);
    if (!Array.isArray(steps) || steps.length < 2 || steps.length > 12)
      throw new Error("Invalid study sequence: " + id);
    await load(id);
    await page.evaluate(() => {
      for (const label of globalThis.document.querySelectorAll("svg > text")) {
        if (Number(label.getAttribute("y")) < 100)
          label.style.visibility = "hidden";
      }
    });
    for (const [index, step] of steps.entries()) {
      const name = id + "-" + index + ".png";
      if (
        step.src !== "/exercise-steps/" + name ||
        !Number.isFinite(step.time) ||
        step.time < 0 ||
        step.time >= seconds ||
        (index > 0 && step.time <= steps[index - 1].time)
      )
        throw new Error("Invalid cue for " + name);
      await seek(step.time);
      const cue = await page.evaluate(() =>
        Array.from(globalThis.document.querySelectorAll('svg > text[y="680"]'))
          .filter(
            (label) => Number(globalThis.getComputedStyle(label).opacity) > 0.5,
          )
          .map((label) => label.textContent.trim()),
      );
      if (cue.length !== 1 || cue[0] !== step.cue)
        throw new Error("Caption and pose disagree at " + name);
      const image = await page.screenshot({
        type: "png",
        clip: { x: 0, y: 74, width: 960, height: 576 },
      });
      const output = path.join(folder, name);
      const pending = output + "." + process.pid + ".tmp";
      await writeFile(pending, image, { flag: "wx" });
      await rename(pending, output);
      count++;
    }
  }
  console.log("Recorded " + count + " poses in " + ids.length + " guides.");
} finally {
  await browser.close();
}
