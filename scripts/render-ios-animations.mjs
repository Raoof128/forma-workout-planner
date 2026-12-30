/**
 * Records the website's animated exercise demonstrations as looping videos
 * for the native app, which cannot play SMIL. Called by
 * scripts/build-ios-media.py; run it directly only to re-record:
 *
 *   node scripts/render-ios-animations.mjs <output-folder> <exercise-id>...
 *
 * Each SVG is opened in headless Chromium with its animations paused, and
 * every frame is drawn at an exact time (`setCurrentTime`), so the video is
 * the same motion as the web at 30 frames per second, never a screen capture
 * that can drop frames. Writes `<id>.mp4` (H.264, no audio) and `<id>.png`,
 * the still start pose the web shows for reduced motion.
 */
import { spawnSync } from "node:child_process";
import { mkdtemp, rm } from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import console from "node:console";
import process from "node:process";
import { drawing, makeStage } from "./exercise-stage.mjs";
import { chromium } from "playwright";

const fps = 30;
const [output, ...ids] = process.argv.slice(2);
if (!output || ids.length === 0) {
  console.error(
    "usage: render-ios-animations.mjs <output-folder> <exercise-id>...",
  );
  process.exit(2);
}
const browser = await chromium.launch();
try {
  const { page, load, seek } = await makeStage(browser);
  for (const id of ids) {
    const entry = drawing(id);
    const frames = await mkdtemp(path.join(os.tmpdir(), `forma-${id}-`));
    try {
      await load(id);
      const count = Math.round(entry.seconds * fps);
      for (let index = 0; index < count; index += 1) {
        await seek(index / fps);
        await page.screenshot({
          path: path.join(frames, `${String(index).padStart(4, "0")}.png`),
        });
      }
      const encoded = spawnSync(
        "ffmpeg",
        [
          "-y",
          "-loglevel",
          "error",
          "-framerate",
          String(fps),
          "-i",
          path.join(frames, "%04d.png"),
          "-c:v",
          "libx264",
          "-threads",
          "2",
          "-preset",
          "slow",
          "-crf",
          "26",
          "-tune",
          "animation",
          "-pix_fmt",
          "yuv420p",
          "-movflags",
          "+faststart",
          "-an",
          path.join(output, `${id}.mp4`),
        ],
        { stdio: "inherit" },
      );
      if (encoded.status !== 0) throw new Error(`ffmpeg failed for ${id}`);
      await load(id, true);
      await page.screenshot({ path: path.join(output, `${id}.png`) });
      console.log(`recorded ${id}: ${count} frames`);
    } finally {
      await rm(frames, { recursive: true, force: true });
    }
  }
} finally {
  await browser.close();
}
