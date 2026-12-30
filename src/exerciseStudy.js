const fileCharacters = new Set("abcdefghijklmnopqrstuvwxyz0123456789-");

// Reject a whole sequence if any cue, timestamp or local image is out of
// place. Keeping only the good frames could teach a different movement.
export function studySteps(id, entry) {
  if (typeof id !== "string" || !id.length || id.length > 128) return [];
  for (const character of id) {
    if (!fileCharacters.has(character)) return [];
  }
  const { steps, seconds } = entry ?? {};
  if (
    !Array.isArray(steps) ||
    steps.length < 2 ||
    steps.length > 12 ||
    !Number.isFinite(seconds)
  )
    return [];

  let previous = -1;
  for (const [index, step] of steps.entries()) {
    if (
      typeof step?.cue !== "string" ||
      step.cue.length > 140 ||
      !step.cue.trim() ||
      !Number.isFinite(step.time) ||
      step.time < 0 ||
      step.time <= previous ||
      step.time >= seconds ||
      step.src !== `/exercise-steps/${id}-${index}.png`
    )
      return [];
    previous = step.time;
  }
  return steps;
}
