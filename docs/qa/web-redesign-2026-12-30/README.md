# The FORMA website and interactive tour

*Local candidate · 30 December 2026*

![The tour starts by asking how much time is available](screens/tour.png)

## Try it locally

From the repository root with Node 24 and npm installed, run

```sh
npm ci
VITE_ACCOUNT_MODE=guest npm run dev -- --host 127.0.0.1
```

Open the URL Vite prints. The app still opens at `/`. Add `/tour/` to
try a sample without touching the workspace. The tour is also linked
from **Explore FORMA** in the navigation.

1. In the tour, switch from 20 to 10 or 30 minutes. Notice which sets
   remain. Select **Try Set Map** and change a completed set.
2. Open the print. Turn it, change the finish and save the sample. The
   sample starts over when you reload. Open the regular app.
3. In a new guest workspace, pick **Upper body strength**. Choose
   **Session Cut**, select 20 minutes, then pin **Barbell bench press**.
   Temporarily mark the barbell unavailable to see why the workout cannot
   start. Restore the barbell and start the ten-set workout.
4. Use **Set Map** to find a set. Check it off. Return to Today and
   resume. Finish and save, then open the workout in History. Turn the
   Session Print, select Lime, Ice or Ember and download the PNG. The
   saved routine still has all eighteen sets.

The time is an estimate based on the selected routine and rest setting.
The tour uses a fixed sample. The workout app recalculates the preview for
your data. A different prescription or rest time can change the result.

## At a glance

| Today | Time and equipment | Set Map sample | Logging |
| --- | --- | --- | --- |
| ![Today and the five destinations](screens/mobile.png) | ![The available time and equipment switches](screens/cut.png) | ![One box for every actual set](screens/map.png) | ![Training and a rest timer](screens/logged.png) |

[Desktop Today](screens/today.png) · [Study a movement](screens/study.png) ·
[See the print](screens/print.png) · [Design decisions and references](RESEARCH.md)

## What crosses each boundary

- The tour has its own HTML entry and React root. A sample download
  happens in the browser. Opening the tour from the app leaves the user's
  work in the original tab. Reloading the tour clears the sample.
- Session Cut is a temporary prescription. Revalidate the source when
  starting it. Archived routines, conflicts, insufficient time or changed
  inputs must never silently replace an active session.
- Guest and account mode use the existing storage and authenticated save
  paths. No new server route or database migration is required. Account
  approvals, privacy changes and release credentials stay separate.
- Printing uses exercise order and planned and completed set counts. The
  graphic reveals those counts. It omits identity, titles, movement names,
  loads, dates, notes and Watch measurements. A saved or shared file can
  outlive deletion of the corresponding record.
- Deployment assets are built by Vite. The demonstration filter copies
  13 videos and 13 posters and removes references to the nine excluded
  clips. Retain the original exercise credits and font licenses.
- Library guides and routine previews keep the original exercise entry
  separate from the instructions when each has its own attribution. Look
  up **Nordic Curl** to see the two sources. **Frog stand balance** shows
  how an older catalogue entry relates to new instructions and references.

## Implementation and release

Read the [architecture](../../architecture.md), [design audit](AUDIT.md),
[web verification](VERIFICATION.md),
[native review](../review-upgrade-2026-12-30/README.md) and
[remaining content review](../release-readiness-2026-12-04/CONTENT_LICENSING_AUDIT.md).
The local work leaves the public site, database and App Store listing unchanged.
