# Build 3 signing and release

Xcode 27.2 (27B52), iOS and watchOS SDKs 27.2, XcodeGen 2.49.0, deployment
iOS 17 and watchOS 10. `ios/project.yml` holds the signing settings, targets
and version. The Mac initially exposed one local Apple Development identity
and existing provisioning records. Local distribution, archive export and
Apple validation are measured independently.

From the release root, set `FORMA_RELEASE_OUTPUT` to a private directory
outside the repository. Generate the project from source and archive the
integrated commit.

```sh
(cd ios && xcodegen generate)
xcodebuild archive -project ios/FORMA.xcodeproj -scheme FORMA \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$FORMA_RELEASE_OUTPUT/DerivedData" \
  -archivePath "$FORMA_RELEASE_OUTPUT/FORMA.xcarchive" \
  -resultBundlePath "$FORMA_RELEASE_OUTPUT/archive.xcresult"
```

The [prior signing runbook](../release-readiness-2026-11-30/SIGNING_AND_RELEASE.md)
describes automatic provisioning and App Store Connect export options. Set
`method=app-store-connect`, `destination=export`, and disable automatic
version-number management in the export plist. Verify all nested signatures
and run the extension checker with `--distribution` on the exported app.
Keep the signed archives, dSYMs, hashes and Xcode results private. The owner
authorises any later upload separately.
