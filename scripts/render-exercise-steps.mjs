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

// Frame the complete range of this exercise once, so the camera never
// follows a moving limb. The looping movie has a title and a progress rail.
// The study view uses that space for movement and renders its own captions.
function frameStudy(times) {
  const svg = globalThis.document.documentElement;
  const floor = svg.querySelector('rect[width="960"][y]');
  const line = svg.querySelector('line[x1="0"][x2="960"]');
  const paper = svg.querySelector('rect[width="960"]:not([y])');
  if (!floor || !paper) throw new Error("Unrecognized drawing surface");
  for (const label of svg.querySelectorAll(
    ':scope > text, :scope > rect[y="698"]',
  )) {
    const y = Number(label.getAttribute("y"));
    if (y < 100 || y >= 680) label.style.visibility = "hidden";
  }
  const figures = Array.from(
    svg.querySelectorAll(
      "circle, ellipse, line, path, polygon, polyline, rect, text",
    ),
  ).filter(
    (node) =>
      node !== line &&
      node !== paper &&
      node !== floor &&
      globalThis.getComputedStyle(node).visibility !== "hidden",
  );
  let left = Infinity,
    top = Infinity,
    right = -Infinity,
    bottom = -Infinity;
  for (const time of times) {
    svg.setCurrentTime(time);
    for (const node of figures) {
      const bounds = node.getBoundingClientRect();
      const style = globalThis.getComputedStyle(node);
      // SVG geometry bounds omit the round caps at hands, feet and weights.
      const { a, b, c, d } = node.getScreenCTM();
      const stroke =
        style.stroke === "none" ? 0 : parseFloat(style.strokeWidth);
      const margin =
        (stroke * Math.max(Math.hypot(a, b), Math.hypot(c, d))) / 2;
      left = Math.min(left, bounds.left - margin);
      top = Math.min(top, bounds.top - margin);
      right = Math.max(right, bounds.right + margin);
      bottom = Math.max(bottom, bounds.bottom + margin);
    }
  }
  const scale = Math.min(1.35, 908 / (right - left), 524 / (bottom - top));
  if (!Number.isFinite(scale) || scale < 0.7 || right <= left || bottom <= top)
    throw new Error("Invalid exercise framing");
  // Center in the 960 × 576 capture window (its top edge is at y = 74).
  const x = (left + right) / 2 - 480 / scale;
  const y = (top + bottom) / 2 - 362 / scale;
  const width = 960 / scale;
  svg.setAttribute("viewBox", [x, y, width, 720 / scale].join(" "));
  for (const surface of [paper, floor]) {
    surface.setAttribute("x", x - 1);
    surface.setAttribute("width", width + 2);
    surface.setAttribute("height", 1440);
  }
  paper.setAttribute("y", y - 1);
  if (line) {
    line.setAttribute("x1", x - 1);
    line.setAttribute("x2", x + width + 1);
  }
}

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
    }
    await load(id);
    await page.evaluate(
      frameStudy,
      steps.map((step) => step.time),
    );
    for (const [index, step] of steps.entries()) {
      const name = id + "-" + index + ".png";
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
