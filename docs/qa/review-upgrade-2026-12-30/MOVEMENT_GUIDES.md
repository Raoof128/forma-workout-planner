# How FORMA draws a movement

The exercise library contains 1,411 selectable movements. A subset of 39
has an original animated drawing with step controls. The 178 illustrated
steps are different from the 13 filmed demonstrations in the native app.
A still has the same cue in both clients. The iPhone and website each lay
out the text in the reader's chosen size.

## New drawings

| Movement | Steps | Visual detail | Reference used for movement or equipment |
| --- | ---: | --- | --- |
| Barbell back squat | 4 | Feet and the path of the knees are visible together from the front. A second view shows the hips. | [American Council on Exercise, Back Squat](https://www.acefitness.org/resources/everyone/exercise-library/11/back-squat/) |
| Barbell bent-over row | 4 | The elbows move while the angle of the torso stays steady. | [American Council on Exercise, Bent-Over Row](https://www.acefitness.org/resources/everyone/exercise-library/12/bent-over-row/) |
| Barbell deadlift | 4 | The bar stays close to the legs as the lifter rises and returns it to the floor. | [American Council on Exercise, Deadlift](https://www.acefitness.org/resources/everyone/exercise-library/6/deadlift/) |
| Incline barbell bench press | 5 | The side view shows the angle of the bench and the bar above the upper chest. | [Human Kinetics, Incline Bench Press excerpt](https://us.humankinetics.com/blogs/excerpt/train-to-maximize-your-explosive-power) |
| Standing military press | 5 | Straight legs distinguish the press from a push press. The side view shows clearance for the chin. | [CrossFit, Shoulder Press](https://www.crossfit.com/essentials/the-shoulder-press) |
| Pull-up | 4 | The bar stays fixed. Both views show elbow travel and the controlled return. | [Cleveland Clinic, Pull-Up](https://health.clevelandclinic.org/pull-ups) |
| Leg press calf raise | 4 | A close view of the footplate makes the small motion at the ankle visible. The equipment reference concerns the foot support only. | [HOIST, leg press and calf raise machine](https://www.hoistfitness.com/pages/hd-3403-leg-press-calf-raise) |

These are reference materials for drawing. No external photograph or video
was traced into these seven sequences. The diagrams are simplified examples.
They do not assess the viewer's technique or determine an appropriate load.

## How to reproduce the assets

Use a macOS checkout with the locked npm dependencies, Playwright's matching
Chromium, Python with fontTools and Brotli, ffmpeg, and Apple's sips. The
[builder](../../../scripts/build-ios-media.py) checks for missing or unexpected
files. Rebuilding writes generated files. Start with a clean working tree.

```sh
npm ci
npx playwright install chromium
PYTHONDONTWRITEBYTECODE=1 python3 scripts/exercise-svg/build.py
node scripts/render-exercise-steps.mjs
python3 scripts/build-ios-media.py
python3 scripts/build-ios-media.py --check
node scripts/build-ios-resources.mjs --check
```

1. The [rig builder](../../../scripts/exercise-svg/build.py) generates
   the animated SVG, a static starting view and a timetable for each cue.
   The [manifest](../../../src/catalog/animations.json) associates each with
   an existing exercise ID.
2. The [rendering stage](../../../scripts/exercise-stage.mjs) supplies only
   the selected local SVG. Scripts and external requests are blocked. The
   [step renderer](../../../scripts/render-exercise-steps.mjs) seeks to each
   specified time and verifies the active caption. One set of bounds covers
   every position of a movement, including the width of the strokes. A new
   crop for each pose would cause the floor to jump during comparison.
   When a labelled hold follows a movement, the hold shows the endpoint.
   In its absence, the sample is taken just before that moving phase ends.
   This keeps the bottom of a leg press visible and completes a pull-up's
   return to straight arms. The plank drawing has no timer. Its short loop
   is independent of the duration in the person's workout.
3. The [movie renderer](../../../scripts/render-ios-animations.mjs) samples
   the same drawing at 30 frames per second. The native bundle contains
   H.264 video without sound, HEIC start frames, HEIC study poses and text.
   The website uses SVG, PNG and text. HEIC byte output may vary by OS.
4. Review the motion in both directions. Check the head, hand, foot and
   equipment clearances, the order of steps, endpoint controls, error
   recovery and spoken step numbers. The [iPhone media tests](../../../ios/FORMAAppTests/ExerciseMediaTests.swift)
   check the bundle. The [iPhone guide test](../../../ios/FORMAUITests/ScreenshotTourTests.swift)
   uses five bench press positions and returns to playback.

For a read-only check on a prepared checkout, run just the last two commands.
Those checks verify the generated inputs and inventory. They cannot establish
how a person experiences movement, assistive technology or exercise instruction.
