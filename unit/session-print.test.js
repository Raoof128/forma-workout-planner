import test from "node:test";
import assert from "node:assert/strict";
import {
  PRINT_VIEWS,
  drawSessionPrint,
  printAccents,
  printAngle,
  printPlates,
  printView,
  sessionPrintData,
  sessionPrintPNG,
  turnAngle,
} from "../src/sessionPrint.js";

function workout(counts, completed) {
  return {
    exercises: counts.map((length, row) => ({
      sets: Array.from({ length }, (_, index) => ({
        done: index < completed[row],
      })),
    })),
  };
}

// The six-exercise example used for the native print artwork.
const sample = () =>
  sessionPrintData(workout([3, 2, 2, 1, 1, 1], [3, 1, 1, 0, 0, 1]));

test("only ordered set counts cross the print boundary", () => {
  const guarded = (field, value) =>
    new Proxy(
      {},
      {
        get(_, key) {
          assert.equal(
            key,
            field,
            "a field outside the print boundary was read",
          );
          return value;
        },
        set() {
          assert.fail("a saved field was modified");
        },
      },
    );
  const guardedSession = guarded("exercises", [
    guarded("sets", [guarded("done", false), guarded("done", true)]),
    guarded("sets", [guarded("done", true)]),
  ]);
  const data = sessionPrintData(guardedSession);
  assert.deepEqual(data, {
    rows: 2,
    done: 2,
    total: 3,
    bands: [
      { done: 1, total: 2 },
      { done: 1, total: 1 },
    ],
  });
  const changed = {
    id: "example",
    name: "Fixture",
    notes: "Private",
    watch: { averageHeartRate: 150 },
    date: "2026-01-01T00:00:00Z",
    exercises: [
      {
        exerciseId: "a",
        note: "Do not include",
        sets: [{ done: true, weight: 60, reps: 8 }, { done: false }],
      },
      {
        exerciseId: "a",
        entryId: "b",
        sets: [{ done: true, durationSeconds: 60 }],
      },
    ],
  };
  assert.deepEqual(sessionPrintData(changed), data);
  changed.exercises.reverse();
  assert.notDeepEqual(sessionPrintData(changed), data);
});

test("a hundred exercises group into the same adjacent bands as iPhone", () => {
  const counts = Array.from({ length: 100 }, (_, i) => i + 1);
  const print = sessionPrintData(
    workout(
      counts,
      counts.map((n) => n - 1),
    ),
  );
  assert.equal(print.rows, 100);
  assert.equal(print.total, 5050);
  assert.equal(print.done, 4950);
  assert.equal(print.bands.length, 16);
  assert.deepEqual(print.bands[0], { done: 15, total: 21 });
  assert.deepEqual(print.bands.at(-1), { done: 672, total: 679 });
});

test("geometry is bounded even at the import limit, and empty sessions produce no plates", () => {
  const sets = Array(100).fill({ done: true });
  Object.defineProperty(sets, 100, {
    get() {
      return assert.fail("read too many sets");
    },
  });
  const exercises = Array(100).fill({ sets });
  Object.defineProperty(exercises, 100, {
    get() {
      return assert.fail("read too many groups");
    },
  });
  const print = sessionPrintData({ exercises });
  assert.equal(print.done, 10000);
  assert.equal(print.total, 10000);
  assert.equal(print.rows, 100);
  const plates = printPlates(print, 0);
  assert.ok(plates.length > 0 && plates.length <= 288);
  assert.ok(plates.every((p) => p.lit));
  for (const session of [
    null,
    {},
    { exercises: [null, { sets: [{ done: 1 }, { done: "yes" }, {}] }] },
  ]) {
    assert.deepEqual(printPlates(sessionPrintData(session), 0), []);
  }
  for (const invalid of [
    { ...print, rows: "100" },
    { ...print, done: 0 },
    { ...print, total: Infinity },
    { ...print, bands: [{ done: Number.MAX_SAFE_INTEGER, total: 1 }] },
    { ...print, bands: Array(16).fill({ done: 0.25, total: 1 }) },
  ])
    assert.deepEqual(printPlates(invalid, 0), []);
  assert.deepEqual(printPlates(print, NaN), []);
});

test("the eight views wrap in both directions across the shortest arc", () => {
  assert.equal(PRINT_VIEWS, 8);
  assert.equal(printView(-1), 7);
  assert.equal(printView(-9), 7);
  assert.equal(printView(8), 0);
  assert.equal(printView(9), 1);
  const last = printAngle(7);
  assert.ok(Math.abs(turnAngle(0, last, 0.5) + Math.PI / 8) < 1e-10);
  assert.ok(Math.abs(turnAngle(last, 0, 0.5) - (15 * Math.PI) / 8) < 1e-10);
  assert.equal(turnAngle(last, 0, NaN), last);
  assert.equal(turnAngle(last, 0, -1), last);
  assert.equal(turnAngle(last, 0, 1), 0);
});

test("all eight views have distinct depth-sorted plates and non-singular projections", () => {
  const art = sample();
  const views = new Set();
  for (let view = 0; view < PRINT_VIEWS; view++) {
    const plates = printPlates(art, printAngle(view));
    assert.ok(plates.some((p) => p.lit));
    assert.ok(plates.some((p) => !p.lit));
    assert.equal(plates.filter((p) => p.end).length, 12);
    let depth = -Infinity;
    for (const p of plates) {
      assert.ok(p.depth >= depth);
      assert.ok(Math.abs(p.a * p.d - p.b * p.c) > 0.01);
      assert.ok([p.x, p.y, p.depth, p.rx, p.ry].every(Number.isFinite));
      depth = p.depth;
    }
    views.add(plates.map(({ x, y }) => [x.toFixed(2), y.toFixed(2)]).join("|"));
  }
  assert.equal(views.size, 8);
});

test("the rounded rims remain visible even when a plate is edge-on", () => {
  const example = sessionPrintData(
    workout([2, 2, 2, 2, 1, 1], [2, 1, 1, 0, 1, 1]),
  );
  const count = printPlates(example, 0).length;
  for (let step = 0; step < 96; step++) {
    const plates = printPlates(example, (step * Math.PI) / 48);
    assert.equal(plates.length, count);
    for (const { a, b, c, d } of plates) {
      // Area divided by the bounding radius is a conservative lower bound
      // on the shorter axis. No plate should collapse to a line on a turn.
      const lowerBound = Math.abs(a * d - b * c) / Math.hypot(a, b, c, d);
      assert.ok(lowerBound > 2.4);
    }
  }
});

test("the first angle matches the native print silhouette and front plate", () => {
  // Pixel landmarks on the approved 1080 by 1350 poster. Check the projection
  // rather than testing a fragile snapshot of font antialiasing.
  const plates = printPlates(sample(), 0);
  const left = Math.min(...plates.map((p) => p.x - p.rx));
  const right = Math.max(...plates.map((p) => p.x + p.rx));
  const top = Math.min(...plates.map((p) => p.y - p.ry));
  const bottom = Math.max(...plates.map((p) => p.y + p.ry));
  const scale = 0.99 * Math.min(996 / (right - left), 870 / (bottom - top));
  assert.ok(Math.abs(scale * (right - left) - 936) < 4);
  assert.ok(Math.abs(scale * (bottom - top) - 861) < 4);
  const matches = plates.some((p) => {
    const x = 540 + scale * (p.x - (left + right) / 2);
    const y = 621 + scale * (p.y - (top + bottom) / 2);
    return p.lit && p.end && Math.hypot(x - 866, y - 358) < 4;
  });
  assert.ok(matches);
});

// A recording context checks the poster's output vocabulary without a browser,
// a real canvas, a filesystem export, or a graphics dependency.
function recordingCanvas() {
  const labels = [];
  const commands = [];
  const colors = new Set();
  const gradient = () => ({
    addColorStop(offset, color) {
      assert.ok(offset >= 0 && offset <= 1);
      colors.add(color);
    },
  });
  const ctx = {
    createLinearGradient: gradient,
    createRadialGradient: gradient,
    measureText: () => ({ width: 6 }),
    fillText(text) {
      labels.push(text);
    },
  };
  for (const method of [
    "save",
    "restore",
    "translate",
    "scale",
    "transform",
    "beginPath",
    "moveTo",
    "lineTo",
    "arc",
    "roundRect",
    "fill",
    "fillRect",
    "stroke",
  ]) {
    ctx[method] = (...values) => {
      commands.push([method, ...values]);
      assert.ok(
        values.every((v) => typeof v === "boolean" || Number.isFinite(v)),
      );
    };
  }
  return { labels, colors, commands, getContext: () => ctx };
}

test("different private histories produce identical print commands for the same checked counts", () => {
  function render(index) {
    const source = {
      id: "fixture-" + index,
      name: "Routine " + index,
      date: new Date(Date.UTC(2026, 0, index + 1)).toISOString(),
      notes: "Secret " + index,
      exercises: [3, 2, 2, 1, 1, 1].map((n, row) => ({
        exerciseId: "entry-" + index,
        sets: Array.from({ length: n }, (_, set) => ({
          done: set < [3, 1, 1, 0, 0, 1][row],
          weight: 15 + index * 10,
          reps: 8 + index,
        })),
      })),
    };
    const canvas = recordingCanvas();
    assert.ok(drawSessionPrint(canvas, sessionPrintData(source), "Lime", 0));
    return [canvas.commands, canvas.labels, canvas.colors];
  }
  assert.deepEqual(render(0), render(1));
});

test("all three finishes preserve fixed typography, set counts and 4:5 dimensions", () => {
  const art = sample();
  assert.deepEqual(Object.keys(printAccents), ["Lime", "Ice", "Ember"]);
  for (const [finish, highlight] of [
    ["Lime", "#f7ffc4"],
    ["Ice", "#f0feff"],
    ["Ember", "#ffe2a8"],
  ]) {
    const canvas = recordingCanvas();
    assert.ok(drawSessionPrint(canvas, art, finish, 0));
    assert.equal(canvas.width, 1080);
    assert.equal(canvas.height, 1350);
    assert.ok(canvas.colors.has(highlight));
    assert.ok(canvas.colors.has("#c3cec6"));
    assert.deepEqual(canvas.labels, [
      ..."FORMA",
      ..."SESSION PRINT",
      ..."SETS COMPLETED",
      ..."EXERCISES",
      "06",
      "6 / 10",
    ]);
  }
  const canvas = recordingCanvas();
  assert.equal(drawSessionPrint(canvas, art, "__proto__", 0), false);
  assert.equal(drawSessionPrint(canvas, art, "Ice", Infinity), false);
  assert.equal(
    drawSessionPrint({ getContext: () => null }, art, "Ice", 0),
    false,
  );
  assert.equal(canvas.labels.length, 0);
});

test("only a settled full-size canvas with a nonempty PNG can be exported", async () => {
  const canvas = recordingCanvas();
  const art = sessionPrintData(workout([1], [1]));
  drawSessionPrint(canvas, art, "Lime", 0.4, true);
  assert.equal(canvas.width, 540);
  assert.equal(canvas.height, 675);
  await assert.rejects(sessionPrintPNG(canvas), /still being drawn/);
  drawSessionPrint(canvas, art, "Lime", printAngle(1));
  assert.deepEqual(canvas.labels.slice(-10), [..."EXERCISE", "01", "1 / 1"]);
  for (const failure of [
    null,
    new Blob([], { type: "image/png" }),
    new Blob(["wrong"], { type: "text/plain" }),
  ]) {
    canvas.toBlob = (callback) => callback(failure);
    await assert.rejects(sessionPrintPNG(canvas), /could not create a PNG/);
  }
  canvas.toBlob = () => {
    throw new Error("unavailable");
  };
  await assert.rejects(sessionPrintPNG(canvas), /unavailable/);
  const testBlob = new Blob(["encoded"], { type: "image/png" });
  canvas.toBlob = (callback, type) => {
    assert.equal(type, "image/png");
    callback(testBlob);
  };
  assert.equal(await sessionPrintPNG(canvas), testBlob);
});
