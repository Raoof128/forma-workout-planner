import test from "node:test";
import assert from "node:assert/strict";
import { separateRecordSource, creditURL } from "../src/catalog/credits.js";
import {
  exerciseById,
  guideExercise,
  selectableExercises,
} from "../src/data.js";

test("exercise credits stay distinct from instructions, including in older workouts", () => {
  const active = new Set(selectableExercises.map((entry) => entry.id));
  const counts = { selected: 0, legacy: 0, rewritten: 0 };
  assert.equal(exerciseById.size, 1711);
  for (const [id, entry] of exerciseById) {
    const guide = guideExercise(id);
    const extra = separateRecordSource(entry.source, guide.source);
    if (extra) {
      assert.deepEqual(extra, entry.source);
      assert.notDeepEqual(extra, guide.source);
      if (active.has(id)) {
        counts.selected++;
        if (!guide.source) counts.rewritten++;
      } else {
        counts.legacy++;
      }
    } else if (entry.source) {
      assert.deepEqual(entry.source, guide.source);
    }
    for (const source of [entry.source, guide.source]) {
      if (!source) continue;
      assert.ok(creditURL(source.url), id);
      assert.ok(creditURL(source.licenseUrl), id);
    }
    for (const reference of guide.references ?? [])
      assert.ok(creditURL(reference.url), id);
  }
  assert.deepEqual(counts, { selected: 36, legacy: 260, rewritten: 32 });
});

test("identical URLs can have different credits", () => {
  const record = {
    title: "Catalogue",
    url: "https://example.org",
    modified: "Original",
  };
  assert.equal(separateRecordSource(record, { ...record }), null);
  for (const key of ["modified", "author", "license", "licenseUrl", "title"]) {
    const other = { ...record, [key]: "Different" };
    assert.equal(separateRecordSource(record, other), record);
  }
  assert.equal(separateRecordSource(null, record), null);
});

test("source links are public web URLs without embedded credentials", () => {
  for (const value of [
    undefined,
    {},
    "",
    "mailto:team@example.org",
    "file:///tmp/credits",
    "/local",
    "https://",
    "https://[bad",
    "https://user@example.org",
    "https://:pw@example.org",
    "javascript:void(0)",
  ]) {
    assert.equal(creditURL(value), null);
  }
  assert.equal(creditURL("https://example.org"), "https://example.org/");
});
