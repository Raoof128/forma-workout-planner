# Technical design audit

*FORMA website · 30 December 2026 · local build*

**Implementation integrity passes the checks on the reviewed surfaces.**
The routine, available time, equipment and completed sets control what
appears on screen. Pinning the bench press in the sample keeps all three
of its sets. Checking an actual set updates the workout, the sheet and the
counts used in the exported artwork. The sample tour deliberately uses its
own fixed data. The live workout reads and writes the existing workspace.

## Scope and assessment

The five scores use Impeccable's 0–4 rubric. This is an internal
engineering assessment. It cannot certify accessibility or predict an
App Review decision.

| Dimension | Score | Evidence and limitations |
| --- | ---: | --- |
| Accessibility | 3 | Visible keyboard focus and labels. The drawer and compact bar return focus. The planner explains conflicts. The guide offers stills and captions. Automated tests cover keyboard and reduced motion. Complete VoiceOver and switch-control passes are open. |
| Performance | 3 | Lazy instruction and prescription chunks. The tour loads independently. Poster art uses local WebP with explicit sizes. The main workspace still parses the exercise index on first load. |
| Theming | 3 | Shared surface, line, ink, accent, radius and text variables. The navigation, motion preferences and charts include contrast accommodations. Some older status colors remain local. General browser dark mode is outside the tested web theme. |
| Responsive behavior | 3 | Compact navigation and keyboard travel at 320 CSS pixels. Desktop and touch browser projects. Dialog layouts use available width and scrolling. A physical Safari check of software keyboard and zoom remains useful. |
| Implementation integrity | 4 | No detector findings in the final scan without project ignores. Fixed artwork choices, source-derived prescriptions and a saved-workout export keep both routes specific to strength training. |
| **Total** | **16/20** | **Good** |

## Findings and follow-through

The first standalone scan of `src`, `index.html` and `tour` reported
eight warnings. Seven were heavy one-sided borders. One was an inactive
width transition. The subsequent unfiltered scan returned an empty list.
No project or inline detector ignores were added.

| Priority | Evidence | Impact and treatment |
| --- | --- | --- |
| P2, corrected | `src/browserValidation.js` and `tests/production.spec.js` | Firefox reported a blocked dynamic-code probe while validating a local workspace. The web entry selects Zod's interpreter before loading the schemas. Five projects saved preferences with zero script violations under the same script restriction as the Worker. |
| P2, improved | `scripts/vite-lean-catalog.mjs` and `unit/lean-catalog.test.js` | Repeated internal artwork references enlarged the app entry. Browser-only indexing removed 301,534 bytes before transfer compression. The tests match every rendered caption, crop, title, type and image URL against the 1,411 source entries. Real device performance remains open. |
| P2, corrected | `src/components/Routines.jsx` and `src/studio-routines.css` | The first exercise could finish loading during the next press, moving the target by 46.8 px. The editor now grows down, with its top and scrollbar space reserved. A delayed-load regression observes selection and position. |
| P2, corrected | `RoutinePrescriptions.jsx`, `UI.jsx` and shared styles | A late touch rule allowed browser panning during reorder. A growing or shrinking dialog could also move the drop point. Track the initial height, preserve the grip's touch behavior and only auto-scroll towards the active edge. |
| P2, corrected | `RoutinePrescriptions.jsx` and `tests/routine-drag.spec.js` | Quick drops shifted the scroll position by 120 px on desktop and 198 px at phone width in WebKit. Reserving space before the reorder and releasing it after the layout commit protects an immediate press and release. The test verifies the scroll position after each of three drops and checks all saved fields. |
| P2, corrected | `src/components/UI.jsx`, `Routines.jsx` and `src/studio.js` | Full-width artwork on tiny cards competed with the banner. The new images use 432 and 864 px candidates. Tests check selection and safe fallback for untrusted input. The editor hook initially failed to see the spread image props. Explicit source and source-set attributes make the fallback auditable. |
| P3, corrected | `src/styles.css`, `src/public-pages.css`, `src/studio-account.css`, `src/studio-progress.css` and `src/workout-history.css` | Heavy side bars signaled urgency in ordinary guidance and personal notes. Quiet guidance now uses a single light fill. Errors retain readable text and a complete thin outline. The seven matches included base and override styles for the same note. |
| P3, resolved | `src/account.css` and `src/studio-account.css` | The account goal width transition was already overridden by the theme. Removing both declarations avoids accidentally introducing layout work if import order changes. |

## Remaining checks

There are no unresolved P0 or P1 findings from this inspection. Two P2
validation gaps and a P3 maintenance item remain. They have no claimed
WCAG failure until measured on the target hardware.

1. **P2 · Accessibility and input.** Use VoiceOver on the compact bar and
   editing sheets, dictate a final set and verify the virtual keyboard
   leaves the field and save action visible. Check the date and count
   announcements after a quick switch. The related WCAG 2.2 criteria are
   2.4.11 Focus Not Obscured and 4.1.3 Status Messages. Use
   `/impeccable adapt` for any confirmed sizing or focus issues.
2. **P2 · Cold startup.** Test the first visit on a real lower-end phone
   under a representative network. The lab run found main-thread tasks
   above 50 ms in the app. A large exercise index can delay the first
   interaction. Check actual latency before splitting the index further,
   then use `/impeccable optimize` if the measurement warrants it.
3. **P3 · Shared colors.** When adding a theme, move the remaining status
   colors in `src/styles.css` and `src/studio-account.css` into semantic
   variables. Check all status backgrounds at the same time with
   `/impeccable extract`.
4. Use `/impeccable polish` for the last review after any of these changes.

The checks can run separately, together or in a different order. Rerun
`/impeccable audit` after changes to compare findings. Audit coverage
and the quality of the actual interaction matter more than the sum.
