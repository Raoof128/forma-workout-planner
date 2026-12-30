import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import leanExerciseCatalog, {
  leanCatalogRows,
  leanMediaCatalog,
} from "../scripts/vite-lean-catalog.mjs";

const read = (path) => JSON.parse(readFileSync(path, "utf8"));
const catalog = read("src/catalog/exercises.json");
const curation = read("src/catalog/curation.json");
const instructions = read("src/catalog/instructions.json");

test("the browser catalogue drops only the description preview", () => {
  const lean = leanCatalogRows(catalog);
  assert.equal(lean.length, catalog.length);
  lean.forEach((row, index) => {
    const expected = { ...catalog[index] };
    delete expected.description;
    assert.deepEqual(row, expected);
  });
});

test("every sourced catalogue guide still has lazily loaded full text", () => {
  // The preview is only safe to drop while the full instructions cover it.
  const missing = catalog
    .filter((row) => row.source)
    .map((row) => curation.overrides?.[row.id]?.instructionId ?? row.id)
    .filter((id) => typeof instructions[id] !== "string");
  assert.deepEqual(missing, []);
});

test("the Vite transform leaves unrelated catalogues intact", () => {
  const plugin = leanExerciseCatalog();
  const code = JSON.stringify([{ id: "a", name: "A", description: "x" }]);
  assert.equal(plugin.transform(code, "/app/src/catalog/curation.json"), null);
  const result = plugin.transform(
    code,
    "/app/src/catalog/exercises.json?import",
  );
  assert.deepEqual(JSON.parse(result.code), [{ id: "a", name: "A" }]);
  assert.equal(plugin.transform(code, "/app/public/media.json"), null);
});

test("the browser keeps each guide's text, image, crop and preview", () => {
  const media = read("src/catalog/media.json");
  const raw = JSON.stringify(media);
  const lean = leanMediaCatalog(media);
  assert.equal(JSON.stringify(media), raw);
  const result = leanExerciseCatalog().transform(
    raw,
    "C:\\app\\src\\catalog\\media.json?import",
  );
  const browser = JSON.parse(result.code);
  assert.equal(JSON.stringify(lean), result.code);
  assert.ok(Buffer.byteLength(result.code) < Buffer.byteLength(raw));
  assert.deepEqual(
    Object.keys(browser.exercises),
    Object.keys(media.exercises),
  );
  assert.equal(browser.assets.length, Object.keys(media.assets).length);
  assert.equal(browser.previews.length, Object.keys(media.previews).length);
  for (const [id, entry] of Object.entries(media.exercises)) {
    const original = media.assets[entry.assetId];
    const row = browser.exercises[id];
    const asset = browser.assets[row.assetId];
    assert.equal(row.caption, entry.caption, id);
    for (const key of ["title", "src", "kind", "width", "height"])
      assert.equal(asset[key], original[key], id);
    assert.deepEqual(
      asset.region?.bounds ?? asset.region,
      original.region?.bounds ?? original.region,
      id,
    );
    assert.equal(
      browser.previews[asset.previewId].src,
      media.previews[original.previewId].src,
      id,
    );
  }
});

test("missing artwork references stop the client build", () => {
  const media = {
    exercises: { bench: { assetId: "cover" } },
    assets: {},
    previews: {},
  };
  assert.throws(
    () => leanMediaCatalog(media),
    /Missing illustration for bench/,
  );
  media.assets.cover = { title: "Bench", previewId: "absent" };
  assert.throws(
    () => leanMediaCatalog(media),
    /Missing illustration preview for Bench/,
  );
});
