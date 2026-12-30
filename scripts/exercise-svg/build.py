"""Build every exercise demonstration: python3 build.py

Writes public/exercise-animations/<slug>.svg (animated) and <slug>-still.svg
(the start pose, shown while paused or with reduced motion), then
src/catalog/animations.json mapping each FORMA exercise ID to its files.
Each exercise is built once even when several routines use it.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

import core
import exercises
import legs
import legs_b
import strength_hinge
import strength_lower
import strength_press
import strength_pull
import upper_b
from rig import render

ROOT = Path(__file__).resolve().parents[2]
SETS = {
    # Monday uses the two-view lateral raise from the core set.
    "upper-a": [core.LATERAL3 if ex["slug"] == "dumbbell-lateral-raise" else ex for ex in exercises.ALL],
    "legs-a": legs.ALL,
    "core": core.ALL,
    # Thursday's lateral raise is the same demo as core's, so it is not repeated.
    "upper-b": upper_b.ALL,
    # Saturday's seated leg curl (legs-a) and standing calf raise (core) are shared.
    "legs-b": legs_b.ALL,
    "strength": (
        strength_hinge.ALL + strength_lower.ALL + strength_press.ALL + strength_pull.ALL
    ),
}


def unique():
    seen = {}
    for items in SETS.values():
        for ex in items:
            seen.setdefault(ex["slug"], ex)
    return list(seen.values())


def resolve_ids(names):
    """Map exact FORMA exercise names to canonical guide IDs via the catalogue."""
    script = (
        'import("./src/data.js").then(({selectableExercises, guideExercise}) => {'
        "const names = JSON.parse(process.argv[1]); const out = {};"
        "for (const name of names) { const hit = selectableExercises.filter("
        "e => e.name.toLowerCase() === name.toLowerCase());"
        "if (hit.length !== 1) throw new Error(`No unique exercise named ${name}`);"
        "out[name] = guideExercise(hit[0].id).id; } console.log(JSON.stringify(out)); })"
    )
    result = subprocess.run(["node", "-e", script, json.dumps(names)], cwd=ROOT, check=True,
                            capture_output=True, text=True)
    return json.loads(result.stdout)


def study_steps(exercise, exercise_id):
    """Keep an end position visible even when the loop has no labelled pause."""
    if not re.fullmatch("[a-z0-9-]+", exercise_id):
        raise ValueError("Invalid study guide ID")
    elapsed = 0.0
    steps = []
    phases = exercise["steps"]
    for index, (duration, targets, label) in enumerate(phases):
        if label.strip():
            if duration <= 0:
                raise ValueError(f"Empty phase for {exercise_id}")
            # A following labelled hold already shows the end of the move.
            # Otherwise sample just before the cue changes. Two midpoints on
            # a down/up pair would show the same partial squat or bent elbow.
            following = phases[index + 1] if index + 1 < len(phases) else None
            has_hold = following and not following[1] and following[2].strip()
            offset = duration / 2
            if targets and not has_hold:
                offset = duration - min(0.015, duration * 0.05)
            steps.append({
                "cue": label.strip(),
                "time": round(elapsed + offset, 3),
                "src": f"/exercise-steps/{exercise_id}-{len(steps)}.png",
            })
        elapsed += duration
    if not 2 <= len(steps) <= 12:
        raise ValueError(f"Unexpected step count for {exercise_id}")
    return steps


if __name__ == "__main__":
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "public/exercise-animations"
    out.mkdir(parents=True, exist_ok=True)
    items = unique()
    ids = resolve_ids([ex["name"] for ex in items])
    manifest = {}
    for ex in items:
        exercise_id = ids[ex["name"]]
        if exercise_id in manifest:
            raise ValueError(f"Duplicate guide ID {exercise_id}")
        total, size = render(ex, out / f"{ex['slug']}.svg")
        render(ex, out / f"{ex['slug']}-still.svg", still=True)
        manifest[exercise_id] = {
            "src": f"/exercise-animations/{ex['slug']}.svg",
            "still": f"/exercise-animations/{ex['slug']}-still.svg",
            "seconds": round(total, 2),
            "description": ex["desc"],
            "steps": study_steps(ex, exercise_id),
        }
        print(f"{ex['slug']:40} {total:4.1f}s {size // 1024:4} KB")
    if len(sys.argv) == 1:
        (ROOT / "src/catalog/animations.json").write_text(json.dumps(dict(sorted(manifest.items())), indent=2) + "\n")
    print(f"{len(items)} exercises")
