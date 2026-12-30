import test from "node:test";
import assert from "node:assert/strict";
import { starterRoutines } from "../src/data.js";
import { equipmentParts, makeSessionCut } from "../src/sessionCut.js";
import { freshData, validateData } from "../src/storage.js";
import { sessionEntry } from "../src/workoutSession.js";

const row = (exerciseId, overrides = {}) => ({
  exerciseId,
  sets: 1,
  reps: 10,
  weight: 0,
  ...overrides,
});
const timed = (entryId, durationSeconds, restSeconds) =>
  row("db-plank", { entryId, reps: 1, durationSeconds, restSeconds });
const preview = (exercises, options = {}) =>
  makeSessionCut({
    routine: { ...starterRoutines[0], exercises },
    minutes: 5,
    ...options,
  });

test("a missing sled keeps rope work and a missing jump rope keeps the sled", () => {
  const rope = "wger-cd51aa2a-52b3-43df-8011-0c8ef4b7ed11";
  const sled = "db-sled-push";
  const rows = [
    row(sled, { distanceMeters: 30 }),
    row(rope, { reps: 1, durationSeconds: 60 }),
  ];
  for (const [missing, kept] of [
    ["Sled", rope],
    ["Jump rope", sled],
  ]) {
    const cut = preview(rows, { excludedEquipment: new Set([missing]) });
    assert.equal(cut.issue, null);
    assert.deepEqual(
      cut.result.exercises.map((entry) => entry.exerciseId),
      [kept],
    );
  }
});

test("the guest cut starts through normal session entries without modifying the saved routine", () => {
  const data = freshData();
  const routine = data.routines[0];
  const original = structuredClone(routine);
  const options = {
    routine,
    minutes: 20,
    pinned: new Set([0]),
    excludedEquipment: new Set(["Machine", "Cable"]),
  };
  const cut = makeSessionCut(options);
  assert.deepEqual(cut, makeSessionCut(options));
  assert.equal(cut.issue, null);
  assert.deepEqual(cut.counts, [3, 3, 2, 0, 2, 0]);
  assert.equal(cut.originalSeconds, 2160);
  assert.equal(cut.estimatedSeconds, 1200);
  assert.equal(cut.result.minutes, 20);
  const reviewed = makeSessionCut({ routine: cut.result, minutes: 20 });
  assert.deepEqual(reviewed.result, cut.result);
  assert.equal(reviewed.originalSeconds, cut.estimatedSeconds);
  const active = {
    id: "cut",
    name: cut.result.name,
    routineId: cut.result.id,
    startedAt: 0,
    exercises: cut.result.exercises.map((entry) => sessionEntry(entry)),
  };
  const saved = validateData({ ...data, active }, { strict: true });
  assert.equal(saved.active.routineId, original.id);
  assert.deepEqual(
    saved.active.exercises.map((entry) => entry.sets.length),
    [3, 3, 2, 2],
  );
  assert.deepEqual(saved.active.exercises[1].sets[0].sides, {
    left: 10,
    right: 10,
  });
  assert.deepEqual(saved.routines[0], original);
  assert.deepEqual(routine, original);
});

test("exact timed targets fit with no final rest, fractional seconds round up", () => {
  const rows = [timed("one", 1200, 600)];
  const cut = preview(rows, { minutes: 20 });
  assert.equal(cut.estimatedSeconds, 1200);
  assert.deepEqual(cut.result.exercises, rows);
  const over = preview([timed("one", 1200.1)], { minutes: 20 });
  assert.equal(over.result, null);
  assert.match(over.issue, /21 minutes/);
});

test("upper target on both sides, timed distance, loaded metres and legacy plank match native units", () => {
  const rows = [
    row("row", { reps: 6, repsMax: 10, perSide: true }),
    row("db-rowing-stationary", {
      durationSeconds: 120.1,
      distanceMeters: 500,
    }),
    row("db-farmers-walk", { distanceMeters: 30.2 }),
    row("plank", { reps: 4 }),
  ];
  const cut = preview(rows, { minutes: 10 });
  assert.equal(cut.estimatedSeconds, 60 + 121 + 31 + 40 + 3 * 90);
  assert.equal(cut.result.minutes, 9);
  assert.deepEqual(cut.result.exercises, rows);
});

test("pins use source indexes for repeated movements and preserve every retained field", () => {
  const rows = [
    row("row", {
      entryId: "heavy",
      sets: 4,
      weight: 25,
      perSide: true,
      restSeconds: 180,
    }),
    row("pulldown"),
    row("row", {
      entryId: "light",
      sets: 2,
      weight: 12.5,
      perSide: true,
      reps: 4,
      repsMax: 5,
      note: "Slow return",
      rpe: 7.5,
      restSeconds: 15,
    }),
  ];
  const cut = preview(rows, {
    pinned: new Set([2]),
    excludedEquipment: new Set(["Machine"]),
  });
  assert.deepEqual(cut.counts, [0, 0, 2]);
  assert.deepEqual(cut.result.exercises, [rows[2]]);
  assert.notEqual(cut.result.exercises[0], rows[2]);
});

test("uneven supersets keep a prefix of rounds and rest only on the last member", () => {
  const rows = [
    row("bench", { sets: 3, groupId: "pair", restSeconds: 600 }),
    row("row", { sets: 2, groupId: "pair", reps: 20, restSeconds: 60 }),
  ];
  const cut = preview(rows);
  assert.deepEqual(cut.counts, [2, 2]);
  assert.equal(cut.estimatedSeconds, 240);
  assert.equal(cut.originalSeconds, 330);
  assert.deepEqual(cut.result.exercises, [{ ...rows[0], sets: 2 }, rows[1]]);
  const pinned = new Set([1]);
  assert.match(preview(rows, { pinned }).issue, /Pinned sets.*6 minutes/);
  assert.deepEqual(preview(rows, { minutes: 6, pinned }).counts, [3, 2]);
});

test("missing equipment drops the entire group and conflicts with a pinned partner", () => {
  const rows = [
    row("bench", { groupId: "pair" }),
    row("row", { groupId: "pair" }),
    row("pushup"),
  ];
  const excludedEquipment = new Set(["Dumbbell"]);
  assert.deepEqual(preview(rows, { excludedEquipment }).counts, [0, 0, 1]);
  const blocked = preview(rows, { pinned: new Set([0]), excludedEquipment });
  assert.equal(blocked.result, null);
  assert.deepEqual(blocked.counts, [0, 0, 0]);
  assert.match(blocked.issue, /equipment/);
});

test("compound equipment exclusions use whole labels and exact parts", () => {
  assert.deepEqual(equipmentParts(" Barbell + Band "), ["Barbell", "Band"]);
  assert.deepEqual(equipmentParts(null), []);
  const rows = [row("db-deadlift-with-bands")];
  for (const label of ["Barbell", "Band", "Barbell + Band"]) {
    const cut = preview(rows, { excludedEquipment: new Set([label]) });
    assert.equal(cut.result, null);
    assert.equal(cut.originalSeconds, 30);
    assert.match(cut.issue, /equipment/);
  }
  assert.deepEqual(
    preview(rows, { excludedEquipment: new Set(["Bar"]) }).counts,
    [1],
  );
  const boxSquat = [row("db-box-squat-with-bands")];
  for (const part of ["Box", "Band", "Barbell", "Barbell + Band + Box"])
    assert.equal(
      preview(boxSquat, { excludedEquipment: new Set([part]) }).result,
      null,
    );
  assert.deepEqual(
    preview(boxSquat, { excludedEquipment: new Set(["Barbell + Band"]) })
      .counts,
    [1],
  );
});

test("one shared bench can exclude three movements without changing the starter routine", () => {
  const routine = structuredClone(starterRoutines[0]);
  const original = structuredClone(routine);
  const options = {
    routine,
    minutes: 45,
    excludedEquipment: new Set(["Bench"]),
  };
  const cut = makeSessionCut(options);
  assert.equal(cut.issue, null);
  assert.deepEqual(cut.counts, [0, 0, 0, 3, 3, 3]);
  assert.deepEqual(
    cut.result.exercises.map((entry) => entry.exerciseId),
    ["pulldown", "curl", "triceps"],
  );
  const blocked = makeSessionCut({ ...options, pinned: new Set([1]) });
  assert.equal(blocked.result, null);
  assert.match(blocked.issue, /equipment/);
  assert.deepEqual(routine, original);
});

test("the selected coverage matches exhaustive search with different terminal rests and pins", () => {
  const work = [175, 65, 115, 80, 135];
  const rests = [10, 270, 30, 100, 600];
  const rows = work.map((seconds, i) => timed(String(i), seconds, rests[i]));
  for (const minutes of [5, 7, 10, 15, 20]) {
    for (const pins of [[], [0], [1, 3]]) {
      let best = 0;
      let shortest = 0;
      for (let mask = 1; mask < 1 << rows.length; mask++) {
        const chosen = rows.filter((_, i) => mask & (1 << i));
        if (pins.some((i) => !chosen.includes(rows[i]))) continue;
        const total = chosen.reduce(
          (sum, item, i) =>
            sum +
            item.durationSeconds +
            (i === chosen.length - 1 ? 0 : item.restSeconds),
          0,
        );
        if (total > minutes * 60 || chosen.length < best) continue;
        if (chosen.length > best || total < shortest) shortest = total;
        best = chosen.length;
      }
      const cut = preview(rows, { minutes, pinned: new Set(pins) });
      assert.equal(cut.result?.exercises.length ?? 0, best);
      assert.equal(cut.estimatedSeconds, shortest);
      assert.equal(cut.issue === null, best > 0);
    }
  }
});

test("equal costs favour earlier rows and extra rounds are offered evenly", () => {
  const tied = ["a", "b", "c"].map((id) => timed(id, 130, 40));
  assert.deepEqual(preview(tied).counts, [1, 1, 0]);
  const rows = ["a", "b", "c"].map((entryId) =>
    row("bench", { entryId, sets: 4 }),
  );
  const cut = preview(rows, { restSeconds: 20 });
  assert.deepEqual(cut.counts, [2, 2, 2]);
  assert.equal(cut.estimatedSeconds, 280);
});

test("malformed settings, entries and unsupported targets fail without a partial workout", () => {
  const invalid = [
    makeSessionCut(null),
    makeSessionCut({
      routine: { ...starterRoutines[0], archivedAt: 0 },
      minutes: 20,
    }),
    preview([]),
    preview([null]),
    preview(new Array(101)),
    preview([row("bench"), row("bench")]),
    preview([row("unknown")]),
    preview([row("bench", { groupId: "orphan" })]),
    preview([row("row", { perSide: true, repsMax: 51 })]),
    preview([row("bench", { sets: Number.MAX_SAFE_INTEGER })]),
    preview([row("db-plank")]),
    preview([timed("a", NaN)]),
    preview([timed("a", Infinity)]),
    preview([row("db-farmers-walk", { distanceMeters: 0 })]),
    ...[
      { minutes: 4 },
      { minutes: 5.1 },
      { minutes: 181 },
      { restSeconds: 9 },
      { pinned: [0] },
      { pinned: new Set([1]) },
      { excludedEquipment: null },
      { excludedEquipment: new Set([1]) },
    ].map((options) => preview([row("bench")], options)),
  ];
  for (const cut of invalid) {
    assert.equal(cut.result, null);
    assert.ok(cut.issue);
    assert.ok(cut.counts.every((count) => count === 0));
    assert.equal(cut.estimatedSeconds, 0);
  }
});

test("maximum valid workloads stay bounded by row count even at the longest budget", () => {
  const rows = Array.from({ length: 100 }, (_, i) =>
    row("db-farmers-walk", {
      entryId: String(i),
      sets: 12,
      distanceMeters: 1_000_000,
    }),
  );
  const cut = preview(rows, { minutes: 180, restSeconds: 600 });
  assert.match(cut.issue, /180 minutes/);
  assert.equal(cut.originalSeconds, 1_200_000_000 + 1199 * 600);
  assert.equal(cut.counts.length, 100);
});
