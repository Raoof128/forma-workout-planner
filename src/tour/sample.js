// These are the built-in plan's real Session Cut allocations. Verify against
// the full planner in unit/tour.test.js without shipping the account store or
// the exercise catalogue to a visitor who only wants to try the sample.
export const sample = {
  name: "Upper body strength",
  movements: [
    "Barbell bench press",
    "One-arm dumbbell row",
    "Dumbbell shoulder press",
    "Lat pulldown",
    "Dumbbell biceps curl",
    "Cable triceps pushdown",
  ],
  sets: [3, 3, 3, 3, 3, 3],
  counts: {
    10: [1, 0, 1, 1, 1, 1],
    20: [2, 2, 2, 2, 1, 1],
    30: [3, 3, 3, 2, 2, 2],
  },
};

export function starterChecks() {
  const completed = [2, 1, 1, 0, 1, 1];
  return sample.sets.map((total, index) =>
    Array.from({ length: total }, (_, set) => set < completed[index]),
  );
}

// Preserve each set by its ORIGINAL position. In the shortest sample the
// second exercise is missing. Its checks must never migrate to the third.
export function sampleRows(minutes, checks) {
  return sample.counts[minutes].flatMap((count, index) =>
    count
      ? [
          {
            index,
            name: sample.movements[index],
            sets: checks[index].slice(0, count).map((done) => ({ done })),
          },
        ]
      : [],
  );
}
