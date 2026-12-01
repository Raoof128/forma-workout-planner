# Signing and release: FORMA 1.0.0 (2)

How to archive, export and validate the App Store build of FORMA 1.0.0 (2) for
iPhone, with its embedded Apple Watch app, Training widget and workout Live
Activity, and what was done for build 2. Written on 1 December 2026 against
branch `release/app-store-hardening-2026-11-30` and updated on 2 December 2026.
Build 1.0.0 (2) is `ea417f8`, built with Xcode 27.2 (27B52). The commands are
adapted from the OPUS-21 audit and checked against `ios/project.yml` and
`scripts/check-ios-widget-bundle.py` on this branch.

Related records: [submission checklist](SUBMISSION_CHECKLIST.md),
[deployment plan](DEPLOYMENT_AND_ROLLBACK.md), the
[submission runbook](../../../ios/docs/app-store-submission.md) and the
[privacy inventory](../../../ios/docs/privacy-inventory.md#privacy-manifest).

## Verdict

**Build 1.0.0 (2) is archived, distribution-signed, checked and uploaded. It is
not submitted.**

- **Archive:** a Release archive of `ea417f8` (ARCHIVE SUCCEEDED).
- **Export:** exported for App Store Connect with Apple Distribution signing,
  created by automatic signing through the owner's Xcode account (EXPORT
  SUCCEEDED).
- **Checks on the exported app:**
  - `check-ios-widget-bundle.py --distribution` passed (rc 0).
  - `nm -u`: the app uses `NSUserDefaults` only; the widget, the Live Activity
    and the Watch app use no required-reason API.
  - The orchestrator reports that codesign verification passed. That step is
    not in the saved check file.
- **Upload:** to App Store Connect on 1 December 2026 at 17:57 AEDT, as build
  1.0.0 (2). Result: "Upload succeeded"; the build was processing when this
  record was written.
- **Evidence:** `archive/distribution-checks.txt` and `archive/upload.log`, kept
  outside the repository with the other release artefacts.
- **Not done yet:** TestFlight install and an internal test of the distribution
  build.

Earlier Release builds (development signed):

- `a397d62`, built and checked in Release (see [Gates](#gates)).
- `5e55a3c` (with the owner's grey-band fix), built in Release, then installed
  and launched on the iPhone Air (`device/rel3/`).
- The watchOS target built (`xcodebuild build -scheme FORMAWatch`, generic
  watchOS) in every native review round through round 8 (implementer report).

**Build 2 will be replaced by build 1.0.0 (3).** It carries owner-reported fixes
(see the [final go/no-go](FINAL_GO_NO_GO.md)). Build 3 must repeat every step
here: archive, export, `--distribution` check, `nm -u` and upload, each with a
new build number.

## Release configuration (source)

| Item                  | Value                                                                                           | State   | Evidence                                                                         |
| --------------------- | ----------------------------------------------------------------------------------------------- | ------- | -------------------------------------------------------------------------------- |
| Version and build     | `MARKETING_VERSION` 1.0.0, `CURRENT_PROJECT_VERSION` 2, project-wide                            | PASS    | `ios/project.yml`                                                                |
| Build number unique   | Build 1 was exported on 13 November 2026 and never uploaded; 2 was uploaded on 1 December 2026; the next upload needs 3 | PASS    | `docs/qa/app-store-1.0-2026-11-13/README.md`; `archive/upload.log` |
| Team                  | `DEVELOPMENT_TEAM` `3L5A4R7JNY`, automatic signing on every target                              | PASS    | `ios/project.yml`                                                                |
| Bundle IDs            | `dev.raoufabedini.forma`, `.watchkitapp`, `.widgets`, `.workoutactivity`                        | PASS    | `ios/project.yml`; now permanent: the App Store Connect record uses `dev.raoufabedini.forma` |
| Device family         | iPhone only (`TARGETED_DEVICE_FAMILY` `1`); Watch `4`                                           | PASS    | `ios/project.yml`                                                                |
| Deployment targets    | iOS 17.0, watchOS 10.0                                                                          | PASS    | `ios/project.yml`                                                                |
| Orientation           | Portrait and both landscapes are declared                                                       | NOT RUN | Owner decision on portrait-only still open; build 2 shipped with all three declared in `ios/FORMA/Info.plist` |
| Archive configuration | Scheme `FORMA` archives Release; Watch app and both extensions are embedded with `SKIP_INSTALL` | PASS    | `ios/project.yml` (`schemes.FORMA.archive.config: Release`); OPUS-21 R21-09      |
| Release settings      | `-O`, whole module, no testability, dSYMs, stripped, no coverage, no `DEBUG` condition          | PASS    | OPUS-21 R21-08 (generated settings, 30 November 2026)                            |
| Debug hooks           | `--ui-testing`, workspace reset, hosted-XCTest isolation and staging headers are `#if DEBUG`    | PASS    | Source review in the gauntlet; Release compile on 30 November                    |
| Export compliance key | `ITSAppUsesNonExemptEncryption` false                                                           | PASS    | `ios/FORMA/Info.plist`                                                           |
| Privacy manifests     | Four, one per bundle; app declares six data types and `CA92.1`, widget `C617.1`                 | PASS    | [Privacy inventory](../../../ios/docs/privacy-inventory.md#privacy-manifest)     |
| Toolchain             | Xcode 27.2, `iphoneos27.2`, `watchos27.2`; Apple requires Xcode 26 or later                     | PASS    | `xcodebuild -version`; Apple's upcoming-requirements page as read on 30 November |
| XcodeGen              | 2.49.0 locally; CI pins 2.44.1                                                                  | PASS    | Meets `minimumXcodeGenVersion` 2.44.1; record the version used for the archive   |

## Gates

| Step                                                             | Owner | State         | Evidence or reason                                                                                                                                            |
| ---------------------------------------------------------------- | ----- | ------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Release build compiles, 30 November integration commit           | Agent | PASS          | Unsigned Release device build of 1.0.0 (2), used for the `nm -u` record in the privacy inventory                                                              |
| Release build compiles on `a397d62` (iPhone, Watch, extensions)  | Agent | PASS          | Orchestrator, 1 December 2026: `generic/platform=iOS`, Xcode 27.2, BUILD SUCCEEDED; 1.0.0 (2), iOS 17.0, watchOS 10.0, `UIDeviceFamily` [1]                   |
| Required-reason symbols per executable on `a397d62` (`nm -u`)    | Agent | PASS          | FORMA: `NSUserDefaults` only (`CA92.1`); FORMAWidgets: `URLResourceValues.contentModificationDate` only (`C617.1`); FORMAWorkoutActivity and FORMAWatch: none |
| Release build of `5e55a3c`, installed and launched on the iPhone Air | Agent | PASS          | Build, install and launch log (`device/rel3/`), kept outside the repository                                                                                  |
| `check-ios-widget-bundle.py` on the development-signed app       | Agent | PASS          | Embedded Watch app, both extensions, version parity, four privacy manifests, signature verified; `--distribution` correctly refuses it (`get-task-allow`)     |
| Distribution-signed archive of `ea417f8`                         | Agent | PASS          | ARCHIVE SUCCEEDED (`archive/archive.log`)                                                                                                                    |
| App Store Connect export (`app-store-connect`)                   | Owner | PASS          | Apple Distribution signing through automatic signing and the owner's Xcode account; EXPORT SUCCEEDED (`archive/export.log`)                                 |
| `check-ios-widget-bundle.py --distribution` on the exported app  | Agent | PASS          | rc 0 (`archive/distribution-checks.txt`)                                                                                                                     |
| Required-reason symbols on the export (`nm -u`)                  | Agent | PASS          | FORMA: `NSUserDefaults` only (`CA92.1`); FORMAWidgets, FORMAWorkoutActivity and FORMAWatch: none. The widget manifest still declares `C617.1`; declaring a reason the binary no longer needs is harmless |
| Per-bundle `codesign` on the export                              | Agent | PASS (reported) | The orchestrator reports codesign verification OK; it is not in the saved check file                                                                       |
| Apple validation and upload                                      | Owner | PASS          | Uploaded on 1 December 2026 at 17:57 AEDT as 1.0.0 (2): "Upload succeeded" (`archive/upload.log`); App Store Connect validates on upload. Processing outcome not recorded here |
| TestFlight install and internal test                             | Owner | NOT RUN       | Next, on build 3                                                                                                                                             |
| Build 1.0.0 (3): archive, export, checks and upload              | Agent | NOT RUN       | Build 3 replaces build 2; repeat every row above                                                                                                             |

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

- No TestFlight install or internal test of the distribution build.
- Build 1.0.0 (3) has not been archived or uploaded.
- Nothing was submitted to App Review.
- CI never builds Release or archives (OPUS-21 R21-03); the archive step above is
  the only Release-signing check.
