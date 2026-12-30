import process from "node:process";
import console from "node:console";
import { chromium } from "@playwright/test";
import { readFile, mkdir, writeFile } from "node:fs/promises";
import { resolve, join } from "node:path";
import assert from "node:assert/strict";

// A private, isolated renderer. The only exercise data available here is
// the tour sample. No account, training history or remote resource is read.
const origin = "https://preview.invalid";
// Treat the .invalid hostname only as a resource map key. Every other URL
// is blocked, including unexpected local requests.
const resources = new Map([
  ["/src/studio-fonts.css", ["text/css", "src/studio-fonts.css"]],
  [
    "/fonts/barlow-condensed-700.woff2",
    ["font/woff2", "public/fonts/barlow-condensed-700.woff2"],
  ],
  [
    "/fonts/dm-sans-variable.woff2",
    ["font/woff2", "public/fonts/dm-sans-variable.woff2"],
  ],
  ["/tour.webp", ["image/webp", "public/images/studio/tour.webp"]],
  ["/print.js", ["text/javascript", "src/sessionPrint.js"]],
  ["/sample.js", ["text/javascript", "src/tour/sample.js"]],
]);
async function render() {
  const files = new Map();
  for (const [path, [contentType, source]] of resources) {
    files.set(origin + path, { body: await readFile(source), contentType });
  }
  files.set(origin + "/", {
    contentType: "text/html",
    body: await readFile("scripts/link-preview.html"),
  });
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage({
      viewport: { width: 1200, height: 630 },
      deviceScaleFactor: 1,
      serviceWorkers: "block",
    });
    const issues = [];
    page.on("pageerror", () => issues.push("render error"));
    await page.route("**/*", (route) => {
      const file = files.get(route.request().url());
      if (file) return route.fulfill(file);
      issues.push("unexpected resource");
      return route.abort();
    });
    await page.goto(origin + "/");
    await page.evaluate(async () => {
      await Promise.all([
        globalThis.document.fonts.ready,
        globalThis.document.querySelector("img").decode(),
      ]);
      if (
        globalThis.document.fonts.size !== 2 ||
        [...globalThis.document.fonts].some((font) => font.status !== "loaded")
      )
        throw Error("Could not load fonts");
    });
    const output = new Map();
    for (const [mode, file] of [
      ["time", "forma-strength.jpg"],
      ["print", "forma-tour.jpg"],
    ]) {
      await page.evaluate(async (mode) => {
        const { sample, sampleRows, starterChecks } =
          await import("/sample.js");
        const { sessionPrintData, drawSampleSculpture, printAngle } =
          await import("/print.js");
        globalThis.document.body.className = mode;
        const print = mode === "print";
        const rows = sampleRows(20, starterChecks());
        const art = sessionPrintData({ exercises: rows });
        if (art.total !== 10 || art.done !== 6)
          throw Error("Review the sample counts");
        if (
          print &&
          !drawSampleSculpture(
            globalThis.document.querySelector("canvas"),
            art,
            "Lime",
            printAngle(0),
          )
        )
          throw Error("Unable to draw Session Print");
        const symbols = globalThis.document.querySelector("output");
        symbols.replaceChildren();
        const lengths = print ? sample.counts[20] : sample.sets;
        for (const [index, count] of lengths.entries()) {
          const group = globalThis.document.createElement("span");
          for (let set = 0; set < count; set++) {
            const position = globalThis.document.createElement("i");
            const highlighted = print
              ? rows[index].sets[set].done
              : set < sample.counts[20][index];
            if (highlighted) position.className = "on";
            group.append(position);
          }
          symbols.append(group);
        }
      }, mode);
      output.set(file, await page.screenshot({ type: "jpeg", quality: 94 }));
    }
    await page.evaluate(() => {
      globalThis.document.body.className = "icon";
    });
    output.set(
      "apple-touch-icon.png",
      await page.screenshot({
        type: "png",
        clip: { x: 0, y: 0, width: 180, height: 180 },
      }),
    );
    assert.deepEqual(issues, []);
    return output;
  } finally {
    await browser.close();
  }
}
async function main() {
  const destination = process.argv[2];
  assert(
    destination && process.argv.length === 3 && !destination.startsWith("-"),
    "Pass a new output folder",
  );
  const directory = resolve(destination);
  const result = await render();
  await mkdir(directory, { mode: 0o700 });
  for (const [file, bytes] of result)
    await writeFile(join(directory, file), bytes, { flag: "wx", mode: 0o600 });
}
main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
