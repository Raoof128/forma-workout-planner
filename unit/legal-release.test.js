import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";
import { legalDocuments } from "../src/legal/content.js";

const read = (relativePath) =>
  readFile(new URL(`../${relativePath}`, import.meta.url), "utf8");
const text = (document) => JSON.stringify(document.blocks);
const plistString = (plist, key) =>
  plist.match(new RegExp(`<key>${key}</key>\\s*<string>([^<]*)</string>`))?.[1];

test("Privacy Policy 1.5 discloses coach access and keeps Watch health data out of it", () => {
  const { privacy } = legalDocuments;
  assert.equal(privacy.version, "1.5");
  assert.equal(privacy.effective, "1 December 2026");
  const body = text(privacy);
  const section = privacy.blocks.find((block) => block.id === "coach-access");
  assert.ok(section, "a Coach access section");
  assert.match(body, /coaching tool or AI assistant/);
  assert.match(body, /read-only token/);
  assert.match(body, /full-access token/);
  assert.match(
    body,
    /Apple Watch health measurements \(heart rate and active energy summaries\) are never shared through coach tokens/,
  );
  assert.match(body, /Nothing is shared until you create a token/);
  // A full-access token can delete a whole workout, and its summary goes with
  // it, so the policy must not claim a token can never remove a summary.
  assert.doesNotMatch(body, /cannot add, change or remove/);
  assert.match(
    body,
    /If a full-access token deletes a whole workout, that workout's summary is deleted with it/,
  );
  assert.match(body, /revoke a token at any time/);
  assert.match(body, /expire after 90 days/);
  // The blanket "no other disclosure" line must name the member-directed exception.
  assert.doesNotMatch(
    body,
    /We do not otherwise disclose your personal information to third parties/,
  );
  assert.match(privacy.summary, /coach token/);
});

test("Privacy Policy 1.5 covers the iPhone and Apple Watch apps", () => {
  const { privacy } = legalDocuments;
  const body = text(privacy);
  assert.match(body, /FORMA apps for iPhone and Apple Watch/);
  assert.ok(privacy.blocks.some((block) => block.id === "apps"));
  for (const phrase of [
    /Apple Health/,
    /Widgets/,
    /Live Activity/,
    /Keychain/,
    /average and highest heart rate, and active energy/,
  ])
    assert.match(body, phrase);
});

test("Terms 1.1 leave third-party licensed exercise content under its own licence", () => {
  const { terms } = legalDocuments;
  assert.equal(terms.version, "1.1");
  const body = text(terms);
  assert.match(body, /provided under their own licences/);
  for (const licence of [
    /Creative Commons Attribution-ShareAlike/,
    /CC0/,
    /the Unlicense/,
    /SIL Open Font License/,
    /United States government works, which are in the public domain/,
  ])
    assert.match(body, licence);
  assert.doesNotMatch(body, /public domain dedication/);
  assert.match(
    body,
    /nothing in these terms limits the rights its licence gives you/,
  );
  assert.doesNotMatch(
    body,
    /software and exercise library are owned by us or our licensors/,
  );
});

test("the native notice quotes the current policy versions and describes coach access", async () => {
  const legal = JSON.parse(await read("ios/FORMA/Resources/legal.json"));
  const notice = JSON.stringify(legal.nativeGuestNotice);
  assert.equal(legal.nativeGuestNotice.version, "1.2");
  assert.match(notice, /Guest training does not sync to a FORMA account/);
  assert.doesNotMatch(notice, /sends nothing about your training anywhere/);
  assert.match(
    notice,
    new RegExp(
      `Privacy Policy \\(version ${legalDocuments.privacy.version}\\) and Terms of Use \\(version ${legalDocuments.terms.version}\\)`,
    ),
  );
  assert.match(notice, /never shared through coach tokens/);
  assert.match(notice, /Live Activity/);
  const markdown = await read("ios/FORMA/Resources/native-privacy.md");
  assert.match(markdown, /Version 1\.2 · 30 December 2026/);
  for (const text of [notice, markdown.replace(/\s+/g, " ")]) {
    assert.match(text, /Session Print draws an image on your iPhone/);
    assert.match(text, /omits names, dates, weights, notes and Watch readings/);
    assert.match(text, /Watch summaries asks for separate approval/);
  }
  assert.match(markdown, /### Coach access/);
  assert.match(markdown, /never shared through coach tokens/);
  assert.match(markdown, /Privacy Policy \(version 1\.5\)/);
});

test("HealthKit purpose strings say the summary is saved and synced", async () => {
  for (const path of ["ios/FORMA/Info.plist", "ios/FORMAWatch/Info.plist"]) {
    const plist = await read(path);
    const share = plistString(plist, "NSHealthShareUsageDescription");
    const update = plistString(plist, "NSHealthUpdateUsageDescription");
    assert.match(share, /saves a summary/, path);
    assert.match(share, /average and highest heart rate, active energy/, path);
    assert.match(
      share,
      /signed in, the summary syncs to your FORMA account/,
      path,
    );
    assert.match(update, /Apple Health/, path);
    assert.match(update, /When you allow it/, path);
  }
});

test("the app privacy manifest declares content and retained session data", async () => {
  const manifest = await read("ios/FORMA/Resources/PrivacyInfo.xcprivacy");
  const types = [
    ...manifest.matchAll(/<string>(NSPrivacyCollectedDataType\w+?)<\/string>/g),
  ]
    .map((match) => match[1])
    .filter((type) => !type.startsWith("NSPrivacyCollectedDataTypePurpose"));
  assert.deepEqual(types.sort(), [
    "NSPrivacyCollectedDataTypeEmailAddress",
    "NSPrivacyCollectedDataTypeFitness",
    "NSPrivacyCollectedDataTypeHealth",
    "NSPrivacyCollectedDataTypeName",
    "NSPrivacyCollectedDataTypeOtherDataTypes",
    "NSPrivacyCollectedDataTypeOtherUserContent",
    "NSPrivacyCollectedDataTypeUserID",
  ]);
});

test("release build 1.0.0 (4) and complete extension Info.plists", async () => {
  const project = await read("ios/project.yml");
  assert.match(project, /^ {4}MARKETING_VERSION: "1\.0\.0"$/m);
  assert.match(project, /^ {4}CURRENT_PROJECT_VERSION: 4$/m);
  // One project-wide value: no target may override it.
  assert.equal(project.match(/CURRENT_PROJECT_VERSION/g).length, 1);
  for (const path of [
    "ios/FORMAWidgets/Info.plist",
    "ios/FORMAWorkoutActivity/Info.plist",
  ]) {
    const plist = await read(path);
    assert.equal(
      plistString(plist, "CFBundleInfoDictionaryVersion"),
      "6.0",
      path,
    );
    assert.equal(plistString(plist, "CFBundleDevelopmentRegion"), "en", path);
    assert.equal(
      plistString(plist, "CFBundleVersion"),
      "$(CURRENT_PROJECT_VERSION)",
      path,
    );
  }
});

test("each privacy manifest declares the required-reason APIs its target uses", async () => {
  const declared = async (path) => {
    const manifest = await read(path);
    const block = manifest.split("<key>NSPrivacyAccessedAPITypes</key>")[1];
    return [
      ...block.matchAll(
        /<string>(NSPrivacyAccessedAPICategory\w+)<\/string>\s*<key>NSPrivacyAccessedAPITypeReasons<\/key>\s*<array>\s*<string>([\w.]+)<\/string>/g,
      ),
    ].map((match) => `${match[1]}:${match[2]}`);
  };
  // WatchRecordingMarker keeps one value in the app's own UserDefaults (CA92.1).
  assert.deepEqual(
    await declared("ios/FORMA/Resources/PrivacyInfo.xcprivacy"),
    ["NSPrivacyAccessedAPICategoryUserDefaults:CA92.1"],
  );
  assert.deepEqual(await declared("ios/FORMAWidgets/PrivacyInfo.xcprivacy"), [
    "NSPrivacyAccessedAPICategoryFileTimestamp:C617.1",
  ]);
  for (const path of [
    "ios/FORMAWatch/PrivacyInfo.xcprivacy",
    "ios/FORMAWorkoutActivity/PrivacyInfo.xcprivacy",
  ])
    assert.deepEqual(await declared(path), [], path);
  // The bundle checker expects the same declarations.
  const checker = await read("scripts/check-ios-widget-bundle.py");
  assert.match(checker, /^APP_API_REASONS = USER_DEFAULTS_REASONS$/m);
  assert.match(checker, /^ACTIVITY_API_REASONS = \[\]$/m);
  assert.match(checker, /"NSPrivacyAccessedAPICategoryUserDefaults": \(/);
});

test("coach-access copy on the website and iPhone matches the Privacy Policy", async () => {
  const web = await read("src/components/Account.jsx");
  const ios = await read("ios/FORMA/Account/AccountSecurityView.swift");
  // The read-only consent must name everything a read token returns
  // (server/coachTokens.ts coachSummary), in the Privacy Policy's own words,
  // in both the Coach access intro and the confirmation dialog.
  const policyPrefix =
    "A read-only token lets the tool read a summary of your training: ";
  const policyBullet = legalDocuments.privacy.blocks
    .flatMap((block) => block.ul ?? [])
    .find((item) => item.startsWith(policyPrefix));
  assert.ok(policyBullet, "Privacy Policy read-only coach bullet");
  const readOnlyScope = policyBullet.slice(policyPrefix.length, -1);
  for (const item of ["any workout in progress", "weekly totals"])
    assert.ok(readOnlyScope.includes(item), item);
  for (const [name, source] of [
    ["web", web],
    ["iOS", ios],
  ]) {
    const copy = source.replace(/\s+/g, " ");
    assert.match(
      copy,
      /read-only token reads a summary of your training/,
      name,
    );
    assert.equal(
      copy.split(`summary of your training: ${readOnlyScope}.`).length - 1,
      2,
      `${name}: intro and read-only confirmation both list the full read scope`,
    );
    assert.match(copy, /including their notes/, name);
    assert.match(
      copy,
      /workout plans, any workout in progress, workout history and notes, profile and schedule/,
      name,
    );
    // RL3-01: a full token reads and can replace the workout in progress
    // (COACH_SECTIONS in server/workspace.ts), so both full-access texts
    // name it.
    assert.equal(
      copy.split(
        "workout plans, any workout in progress, workout history and notes, profile and schedule",
      ).length - 1,
      2,
      `${name}: full-access intro and confirmation`,
    );
    assert.match(
      copy,
      /Apple Watch health measurements are never shared through coach tokens/,
      name,
    );
    assert.match(copy, /under its own terms, possibly outside Australia/, name);
    assert.match(copy, /“Coach access” in the/, name);
    assert.doesNotMatch(
      copy,
      /change everything in your training workspace/,
      name,
    );
  }
});

// App Review 5.1.1(v): deletion says plainly what it leaves alone. Workouts
// the Watch saved to Apple Health and backup files already exported survive
// a FORMA account deletion, on every surface that explains deletion.
test("account deletion says Apple Health workouts and exported backups stay", async () => {
  const deletion = legalDocuments.privacy.blocks
    .map((block) => block.p ?? "")
    .find((text) => text.startsWith("When you delete your account"));
  const notice = JSON.parse(
    await read("ios/FORMA/Resources/legal.json"),
  ).nativeGuestNotice.blocks.find(
    (block, index, blocks) => blocks[index - 1]?.id === "delete-account",
  )?.p;
  const surfaces = [
    ["Privacy Policy", deletion],
    ["native notice", notice],
    ["native-privacy.md", await read("ios/FORMA/Resources/native-privacy.md")],
    ["website", await read("src/components/PublicPages.jsx")],
    ["iPhone", await read("ios/FORMA/Account/AccountPrivacyView.swift")],
  ];
  for (const [name, source] of surfaces) {
    assert.ok(source, name);
    const copy = source.replace(/\s+/g, " ");
    assert.match(copy, /already saved to Apple Health/, name);
    assert.match(copy, /delete (?:them|those) in the Health app/, name);
    assert.match(copy, /backup files you (?:have )?already exported/i, name);
  }
});
