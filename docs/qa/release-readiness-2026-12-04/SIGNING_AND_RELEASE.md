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

## Executed distribution checks

The initial generic Release archive at `c86abbf` exited 65 at the Watch's
`arm64_32` compile. The wire-revision portability correction is `c152871`.
The subsequent archive at `17a660f` succeeded with Apple Development signing.
It contains the iPhone `arm64` app, the Watch `arm64` and `arm64_32` app, both
extensions and four dSYM bundles. The iPhone dSYM UUID matches its binary, and
the nested signatures and extension checker passed.

`xcodebuild -exportArchive` with `method=app-store-connect` and
`destination=export` exited 70. Xcode reported `No Accounts` and
`No signing certificate "iOS Distribution" found`. The development export
under the `debugging` method succeeded.

Private evidence under `archive/` includes `FORMA-17a660f.xcarchive`,
`corrected-archive.xcresult`, nested signing and bundle receipts, and
`development-export-17a660f/FORMA.ipa`. The latter has SHA-256
`7e3e147130e167253f81bdf8829b60dedcb7aab6a508bc206e4d95119eb231b4`.

## First post-resume candidate

The clean archive of `cc5dd8843fdaf27a5c55ee85af342ef9be237a2e` passed on
Xcode 27.2. The Xcode build summary recorded zero errors and warnings.
Both extensions, the iPhone app and the Watch app passed nested signature
and dSYM UUID verification. The iPhone and extensions are arm64. The
Watch binary contains arm64 and arm64_32. The bundle verifier confirmed
the four privacy manifests, the Widget-only protected group and the
separate Live Activity extension. Selected isolated QA launch identifiers
were absent from the Release app binary.

The repeated App Store export exited 70 with the same signing errors.
Local Apple Development export succeeded. Private outputs are
`archive/FORMA-cc5dd88.xcarchive`, `archive/release-cc5dd88.xcresult` and
`archive/development-export-cc5dd88/FORMA.ipa`. The IPA SHA-256 is
`e2c8dcec7536aa7d3927cfab8f77e2097a14817d736b719caeacf05dc8812b5f`.
Distribution validation requires team access from Xcode and a usable Apple
Distribution certificate with its private key.

## Candidate after the hosted Watch correction

Release source `6d1f879cd739438c9d5957ff48f7a2cadd271f17` built from a clean
derived-data path. The Xcode result recorded zero errors and warnings.
The bundle checker and nested signature and dSYM UUID checks passed for the
iPhone app, Watch app, WidgetKit and Live Activity extensions. App Store
export again exited 70 with `No Accounts` and no usable Apple Distribution
certificate. Local development export succeeded.

The private candidate paths are `archive/FORMA-6d1f879.xcarchive`,
`archive/release-6d1f879.xcresult` and
`archive/development-export-6d1f879/FORMA.ipa`. The IPA SHA-256 is
`c0ba3c5723ec06816182899e97b91965de2c1dcaf0703c3fb686bbb0c070e0b8`.

`81bce3c` changes only a hosted test fixture and its exact historical leak
scanner exception. The release archive records the shipping source SHA above.

## Earlier integrated candidate

`a4f1dafb44821f00f41037ff3135034e95e519cd` produced a clean Release archive on
Xcode 27.2 with both 27.2 SDKs and an Xcode result of zero errors and warnings.
Swift 6 and complete strict concurrency remain enabled. iPhone, WidgetKit
and Live Activity are arm64 and iOS 17.0. The Watch app is arm64 and arm64_32
and watchOS 10.0. The iPhone family is 1, the Watch family is 4, and all
embedded targets record version 1.0.0 (3).

The four nested signatures, dSYM UUID comparisons, privacy manifests,
extension boundaries and selected isolated-fixture string checks passed.
The local development IPA was exported, expanded and checked independently.
Its SHA-256 is `9e869f91eaa6776814c398605330dfd49832479dcc3e13d1c08b3829aadd423a`.
Private evidence includes `archive/FORMA-a4f1daf.xcarchive`,
`archive/release-a4f1daf.xcresult`, `archive/release-a4f1daf-status.tsv`
and `archive/development-export-a4f1daf/FORMA.ipa`.

App Store export exited 70. The exact attempt reported missing
`iOS Distribution` signing for all four targets. Earlier attempts also
reported `No Accounts`. App Store distribution validation remains open.

## Build 3 before the physical iPhone recheck

`091fd8a65a092fa5e6a86b38bd91a97ca4487f5a` produced a Release
archive with Xcode 27.2 (27B52) and the iOS and watchOS 27.2 SDKs. The
retained Xcode summary reports zero errors and zero warnings. The archive
includes the arm64 iPhone app, WidgetKit and Live Activity extensions and
the arm64 and arm64_32 Watch app. The iPhone family is 1 and the Watch
family is 4. iOS 17.0 and watchOS 10.0 remain the deployment floors. All
four targets report 1.0.0 (3).

Nested signing, matching dSYM UUIDs, all privacy manifests, the widget
bundle check and the selected Debug fixture string checks passed. Local
development export and strict signing on the expanded IPA also passed.
SOL-23 rehashed the 27,209,437-byte IPA and independently compared all 340
payload files to the signed inspected app. Its SHA-256 is
`8a68c10853adcf03357e1dd95db459de6b9ced13f94a9076beba0a682da901f2`.

Private evidence is in `archive/FORMA-091fd8a.xcarchive`,
`archive/release-091fd8a.xcresult`,
`archive/development-export-091fd8a/FORMA.ipa`, and
`archive/release-091fd8a-status.tsv`. The archive contains the dSYMs.

App Store export exited 70 with four
`No signing certificate "iOS Distribution" found` errors. Qualifying
distribution requires a usable Apple Distribution identity for the team
and the four provisioning profiles. The development IPA and local checks
establish the archive's local signing and structure. G26 remains blocked.

## Build 3 after the physical iPhone recheck

The Release archive for `5732eeef4ff1b0c208e3dd3c79570e990e84ba41`
built under Xcode 27.2 (27B52) with zero errors and zero warnings. All four
targets passed strict signature checks, matching dSYM UUID checks
and privacy manifest presence. The iPhone build includes the WidgetKit,
Live Activity and Watch targets. The iPhone and Watch release deployment
targets are 17.0 and 10.0. All report 1.0.0 (3). The widget bundle check and
selected QA fixture string checks passed.

The exported development IPA passed signature and widget inspection. It is
27,209,230 bytes with SHA-256
`4c03ac984abc4184c0dc8b9738179e660235a6da1ad9a873a30ced4fc9de4aa6`.
An independent reviewer reproduced the checksum, matched all 340 IPA
payload files and verified the signatures and dSYM UUIDs.
The archive, dSYMs, result bundle and export proof are in the private
`archive/FORMA-5732eee.xcarchive`, `archive/release-5732eee.xcresult`,
`archive/development-export-5732eee/FORMA.ipa` and
`archive/release-5732eee-status.tsv`.

The initial App Store export used `destination=export` and exited 70 with
a missing iOS Distribution identity for all four targets.

## App Store distribution on 4 December 2026

The signed-in owner’s Developer team matched `ios/project.yml` and the
archive’s embedded provisioning. An automatic `app-store-connect` export
with that team explicitly selected succeeded. The extended bundle checker,
strict distribution signatures, App Store provisioning profiles, matching
dSYM UUIDs and privacy manifests passed for the iPhone app, Watch app, WidgetKit
extension and Live Activity extension. The iPhone family is 1, and all four
bundles report 1.0.0 (3).

The local distribution IPA is 30,758,916 bytes with SHA-256
`67bf974822e218a79431bcb395a6cdc4b235f6b04d348c75b6abfabd8af9b9dc`.
Xcode then exported the same archive with `destination=upload`, the same
Developer team and version management disabled. It exited 0 after Apple’s
upload checks. App Store Connect processed build 3 and listed it as **Ready to
Submit**. The iOS 1.0 record read back build 3 after reload, with **Prepare for
Submission** status and manual release selected.

Private evidence is in `archive/build-3-distribution.HVami6/` within the
release evidence backup. It contains the IPA, verification results, Xcode
export and upload receipts, and the App Store Connect readback summary.

## App Review receipt

The owner authorised submission after Apple accepted the media, contact and
reviewer materials and the updated privacy label was published. App Store
Connect received the iOS 1.0 submission at 19:28 AEDT on 4 December 2026.
The evening readback showed Waiting for Review. Manual release was verified
immediately before submission. The [release decision](FINAL_GO_NO_GO.md)
records the receipt and outstanding public release gates.
