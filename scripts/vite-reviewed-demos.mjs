import { execFile } from "node:child_process";
import { constants } from "node:fs";
import { cp, lstat, mkdir, readdir } from "node:fs/promises";
import path from "node:path";
import { platform } from "node:process";
import { promisify } from "node:util";

const runFile = promisify(execFile);

// Keep the source registry intact for provenance. Match the native release
// policy even for direct requests to static assets in the published site.
const reviewedSources = new Set(["cdc", "us-army"]);

export function releaseDemos(catalog) {
  const sources = Object.fromEntries(
    Object.entries(catalog.sources).filter(([id]) => reviewedSources.has(id)),
  );
  const clips = Object.fromEntries(
    Object.entries(catalog.clips).filter(([id, clip]) => {
      if (!Object.hasOwn(sources, clip.sourceId)) return false;
      const base = "/exercise-demos/" + id;
      if (
        !/^[a-z0-9-]+$/.test(id) ||
        clip.src !== base + ".mp4" ||
        clip.poster !== base + ".jpg"
      )
        throw new Error("Invalid release demonstration path for " + id);
      return true;
    }),
  );
  const exercises = Object.fromEntries(
    Object.entries(catalog.exercises).filter(([, entry]) =>
      Object.hasOwn(clips, entry.clipId),
    ),
  );
  return { sources, clips, exercises };
}

// Node's COPYFILE_FICLONE can silently fall back to a full copy on macOS.
// Share the 320 MB of unchanged originals on APFS without hard-linking a
// build product to its source. Demo videos always take the filtered path.
async function cloneOriginals(source, destination) {
  const images = await readdir(source, { withFileTypes: true });
  if (images.some((image) => !image.isFile() || !image.name.endsWith(".png")))
    throw new Error("Unexpected public asset in exercise-media/original");
  await mkdir(destination);
  // Only absolute, individually validated operands reach cp. -P avoids
  // following links if a file changes between enumeration and copying.
  for (let i = 0; i < images.length; i += 64) {
    const batch = images
      .slice(i, i + 64)
      .map(({ name }) => path.resolve(source, name));
    await runFile("/bin/cp", ["-cRP", ...batch, path.resolve(destination)]);
  }
  const published = await readdir(destination, { withFileTypes: true });
  const names = new Set(images.map(({ name }) => name));
  if (
    published.length !== names.size ||
    published.some((image) => !image.isFile() || !names.has(image.name))
  )
    throw new Error("Published artwork differs from the original inventory");
}

export async function copyReleaseAssets(root, output, demos) {
  const files = new Set(
    Object.values(demos.clips).flatMap(({ src, poster }) => [src, poster]),
  );
  // Vite normally copies public wholesale, including clips absent from the UI.
  // Select files before copying so an unreviewed original never enters dist.
  await cp(root, output, {
    recursive: true,
    mode: constants.COPYFILE_FICLONE,
    filter: async (source, destination) => {
      const key = "/" + path.relative(root, source).split(path.sep).join("/");
      if (key.startsWith("/exercise-demos/") && !files.has(key)) return false;
      const stat = await lstat(source);
      if (!stat.isFile() && !stat.isDirectory())
        throw new Error("Unexpected public asset type at " + key);
      const existing = await lstat(destination).catch((error) => {
        if (error.code !== "ENOENT") throw error;
      });
      if (
        existing &&
        (stat.isDirectory() ? !existing.isDirectory() : !existing.isFile())
      )
        throw new Error("Unexpected release destination at " + key);
      if (
        key === "/exercise-media/original" &&
        stat.isDirectory() &&
        platform === "darwin" &&
        !existing
      ) {
        await cloneOriginals(source, destination);
        return false;
      }
      return true;
    },
  });
  // Also fail a build that reuses a directory containing older releases.
  // This is deliberately a check, so no unknown files are removed here.
  const published = await readdir(path.join(output, "exercise-demos"), {
    withFileTypes: true,
  });
  if (
    published.length !== files.size ||
    published.some(
      (item) => !item.isFile() || !files.has("/exercise-demos/" + item.name),
    )
  )
    throw new Error("Published demo files differ from the release catalog");
}

export default function reviewedDemos() {
  let root;
  let catalog;
  return {
    name: "forma-reviewed-demos",
    enforce: "pre",
    config() {
      return { build: { copyPublicDir: false } };
    },
    configResolved(config) {
      root = config.publicDir;
    },
    transform(code, id) {
      if (
        !id
          .split("?")[0]
          .replaceAll("\\", "/")
          .endsWith("/src/catalog/demos.json")
      )
        return null;
      catalog = releaseDemos(JSON.parse(code));
      return { code: JSON.stringify(catalog), map: null };
    },
    async writeBundle(options) {
      if (!root) return;
      if (!options.dir || !catalog)
        throw new Error(
          "Missing output directory or release demonstration catalog",
        );
      await copyReleaseAssets(root, options.dir, catalog);
    },
  };
}
