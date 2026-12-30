import test from "node:test";
import assert from "node:assert/strict";
import { initialData, exerciseById } from "../src/data.js";
import { makeSessionCut } from "../src/sessionCut.js";
import { sessionPrintData } from "../src/sessionPrint.js";
import { sample, sampleRows, starterChecks } from "../src/tour/sample.js";

test("tour shows the planner’s real starter prescription at every time budget", () => {
  const routine = initialData.routines[0];
  assert.equal(sample.name, routine.name);
  assert.deepEqual(
    sample.movements,
    routine.exercises.map((e) => exerciseById.get(e.exerciseId).name),
  );
  assert.deepEqual(
    sample.sets,
    routine.exercises.map((e) => e.sets),
  );
  for (const minutes of Object.keys(sample.counts).map(Number)) {
    const cut = makeSessionCut({ routine, minutes, restSeconds: 90 });
    assert.equal(cut.issue, null);
    assert.deepEqual(sample.counts[minutes], cut.counts);
    const rows = sampleRows(minutes, starterChecks());
    assert.deepEqual(
      rows.map((r) => r.name),
      cut.result.exercises.map((e) => exerciseById.get(e.exerciseId).name),
    );
    assert.deepEqual(
      rows.map((r) => r.sets.length),
      cut.result.exercises.map((e) => e.sets),
    );
    assert.deepEqual(
      sessionPrintData({ exercises: rows }).bands.map((b) => b.total),
      cut.counts.filter(Boolean),
    );
  }
});

test("shortening and restoring a sample leaves exercise and set identities intact", () => {
  const checked = starterChecks();
  assert.deepEqual(
    sessionPrintData({ exercises: sampleRows(20, checked) }).bands.map(
      (b) => b.done,
    ),
    [2, 1, 1, 0, 1, 1],
  );
  checked[1][0] = false;
  checked[2][0] = true;
  const short = sampleRows(10, checked);
  assert.deepEqual(
    short.map(({ index }) => index),
    [0, 2, 3, 4, 5],
  );
  assert.equal(short[1].sets[0].done, true);
  const expanded = sampleRows(30, checked);
  assert.equal(expanded[1].sets[0].done, false);
  assert.equal(expanded[0].sets[1].done, true);
  assert.equal(starterChecks()[1][0], true);
});
