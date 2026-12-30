// Run from this repository with Node 24, Swift 6 and SQLite headers.
// Only the bundled catalogue and synthetic active routines enter this check.
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { log } from "node:console";
import { mkdtempSync, readFileSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath, URL } from "node:url";
import { exerciseById } from "../../src/data.js";
import { makeSessionCut, equipmentParts } from "../../src/sessionCut.js";
import { freshData } from "../../src/storage.js";

const root = fileURLToPath(new URL("../../", import.meta.url));
const source = "ios/Sources/FORMACore";
const catalogue = JSON.parse(
  readFileSync(join(root, "ios/FORMA/Resources/catalog.json"), "utf8"),
);
const { routines } = freshData();
const cases = [];
const add = (
  routine,
  minutes,
  restSeconds = 90,
  pinned = [],
  excludedEquipment = [],
) => cases.push({ routine, minutes, restSeconds, pinned, excludedEquipment });

for (const exercise of catalogue) {
  add(
    {
      ...routines[0],
      exercises: [{ exerciseId: exercise.id, ...exercise.defaults }],
    },
    20,
  );
}
// Exercise the actual gear choices for every current and historical ID. A
// single unavailable component of the only movement must prevent a start.
const gearCases = new Set();
for (const exercise of catalogue) {
  const { equipment } = exerciseById.get(exercise.id);
  assert.equal(exercise.equipment, equipment, exercise.id);
  for (const piece of new Set(equipmentParts(equipment))) {
    if (
      ["bodyweight", "none (bodyweight exercise)", "none"].includes(
        piece.toLowerCase(),
      )
    )
      continue;
    gearCases.add(cases.length);
    add(
      {
        ...routines[0],
        exercises: [{ exerciseId: exercise.id, ...exercise.defaults }],
      },
      180,
      10,
      [],
      [piece],
    );
  }
}
for (const routine of routines) {
  const id = routine.exercises[0].exerciseId;
  const equipment = equipmentParts(exerciseById.get(id).equipment);
  for (const minutes of [5, 10, 15, 20, 30, 45, 180]) {
    for (const rest of [10, 90, 600]) {
      add(routine, minutes, rest);
      add(routine, minutes, rest, [0]);
      add(routine, minutes, rest, [0], equipment);
      add(routine, minutes, rest, [], equipment);
    }
  }
}

// A reproducible selection of repeated movements, timed and bilateral lifts,
// uneven supersets and high rest costs. Distinct entry IDs preserve row identity.
const groups = [
  "load_reps",
  "duration",
  "load_distance",
  "duration_distance",
].map((metric) => catalogue.filter((exercise) => exercise.metric === metric));
for (const group of groups) assert(group.length);
let seed = 30012026;
function pick(limit) {
  seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
  return Math.floor((seed / 4294967296) * limit);
}

for (let i = 0; i < 512; i++) {
  const length = i % 64 === 0 ? 100 : 4 + pick(14);
  const pairSize = 2 + pick(2);
  const exercises = [];
  for (let j = 0; j < length; j++) {
    const group = groups[(i + j) % groups.length];
    const item = group[pick(group.length)];
    const { defaults } = item;
    const row = {
      exerciseId: item.id,
      ...defaults,
      entryId: "position-" + j,
      sets: 1 + pick(12),
      rpe: 6.5,
      restSeconds: j % 3 === 0 ? 10 + pick(591) : null,
      groupId: j < pairSize ? "pair" : null,
      note: "Test " + j,
    };
    if (item.metric === "load_reps") {
      row.reps = 4 + pick(15);
      row.repsMax = row.reps + 2;
      row.perSide = Boolean(pick(2));
    }
    if (item.metric === "duration" || item.metric === "duration_distance")
      row.durationSeconds = 1.5 + pick(240);
    if (item.metric === "load_distance") row.distanceMeters = 20.5 + pick(220);
    exercises.push(row);
  }
  if (i % 3 === 0) {
    exercises[length - 1] = {
      ...exercises[0],
      entryId: "repeat",
      groupId: null,
      note: "Repeat",
    };
  }
  const equipment = exerciseById.get(exercises[2].exerciseId).equipment;
  add(
    { ...routines[0], exercises },
    5 + pick(176),
    10 + pick(591),
    i % 3 === 0 ? [1] : i % 5 === 0 ? [0, length - 1] : [],
    i % 4 === 0 ? equipmentParts(equipment) : [],
  );
}

function compile(directory) {
  const executable = join(directory, "compare");
  const files = readdirSync(join(root, source))
    .filter((name) => name.endsWith(".swift"))
    .sort()
    .map((name) => join(source, name));
  execFileSync(
    "swiftc",
    [
      "-parse-as-library",
      "-whole-module-optimization",
      "-Onone",
      "-num-threads",
      "1",
      "-swift-version",
      "6",
      "-I",
      "ios/Sources/CSQLite",
      "-module-cache-path",
      join(directory, "modules"),
      "-o",
      executable,
      ...files,
      "scripts/session-cut-parity/CompareSessionCuts.swift",
    ],
    { cwd: root, timeout: 360000, stdio: ["ignore", "inherit", "inherit"] },
  );
  return executable;
}

// Swift omits nil optionals when encoding. Preserve false, zero, empty values
// and all other fields, including the full retained routine.
function canonical(value) {
  return JSON.parse(
    JSON.stringify(value, (_, field) => (field === null ? undefined : field)),
  );
}

function verify(executable) {
  let ready = 0;
  const reasons = new Map();
  for (let start = 0; start < cases.length; start += 128) {
    const chunk = cases.slice(start, start + 128);
    const lines = execFileSync(executable, [], {
      input: chunk.map((c) => JSON.stringify(c)).join("\n") + "\n",
      cwd: root,
      encoding: "utf8",
      timeout: 90000,
      maxBuffer: 8 * 1024 * 1024,
    })
      .trim()
      .split("\n");
    assert.equal(lines.length, chunk.length, "Unexpected outcome count");
    for (const [i, input] of chunk.entries()) {
      const native = JSON.parse(lines[i]);
      const web = makeSessionCut({
        ...input,
        pinned: new Set(input.pinned),
        excludedEquipment: new Set(input.excludedEquipment),
      });
      const label =
        "Case " +
        (start + i) +
        " (" +
        input.routine.exercises[0].exerciseId +
        ")";
      assert.deepEqual(native, canonical(web), label);
      if (gearCases.has(start + i)) {
        assert.equal(
          web.result,
          null,
          label + " started without required equipment",
        );
        assert.deepEqual(web.counts, [0], label);
      }
      assert(
        web.originalSeconds > 0,
        label + " failed to validate the synthetic routine",
      );
      if (web.result) {
        assert(
          web.estimatedSeconds <= input.minutes * 60,
          label + " exceeded the time budget",
        );
        assert.equal(web.counts.length, input.routine.exercises.length);
        ready++;
      } else {
        assert(web.issue, label + " missing explanation");
        reasons.set(web.issue, (reasons.get(web.issue) ?? 0) + 1);
      }
    }
  }
  assert(ready > 0 && ready < cases.length);
  log(
    JSON.stringify(
      {
        catalogue: catalogue.length,
        equipment: gearCases.size,
        starters: routines.length * 7 * 3 * 4,
        mixed: 512,
        compared: cases.length,
        workouts: ready,
        blocked: cases.length - ready,
        explanations: reasons.size,
        mismatches: 0,
      },
      null,
      2,
    ),
  );
}

const directory = mkdtempSync(join(tmpdir(), "forma-cut-"));
try {
  verify(compile(directory));
} finally {
  rmSync(directory, { recursive: true, force: true });
}
