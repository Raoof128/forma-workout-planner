import assert from "node:assert/strict";
import test from "node:test";
import { watchWorkoutClock } from "../src/workoutClock.js";

function harness(anchors, start = 5000) {
  const host = new EventTarget();
  const jobs = new Map();
  const values = [];
  let now = start;
  let serial = 0;
  host.document = new EventTarget();
  host.Date = { now: () => now };
  host.setTimeout = (sample, delay) => {
    assert.ok(Number.isFinite(delay) && delay >= 0 && delay <= 1000);
    jobs.set(++serial, { sample, delay });
    return serial;
  };
  host.clearTimeout = (key) => jobs.delete(key);
  const stop = watchWorkoutClock(anchors, (value) => values.push(value), host);
  function fire(at) {
    assert.equal(jobs.size, 1);
    const [[key, { sample, delay }]] = jobs;
    jobs.delete(key);
    now = at ?? now + delay;
    sample();
    return now;
  }
  const focus = () => host.dispatchEvent(new Event("focus"));
  const visibility = () =>
    host.document.dispatchEvent(new Event("visibilitychange"));
  return { jobs, values, fire, stop, focus, visibility };
}

test("the workout clock redraws at elapsed seconds instead of polling", () => {
  const c = harness({ startedAt: 17 });
  assert.equal(c.fire(), 5000);
  assert.equal(c.fire(), 5017);
  for (let n = 1; n <= 120; n++) assert.equal(c.fire(), 5017 + n * 1000);
  c.stop();
  assert.equal(c.jobs.size, 0);
});

test("elapsed, rest and hold align independently and stop at their own deadlines", () => {
  const c = harness({ startedAt: 100, restEnd: 6450, holdEnd: 5750 });
  const expected = [5000, 5100, 5450, 5750, 6100, 6450, 7100, 8100];
  for (const time of expected) assert.equal(c.fire(), time);
  assert.deepEqual(c.values, expected);
  c.stop();
});

test("clock rounding coalesces close boundaries with no zero-delay polling", () => {
  const c = harness({ startedAt: 1, restEnd: 5005, holdEnd: 5013 });
  assert.equal(c.fire(), 5000);
  assert.equal(c.fire(), 5016);
  assert.equal(c.fire(), 6001);
  c.stop();
});

test("wake, focus and visibility defer one reading and never replay missed ticks", () => {
  const c = harness({ startedAt: 72, holdEnd: 5600, restEnd: 9172 });
  c.fire();
  c.focus();
  c.visibility();
  c.focus();
  assert.deepEqual(c.values, [5000]);
  assert.equal(c.jobs.size, 1);
  assert.equal([...c.jobs.values()][0].delay, 0);
  c.fire(91_520);
  assert.deepEqual(c.values, [5000, 91_520]);
  assert.equal(c.fire(), 92_072);
  c.stop();
});

test("a clock change and delayed callback still sample the current wall time", () => {
  const c = harness({ startedAt: 1000, restEnd: 6000 });
  c.fire();
  c.fire(500);
  c.fire(2200);
  assert.equal(c.fire(), 3000);
  c.fire(7000);
  assert.equal(c.fire(), 8000);
  assert.deepEqual(c.values, [5000, 500, 2200, 3000, 7000, 8000]);
  c.stop();
});

test("unmount cancels the pending tick and removes both lifecycle listeners", () => {
  for (const sampled of [false, true]) {
    const c = harness({ startedAt: 1000 });
    if (sampled) {
      c.fire();
      c.focus();
    }
    c.stop();
    c.focus();
    c.visibility();
    assert.equal(c.jobs.size, 0);
    assert.equal(c.values.length, Number(sampled));
  }
});
