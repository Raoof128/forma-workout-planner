// Elapsed time rounds down from the start. Rest and holds round up to
// independent deadlines. Each number changes on its own second boundary.
function nextBoundary(now, { startedAt, restEnd, holdEnd }) {
  const elapsed = now - startedAt;
  let delay =
    Number.isFinite(elapsed) && elapsed > 0 ? 1000 - (elapsed % 1000) : 1000;
  for (const deadline of [restEnd, holdEnd]) {
    if (!Number.isFinite(deadline) || deadline <= now) continue;
    delay = Math.min(delay, (deadline - now) % 1000 || 1000);
  }
  // Clocks less than a frame apart can share a redraw. This also guards
  // against a tight retry when a browser rounds its reported wall time.
  return Math.max(16, Math.ceil(delay));
}

export function watchWorkoutClock(anchors, onTick, host = window) {
  let timer;
  function sample() {
    // Derive elapsed time from the actual clock, including after sleep.
    // Replaying missed ticks could finish the same hold more than once.
    const now = host.Date.now();
    timer = host.setTimeout(sample, nextBoundary(now, anchors));
    onTick(now);
  }
  function refresh() {
    // Focus and visibility may change in the middle of a browser task.
    // Defer the update and collapse a burst of lifecycle events into one.
    host.clearTimeout(timer);
    timer = host.setTimeout(sample, 0);
  }
  refresh();
  host.addEventListener("focus", refresh);
  host.document.addEventListener("visibilitychange", refresh);
  return () => {
    host.clearTimeout(timer);
    host.removeEventListener("focus", refresh);
    host.document.removeEventListener("visibilitychange", refresh);
  };
}
