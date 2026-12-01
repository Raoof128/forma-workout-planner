# Signing and release: FORMA 1.0.0 (2)

How to archive, export and validate the App Store build of FORMA 1.0.0 (2) for
iPhone, with its embedded Apple Watch app, Training widget and workout Live
Activity. Written on 1 December 2026 against branch
`release/app-store-hardening-2026-11-30` at `a397d62`, using Xcode 27.2 (27B52).
No archive, export, validation or upload was run for this record, and nothing was
sent to Apple. The commands are adapted from the OPUS-21 audit and checked against
`ios/project.yml` and `scripts/check-ios-widget-bundle.py` on this branch.

Related records: [submission checklist](SUBMISSION_CHECKLIST.md),
[deployment plan](DEPLOYMENT_AND_ROLLBACK.md), the
[submission runbook](../../../ios/docs/app-store-submission.md) and the
[privacy inventory](../../../ios/docs/privacy-inventory.md#privacy-manifest).

## Verdict

**BLOCKED.** The configuration is ready in source, but the signed archive, the App
Store export and Apple's validation have not been produced, for three external
reasons:

1. **No Apple Distribution identity in the local keychain.**
   `security find-identity -v -p codesigning` on 1 December 2026 lists one valid
   identity, an Apple Development certificate. OPUS-21 found App Store provisioning
   profiles for all four bundle IDs that name an Apple Distribution certificate for
   team `3L5A4R7JNY` (valid to November 2027), so the export depends on Xcode's
   cloud-managed distribution signing: `-allowProvisioningUpdates` with the owner's
   signed-in Xcode account (Admin or Account Holder), or an App Store Connect API
   key with cloud-signing access. Agents must not import, create or revoke
   certificates.
2. **No App Store Connect record.** Validation and upload need the app record,
   which only the owner can create, and the bundle IDs become permanent then.
3. **Owner-only steps.** Validation contacts Apple; the brief and the owner's
   standing instruction reserve it, and any upload, for an explicit owner yes.

On 1 December 2026 the orchestrator built `a397d62` in Release for
`generic/platform=iOS` and checked it (see [Gates](#gates)); evidence is kept
outside the repository with the release artefacts. That build is development
signed, so it proves the Release compile, the embedding and the required-reason
symbols, but it is not the distribution archive.

## Release configuration (source)

| Item                  | Value                                                                                           | State   | Evidence                                                                         |
| --------------------- | ----------------------------------------------------------------------------------------------- | ------- | -------------------------------------------------------------------------------- |
| Version and build     | `MARKETING_VERSION` 1.0.0, `CURRENT_PROJECT_VERSION` 2, project-wide                            | PASS    | `ios/project.yml`                                                                |
| Build number unique   | Build 1 was exported on 13 November 2026 and never uploaded; 2 is new                           | PASS    | `docs/qa/app-store-1.0-2026-11-13/README.md`; no App Store Connect record exists |
| Team                  | `DEVELOPMENT_TEAM` `3L5A4R7JNY`, automatic signing on every target                              | PASS    | `ios/project.yml`                                                                |
| Bundle IDs            | `dev.raoufabedini.forma`, `.watchkitapp`, `.widgets`, `.workoutactivity`                        | PASS    | `ios/project.yml`; owner confirms they are final before the record is created    |
| Device family         | iPhone only (`TARGETED_DEVICE_FAMILY` `1`); Watch `4`                                           | PASS    | `ios/project.yml`                                                                |
| Deployment targets    | iOS 17.0, watchOS 10.0                                                                          | PASS    | `ios/project.yml`                                                                |
| Orientation           | Portrait and both landscapes are declared                                                       | BLOCKED | Owner decision on portrait-only; `ios/FORMA/Info.plist` declares all three today |
| Archive configuration | Scheme `FORMA` archives Release; Watch app and both extensions are embedded with `SKIP_INSTALL` | PASS    | `ios/project.yml` (`schemes.FORMA.archive.config: Release`); OPUS-21 R21-09      |
| Release settings      | `-O`, whole module, no testability, dSYMs, stripped, no coverage, no `DEBUG` condition          | PASS    | OPUS-21 R21-08 (generated settings, 30 November 2026)                            |
| Debug hooks           | `--ui-testing`, workspace reset, hosted-XCTest isolation and staging headers are `#if DEBUG`    | PASS    | Source review in the gauntlet; Release compile on 30 November                    |
| Export compliance key | `ITSAppUsesNonExemptEncryption` false                                                           | PASS    | `ios/FORMA/Info.plist`                                                           |
| Privacy manifests     | Four, one per bundle; app declares six data types and `CA92.1`, widget `C617.1`                 | PASS    | [Privacy inventory](../../../ios/docs/privacy-inventory.md#privacy-manifest)     |
| Toolchain             | Xcode 27.2, `iphoneos27.2`, `watchos27.2`; Apple requires Xcode 26 or later                     | PASS    | `xcodebuild -version`; Apple's upcoming-requirements page as read on 30 November |
| XcodeGen              | 2.49.0 locally; CI pins 2.44.1                                                                  | PASS    | Meets `minimumXcodeGenVersion` 2.44.1; record the version used for the archive   |

## Gates

| Step                                                            | Owner | State   | Evidence or reason                                                                                                                                            |
| --------------------------------------------------------------- | ----- | ------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Release build compiles, 30 November integration commit          | Agent | PASS    | Unsigned Release device build of 1.0.0 (2), used for the `nm -u` record in the privacy inventory                                                              |
| Release build compiles on `a397d62` (iPhone, Watch, extensions) | Agent | PASS    | Orchestrator, 1 December 2026: `generic/platform=iOS`, Xcode 27.2, BUILD SUCCEEDED; 1.0.0 (2), iOS 17.0, watchOS 10.0, `UIDeviceFamily` [1]                   |
| Required-reason symbols per executable on `a397d62` (`nm -u`)   | Agent | PASS    | FORMA: `NSUserDefaults` only (`CA92.1`); FORMAWidgets: `URLResourceValues.contentModificationDate` only (`C617.1`); FORMAWorkoutActivity and FORMAWatch: none |
| `check-ios-widget-bundle.py` on the development-signed app      | Agent | PASS    | Embedded Watch app, both extensions, version parity, four privacy manifests, signature verified; `--distribution` correctly refuses it (`get-task-allow`)     |
| Distribution-signed archive of the final commit                 | Owner | BLOCKED | Distribution signing needs the owner's Xcode account session or an API key                                                                                    |
| `check-ios-widget-bundle.py --distribution` on the exported app | Agent | BLOCKED | Needs the export                                                                                                                                              |
| Per-bundle `codesign`, entitlements and `lipo` on the export    | Agent | BLOCKED | Needs the export                                                                                                                                              |
| App Store Connect export (`app-store-connect`, export only)     | Owner | BLOCKED | No Apple Distribution identity locally; needs the owner's live Xcode account session or an API key                                                            |
| Inspect the exported IPA                                        | Agent | BLOCKED | Needs the export                                                                                                                                              |
| Apple validation (Organizer Validate App or `altool`)           | Owner | BLOCKED | No App Store Connect record; contacts Apple                                                                                                                   |
| Upload                                                          | Owner | BLOCKED | Same; separate explicit owner yes                                                                                                                             |

## Commands

Run from the repository root. `$OUT` must be outside the repository: archives,
IPAs, dSYMs and logs are never committed. Replace every `<…>` placeholder; none of
them may be written into the repository.

### 1. Inputs and project generation (agent)

```sh
REPO="$(git rev-parse --show-toplevel)"
OUT="<scratch directory outside the repository>/forma-1.0.0-2"
mkdir -p "$OUT" && cd "$REPO"
git rev-parse HEAD | tee "$OUT/commit.txt"        # record the exact commit
git status --porcelain                             # must be empty
node scripts/build-ios-resources.mjs --check
python3 scripts/build-ios-media.py --check
swift test --package-path ios
xcodebuild -version | tee "$OUT/xcode-version.txt"
xcodegen --version | tee "$OUT/xcodegen-version.txt"
xcodegen generate --spec ios/project.yml --project ios
git status --porcelain                             # still empty: the project is untracked
```

If Privacy Policy 1.5's effective date is changed for the deploy (see the
[deployment plan](DEPLOYMENT_AND_ROLLBACK.md#privacy-policy-15-effective-date)),
make that commit and regenerate `ios/FORMA/Resources/legal.json` **before** this
step: the app bundles the policy text, so a later change would leave the archived
binary out of step with the repository.

### 2. Confirm the Release settings that will ship (agent)

```sh
xcodebuild -project ios/FORMA.xcodeproj -scheme FORMA -configuration Release \
  -destination 'generic/platform=iOS' -showBuildSettings \
  | grep -E ' (PRODUCT_BUNDLE_IDENTIFIER|MARKETING_VERSION|CURRENT_PROJECT_VERSION|SWIFT_ACTIVE_COMPILATION_CONDITIONS|ENABLE_TESTABILITY|SWIFT_OPTIMIZATION_LEVEL|DEBUG_INFORMATION_FORMAT|FORMA_ACCOUNT_ORIGIN) = '
```

Expect 1.0.0, 2, no `DEBUG`, `ENABLE_TESTABILITY = NO`, `-O`,
`dwarf-with-dsym` and `FORMA_ACCOUNT_ORIGIN = https://forma.raoufabedini.dev`.

### 3. Archive: app, Watch app, widget and Live Activity (agent)

One archive of the `FORMA` scheme builds and embeds all four targets: the Watch
app under `Watch/`, both extensions under `PlugIns/`.

```sh
xcodebuild archive \
  -project ios/FORMA.xcodeproj -scheme FORMA -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$OUT/FORMA.xcarchive" \
  -derivedDataPath "$OUT/DerivedData" \
  -resultBundlePath "$OUT/archive.xcresult" \
  -allowProvisioningUpdates 2>&1 | tee "$OUT/archive.log"
shasum -a 256 -b "$OUT/FORMA.xcarchive/Products/Applications/FORMA.app/FORMA" | tee "$OUT/checksums.txt"
```

### 4. Inspect the archive (agent)

```sh
APP="$OUT/FORMA.xcarchive/Products/Applications/FORMA.app"
plutil -p "$OUT/FORMA.xcarchive/Info.plist"
ls "$APP/Watch" "$APP/PlugIns"      # FORMAWatch.app; FORMAWidgets.appex, FORMAWorkoutActivity.appex
python3 scripts/check-ios-widget-bundle.py "$APP" --distribution

for B in "$APP" "$APP/Watch/FORMAWatch.app" \
         "$APP/PlugIns/FORMAWidgets.appex" "$APP/PlugIns/FORMAWorkoutActivity.appex"; do
  echo "== $B"
  /usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' -c 'Print :CFBundleShortVersionString' \
    -c 'Print :CFBundleVersion' -c 'Print :MinimumOSVersion' "$B/Info.plist"
  codesign -d --entitlements :- "$B" 2>/dev/null | plutil -p -   # no health-records
  test -f "$B/PrivacyInfo.xcprivacy" && plutil -lint "$B/PrivacyInfo.xcprivacy"
done
/usr/libexec/PlistBuddy -c 'Print :WKCompanionAppBundleIdentifier' "$APP/Watch/FORMAWatch.app/Info.plist"
lipo -info "$APP/FORMA"                                   # arm64
lipo -info "$APP/Watch/FORMAWatch.app/FORMAWatch"         # arm64 arm64_32
ls "$OUT/FORMA.xcarchive/dSYMs"                           # one per executable
codesign --verify --deep --strict --verbose=2 "$APP"
```

The archive itself is development-signed, so `get-task-allow` may be true here;
the `--distribution` flag is meant for the exported app (step 6). If it fails on
`get-task-allow` at this stage, rerun it without the flag and keep the flagged run
for step 6. Every other check (embedding, companion ID, manifests, version parity,
required-reason symbols) must pass now.

### 5. Export for App Store Connect, export only (owner)

```sh
cat > "$OUT/ExportOptions.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key><string>app-store-connect</string>
  <key>destination</key><string>export</string>
  <key>teamID</key><string>3L5A4R7JNY</string>
  <key>signingStyle</key><string>automatic</string>
  <key>uploadSymbols</key><true/>
  <key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
PLIST
xcodebuild -exportArchive \
  -archivePath "$OUT/FORMA.xcarchive" \
  -exportOptionsPlist "$OUT/ExportOptions.plist" \
  -exportPath "$OUT/export" \
  -allowProvisioningUpdates 2>&1 | tee "$OUT/export.log"
# With an API key instead of the Xcode account session, add:
#   -authenticationKeyPath <path to .p8 outside the repo>
#   -authenticationKeyID <key id> -authenticationKeyIssuerID <issuer id>
```

`destination export` writes an IPA and does not upload. Run it only with the
owner present: cloud-managed signing uses the owner's Apple account.

### 6. Inspect the exported IPA (agent)

```sh
plutil -p "$OUT/export/DistributionSummary.plist"   # Apple Distribution; store profiles for all four IDs
mkdir -p "$OUT/ipa" && ditto -x -k "$OUT/export/FORMA.ipa" "$OUT/ipa"
python3 scripts/check-ios-widget-bundle.py "$OUT/ipa/Payload/FORMA.app" --distribution
codesign -d --entitlements :- "$OUT/ipa/Payload/FORMA.app" | plutil -p -   # get-task-allow false
shasum -a 256 "$OUT/export/FORMA.ipa" | tee -a "$OUT/checksums.txt"
```

### 7. Validate with Apple (owner only, after the app record exists)

Xcode > Window > Organizer > the archive > Validate App, or:

```sh
xcrun altool --validate-app -f "$OUT/export/FORMA.ipa" -t ios \
  --apiKey <key id> --apiIssuer <issuer id>
```

Record the result, without credentials, in the release evidence. Upload is a
separate owner decision (Organizer > Distribute App, or Transporter), and every
later upload needs a new build number (3 or higher).

### 8. Keep and clean up

Keep outside the repository: `$OUT/FORMA.xcarchive` (with dSYMs),
`$OUT/export/FORMA.ipa`, `archive.xcresult`, `archive.log` and `export.log`
(redact account emails before sharing), `checksums.txt`, `commit.txt` and the
tool versions. Commit only a redacted summary. Finish with `git status --porcelain`.

## Watch, widget and Live Activity specifics

| Target               | Bundle ID                                | Entitlements expected in the export                                   | Manifest                  |
| -------------------- | ---------------------------------------- | --------------------------------------------------------------------- | ------------------------- |
| FORMA (iPhone)       | `dev.raoufabedini.forma`                 | HealthKit, App Group `group.dev.raoufabedini.forma`, `webcredentials` | Six data types; `CA92.1`  |
| FORMAWatch           | `dev.raoufabedini.forma.watchkitapp`     | HealthKit; `WKCompanionAppBundleIdentifier` is the iPhone ID          | No collected data, no API |
| FORMAWidgets         | `dev.raoufabedini.forma.widgets`         | App Group, `NSFileProtectionComplete`                                 | `C617.1` (file timestamp) |
| FORMAWorkoutActivity | `dev.raoufabedini.forma.workoutactivity` | None (no App Group, no data protection, by design)                    | None                      |

No bundle may carry `com.apple.developer.healthkit.access` for health records or
`get-task-allow` in the export.

## Not done

- No distribution-signed archive, export, IPA inspection, validation or upload.
- No device install of the 1.0.0 (2) Release build.
- CI never builds Release or archives (OPUS-21 R21-03); the archive step above is
  the only Release-signing check.
