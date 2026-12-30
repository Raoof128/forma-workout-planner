# Website verification

*Local release candidate · 30 December 2026*

The checks use synthetic training, test accounts and a disposable local
database. The app and tour were also served by a local Cloudflare runtime.
No production credentials, personal workout data or outgoing email are
needed. These observations do not establish live site availability or
App Store acceptance.

## Shared planner

Run `node scripts/session-cut-parity/check.mjs` at the repository root
with the npm dependencies installed, Swift 6 and SQLite headers available.
The check builds FORMACore in a fresh temporary directory and compares
the real Swift and JavaScript planners. It uses no device or account.

| Input | Cases |
| --- | ---: |
| One exercise from every compatible catalogue ID | 1,711 |
| A required item excluded from a single movement, including legacy IDs | 1,650 |
| Three starter routines, seven time budgets, three rests and four combinations of pins and equipment | 252 |
| Deterministic mixed plans with timed targets, rep ranges, supersets, repeated movements, exclusions and up to 100 rows | 512 |
| **Total** | **4,125** |

Both implementations returned the same 2,286 workouts and the same 1,839
blocked plans with 73 distinct explanations. All returned prescriptions,
ordered counts, initial durations and estimates matched. Zero, false and
empty values were preserved. The check treats an omitted optional field in
Swift and a null optional in JavaScript as equivalent. It checks valid,
unarchived input. Permission checks, editing and account conflicts have
separate tests.

The starter bench press, one-arm row and seated shoulder press use a bench.
With the bench unavailable and 45 minutes allowed, the planner keeps the
pulldown, biceps curl and triceps pushdown. The resulting workout has nine
sets. The original still has 18. When the row is pinned, the same
exclusion blocks starting and explains why. The Swift and JavaScript
unit suites check both outcomes. The production browser test opens the
plan and starts the nine-set copy.

## Problems found during integration

- The original brand query could match more than one control. Scope the
  assertion to the exact accessible name.
- A WebKit reorder could temporarily remove a focused row from the layout,
  reduce the scroll limit and pull a dialog out from under the pointer.
  The editor reserves the original list height during the gesture.
- The compact bar needed a reliable Tab order, labels at 320 px and
  consistent bottom spacing behind the drawer. A selected native menu can
  retain focus after dismissal. It no longer hides navigation by itself.
- A late icon-button rule overrode the grip's touch policy. The browser
  cancelled the drag and panned the editor. The new test checks that the
  row remains lifted before release and verifies its saved fields. Three
  repeats of the five mobile gesture cases passed after the fix.
- A second problem appeared after returning from the exercise library.
  When the grip started close to an edge, auto-scroll moved the list
  against an inward drag. The isolated test measured 20 px and 30 px of
  movement at opposite edges in five frames. The editor now uses the last
  vertical direction. Starting inward holds the list still. Reversing
  towards the edge scrolls it. Both directions and the library return
  passed twice in the focused run.
- In a fast touch drag the pointer could stop moving while the selected
  row kept shifting. Retain the last valid grip position through release.
  The regression exercises a hold at the edge of the editor, moving away
  from that edge, cancellation and returning from the library.
- A barbell workflow test still assumed every exercise required only
  the bar. It reported a failure when the bench press began requiring
  a bench as well. The test now verifies all 24 names and full gear labels
  in order, including the combined label on the first item.
- A first offline build combined the latest catalogue and a stale local
  distribution directory. Comparing the artwork exposed five missing
  source sheets and five missing previews. The offline builder now
  checks all 380 referenced artwork files by hash before copying them.
- The local Workers runtime tried to interpret ordinary exports from the
  gateway module as Worker entry points. A default-only runtime module
  fixed startup. The gateway remains independently testable.
- Waiting for the first prescription fields shifted the next exercise
  underneath a press. Holding the chunk request until pointer-down
  reproduced a 46.8 CSS pixel jump in the 1536 × 1024 Chromium window.
  Pinning the editor's top edge to its available space lets the bottom
  expand. The delayed-load test now allows at most one pixel of movement
  and verifies the selection and options. It and the original superset
  test passed in all five production browser projects. The delayed-load
  case fixes the viewport at desktop dimensions to expose the recentering.
- On this Mac, Node 24's file-clone hint silently made full copies.
  The build now uses APFS copies of the 210 large original PNGs when
  creating a fresh output directory on macOS. Each output matched its
  source, shared the same clone ID and had a different inode. Together
  they contain 343,260,826 bytes. Artwork changes in a scratch release
  left the source unchanged. Tests cover input links, destination links,
  batches larger than 64 files and stale demo assets. Other platforms
  keep the regular Node file copy.
- Reloading as soon as a restored profile name appeared could cancel
  requests for three lazy covers. The backup check waits for Today,
  scrolls to each actual image and decodes it before and after a reload.
  The network monitor still records every cancelled request.
- Rapid drops could start and finish in one React update, before the
  earlier height reservation took effect. WebKit scrolled by 120 px on
  desktop and 198 px at phone width. Reserving space synchronously and
  removing it after the final DOM update keeps all three rapid drops
  within one CSS pixel of the intended position. The two WebKit profiles
  passed the backup and rapid-drop cases three times each.
- Offline Firefox reported a blocked dynamic-code probe, twice in one
  workout. A production test reproduced the violation under the gateway's
  self-only script rule. The browser now configures Zod to interpret
  schemas before importing the app. A first implementation changed a
  shared source hash in the iPhone resource manifest. Moving the setting
  to the browser entry restored exact reproduction of all six native
  resources. All five browser projects passed the new script policy test.
- Tapping Pause or End set immediately after waking a tab could use the
  last rendered time. In a paused-clock test, a hold showed 58 seconds
  remaining after 18 seconds of a minute, and a manual log recorded two
  seconds. Two saves reported 32 seconds instead of 50 and 132 seconds.
  Now each action reads the time when it happens. If the hold expired
  during suspension, the log is written once and rest keeps its original
  deadline. All five cases failed before the correction. The rerun passed
  on Chromium, WebKit and Firefox, including saving with a completed hold.
- Displaying a new study pose could leave a blank frame while an image
  decoded. In Steps, the browser prepares the neighboring poses when
  available and keeps the current pose fully visible. With data saving
  enabled it fetches the requested pose only. A lost animation falls back
  to the first pose, with a Play retry. Both guide entry points preserve
  the pause. Tests cover the first visible frame with and without reduced
  motion, retry after a media error and the order of requests.

## Timer updates

The old timer woke the app every 250 milliseconds. Elapsed time, rest
and an active hold now share a timeout. It waits for the next displayed
second to change. Focus and visibility events schedule one refresh after
the current browser task. Closing the workout removes the listeners and
cancels the timeout. The clock recalculates from elapsed time on wake.

A local Chromium check counted React root commits in the same synthetic
workout, about 12 seconds per state. A repeated reading means that both
visible timer strings stayed unchanged from the previous commit.

| State | Earlier commits | Final commits | Earlier repeated readings | Final repeated readings |
| --- | ---: | ---: | ---: | ---: |
| Elapsed | 48 | 12 | 35 | 0 |
| Elapsed and rest | 48 | 24 | 23 | 0 |

The two clocks may tick at different moments. Fewer commits leave less
render work for the main thread. The experiment did not measure battery
use, motion frame rates or background execution on a real phone.

## Client and asset sizes

Two guest builds used the same dependencies and browser settings. The
second applied the illustration table optimization. The table below
measures the actual entry files with Node's zlib at gzip level 6 and
Brotli quality 5. It excludes other scripts, styles and assets.

| Entry | Before | After | Bytes saved |
| --- | ---: | ---: | ---: |
| Workout app JavaScript | 2,499,994 | 2,198,460 | 301,534 |
| Workout app, gzip | 410,963 | 380,727 | 30,236 |
| Workout app, Brotli | 320,290 | 298,304 | 21,986 |
| Tour entry | 7,550 | 7,550 | 0 |

The tour entry was identical by SHA-256. The smaller table is local to
the browser bundle. Source asset checksums stay available to the build.
The new tests compare all 1,411 entries with their original captions,
titles, image kinds, dimensions, positions and full and preview URLs.
Both an absent sheet and an invalid preview reference fail the build.
Vite still warns about the app entry and the separate instructions chunk.
These sizes cannot predict real first-input latency.

One cold local context per version loaded Today and three visible cards.
The table counts studio artwork only. Browser settings were held constant
for each pair. These measurements exclude headers and network latency.

| Browser and viewport | Original bytes | Current bytes | Reduction |
| --- | ---: | ---: | ---: |
| Chromium and Firefox, 390 px | 544,168 | 253,248 | 53.46% |
| WebKit, 390 px | 749,502 | 253,248 | 66.21% |
| All three, 1536 px | 749,502 | 354,050 | 52.76% |

## Browser checks

The browser suite covers the development interface and production
bundle. The guest projects use Chromium, Firefox and WebKit. The five
production profiles are desktop on all three engines and mobile layout
on Chromium and WebKit. The account projects use the same five profiles
in each mode. One scenario on two profiles counts twice.

| Browser group | Scenarios across its profiles |
| --- | ---: |
| Guest development | 660 |
| Guest production | 320 |
| Account development | 260 |
| Account production | 260 |
| **Full suite** | **1,500** |

All 1,500 passed. The totals exclude exploratory runs and repeat checks.

Each profile ran on its own or with one worker in a group. The complete
guest suites used one worker, no Playwright retries and a 120-second
per-test limit. The build and comparison used headless browsers on macOS.
Mobile layouts are emulations. Browser results do not stand in for
iPhone or Watch tests. A deliberate rendering failure verifies that
saved training can still be downloaded from the recovery screen. Its
development console reports React's expected error-boundary diagnostics.

The project passed lint, formatting, type and documentation checks, plus
238 JavaScript unit tests, 48 Worker tests, 122 server tests, 12 Node
operations tests and 19 Python operations tests. These 439 are independent
of the browser total. A separate planner comparison and repeated focused
runs are also excluded.

### Finish dialog and focus

An earlier Firefox development run logged one React warning near a
finish-dialog test. It reported an update to Workout while ForwardRef
was rendering. The original stack and exact event were unavailable.
The test passed then and in the updated full Firefox suite.

For a controlled comparison, a test-only child inside the actual finish
dialog fired a focus event or a visibility change while rendering. With
the earlier clock, both cases produced the warning. With the current
clock, neither did. Both versions preserved one completed set, a 52.5 kg
unfinished entry and a session note. Focus stayed on Save through a timer
update and returned to Finish after Escape. The comparison ran twice,
including once against the standalone source. It demonstrates the
synchronous update hazard without attributing the earlier warning to
a particular event.

Fourteen further Firefox checks followed keyboard focus in the dialog
across a timer tick, Tab and Escape. Seven also sent four bursts of
visibility and focus events. Six checked that an unfinished 52.5 kg entry
and a session note survived leaving the dialog and reloading. All 14
retained exactly one completed set and reported no React update warning.

## Public link previews

The public pages now supply different link images and an Apple Home Screen
icon. The two JPEGs measure 1200 × 630 and contain 103,332 and 152,652
bytes. The 180 × 180 PNG contains 1,964 bytes. The renderer draws the tour
sample using the local typefaces, original weight artwork and real print
code. It has a fixed list of resources. A second run matched all three
images byte for byte.

With Chromium installed through Playwright, run the following from the
project root. The renderer requires a new directory.

```sh
node scripts/render-link-previews.mjs ./link-art
```

All five production profiles read the initial HTML without launching
the app and checked both pages. Each client decoded the local images
and verified their type and dimensions. No sample query or workout
fragment appeared in the card fields. The canonical URLs refer to the
public site. No link was shared.

The local HTTPS gateway returned matching bytes for all three images
and supported GET and HEAD. The home page and the tour returned their
own static HTML. The tour without a trailing slash redirected locally
to the tour with a slash. CSP, HSTS, frame restrictions and ten new
source and preview illustrations were checked. The domain association
response matched the iPhone application identifier extracted from the
signed archive. A Chromium walkthrough at 390 CSS pixels completed a
six-of-ten workout, inspected the guides and exported four prints.

The full and standalone guest builds produced the same 714 files by
byte comparison. Compared with the build before preview metadata,
the only changes were two HTML heads and the three new assets. All
709 other files were identical, including all eight JavaScript and CSS
files. Third-party caches and the production deployment are unverified.

## Accessibility and motion

Three browser engines checked the tour at each of its three stages,
Today and Session Cut, at 390 × 844 and 1536 × 1024. Across 30 views,
automated WCAG A and AA rules through 2.2 reported no violations.
Rendered background sampling resolved text contrast cases the automated
checks left open. There were 47 visible samples per engine plus three
visually hidden count fragments per engine, excluded from sampling.

| Local engine | Views | Visible samples | Lowest sampled contrast |
| --- | ---: | ---: | ---: |
| Chromium 156.0.8078.4 | 10 | 47 | 7.19 to 1 |
| WebKit 27.2 | 10 | 47 | 7.30 to 1 |
| Firefox 157.0 | 10 | 47 | 7.00 to 1 |

Chromium measured zero initial layout shift on the four page loads.
It observed one main-thread task of 98 ms on mobile Today and one of
82 ms on desktop Today. It observed no long tasks on the tour. The
other two engines did not supply those measurements. Field performance and assistive technology require
separate checks on real devices.

A design scan with configuration and suppression rules disabled
reported no findings for the app and tour. The separate poster template
received a decorative stripe advisory. The reviewed concentric circles
continue the guides in the saved print. They carry no information and
are static. Check the [design audit](AUDIT.md) for remaining work.

## Offline demonstrations

The standalone demonstration uses a separate test storage key. An
existing guest record was preserved during the checks. Chromium at
390 and 1536 px, WebKit at 390 px and Firefox at 1536 px each passed
a 32-view sequence, checked 20 new illustrations and exported four
1080 × 1350 images. The generated credit register covers all 1,411
current and 300 legacy IDs. It was checked at 320, 390, 768, 1024 and
1440 px with each engine. Its two audited states per width yielded
30 checks. The separately reviewed label and caption contrast ratios
were 18.08 to 1 and 6.62 to 1.

These files use synthetic workouts. Local file storage differs among
browsers. Use the normal site over HTTP for service, browser storage
and account testing.

## Repeat the project checks

Use Node 24, a recent Python 3, the locked npm dependencies and the
Playwright browser builds that match the lock file. Use a separate
checkout for parallel development. Run the checks from the project root.

```sh
npm ci
npx playwright install chromium firefox webkit
npm run lint
npm run format:check
npm run typecheck
npm run docs:check
npm run test:unit
npm run test:worker
npm run test:operations
npm run test:browser -- --workers=1
npm run test:browser:production -- --workers=1
```

The server and account tests need a **disposable local test database**.
Follow `docs/testing.md` in the full repository to configure PostgreSQL
and `TEST_DATABASE_URL`. Test teardown can erase data. Never point the
suite at a personal or shared database. With the disposable database ready,
run

```sh
npm run test:server
npm run test:accounts
npm run test:accounts:production
```

The test runs used a local Unix socket, an in-memory test mail sink
and no production accounts. Review real-device performance, keyboard and
screen reader behavior, Watch and account consent, privacy and content
rights separately. Verify the deployed URLs from a clean signed-out browser
before asking for a new review.
