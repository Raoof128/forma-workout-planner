# FORMA Session Cut · App Review draft

Prepared for the existing iOS 1.0 record and proposed build 4. The text below is unsent. Confirm the chosen build, screenshots and account details before using it. Never put credentials in this document, screenshots, source control or the public description.

## Reply to the similarity concern

> Thank you for reviewing FORMA. We understand the concern under Guideline 4.3(a) about similarity in the binary, metadata or concept. We have kept FORMA on its existing app record and reworked the experience around a specific problem. What should someone do when a saved workout is too long or equipment is unavailable?
>
> Build 4 includes Session Cut. From Today, open Session Cut on Upper body strength, choose 20 minutes and pin Barbell bench press. The default 18-set routine becomes a 10-set workout for this session. Try marking Barbell unavailable. The app explains the conflict and prevents starting until it is resolved. Restore Barbell and the pinned exercise remains intact.
>
> Start the shortened workout, log a set, open Set Map and finish. Session Replay shows the actual saved workout. Session Print creates a graphic on the device from set totals, with an optional system share action. Return to Plan to see that the original routine still has 18 sets. The workflow works as a guest without a Watch or a network connection.
>
> We also added an equipment comparison in the routine editor, original equipment artwork and a Steps control for 39 animated exercises. In Plan, open Exercise library, find Barbell back squat and use Steps to move through the four illustrated positions at your own pace. The exercise library includes credited third-party material. Please let us know if a particular element or comparison is still a concern so we can address it directly.

## Notes for the reviewer

Start on iPhone with a fresh guest workspace. The steps below use the included starter routine and default 90-second rests. No actual exercise, account, Watch or Health authorization is needed to inspect the guest interface.

1. In **Today**, choose **Upper body strength**. Tap **Session Cut**. Select **20** and pin **Barbell bench press**. Look for 10 retained sets across six exercises. The estimate is about 20 minutes. Tap the information button to see the timing assumptions.
2. Under **Unavailable equipment**, tap **Barbell**. The pinned movement requires it, so Start is disabled. Tap **Barbell** again to restore it. Alternatively, unpin the affected movement to see a version without the barbell.
3. Restore the 20-minute version with the bench press pinned. Tap **Start workout**, then **Start on iPhone only** if the Watch chooser appears. A completed test set fills a mark after the local save. Expand **Set Map** and choose One-arm dumbbell row. Use the finish flag and confirm. The app keeps the completed and unfinished set counts.
4. On the receipt, open **Session Replay**, then **Session Print**. Select Lime, Ice or Ember. Turn the sculpture with the two arrow buttons. Previewing the artwork sends nothing. Close the sheet. In **Plan**, open **Upper body strength** and verify the 18-set original.
5. For planning, open **Plan → Create a routine → Add exercise**. Search for **Barbell bench press**, open its information button and expand **Explore other equipment**. Inspect a guide. **Choose** adds it to the pending list. **Add** applies the chosen exercises to the editable routine.
6. In **Plan → Exercise library**, find Barbell back squat. Open **Steps**. Move through the four positions with Next and Previous, then tap Play to see the continuous movement. The 39 animated guides include 178 illustrated steps in total.
7. To try the optional paired Watch path, choose **Open FORMA on Apple Watch**, read the summary disclosure and choose **Allow and open Watch** if desired. Tap Start on the Watch and review the system Health request. A Watch already recording has a separate link action. Health access is optional for phone-only training.
8. Account features are optional. Open **You → Account → Sign in**. Use the review login supplied separately through App Store Connect. Account deletion is under **You → Account → Privacy & account**. Use a separate disposable account with access to its confirmation mailbox to test deletion.

## Store listing proposal

| Store field | Proposed English copy |
| --- | --- |
| Name | FORMA Session Cut |
| Subtitle | Strength workouts on your time |
| Promotional text | Twenty minutes and a busy gym? Pin the lifts you want, rule out unavailable equipment and see which sets fit. Keep your full routine for next time. |
| Keywords | gym,lifting,sets,reps,superset,rest,timer,training,exercise,routines,offline,equipment,planner |
| Category | Health & Fitness |

### Description

Keep your full routine. Choose the workout you have time for today.

With Session Cut, pick the minutes you have, pin the movements you want to keep and mark unavailable equipment. FORMA shows the sets that fit and explains conflicts. It keeps your exercise targets, scheduled rests and superset groups together. Time is an estimate. Allow for setup and transitions.

**Plan your week**

Build routines, choose their covers and compare movements that use different equipment. Browse more than 1,400 exercises with technique guides. For 39 movements, watch an animation or study each illustrated step at your own pace. Save the targets you use for reps, weight, time or distance.

**See every set**

Follow the Set Map during your workout. Jump between movements, mark sets complete, pause a rest or pick up an unfinished session. Your phone saves your log locally.

**Look back**

Open Session Replay to see what you completed. Compare matching movements with earlier workouts when available. Turn your sets into a Session Print in Lime, Ice or Ember. Pick an angle and preview the artwork before deciding whether to share it.

**Use the devices you choose**

Train offline as a guest. A FORMA account can sync your training with the web. With your permission, a paired Apple Watch can record heart rate and active energy and save workouts to Apple Health. When you link a recording, confirmed summaries can appear in your training history and sync to your account if signed in.

## Before entering this copy

- Check the [name review](NAME_REVIEW.md). Confirm availability and rights for the proposed title on the existing record.
- Keep only plain text in the store description. Remove the heading markup. The first release has no update notes field. [Apple app information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information/) and [version field limits](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/) govern the entries.
- Retain the existing support and privacy destinations only after checking the live signed-out pages and confirming any required changes for the candidate. Verify that App Privacy accurately describes account and health data. Keep the current contact and reviewer credentials private and recheck native access.
- Record only changes that ship in the selected binary. Recheck the retention counts if a starter routine changes. The displayed 50-minute plan is a planning value. The full set-based estimate is about 36 minutes. The pinned version is 19 minutes 30 seconds before setup, rounded up to 20 minutes.
- Use actual app captures. Lead with Today, Session Cut, Set Map, Replay and Print. Include the routine editor or exercise guide and an accurate Watch screen. [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/) and [showing the app in use](https://developer.apple.com/help/app-review/guideline-reference/2-3-3-screenshots) apply to each device family.
- Send a response only with the owner’s authorization. Apple describes [replying to App Review](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/reply-to-app-review-messages/) and the [spam guideline](https://developer.apple.com/app-store/review/guidelines/#spam). Approval remains Apple’s decision.
