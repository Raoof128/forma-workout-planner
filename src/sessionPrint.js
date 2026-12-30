// Project a saved session into the same ordered counts as the iPhone print.
// The renderer never receives a workout, a catalogue entry or a Watch reading.
export function sessionPrintData(session) {
  const entries = Array.isArray(session?.exercises) ? session.exercises : [];
  const rows = Math.min(entries.length, 100);
  const bandCount = Math.min(rows, 16);
  const bands = [];
  let done = 0;
  let total = 0;
  for (let band = 0; band < bandCount; band++) {
    const start = Math.floor((band * rows) / bandCount);
    const end = Math.floor(((band + 1) * rows) / bandCount);
    let checked = 0;
    let count = 0;
    for (let row = start; row < end; row++) {
      const sets = entries[row]?.sets;
      if (!Array.isArray(sets)) continue;
      const length = Math.min(sets.length, 100);
      count += length;
      for (let i = 0; i < length; i++) {
        if (sets[i]?.done === true) checked++;
      }
    }
    bands.push({ done: checked, total: count });
    done += checked;
    total += count;
  }
  return { rows, done, total, bands };
}

export const PRINT_VIEWS = 8;
const TAU = Math.PI * 2;
export function printView(index) {
  return Number.isSafeInteger(index)
    ? ((index % PRINT_VIEWS) + PRINT_VIEWS) % PRINT_VIEWS
    : 0;
}

export const printAngle = (index) => (printView(index) * TAU) / PRINT_VIEWS;

// Interpolate the actual camera, including the short path from view 8 to 1.
export function turnAngle(from, to, progress) {
  if (!Number.isFinite(progress) || progress <= 0) return from;
  if (progress >= 1) return to;
  const turn = Math.atan2(Math.sin(to - from), Math.cos(to - from));
  return from + turn * progress * progress * (3 - 2 * progress);
}

const finishes = {
  Lime: ["#222b13", "#6d8921", "#d5f356", "#f7ffc4", "#a9ca2f", "#435612"],
  Ice: ["#16243a", "#3c79aa", "#89d6fe", "#f0feff", "#6bafd8", "#174162"],
  Ember: ["#381713", "#a34417", "#ff9252", "#ffe2a8", "#f56c43", "#67261e"],
};
export const printAccents = Object.freeze({
  Lime: "#dff779",
  Ice: "#a7e6ff",
  Ember: "#ff9969",
});
const graphite = [
  "#060b09",
  "#191f1d",
  "#505c56",
  "#c3cec6",
  "#47554e",
  "#101813",
];
const stops = [0, 0.24, 0.48, 0.63, 0.71, 1];
const rings = [
  [0.94, "#f5ffe6", 0.012],
  [0.85, "#08100d", 0.025],
  [0.81, "#f5ffe6", 0.012],
  [0.38, "#08100d", 0.04],
  [0.33, "#f5ffe6", 0.018],
];

// Validate the numeric boundary again before sampling a curve or drawing text.
// A malformed total must never become an unbounded sample count or poster label.
function printable(art) {
  if (
    !Number.isInteger(art?.rows) ||
    art.rows < 1 ||
    art.rows > 100 ||
    !Array.isArray(art.bands) ||
    art.bands.length !== Math.min(art.rows, 16)
  )
    return false;
  let done = 0;
  let total = 0;
  for (const band of art.bands) {
    if (
      !Number.isInteger(band?.done) ||
      !Number.isInteger(band.total) ||
      band.done < 0 ||
      band.done > band.total ||
      band.total > 700
    )
      return false;
    done += band.done;
    total += band.total;
  }
  return (
    done > 0 &&
    done === art.done &&
    total === art.total &&
    total <= art.rows * 100
  );
}

// A ring of plates on a swept 3D centreline. Rotate the centre and both local
// axes before projection, so the rims turn edge-on rather than flattening the print.
export function printPlates(art, angle) {
  if (!printable(art) || !Number.isFinite(angle)) return [];
  const cos = Math.cos(angle);
  const sin = Math.sin(angle);
  function project(x, y, z) {
    const across = cos * x - sin * y;
    const away = sin * x + cos * y;
    const up = 0.79 * away - 0.61 * z;
    return [
      0.93 * across + 0.37 * up,
      -0.37 * across + 0.93 * up,
      0.61 * away + 0.79 * z,
    ];
  }
  const stamp = art.bands.reduce(
    (sum, band, i) => sum + (i + 1) * (band.done + 2),
    0,
  );
  const phase = (stamp % 17) * 0.16;
  const n = art.bands.length;
  const gap = Math.min(0.145, 0.91 / n);
  const length = 5.77 - gap * n;
  const plates = [];
  let start = 0.62;
  art.bands.forEach((band, index) => {
    const span = (length * (band.done + 2)) / (art.done + n * 2);
    const ratio = band.done / Math.max(1, band.total);
    const samples = Math.max(6, Math.ceil(span * 36));
    const count = Math.min(band.total, samples);
    const bright = Math.ceil(count * ratio);
    let previous = 0;
    for (let i = 0; i <= samples; i++) {
      const u = start + (i / samples) * span;
      const sweep = 2 * u + phase;
      const radius = 92 + 5 * Math.cos(3 * u + phase);
      const dr = -15 * Math.sin(3 * u + phase);
      const cu = Math.cos(u);
      const su = Math.sin(u);
      const [x, y, depth] = project(
        radius * cu,
        radius * su,
        29 * Math.sin(sweep),
      );
      const tx = dr * cu - radius * su;
      const ty = dr * su + radius * cu;
      const tz = 58 * Math.cos(sweep);
      const xy = Math.hypot(tx, ty);
      const magnitude = Math.hypot(xy, tz);
      // The normal is perpendicular to the tangent in the horizontal plane.
      // Their cross product gives the second radius of this circular plate.
      const nx = ty / xy;
      const ny = -tx / xy;
      const slot = Math.floor((i * count) / (samples + 1));
      const groove = slot !== previous;
      previous = slot;
      const size =
        (24 + 12 * ratio + 5 * Math.sin(3 * u + 0.3)) * (groove ? 0.93 : 1);
      const [ux, uy] = project(nx * size, ny * size, 0);
      const [vx, vy] = project(
        (-tz * ny * size) / magnitude,
        (tz * nx * size) / magnitude,
        (-xy * size) / magnitude,
      );
      // Model each plate as a thin, rounded solid. A zero-thickness face
      // vanishes edge-on. Project all three radii, then factor the 2 × 2
      // screen covariance into the canvas transform of a unit circle.
      const halfWidth = 2.55 / magnitude;
      const [wx, wy] = project(tx * halfWidth, ty * halfWidth, tz * halfWidth);
      const a = Math.hypot(ux, vx, wx);
      const b = (ux * uy + vx * vy + wx * wy) / a;
      const c = 0;
      const d = Math.sqrt(Math.max(0, uy * uy + vy * vy + wy * wy - b * b));
      if (a * d <= 0.01) continue;
      plates.push({
        x,
        y,
        a,
        b,
        c,
        d,
        depth,
        rx: Math.hypot(a, c),
        ry: Math.hypot(b, d),
        lit: slot < bright,
        end: i === 0 || i === samples,
        ridge: groove || (i + index) % 4 === 0,
      });
    }
    start += span + gap;
  });
  return plates.sort((left, right) => left.depth - right.depth);
}

// Trace under the projected transform, then stroke outside it. This keeps
// every cut edge hairline-thin even when the face points straight at us.
function trace(ctx, { a, b, c, d, x, y }) {
  ctx.save();
  ctx.transform(a, b, c, d, x, y);
  const reverse = a * d < b * c;
  ctx.moveTo(1, 0);
  ctx.arc(0, 0, 1, 0, reverse ? -TAU : TAU, reverse);
  ctx.restore();
}

function drawSculpture(ctx, plates, tones, scale) {
  const left = Math.min(...plates.map((p) => p.x - p.rx));
  const right = Math.max(...plates.map((p) => p.x + p.rx));
  const top = Math.min(...plates.map((p) => p.y - p.ry));
  const bottom = Math.max(...plates.map((p) => p.y + p.ry));
  const fit = 0.99 * Math.min(332 / (right - left), 290 / (bottom - top));
  ctx.save();
  ctx.translate(180, 207);
  ctx.scale(fit, fit);
  ctx.translate(-(left + right) / 2, -(top + bottom) / 2);

  // A single shadow under the combined silhouette avoids dark seams between
  // neighbouring plates and needs no extra image buffer.
  ctx.save();
  ctx.beginPath();
  for (const plate of plates) trace(ctx, plate);
  ctx.shadowColor = "rgba(0,0,0,0.42)";
  ctx.shadowBlur = 12 * scale;
  ctx.shadowOffsetY = 8 * scale;
  ctx.fillStyle = "#08100d";
  ctx.fill();
  ctx.restore();

  for (const plate of plates) {
    const { x, y, a, b, c, d, rx, ry, lit, ridge, end } = plate;
    const size = Math.max(rx, ry);
    const dx = size * 0.52;
    const dy = size * 0.9;
    const light = ctx.createLinearGradient(x - dx, y + dy, x + dx, y - dy);
    const colors = lit ? tones : graphite;
    stops.forEach((offset, i) => light.addColorStop(offset, colors[i]));
    ctx.beginPath();
    trace(ctx, plate);
    ctx.fillStyle = light;
    ctx.fill();
    ctx.strokeStyle = ridge ? "rgba(8,16,13,0.56)" : "rgba(245,255,230,0.34)";
    ctx.lineWidth = ridge ? 0.89 : 0.41;
    ctx.stroke();
    if (!end) continue;
    ctx.save();
    ctx.transform(a, b, c, d, x, y);
    for (const [radius, color, width] of rings) {
      ctx.beginPath();
      ctx.arc(0, 0, radius, 0, TAU);
      ctx.strokeStyle = color;
      ctx.lineWidth = width;
      ctx.stroke();
    }
    ctx.beginPath();
    ctx.arc(0, 0, 0.28, 0, TAU);
    ctx.fillStyle = "#08100d";
    ctx.fill();
    ctx.restore();
  }
  ctx.restore();
}

function backdrop(ctx, accent) {
  ctx.fillStyle = "#0f1512";
  ctx.fillRect(0, 0, 360, 450);
  const glow = ctx.createRadialGradient(180, 225, 0, 180, 225, 220);
  glow.addColorStop(0, accent + "1d");
  glow.addColorStop(1, accent + "00");
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, 360, 450);
  ctx.strokeStyle = accent + "1a";
  ctx.lineWidth = 0.5;
  for (let i = 1; i <= 10; i++) {
    ctx.beginPath();
    ctx.arc(180, 212, i * 21, 0, TAU);
    ctx.stroke();
  }
}

function word(ctx, text, x, y, width) {
  // A fixed tracking width also works in browsers without Canvas letterSpacing.
  const widths = Array.from(text, (c) => ctx.measureText(c).width);
  const spacing =
    (width - widths.reduce((sum, value) => sum + value, 0)) / (text.length - 1);
  for (let i = 0; i < text.length; i++) {
    ctx.fillText(text[i], x, y);
    x += widths[i] + spacing;
  }
}

function posterType(ctx, art, accent) {
  ctx.fillStyle = accent;
  ctx.beginPath();
  ctx.roundRect(22, 21, 30, 30, 9);
  ctx.fill();
  ctx.save();
  ctx.translate(25, 24);
  ctx.scale(24 / 64, 24 / 64);
  ctx.fillStyle = "#121914";
  for (const [x, y, width, height] of [
    [18, 12, 11, 40],
    [32, 12, 26, 11],
    [27, 29, 20, 11],
  ]) {
    const shift = height === 40 ? 10 : 3;
    ctx.beginPath();
    ctx.moveTo(x, y);
    ctx.lineTo(x + width, y);
    ctx.lineTo(x + width - shift, y + height);
    ctx.lineTo(x - shift, y + height);
    ctx.fill();
  }
  ctx.restore();
  ctx.direction = "ltr";
  ctx.fillStyle = "#fff";
  ctx.font = '800 16px "DM Sans", sans-serif';
  word(ctx, "FORMA", 59, 41.5, 71);
  ctx.fillStyle = accent;
  ctx.font = '700 10px "DM Sans", sans-serif';
  word(ctx, "SESSION PRINT", 237, 39.5, 100);
  ctx.fillStyle = accent + "61";
  ctx.fillRect(22, 362.7, 316, 0.6);
  const right = art.rows === 1 ? 276 : 268;
  ctx.fillStyle = "#fff";
  word(ctx, "SETS COMPLETED", 22, 428.5, 112);
  word(
    ctx,
    art.rows === 1 ? "EXERCISE" : "EXERCISES",
    right,
    428.5,
    337 - right,
  );
  ctx.font = '700 38px "Barlow Condensed", sans-serif';
  ctx.fillText(String(art.rows).padStart(2, "0"), right, 410, 70);
  ctx.fillStyle = accent;
  ctx.fillText(art.done + " / " + art.total, 22, 410, right - 34);
}

// The tour lets the sculpture float over the page. Keep its projection and
// material identical to the saved print, without the poster's type and frame.
export function drawSampleSculpture(
  canvas,
  art,
  finish,
  angle,
  turning = false,
) {
  if (typeof finish !== "string" || !Object.hasOwn(finishes, finish))
    return false;
  const plates = printPlates(art, angle);
  if (!plates.length) return false;
  const scale = turning ? 2 : 4;
  if (canvas.width !== 360 * scale) canvas.width = 360 * scale;
  if (canvas.height !== 320 * scale) canvas.height = 320 * scale;
  const ctx = canvas.getContext("2d");
  if (!ctx) return false;
  ctx.clearRect(0, 0, canvas.width, canvas.height);
  ctx.save();
  try {
    ctx.scale(scale, scale);
    ctx.translate(0, 160 - 207);
    drawSculpture(ctx, plates, finishes[finish], scale);
    return true;
  } finally {
    ctx.restore();
  }
}

// One canvas. Turning draws at half resolution and only a settled, full-size
// frame may be encoded. The preview and downloaded file share those pixels.
export function drawSessionPrint(canvas, art, finish, angle, turning = false) {
  if (typeof finish !== "string" || !Object.hasOwn(finishes, finish))
    return false;
  const plates = printPlates(art, angle);
  if (!plates.length) return false;
  const scale = turning ? 1.5 : 3;
  if (canvas.width !== 360 * scale) canvas.width = 360 * scale;
  if (canvas.height !== 450 * scale) canvas.height = 450 * scale;
  const ctx = canvas.getContext("2d", { alpha: false });
  if (!ctx) return false;
  ctx.save();
  try {
    ctx.scale(scale, scale);
    const accent = printAccents[finish];
    backdrop(ctx, accent);
    drawSculpture(ctx, plates, finishes[finish], scale);
    posterType(ctx, art, accent);
    return true;
  } finally {
    ctx.restore();
  }
}

export function sessionPrintPNG(canvas) {
  return new Promise((resolve, reject) => {
    if (canvas.width !== 1080 || canvas.height !== 1350) {
      reject(new Error("The print is still being drawn."));
      return;
    }
    canvas.toBlob((blob) => {
      if (blob?.size > 0 && blob.type === "image/png") resolve(blob);
      else reject(new Error("The browser could not create a PNG."));
    }, "image/png");
  });
}
