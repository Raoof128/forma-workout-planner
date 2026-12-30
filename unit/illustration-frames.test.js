import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { basename } from "node:path";
import { test } from "node:test";

const read = (file) => JSON.parse(readFileSync(file, "utf8"));
const web = read("src/catalog/media.json");
const phone = read("ios/FORMA/Media/media.json");

test("the website and iPhone show the same reviewed frame for every exercise", () => {
  const registry = read("docs/research/original-art/registry.json");
  assert.deepEqual(
    Object.keys(phone.images).sort(),
    Object.keys(web.exercises).sort(),
  );
  for (const [id, entry] of Object.entries(web.exercises)) {
    const native = phone.images[id];
    const asset = web.assets[entry.assetId];
    const { region, width, height } = asset;
    assert.equal(entry.assetId, registry.exercises[id].assetId, id);
    assert.deepEqual(region, registry.assets[entry.assetId].region, id);
    assert.equal(native.sheet, basename(asset.src.split("?")[0], ".png"), id);
    assert.equal(phone.sheets[native.sheet].sha256, asset.sha256, id);
    assert.equal(native.caption, entry.caption, id);
    const bounds = region.bounds ?? {
      x: (region.column * width) / region.columns,
      y: (region.row * height) / region.rows,
      width: width / region.columns,
      height: height / region.rows,
    };
    for (const [key, value] of Object.entries(bounds)) {
      assert.ok(Math.abs(native[key] - value) <= 0.0051, id + " " + key);
    }
  }
});

test("reviewed gutters keep the neighbouring image out of the squat and preserve the towel", () => {
  const frame = (name) => web.assets["forma-original-" + name].region.bounds;
  const squat = frame("foundations-01-0-1");
  assert.equal(squat.y + squat.height, 667);
  assert.equal(frame("movements-031-3-2").y, 642);
  assert.equal(frame("movements-092-0-2").width, 406);
  assert.equal(frame("movements-092-1-2").x, 405);
});

test("only individually reviewed practice drawings can be assigned", () => {
  const assigned = Object.keys(web.assets).filter((key) =>
    key.startsWith("forma-original-practice-studio-"),
  );
  const reviewed = [];
  for (const sheet of ["01", "02", "03", "04", "05"]) {
    const name = "practice-studio-" + sheet;
    const batch = read("docs/research/original-art/" + name + ".json");
    assert.equal(batch.name, name);
    const bounds = [];
    for (const cell of batch.cells) {
      const key = ["forma-original", name, cell.column, cell.row].join("-");
      assert.equal(cell.reviewStatus, "accepted");
      assert.ok(cell.reviewNote && cell.cropReviewNote);
      assert.equal(web.exercises[cell.id].assetId, key);
      const asset = web.assets[key];
      assert.deepEqual(asset.region.bounds, cell.bounds);
      const { x, y, width, height } = cell.bounds;
      assert.ok(x >= 0 && y >= 0 && width > 0 && height > 0);
      assert.ok(x + width <= asset.width && y + height <= asset.height);
      for (const other of bounds) {
        assert.ok(
          x + width <= other.x ||
            other.x + other.width <= x ||
            y + height <= other.y ||
            other.y + other.height <= y,
          name + " has overlapping drawings",
        );
      }
      bounds.push(cell.bounds);
      reviewed.push(key);
    }
  }
  assert.equal(reviewed.length, 20);
  assert.deepEqual(assigned.sort(), reviewed.sort());
});
