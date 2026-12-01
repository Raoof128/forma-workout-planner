# Content licensing audit

This document records the provenance, licence and attribution of everything bundled
in the iPhone and Apple Watch apps and served by the website: exercise guides,
demonstration clips, illustrations, animations, photos, icons, fonts and sounds. It
also records the fitness-accuracy pass on the guides and the decisions still owed by
the owner and counsel. It was written on 1 December 2026 against `a397d62` on branch
`release/app-store-hardening-2026-11-30` and checked again against the final native
tree `fb065e1`: since `a397d62` only `a8c328f` touched the catalogue (one credit
phrase for the Crucifix and two weight-loss phrases removed; no ID added or
removed). It is not legal advice,
and FORMA claims no exclusive rights over third-party or AI-assisted material.

Audit reports are cited by ID (OPUS-17 is the content audit, OPUS-16 the legal side,
IMPL-legal the fixes, REVIEW-legal the independent review); they are summarised in
the [agent execution ledger](AGENT_EXECUTION_LEDGER.md) and are not committed.

## Verdict

**Not established.** Attribution is complete and shown in-app, the Terms no longer
restrict third-party material, and the medical and outcome claims are gone from the
guides. The release gate "exercise-content rights are documented" is still open on
one decision: **508 selectable exercise guides (572 catalogue rows) are CC BY-SA 3.0
or 4.0 adaptations from wger**, and whether share-alike material can ship in an App
Store binary (Apple's FairPlay encryption and standard licence) is unresolved. The
owner decided on 30 November 2026 to keep them in 1.0 and refer the question to
counsel. Until counsel answers, the share-alike question is BLOCKED on counsel.

The final gate table ([FINAL_GO_NO_GO.md](FINAL_GO_NO_GO.md), gate 17) follows
OPUS-23 and records the gate "exercise-content rights are documented" as PASS,
because provenance, licences and attribution are recorded here in full and the
catalogue IDs are unchanged against `origin/main`. The counsel question stays an
owner action before submission.

## Exercise guide licences

Counted from `ios/FORMA/Resources/catalog.json` on `a397d62` (1,711 rows, 1,411
selectable), by the `source.license` of the guide text each row shows:

| Licence        | Selectable rows | All rows | Commercial use | Share-alike | Attribution shown in-app |
| -------------- | --------------- | -------- | -------------- | ----------- | ------------------------ |
| Unlicense      | 830             | 1,030    | Yes            | No          | Yes (not required)       |
| CC BY-SA 4.0   | 461             | 514      | Yes            | **Yes**     | Yes (required)           |
| CC BY-SA 3.0   | 47              | 58       | Yes            | **Yes**     | Yes (required)           |
| CC0            | 13              | 15       | Yes            | No          | Yes (not required)       |
| FORMA original | 60              | 94       | Owner's own    | No          | Not applicable           |

The `rawSource` field also bundles upstream description text, including CC BY-SA
text on 799 rows, some of which is not displayed (OPUS-17 F12). Bundled is still
distributed, so it falls under the same counsel decision.

Every third-party guide shows its title, author, source link, licence link and a
change notice on the web (`src/components/GuideInstructions.jsx`) and on the iPhone
(`GuideView` in `ios/FORMA/Features/PlanView.swift`). OPUS-17 checked all 572
CC BY-SA rows for the four fields. The 61 guides edited in this release keep their
credit, and their notice now ends "wording adapted by FORMA" (`8caf423`).

## Other assets

| Asset                                 | Shipped in                                       | Provenance                                                                                   | Licence                            | Attribution                                                                        | State             |
| ------------------------------------- | ------------------------------------------------ | -------------------------------------------------------------------------------------------- | ---------------------------------- | ---------------------------------------------------------------------------------- | ----------------- |
| Demo clips: 9 CDC, 4 US Army          | `public/exercise-demos`, `ios/FORMA/Media/demos` | Wikimedia Commons, hashes recorded                                                           | US government works, public domain | Credited, with a no-endorsement notice                                             | PASS              |
| Demo clips: 9 FitnessScape            | Same                                             | Wikimedia Commons upload of a YouTube video under YouTube's CC option                        | CC BY 3.0                          | Author, licence, notice, source; the iPhone now also shows the title (`fe74636`)   | PASS              |
| Exercise illustrations (1,337 assets) | `public/exercise-media/original`, iPhone sheets  | AI-assisted originals; prompts, generated paths and reviews in `docs/research/original-art/` | Owner's, non-exclusive             | Disclosed on the iPhone "Pictures, videos & font" screen                           | PASS              |
| Animated demonstrations               | Web SVG, iPhone MP4 and PNG                      | FORMA's procedural rig, `scripts/exercise-svg/`                                              | Owner's code output                | The credits screen now says they are drawn by FORMA's own code, not AI (`fe74636`) | PASS              |
| Hero and routine photos               | `public/images`, iPhone photos                   | AI-assisted, fictional adults; prompts, edits, hashes and reviews recorded                   | Owner's, non-exclusive             | Disclosed on the credits screen                                                    | PASS              |
| App icons (iPhone, Watch)             | Asset catalogue                                  | Deterministic rasterisation of the FORMA mark (`ios/design/build-icon.py`)                   | Owner's mark                       | Not applicable                                                                     | PASS              |
| Barlow Condensed Bold                 | iPhone and web                                   | Google Fonts project, unmodified                                                             | SIL OFL 1.1                        | Licence text bundled and shown in-app; web copy beside the font                    | PASS              |
| DM Sans                               | Web                                              | Google Fonts project                                                                         | SIL OFL 1.1                        | Licence text beside the font                                                       | PASS              |
| `hold-tone.caf`                       | iPhone bundle                                    | Not recorded. 0.18 s mono tone, about 1.57 kHz; consistent with synthesis but unproven       | Unknown                            | None                                                                               | NOT RUN           |
| CC BY-SA guide text                   | iPhone catalogue, web                            | wger fixtures and API, per-entry author                                                      | CC BY-SA 3.0 and 4.0               | Complete                                                                           | BLOCKED (counsel) |

The PASS rows rest on OPUS-17's checks on the base, re-run where this release
changed them: `node scripts/check-exercise-media.mjs --require-complete` (1,411 of
1,411 matched), 22 of 22 clip SHA-256 values matching `demos.json`, the iPhone and
web clips byte-identical, and the two OFL texts identical. `unit/catalog.test.js`
(in `test:unit` 189/189 on `19fcfba`) checks that edited guides keep their credit.

## Terms of Use

Terms 1.0 said the exercise library was "owned by us or our licensors" and limited
it to personal, non-commercial use. That added a restriction CC BY-SA forbids
(section 2(a)(5)(B) of 4.0) and misdescribed public-domain and CC0 text (OPUS-17 F2,
OPUS-16 P16-08). Terms 1.1 (`0eeac31`, widened in `be72499` after REVIEW-legal R-05)
limit the ownership clause to FORMA's own name, design, software and content, and
add that third-party guides, clips and fonts stay under their own licences: CC BY-SA,
CC BY and CC0, the Unlicense, the SIL Open Font License and US government works.
Nothing in the Terms limits the rights those licences give. `unit/legal-release.test.js`
pins the carve-out. Counsel is asked to confirm the wording.

## Fitness accuracy

FORMA is a general training log, not a medical service. The guides were checked
against App Review Guideline 1.4.1.

| Finding | Severity | What was wrong                                                                                                                                                         | Status                                                                                                                                                                                                                            |
| ------- | -------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| F3      | Medium   | Health and outcome claims in upstream guides: disease prevention, rehabilitation and physical therapy, weight loss, fat burning, calorie figures for "a 150 lb person" | Fixed `8caf423`: 61 selectable guides edited. `unit/catalog.test.js` now rejects that claim vocabulary in any selectable guide                                                                                                    |
| F4      | Medium   | Guides with no steps or the wrong equipment; an in-water drill with no water-safety note                                                                               | Fixed `8caf423`, `d80d3e8`: steps written for six guides; water-safety notes on the eight swimming drills, scoped in `d80d3e8` ("never swim alone", breath-hold wording only where it applies); Reverse Fly Standing tagged Cable |
| F5      | Low      | "Back arched" in loaded hinges, "hold as long as possible"                                                                                                             | Fixed `8caf423`: 25 guides now say a neutral, braced back; holds are a set time in good form. The Crucifix contradiction found in review was fixed in `d80d3e8`                                                                   |
| F10     | Low      | 36 guides showed raw Markdown on the iPhone                                                                                                                            | Fixed `fe74636` (`GuideText`), then `79f3deb` for one-line guides (REVIEW-native-engine R-02). `GuideTextTests` passes in `swift test`                                                                                            |
| F13     | Info     | Plain YouTube URLs inside guide text                                                                                                                                   | Open: 15 occurrences remain in `ios/FORMA/Resources/catalog.json` (grep on `a397d62`); they are not tappable                                                                                                                      |

A safety line sits beside every guide on both platforms ("not medical advice"; "stop
if you feel pain"), and the Terms carry a health and safety section. Device check of
the edited guides rendering on the iPhone: NOT RUN.

## All OPUS-17 findings

| ID  | Severity | Finding                                                                | Status                                                                               |
| --- | -------- | ---------------------------------------------------------------------- | ------------------------------------------------------------------------------------ |
| F1  | High     | CC BY-SA guides in an App Store binary; compatibility unresolved       | BLOCKED: owner kept them for 1.0; counsel decision outstanding                       |
| F2  | High     | Terms restricted third-party material                                  | Fixed `0eeac31`, `be72499`; counsel to confirm                                       |
| F3  | Medium   | Health and outcome claims                                              | Fixed `8caf423`                                                                      |
| F4  | Medium   | Empty or contradictory guides                                          | Fixed `8caf423`, `d80d3e8`                                                           |
| F5  | Low      | Risky cues                                                             | Fixed `8caf423`, `d80d3e8`                                                           |
| F6  | Low      | iPhone clip credit lacked the title (CC BY 3.0 section 4(b))           | Fixed `fe74636`                                                                      |
| F7  | Low      | FitnessScape licence rests on the Commons uploader's claim             | Open: record the archive.org snapshot and licence date per clip in the clip registry |
| F8  | Low      | `hold-tone.caf` has no provenance record                               | Open: record or regenerate it from a checked-in recipe                               |
| F9  | Low      | No generator field in AI artwork records; credits overstated AI's role | Credits fixed `fe74636`; generator field open                                        |
| F10 | Low      | Raw Markdown in guides                                                 | Fixed `fe74636`, `79f3deb`                                                           |
| F11 | Info     | Credits list "U.S. Marine Corps" with 0 clips                          | Open (cosmetic)                                                                      |
| F12 | Info     | Undisplayed upstream descriptions are bundled                          | Covered by the F1 decision                                                           |
| F13 | Info     | Plain URLs in guide text                                               | Open                                                                                 |

## Pipeline risk

`npm run catalog:sync` rebuilds `src/catalog/instructions.json` and
`src/catalog/exercises.json` from upstream and would undo this release's editorial
pass and the "wording adapted" notices (IMPL-legal request 2). Until the edits move
into an overrides file applied after import, do not run `catalog:sync` without
re-applying them.

## Counsel and owner items

1. **CC BY-SA in the App Store build (F1).** Options recorded by OPUS-17: replace the
   508 guides with FORMA-authored text (the pipeline already does this for some
   entries, and Unlicense or CC0 text needs no clearance), obtain counsel's sign-off,
   or seek relicensing from the authors.
2. **Terms 1.1 carve-out wording (F2).**
3. **Provenance records** for the hold tone and the FitnessScape clips (F7, F8).

## Reproduce

```sh
node scripts/check-exercise-media.mjs --require-complete
node scripts/build-ios-resources.mjs --check
python3 scripts/build-ios-media.py --check
node --test unit/catalog.test.js unit/legal-release.test.js unit/ios-resources.test.js
python3 -I -c "import json,collections;c=json.load(open('ios/FORMA/Resources/catalog.json'));print(collections.Counter((r['source'] or {}).get('license','FORMA') for r in c if r['selectable']))"
```
