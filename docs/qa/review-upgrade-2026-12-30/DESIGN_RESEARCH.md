# FORMA design decisions · December 2026

## What came out of the review

A person with a saved workout and twenty minutes needs a concrete answer to “What can I train today?” The first screen now gives a set count and an estimate for the selected routine. Session Cut lets the person protect one movement, take a piece of equipment out of consideration and see the exact consequences. The saved routine remains available tomorrow.

The same visual vocabulary continues into a workout. A group of marks represents one exercise. In planning, filled marks show retained sets. During training and in history, filled marks count completed sets. The number next to the graphic gives the exact result. A new Session Print uses completed and total set counts to draw the silver and colored bands of a sculpture. The person can keep the image private or share the previewed print. The log retains the details.

## December search

This review searched the native app’s release branch, including December commits, dated filenames and references to December 2026. There were 70 existing Markdown records in that union when searched. All 29 entries in the 4 December release directory were included. The text search located 22 documents with visual or layout topics, 19 on motion or feedback, 30 on accessibility, 50 on release topics and 57 on privacy, consent or licensing. Categories overlap. These are search counts. The highest-value records received a closer read.

| Project record | Consequence for this build |
| --- | --- |
| [Native accessibility audit](../release-readiness-2026-12-04/ACCESSIBILITY_AUDIT.md) and [physical-device results](../release-readiness-2026-12-04/DEVICE_TEST_RESULTS.md) | Preserve explicit counts and independent labels. Keep the primary action above navigation, move fixed controls into the scroll at accessibility sizes and test the actual phone. |
| [App Store material](../release-readiness-2026-12-04/APP_STORE_METADATA.md) and [release gates](../release-readiness-2026-12-04/RELEASE_GATES.md) | Replace the old feature inventory with a scenario the reviewer can reproduce from a fresh guest workspace. Keep earlier results separate from current results. |
| [Media provenance](../release-readiness-2026-12-04/CONTENT_LICENSING_AUDIT.md) | Use original studio assets and procedural art. Exclude nine questionably sourced demonstration clips from the native package while keeping their guides and illustrations. |
| [Watch consent findings](../release-readiness-2026-12-04/HEALTHKIT_COMPLIANCE.md) | Offer a separate choice for linking the recording and an explicit approval for moving guest summaries into an account. Existing-member history and prior permissions remain independent review items. |

## Current Apple material

- The [December 2026 developer newsletter](https://developer.apple.com/hello/december26) highlights the [2026 App Store Awards](https://www.apple.com/newsroom/2026/12/apple-reveals-the-winners-of-the-2026-app-store-awards/). The 3 December announcement describes useful decisions made possible with health information on a Watch. In FORMA the wrist displays the current operation and next action. The longer planning and comparison tasks belong on iPhone.
- The [14 December iOS release](https://developer.apple.com/news/releases/release-20261214g/) and [watchOS release](https://developer.apple.com/news/releases/release-20261214b/) distinguish the December platform baseline from the 4 December archive. [iOS 27.3 release notes](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-27_3-release-notes) discuss soft scroll edges over a safe area bar for apps built with the iOS 26 SDK. This candidate uses the iOS 27.3 SDK. Check row clearance under the bar in light and dark appearance on both older and current systems.
- The visible [Apple design change log](https://developer.apple.com/design/whats-new/) was headed 6 November 2026. The reference material below includes earlier sessions and living guidance. No December rewrite of the motion guidelines was verified.
- [Communicate your brand identity on iOS](https://developer.apple.com/videos/play/wwdc2026/251/) and [Principles of great design](https://developer.apple.com/videos/play/wwdc2026/250/) informed the choice to concentrate identity in the studio photography, display face, set marks and weight-plate geometry. Navigation, permissions, sheets and system sharing use native interactions.
- [Motion](https://developer.apple.com/design/human-interface-guidelines/motion), [Materials](https://developer.apple.com/design/human-interface-guidelines/materials) and [advanced SwiftUI animation](https://developer.apple.com/videos/play/wwdc2023/10157/) informed the measured press feedback, saved-set check stroke, animated seal and stable edit fields. Reduced motion keeps final states and avoids spatial gestures by default. The in-app Off setting also disables FORMA’s decorative fades. Apple controls its own system transitions.
- [Testing accessibility](https://developer.apple.com/documentation/accessibility/testing-system-accessibility-features-in-your-app) and [Reduced Motion evaluation criteria](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/reduced-motion-evaluation-criteria) inform the manual matrix. Passing UI tests alone does not establish eligibility for store accessibility labels.

## Navigation and motion in use

- The four [tab destinations](https://developer.apple.com/design/human-interface-guidelines/tab-bars) remain in a fixed order. A workout sits above them as a separate resume action. For an unfinished 18-set session, the text and ring both show the completed count. Selecting another tab keeps that session available.
- Each symbol has a brief movement on selection. The sun turns through one spoke, plates spread, bars rise and the profile draws in. The selection plate travels within the control. The exercise log stays still. Repeated input restarts that symbol only. The [glass container](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) groups the controls on supported versions. A solid surface supports increased contrast and reduced transparency.
- A physical device capture exposed a collision between the folded control and trailing switches on the You screen. Folding toward the middle leaves room for the switches. In the expanded bar, the tab identity persists through each transition. VoiceOver, Switch Control, accessibility text sizes and reduced motion keep all destinations visible.
- When exporting a widget snapshot the replacement file carries [backup exclusion](https://developer.apple.com/documentation/foundation/optimizing-your-app-s-data-for-icloud-backup) and [complete file protection](https://developer.apple.com/documentation/foundation/nsdata/writingoptions/completefileprotection). Writing attributes to the app-group directory itself failed on a physical phone. Keeping protection on individual files avoids changing that shared directory.

## Books and implementation

Public author pages, publisher descriptions, contents and available excerpts informed these decisions. The original title links lead to their sources.

| Work | Applied decision |
| --- | --- |
| [Designing for Touch](https://bigmedium.com/ideas/designing-for-touch-book.html), Josh Clark | The whole pin row responds. A swipe and a labeled menu both switch routines. |
| [Microinteractions](https://www.oreilly.com/library/view/microinteractions/9781449342760/), Dan Saffer | The press, save and confirmation are separate events. A failed save must leave the last committed result intact. |
| [Designing Interface Animation](https://rosenfeldmedia.com/books/designing-interface-animation/), Val Head | Moving between time budgets changes counts and the set map in place. Keep the user’s finger on the control. |
| [Thinking in SwiftUI](https://www.objc.io/books/thinking-in-swiftui/), Chris Eidhof and Florian Kugler | Preserve entry identity for repeated movements, bind a preview to the inputs that produced it and put modal presentation outside the lazy list rows. |
| [The Non-Designer’s Design Book](https://www.peachpit.com/store/non-designers-design-book-9780133966152), Robin Williams | Repeat group spacing and alignment across planning, logging and replay. Use Barlow Condensed for names and fixed-width figures for comparisons. |
| [Fundamentals of Data Visualization](https://clauswilke.com/dataviz/visualizing-amounts.html), Claus O. Wilke | With one workout, show its actual lift contributions. Use explicit units and comparable scales. The sculpture is expressive. The numerical record remains available in Replay. |

## Review boundary

The response addresses the similarity concern described in the review correspondence. The public [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/#spam) do not identify another app or reveal what Apple compared in this submission. Preserve the current app identity. Explain the changes, show evidence from the candidate and request clarification if needed through [App Review correspondence](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/reply-to-app-review-messages/). The research cannot guarantee approval.
