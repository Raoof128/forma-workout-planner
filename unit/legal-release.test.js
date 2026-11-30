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
  assert.equal(privacy.effective, "30 November 2026");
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
  assert.match(body, /Creative Commons Attribution-ShareAlike/);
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
  assert.equal(legal.nativeGuestNotice.version, "1.1");
  assert.match(
    notice,
    new RegExp(
      `Privacy Policy \\(version ${legalDocuments.privacy.version}\\) and Terms of Use \\(version ${legalDocuments.terms.version}\\)`,
    ),
  );
  assert.match(notice, /never shared through coach tokens/);
  assert.match(notice, /Live Activity/);
  const markdown = await read("ios/FORMA/Resources/native-privacy.md");
  assert.match(markdown, /Version 1\.1 · 30 November 2026/);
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

test("the app privacy manifest declares Other User Content with the account data", async () => {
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
    "NSPrivacyCollectedDataTypeOtherUserContent",
    "NSPrivacyCollectedDataTypeUserID",
  ]);
});

test("release build 1.0.0 (2) and complete extension Info.plists", async () => {
  const project = await read("ios/project.yml");
  assert.match(project, /^ {4}MARKETING_VERSION: "1\.0\.0"$/m);
  assert.match(project, /^ {4}CURRENT_PROJECT_VERSION: 2$/m);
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
