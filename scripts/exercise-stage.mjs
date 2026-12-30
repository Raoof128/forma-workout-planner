import { readFile, realpath } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath, URL } from "node:url";

const root = fileURLToPath(new URL("../", import.meta.url));
const drawings = path.join(root, "public/exercise-animations");
const origin = "https://forma-stage.invalid/";
export const animations = JSON.parse(
  await readFile(path.join(root, "src/catalog/animations.json"), "utf8"),
);

export function drawing(id) {
  if (!/^[a-z0-9-]+$/.test(id) || !Object.hasOwn(animations, id))
    throw new Error("Unknown exercise drawing: " + id);
  const entry = animations[id];
  if (
    !/^\/exercise-animations\/[a-z0-9-]+\.svg$/.test(entry.src) ||
    entry.still !== entry.src.replace(/\.svg$/, "-still.svg") ||
    !(entry.seconds > 0 && entry.seconds <= 30)
  )
    throw new Error("Invalid drawing metadata: " + id);
  return entry;
}

// Load only the SVG bytes we chose. The document has no script, filesystem
// or network access. The controller can still pause the SMIL timeline.
export async function makeStage(browser) {
  const page = await browser.newPage({
    viewport: { width: 960, height: 720 },
    deviceScaleFactor: 1,
    javaScriptEnabled: false,
    serviceWorkers: "block",
  });
  let current;
  await page.route("**/*", (route) => {
    if (
      route.request().resourceType() !== "document" ||
      route.request().url() !== current?.url
    )
      return route.abort();
    return route.fulfill({
      body: current.bytes,
      contentType: "image/svg+xml",
      headers: {
        "content-security-policy":
          "default-src 'none'; style-src 'unsafe-inline'; font-src data:; img-src data:",
      },
    });
  });
  const load = async (id, still = false) => {
    const entry = drawing(id);
    const name = path.basename(still ? entry.still : entry.src);
    const source = path.join(drawings, name);
    if ((await realpath(source)) !== source)
      throw new Error("Unexpected source for " + name);
    current = { url: origin + name, bytes: await readFile(source) };
    await page.goto(current.url);
    await page.evaluate(async () => {
      const svg = globalThis.document.documentElement;
      svg.pauseAnimations();
      svg.setCurrentTime(0);
      await globalThis.document.fonts.ready;
    });
  };
  const seek = (time) =>
    page.evaluate((t) => {
      globalThis.document.documentElement.setCurrentTime(t);
    }, time);
  return { page, load, seek };
}
