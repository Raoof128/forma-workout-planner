# Designing FORMA for a short workout

*Web design notes · 30 December 2026*

A person at the gym has twenty minutes. What can they keep, where should
they start and what did they finish? The same six groups of set marks
answer each question. The first chapter of the tour starts with the
trade-off. The regular app still opens directly on the user's training.

## What changed after the design studies

| Study | Decision in the running site |
| --- | --- |
| Today at 1536 × 1024 | Keep one dominant Start or Resume action. Artwork, routine name, targets and the count change together. The calendar keeps a date and an accessible day label. |
| Phone at 390 × 844 | Keep a five-item bottom bar with permanent labels and a selected background. The bar yields to the drawer, text entry and active workout. Leave room for the last row and the safe area. |
| Session Cut | Use the stored prescription. The pin can reduce another movement's allocation. A conflict gets a reason and a disabled Start action. The sample assumes the initial rest setting. |
| Set Map | The sketch suggested four boxes per exercise. Render only actual sets. The 20-minute sample has groups of 2, 2, 2, 2, 1 and 1. With the bench press pinned in the workout app, these become 3, 2, 2, 1, 1 and 1. |
| Session Print | The sketch showed a closed shape of constant thickness. The render uses rounded plates in perspective, separated by exercise, with a light face for completed work. A numeric summary is always available. |
| Exercise guide | Keep a separate play control, stills and captions so users can study a transition at their own pace. A single source drawing supplies all poses. |

## A working reading list

These are the public examples, documentation, publisher descriptions,
excerpts and contents consulted for this release. The links describe the
scope of the reading. A reference here does not imply review of an entire
paid book or exhaustive coverage of December publications.

- [MDN CSS layout cookbook](https://developer.mozilla.org/en-US/docs/Web/CSS/How_to/Layout_cookbook)
  and [container queries](https://developer.mozilla.org/en-US/docs/Web/CSS/Guides/Containment/Container_queries)
  informed the responsive grids. Check the space left inside a dialog as
  well as the size of the viewport.
- Joe Attardi's [Web API Cookbook, chapter 8](https://www.oreilly.com/library/view/web-api-cookbook/9781098150686/ch08.html)
  covers browser animation controls. Session Print cancels pending drawing
  work when the requested angle changes. The export waits for the new frame.
- Val Head's [Designing Interface Animation](https://rosenfeldmedia.com/books/designing-interface-animation-frequently-asked-questions/),
  Estelle Weyl's [Transitions and Animations in CSS](https://www.oreilly.com/library/view/transitions-and-animations/9781491929872/)
  and Julian Shapiro's [Web Animation using JavaScript](https://www.oreilly.com/library/view/web-animation-using/9780134096681/)
  informed the single response to selection, completion and dropping a row.
  Test immediate reversal, repeated input and reduced motion.
- Tidwell, Brewer and Valencia's [Designing Interfaces](https://www.oreilly.com/library/view/designing-interfaces-3rd/9781492051954/)
  and Adam Silver's [Form Design Patterns](https://www.smashingmagazine.com/2018/10/form-design-patterns-excerpt-a-registration-form/)
  informed the pairing of choices and results in Session Cut. On a narrow
  display, follow the reading order and keep error recovery close to the input.
- [COLLINS on ESPN](https://wearecollins.com/case-studies/espn/) and
  [Pentagram on Breaking4](https://www.pentagram.com/work/nike-breaking4)
  give examples of an editorial sports identity and a repeated mark tied
  to a count. FORMA uses original studio images, custom navigation drawings
  and a countable set for each mark.
- The [ONS chart text guide](https://service-manual.ons.gov.uk/data-visualisation/guidance/chart-text)
  and [Datawrapper on missing observations](https://www.datawrapper.de/docs/missing-data-in-line-charts)
  inform the use of visible dates and units. Zero load, missing input and
  exercise duration have distinct meanings. The user's actual log remains
  available alongside the print.

## December browser checks

- WebKit's [14 December release notes](https://webkit.org/blog/18661/webkit-features-for-safari-27-3/)
  and [MDN on the viewport](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/meta/name/viewport#the_effect_of_interactive_ui_widgets)
  inform keyboard testing. The browser may resize the viewport differently
  across versions. Verify entry into the last field on a physical phone.
- WebKit's [17 December animation article](https://webkit.org/blog/18684/threaded-animations-in-safari-27-3/)
  and [web.dev's animation guide](https://web.dev/articles/animations-guide)
  explain why transforms and opacity are useful for brief feedback.
  Printing still requires drawing the canvas. During a turn, draw a lighter
  preview over 240 ms, then render the requested angle at full quality.
  Changing the finish can fade over 180 ms. Respect reduced motion and
  do not make saving depend on the end of a decorative fade.
- [Motion accessibility](https://motion.dev/docs/react-accessibility)
  and [layout transitions](https://motion.dev/docs/react-layout-animations)
  informed the routine editor. Keep the dragged row's space stable, retain
  arrow controls and support Escape. Each bottom-bar glyph moves once
  on selection. A static label and selected state carry the same information.
- [WCAG 2.2](https://www.w3.org/TR/WCAG22/), the
  [WAI dialog pattern](https://www.w3.org/WAI/ARIA/apg/patterns/dialog-modal/)
  and [Safari keyboard navigation](https://support.apple.com/guide/safari/keyboard-and-other-shortcuts-cpsh003/mac)
  inform the keyboard, focus, tap area and drag alternatives. Safari
  preferences affect which controls receive Tab. Test on the actual devices.
- [Vite's production build](https://vite.dev/guide/build.html) and
  [Cloudflare's HTML handling](https://developers.cloudflare.com/workers/static-assets/routing/advanced/html-handling/)
  inform the independent tour entry. Check a cold visit to both /tour and
  /tour/ through the local Worker. Check security headers and Apple's
  association endpoint alongside the two HTML responses.
- [Interaction to Next Paint](https://web.dev/articles/inp) is a field
  metric. A fast local walkthrough is useful evidence of functionality.
  Check responsiveness again on the target devices with realistic sessions.
  Exclude workout contents and personal identifiers from measurements.

## How a shared link looks

The [Open Graph protocol](https://ogp.me/) describes an initial title,
description, permanent URL, image, dimensions and alternative text. The
home page and tour each declare their own 1200 × 630 image in the static
HTML. Both use the public FORMA host. No search parameters, account names
or private workout identifiers enter the card. The browser does not need
to run the app to read the tags.

The home image shows the sample plan’s ten kept sets and eight omissions.
The second image draws the sample Session Print from six completed sets
and four open ones. Both use the existing FORMA type, mark and set order.
The title and the visible artwork can tell the story at thumbnail size.
The square 180 px icon uses the app mark, with the [Home Screen icon link
described by Apple](https://developer.apple.com/library/archive/documentation/AppleApplications/Reference/SafariWebContent/ConfiguringWebApplications/ConfiguringWebApplications.html).

A local check can validate tags and decoded files. The final preview in
Messages and other apps depends on deployment, crawler access, cache
state and presentation choices.
