import test from "node:test";
import assert from "node:assert/strict";
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import {
  copyReleaseAssets,
  releaseDemos,
} from "../scripts/vite-reviewed-demos.mjs";
import { guideExercise, selectableExercises } from "../src/data.js";
import demos from "../src/catalog/demos.json" with { type: "json" };
import registry from "../docs/research/exercise-videos/registry.json" with { type: "json" };

const root = path.resolve(import.meta.dirname, "..");
const selectable = new Set(selectableExercises.map((exercise) => exercise.id));

test("source demonstration clips match the registry, credits and checksums", () => {
  const reviewed = new Map(registry.clips.map((clip) => [clip.id, clip]));
  for (const [id, entry] of Object.entries(demos.exercises)) {
    assert(selectable.has(id), `${id} is not selectable`);
    assert.equal(guideExercise(id).id, id, `${id} is not a guide id`);
    const clip = demos.clips[entry.clipId];
    assert(clip, `Missing clip for ${id}`);
    assert(
      reviewed.get(entry.clipId)?.formaIds.includes(id),
      `Unreviewed match: ${id}`,
    );
    assert(entry.caption?.trim(), `Missing caption for ${id}`);
  }
  for (const [id, clip] of Object.entries(demos.clips)) {
    const source = demos.sources[clip.sourceId];
    assert(source?.license, `Missing licence for ${id}`);
    assert(clip.author && clip.title, `Missing credit for ${id}`);
    assert.match(clip.url, /^https:\/\/commons\.wikimedia\.org\/wiki\/File:/);
    for (const file of [clip.src, clip.poster]) {
      assert.match(file, /^\/exercise-demos\/[a-z0-9-]+\.(mp4|jpg)$/);
      assert(fs.existsSync(path.join(root, "public", file)), `${file} missing`);
    }
    const bytes = fs.readFileSync(path.join(root, "public", clip.src));
    assert.equal(
      crypto.createHash("sha256").update(bytes).digest("hex"),
      clip.sha256,
      `${clip.src} changed since it was built`,
    );
  }
});

test("only reviewed demonstration sources reach the browser", () => {
  const shipped = releaseDemos(demos);
  assert.deepEqual(Object.keys(shipped.sources).sort(), ["cdc", "us-army"]);
  assert.equal(Object.keys(shipped.clips).length, 13);
  assert.ok(shipped.exercises.shoulder);
  assert.equal(shipped.exercises.bench, undefined);
  for (const [id, entry] of Object.entries(demos.exercises)) {
    const clip = demos.clips[entry.clipId];
    assert.equal(
      Object.hasOwn(shipped.exercises, id),
      Object.hasOwn(shipped.sources, clip.sourceId),
    );
  }
  const altered = structuredClone(demos);
  altered.clips[demos.exercises.shoulder.clipId].poster =
    "/exercise-demos/../unexpected.jpg";
  assert.throws(() => releaseDemos(altered), /demonstration path/);
});

test("unreviewed movies, posters and unexpected static files stay out of the published demos", async (t) => {
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), "forma-demo-test-"));
  t.after(() => fs.rmSync(scratch, { recursive: true }));
  const source = path.join(scratch, "public");
  const destination = path.join(scratch, "dist");
  const directory = path.join(source, "exercise-demos");
  fs.mkdirSync(directory, { recursive: true });
  fs.writeFileSync(path.join(source, "favicon.svg"), "icon");
  for (const clip of Object.values(demos.clips)) {
    for (const asset of [clip.src, clip.poster])
      fs.writeFileSync(path.join(source, asset), "fixture");
  }
  fs.writeFileSync(path.join(directory, "unlisted.mp4"), "fixture");
  const selected = releaseDemos(demos);
  await copyReleaseAssets(source, destination, selected);
  const expected = Object.values(selected.clips).flatMap(({ src, poster }) => [
    path.basename(src),
    path.basename(poster),
  ]);
  assert.deepEqual(
    fs.readdirSync(path.join(destination, "exercise-demos")).sort(),
    expected.sort(),
  );
  assert.ok(fs.existsSync(path.join(destination, "favicon.svg")));
  const stale = path.join(
    destination,
    "exercise-demos",
    "previous-release.jpg",
  );
  fs.writeFileSync(stale, "previous");
  await assert.rejects(
    copyReleaseAssets(source, destination, selected),
    /differ from the release catalog/,
  );
  assert.equal(fs.readFileSync(stale, "utf8"), "previous");
});

test("a fresh release copies the original art independently and refuses linked assets", async (t) => {
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), "forma-originals-"));
  t.after(() => fs.rmSync(scratch, { recursive: true }));
  const source = path.join(scratch, "public");
  const destination = path.join(scratch, "dist");
  const relative = path.join("exercise-media", "original");
  const folder = path.join(source, relative);
  fs.mkdirSync(folder, { recursive: true });
  fs.mkdirSync(path.join(source, "exercise-demos"));
  const originals = Array.from({ length: 65 }, (_, i) => "study " + i + ".png");
  for (const name of originals) fs.writeFileSync(path.join(folder, name), name);
  const empty = { clips: {} };
  await copyReleaseAssets(source, destination, empty);
  const published = path.join(destination, relative);
  assert.deepEqual(fs.readdirSync(published).sort(), originals.sort());
  for (const name of originals)
    assert.equal(fs.readFileSync(path.join(published, name), "utf8"), name);
  fs.writeFileSync(path.join(published, originals[0]), "changed");
  assert.equal(
    fs.readFileSync(path.join(folder, originals[0]), "utf8"),
    originals[0],
  );

  if (process.platform === "win32") return;
  const external = path.join(scratch, "private");
  fs.mkdirSync(external);
  const target = path.join(scratch, "linked-site");
  fs.mkdirSync(target);
  fs.symlinkSync(external, path.join(target, "exercise-media"));
  await assert.rejects(
    copyReleaseAssets(source, target, empty),
    /Unexpected release destination/,
  );
  assert.deepEqual(fs.readdirSync(external), []);
  fs.symlinkSync(
    path.join(folder, originals[0]),
    path.join(folder, "linked.png"),
  );
  await assert.rejects(
    copyReleaseAssets(source, path.join(scratch, "fresh"), empty),
    /Unexpected public asset/,
  );
});
