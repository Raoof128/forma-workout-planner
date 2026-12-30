import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { studySteps } from "../src/exerciseStudy.js";
import { guideExercise, selectableExercises } from "../src/data.js";
import animations from "../src/catalog/animations.json" with { type: "json" };

const root = path.resolve(import.meta.dirname, "..");
const selectable = new Set(selectableExercises.map((exercise) => exercise.id));

test("animated demonstrations map selectable exercises to self-hosted files", () => {
  assert.ok(Object.keys(animations).length >= 39);
  for (const [id, entry] of Object.entries(animations)) {
    assert(selectable.has(id), `${id} is not selectable`);
    assert.equal(guideExercise(id).id, id, `${id} is not a guide id`);
    assert(entry.description?.trim(), `Missing description for ${id}`);
    assert(entry.seconds > 0, `Missing loop length for ${id}`);
    for (const file of [entry.src, entry.still]) {
      assert.match(file, /^\/exercise-animations\/[a-z0-9-]+\.svg$/);
      const full = path.join(root, "public", file);
      assert(fs.existsSync(full), `${file} missing`);
      const svg = fs.readFileSync(full, "utf8");
      assert(svg.length < 300_000, `${file} is too large`);
      assert(!/<script|href="https?:/i.test(svg), `${file} loads code or URLs`);
    }
    const animated = fs.readFileSync(
      path.join(root, "public", entry.src),
      "utf8",
    );
    const still = fs.readFileSync(
      path.join(root, "public", entry.still),
      "utf8",
    );
    assert.match(animated, /<animate /, `${entry.src} does not animate`);
    assert.doesNotMatch(still, /<animate /, `${entry.still} is not still`);
  }
});

test("every labelled phase has a local, correctly sized pose in timeline order", () => {
  const expected = new Set();
  const directory = path.join(root, "public/exercise-steps");
  for (const [id, { steps, seconds }] of Object.entries(animations)) {
    assert.equal(studySteps(id, animations[id]), steps, id);
    assert.ok(steps.length >= 2 && steps.length <= 12, id);
    let previous = -1;
    for (const [index, { cue, time, src }] of steps.entries()) {
      const name = id + "-" + index + ".png";
      assert.ok(cue.trim() && cue.length <= 140, id);
      assert.ok(time > previous && time >= 0 && time < seconds, name);
      previous = time;
      assert.equal(src, "/exercise-steps/" + name);
      const bytes = fs.readFileSync(path.join(directory, name));
      assert.equal(bytes.toString("ascii", 1, 4), "PNG");
      assert.deepEqual(
        [bytes.readUInt32BE(16), bytes.readUInt32BE(20)],
        [960, 576],
      );
      expected.add(name);
    }
  }
  assert.equal(expected.size, 178);
  assert.deepEqual(new Set(fs.readdirSync(directory)), expected);
});

test("movement guides include the turn and the final position, without a simulated hold timer", () => {
  for (const id of [
    "squat",
    "db-pullups",
    "db-barbell-deadlift",
    "db-bent-over-barbell-row",
  ]) {
    const { seconds, steps } = animations[id];
    const end = steps.at(-1).time;
    assert.ok(end < seconds && end > seconds - 1 / 30, id);
  }
  const presses = Object.values(animations).filter(({ src }) =>
    /\/leg-press(?:es-wide)?\.svg$/.test(src),
  );
  assert.equal(presses.length, 2);
  for (const { steps } of presses) {
    // The descent ends at 2.5s with no dwell. A midpoint misses the lowest pose.
    assert.ok(steps[1].time > 2.46 && steps[1].time < 2.5);
  }
  for (const src of [
    animations["db-plank"].src,
    animations["db-plank"].still,
  ]) {
    const drawing = fs.readFileSync(path.join(root, "public", src), "utf8");
    assert.doesNotMatch(drawing, /\b60 s(?:econds)?\b/);
  }
});
test("study images require a bounded local name and an intact timeline", () => {
  const sequence = (id) => ({
    seconds: 2,
    steps: [0, 1].map((time) => ({
      src: `/exercise-steps/${id}-${time}.png`,
      time,
      cue: "Hold",
    })),
  });
  const ok = sequence("db-row-2");
  assert.equal(studySteps("db-row-2", ok), ok.steps);
  for (const id of [
    "",
    "ROW",
    "row\n",
    "row.1",
    "row/2",
    "row%20",
    "røw",
    "a".repeat(129),
    1,
    null,
  ]) {
    assert.deepEqual(studySteps(id, sequence(id)), []);
  }
  const [one, two] = ok.steps;
  for (const steps of [
    null,
    [one],
    new Array(2),
    new Array(13).fill(one),
    [one, null],
    [one, { ...two, src: one.src }],
    [one, { ...two, src: "https://example.org/1.png" }],
    [one, { ...two, time: 0 }],
    [one, { ...two, time: 2 }],
    [one, { ...two, time: NaN }],
    [one, { ...two, cue: " " }],
    [one, { ...two, cue: "x".repeat(141) }],
  ]) {
    assert.deepEqual(studySteps("db-row-2", { ...ok, steps }), []);
  }
  assert.deepEqual(studySteps("db-row-2", undefined), []);
  assert.deepEqual(studySteps("db-row-2", { ...ok, seconds: Infinity }), []);
});
