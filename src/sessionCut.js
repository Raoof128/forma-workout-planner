import { exerciseById } from "./data.js";
import { holdUnit } from "./exerciseLoad.js";
import { logsSides } from "./exerciseMetrics.js";
import {
  entryKey,
  isArchived,
  perSideTargetError,
} from "./routineProgramming.js";
import { dataSchema } from "./storage.js";

// Use the workspace's prescription and group rules without migrating a reviewed
// snapshot or parsing a member's entire history on each adjustment.
const routineSchema = dataSchema.shape.routines.element;

export function equipmentParts(label) {
  return typeof label === "string"
    ? label
        .split("+")
        .map((part) => part.trim())
        .filter(Boolean)
    : [];
}

function setSeconds(row, exercise) {
  switch (exercise.metric ?? "load_reps") {
    case "duration":
    case "duration_distance":
      return Math.ceil(row.durationSeconds);
    case "load_distance":
      // A loaded carry has no time target. Allow one second per metre.
      return Math.ceil(row.distanceMeters);
    case "load_reps": {
      const reps = row.repsMax ?? row.reps;
      const unit = holdUnit(exercise);
      const pace = unit.key === "reps" ? unit.seconds : 3;
      return reps * (logsSides(exercise, row) ? 2 : 1) * pace;
    }
    default:
      return null;
  }
}

// A block is one movement or one intact superset. Round k includes only
// members prescribed at least k sets, so uneven groups keep their shape.
function makeBlocks(rows, restSeconds, pinned, excludedEquipment) {
  const blocks = [];
  let start = 0;
  while (start < rows.length) {
    const group = rows[start].groupId;
    let end = start + 1;
    while (group && end < rows.length && rows[end].groupId === group) end++;
    const work = [0];
    let locked = false;
    let excluded = false;
    for (let index = start; index < end; index++) {
      const row = rows[index];
      const exercise = exerciseById.get(row.exerciseId);
      if (!exercise || perSideTargetError(row, exercise)) return null;
      const seconds = setSeconds(row, exercise);
      if (seconds === null) return null;
      for (let round = 1; round <= row.sets; round++)
        work[round] = (work[round] ?? 0) + seconds;
      locked ||= pinned.has(index);
      const label = exercise.equipment;
      excluded ||=
        excludedEquipment.has(label) ||
        equipmentParts(label).some((part) => excludedEquipment.has(part));
    }
    // Prefix sums make the cost of a retained round count a constant-time lookup.
    for (let round = 1; round < work.length; round++)
      work[round] += work[round - 1];
    const tail = rows[end - 1];
    blocks.push({
      start,
      end,
      work,
      locked,
      excluded,
      rest: tail.restSeconds ?? restSeconds,
      restRounds: tail.sets,
      minimum: locked ? work.length - 1 : 1,
    });
    start = end;
  }
  return blocks;
}

function cost(block, rounds, final) {
  // Only the final superset member starts rest. No rest follows the workout.
  const rests = Math.min(block.restRounds, rounds - (final ? 1 : 0));
  return block.work[rounds] + rests * block.rest;
}

function fullCost(blocks) {
  return blocks.reduce(
    (total, block, index) =>
      total + cost(block, block.work.length - 1, index === blocks.length - 1),
    0,
  );
}

function allocate(blocks, limit) {
  const size = blocks.reduce((n, block) => n + block.end - block.start, 1);
  const take = blocks.map(() => new Uint8Array(size));
  const impossible = new Array(size).fill(Infinity);
  let costs = impossible.slice();
  costs[0] = 0;

  // Minimum time for each reachable number of rows. Work backwards so we
  // know whether to charge a trailing rest when prepending a block. At most
  // 100 × 101 decisions, independent of the size of the duration targets.
  for (let i = blocks.length - 1; i >= 0; i--) {
    const block = blocks[i];
    const width = block.end - block.start;
    const next = block.locked ? impossible.slice() : costs.slice();
    for (let covered = 0; covered + width < size; covered++) {
      if (costs[covered] > limit) continue;
      const seconds =
        costs[covered] + cost(block, block.minimum, covered === 0);
      // An exact tie favours the earlier prescription.
      if (seconds <= limit && seconds <= next[covered + width]) {
        next[covered + width] = seconds;
        take[i][covered + width] = 1;
      }
    }
    costs = next;
  }

  let covered = size - 1;
  while (covered > 0 && costs[covered] > limit) covered--;
  if (covered === 0) return null;
  let seconds = costs[covered];
  const rounds = new Array(blocks.length).fill(0);
  let last = 0;
  for (const [i, block] of blocks.entries()) {
    if (!take[i][covered]) continue;
    covered -= block.end - block.start;
    rounds[i] = block.minimum;
    last = i;
  }

  // Offer every retained movement its second round before any gets a third.
  for (let round = 2; round <= 12; round++) {
    for (let i = 0; i < blocks.length; i++) {
      const block = blocks[i];
      if (rounds[i] !== round - 1 || round >= block.work.length) continue;
      const extra =
        cost(block, round, i === last) - cost(block, round - 1, i === last);
      if (seconds + extra <= limit) {
        rounds[i] = round;
        seconds += extra;
      }
    }
  }
  return { rounds, seconds };
}

function timeIssue(blocks) {
  const locked = blocks.filter((block) => block.locked);
  const minimum = locked.length
    ? fullCost(locked)
    : Math.min(...blocks.map((block) => cost(block, 1, true)));
  const needed = Math.ceil(minimum / 60);
  if (needed > 180)
    return locked.length
      ? "Pinned sets exceed 180 minutes. Unpin an exercise to shorten this routine."
      : "No complete set or round fits within 180 minutes. Choose another routine.";
  return locked.length
    ? `Pinned sets need about ${needed} minutes. Unpin an exercise or choose more time.`
    : `The shortest option needs about ${needed} minutes. Choose more time or another routine.`;
}

/**
 * Preview a one-workout copy. Pins and returned counts use source row indexes,
 * including zeroes for omitted movements and independent repeated exercises.
 * Equipment choices use the original catalogue label or its exact '+' parts.
 */
export function makeSessionCut(options) {
  const {
    routine,
    minutes,
    restSeconds = 90,
    pinned = new Set(),
    excludedEquipment = new Set(),
  } = options ?? {};
  const rows = routine?.exercises;
  const size = Array.isArray(rows) && rows.length <= 100 ? rows.length : 0;
  const counts = new Array(size).fill(0);
  const fail = (issue, originalSeconds = 0) => ({
    result: null,
    counts,
    originalSeconds,
    estimatedSeconds: 0,
    issue,
  });
  if (!size) return fail("Choose a routine with 1–100 exercises.");
  if (!Number.isInteger(minutes) || minutes < 5 || minutes > 180)
    return fail("Choose between 5 and 180 minutes.");
  if (!Number.isInteger(restSeconds) || restSeconds < 10 || restSeconds > 600)
    return fail("Choose a default rest between 10 and 600 seconds.");
  if (
    !(pinned instanceof Set) ||
    pinned.size > size ||
    [...pinned].some(
      (index) => !Number.isInteger(index) || index < 0 || index >= size,
    )
  )
    return fail("The routine changed. Choose your pins again.");
  if (!(excludedEquipment instanceof Set))
    return fail("Choose unavailable equipment from this routine.");
  for (const label of excludedEquipment)
    if (typeof label !== "string" || !label)
      return fail("Choose unavailable equipment from this routine.");

  if (
    !routineSchema.safeParse(routine).success ||
    new Set(rows.map(entryKey)).size !== size
  )
    return fail(
      "Check this routine’s exercises and targets before shortening it.",
    );
  if (isArchived(routine))
    return fail("Restore this routine before starting a workout.");
  const all = makeBlocks(rows, restSeconds, pinned, excludedEquipment);
  if (!all)
    return fail(
      "Check the exercise targets and per-side reps in this routine.",
    );
  const originalSeconds = fullCost(all);
  if (all.some((block) => block.locked && block.excluded))
    return fail(
      "A pinned exercise or its superset needs unavailable equipment. Unpin it or allow the equipment.",
      originalSeconds,
    );
  const available = all.filter((block) => !block.excluded);
  if (!available.length)
    return fail(
      "Allow more equipment or choose another routine.",
      originalSeconds,
    );
  const allocation = allocate(available, minutes * 60);
  if (!allocation) return fail(timeIssue(available), originalSeconds);

  const exercises = [];
  for (const [i, block] of available.entries()) {
    for (let index = block.start; index < block.end; index++) {
      const sets = Math.min(rows[index].sets, allocation.rounds[i]);
      counts[index] = sets;
      if (sets) exercises.push({ ...rows[index], sets });
    }
  }
  const estimatedSeconds = allocation.seconds;
  return {
    result: {
      ...routine,
      minutes: Math.ceil(estimatedSeconds / 60),
      exercises,
    },
    counts,
    originalSeconds,
    estimatedSeconds,
    issue: null,
  };
}
