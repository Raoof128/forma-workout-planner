# FORMA studio covers, Session Print and practice illustrations

Created 30 December 2026 in Sydney for the native iPhone app. The three stills are AI-assisted editorial images made for this project using OpenAI Image Gen with opaque backgrounds. They are decorative equipment studies. The exercise catalogue, technique illustrations and credited demonstrations remain separate.

## Cover selection

The [cover picker](../FORMA/DesignSystem/StudioCover.swift) uses the existing routine image field, which accepts 0, 1 or 2. The web version uses its own pictures for the same positions. No new schema, tracking, camera or photo access is needed.

The source PNGs are 1536 × 1024 pixels. On this Mac, sips encoded each source as a quality 91 JPEG at its original size. The images are packaged as 3× resources. The iPhone uses a wide crop for Today and a shorter crop for Plan. Text sits on an opaque background. The images never supply instructions or determine exercises.

| Stored index | Asset | Original PNG SHA-256 | Bundled JPEG SHA-256 |
| --- | --- | --- | --- |
| 0 | [StudioUpper](../FORMA/Resources/Assets.xcassets/StudioUpper.imageset/StudioUpper.jpg) | 7b32c0fc198b7131b2b256ed005a9389c28d8c2cc13cd92334df498430824251 | 380191d33c4eeca30cc94dbc31ede7f03e52ea2c722d8d491f895bdb593f7ac6 |
| 1 | [StudioLower](../FORMA/Resources/Assets.xcassets/StudioLower.imageset/StudioLower.jpg) | f4a17b5697ac408b260ce0b4c4d0c29db2f2dac12841593aa5774a16c587b605 | 2d422aac93ba4c315334f60fc7d91ee5b2b99764a9e108988200c2f8c8c3dcda |
| 2 | [StudioFull](../FORMA/Resources/Assets.xcassets/StudioFull.imageset/StudioFull.jpg) | a6c771e59dfbf5447bdb49912b4ac9182b5c977f00d5518d7a8a4fb20f4435a7 | 8e9556d4b1b81346fbb3100d28af894d80ed88e9e4df51c72b4c751c58a71e09 |

## Generation prompts

### StudioUpper

Landscape 3:2 premium still life for the FORMA strength app. A single striking fully assembled adjustable dumbbell, coaxial stacked satin black metal discs with slim acid pear-lime enamel perimeter rings, bright knurled silver steel grip. Extreme tactile design photography, three-quarter perspective, diagonal running lower left to upper right, dramatically sculpted by razor warm softbox highlights. Overscale hero fills center, end face left with concentric grooves, sports editorial art direction. Rich, almost-black racing green studio and dark floor with subtle reflection, angular shaft of warm light cutting across from upper left and a faint chartreuse rim light, micro textured details and deep blacks, photorealistic high-end campaign image. All important details in the middle 65% height for wide crop, clean silhouette for thumbnail. No text, numbers, logos, signage, people, graphics, labels, letters, watermarks or extra weights.

### StudioLower

Landscape 3:2 luxury design still life for the FORMA strength app. A beautifully lit heavy squat barbell end on a studio floor, three large satin black weight plates mounted together with very fine acid pear-lime rubber edge rings, a knurled chrome shaft at a low diagonal receding right to left, machined steel center hub facing the camera. Enormous, tactile and precise, high-end sports campaign photography, three-quarter perspective, sculpted by razor warm softbox highlights. Rich, almost-black racing green studio and dark floor with subtle reflection, angular shaft of warm light coming across from upper left and a faint chartreuse rim light, micro textured details and deep blacks, photoreal. Important visual interest in middle 65% height for wide crop, clean distinctive circle silhouette for thumbnail. No text, numbers, lettering, logos, people, graphics, watermarks, signage, other props or extra objects.

### StudioFull

Landscape 3:2 luxury design still life for the FORMA strength app. One large sculptural rounded kettlebell, satin black powder-coated forged iron body, broad rounded handle with a single acid pear-lime enamel band on one side and a fine lime ring near the base. The kettlebell sits on a dark studio floor, dramatically lit, unmistakable silhouette, no extra objects. Closeup dramatic three-quarter perspective, slightly low angle, tactile sports editorial design photography, sculpted by razor warm softbox highlights. Rich, almost-black racing green studio and dark floor with subtle reflection, angular shaft of warm light coming across from upper left and a faint chartreuse rim light, micro textured details and deep blacks, photorealistic luxury campaign image. Bell centered in middle 75% height with room on either side. Absolutely no text, numbers, lettering, logos, signage, people, graphics or watermarks.

## Session Print

The [renderer](../FORMA/DesignSystem/SessionPrintArt.swift) projects weight plates along a three-dimensional curve using Core Graphics. The input consists of the saved set counts and completion counts in exercise order. Adjacent rows form up to 16 bands. More completed sets give a band more space and more color. The image is an interpretation of the counts. Session Replay supplies the exact values and comparisons.

The [preview](../FORMA/Features/SessionPrintView.swift) offers Lime, Ice and Ember. The 1080 × 1350 output includes the FORMA mark, total and completed sets, and exercise count. Names, dates, notes, exercise identities, weights, repetitions and Watch readings are outside the renderer's input. Different sessions can produce the same print. Sharing requires a separate tap in the system share sheet. No account or network request is needed to make an image.

## Practice illustrations

Five additional AI-assisted 1536 × 1024 sheets contain twenty selected
drawings. They use the same exercise IDs, guide wording, credits and
logging fields as before. Only the individually selected frames appear
in the guide. Two unused positions from the third sheet were superseded
by clearer hand positions on the fifth.

| Sheet | Selected views |
| --- | --- |
| 01 | Two shoulder raise variations, kettlebell curl, standing breathing, reverse plate curl, lat foam roll |
| 02 | Incline shoulder raise, inverted lat pull down, front deltoid partner stretch, seated glute partner stretch |
| 03 | Board press and neutral-grip chest pulldown |
| 04 | Hip airplane, band dorsiflexion, incline static hold, bear crawl sled drag |
| 05 | One-arm long bar row, one half locust, upper back foam roll, lying triceps extension |

The repository keeps the source PNGs in `assets/exercise-artwork/` and
the prompts, accepted rectangles and visual notes in
`docs/research/original-art/practice-studio-01.json` through
`practice-studio-05.json`. The public PNGs are identical to those sources.
On the web, small views use half-size WebP derivatives. The app reads
full-size HEIC sheets using the same frame coordinates. The registry
records hashes, assignments and guide text checksums.

A scan of dark pixels close to the borders identified frames to inspect.
It also caught intentional edges such as a pool, rack uprights and straps.
The review adjusted 365 frame records on 91 sheets. Three of those
records were later replaced by new drawings. The remaining 362 frames
serve 500 guides, with 20 additional guides using the new artwork.
The scan went from 557 flags to 198 across 1,263 distinct frames.
No selected new drawing triggered the edge scan. This is a framing
check. A qualified movement reviewer should still check the depicted
technique before publication.

Run `node --test unit/illustration-frames.test.js`,
`node scripts/check-exercise-media.mjs` and
`python3 scripts/build-ios-media.py --check` from the full repository
on macOS. The standalone iOS source archive includes the generated
media but omits the authoring pipeline.
