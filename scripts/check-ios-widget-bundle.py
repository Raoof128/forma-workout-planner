"""Validate a built FORMA.app: its embedded extensions and Watch app, privacy manifests and signing.

`FORMAWidgets.appex` holds the Training widget: App Group, Complete data protection.
`FORMAWorkoutActivity.appex` holds the workout Live Activity: no App Group, no data protection,
so the lock that hides the widget's data cannot hide the workout card (audit 2026-11-02 H2).
`Watch/FORMAWatch.app` is the companion Watch app; it and the iPhone app carry HealthKit.
Every bundle must share one version and build number, and the app and Watch app must ship their
privacy manifests. Pass `--distribution` for an App Store or TestFlight build: then no bundle may
carry `get-task-allow`, and every executable that imports a required-reason API symbol the checker
knows (see REQUIRED_REASON_SYMBOLS) must declare that category. Failures are explicit exceptions,
so `python3 -O` cannot skip a check.

Usage: python3 scripts/check-ios-widget-bundle.py /path/FORMA.app [--distribution]
"""

import json
import pathlib
import plistlib
import re
import subprocess
import sys
from xml.parsers.expat import ExpatError


class CheckFailure(Exception):
    """A bundle property that a release build must have is missing or wrong."""


def require(condition, message):
    # Explicit, not `assert`: `python3 -O` strips assertions, which would pass a broken bundle.
    if not condition:
        raise CheckFailure(message)


def read_plist(path):
    with path.open("rb") as handle:
        return plistlib.load(handle)


def entitlements(bundle, expects_group=True):
    result = subprocess.run(
        ["codesign", "-d", "--entitlements", ":-", str(bundle)],
        check=True, capture_output=True,
    )
    signed = plistlib.loads(result.stdout) if result.stdout.strip() else {}
    if "com.apple.security.application-groups" in signed:
        return signed
    if not expects_group and "application-identifier" in signed:
        # A signed device extension that asks for nothing beyond its own identity.
        return signed
    info = read_plist(bundle / "Info.plist")
    executable = bundle / info["CFBundleExecutable"]
    platform = subprocess.run(
        ["xcrun", "vtool", "-show-build", str(executable)],
        check=True, capture_output=True, text=True,
    ).stdout
    # vtool names IOSSIMULATOR or WATCHOSSIMULATOR for simulator builds.
    if "SIMULATOR" not in platform:
        raise ValueError(f"A device binary must carry real signed entitlements: {bundle.name}")
    # Xcode stores simulated entitlements in a Mach-O section, not the ad-hoc signature.
    section = subprocess.run(
        ["otool", "-s", "__TEXT", "__entitlements", str(executable)],
        check=True, capture_output=True, text=True,
    ).stdout
    data = bytearray()
    for line in section.splitlines():
        words = line.split()
        if words and re.fullmatch(r"[0-9a-f]{16}", words[0]):
            for word in words[1:]:
                if re.fullmatch(r"(?:[0-9a-f]{2}){1,4}", word):
                    data.extend(bytes.fromhex(word)[::-1])
    return plistlib.loads(bytes(data).rstrip(b"\x00"))


SOURCES = pathlib.Path(__file__).resolve().parent.parent / "ios"
FAMILIES = {
    "systemSmall", "systemMedium", "systemLarge",
    "accessoryCircular", "accessoryRectangular", "accessoryInline",
}


def source(relative):
    return (SOURCES / relative).read_text(encoding="utf-8")


def check_link_contract(app_info):
    """Widget taps are `forma://widget/...` links: they die silently if the scheme drifts."""
    schemes = {
        scheme
        for entry in app_info.get("CFBundleURLTypes", [])
        for scheme in entry.get("CFBundleURLSchemes", [])
    }
    route = source("Sources/FORMASurfaces/WidgetRoute.swift")
    emitted = re.findall(r'components\.scheme = "([^"]+)"', route)
    parsed = re.findall(r'parts\.scheme == "([^"]+)"', route)
    host = re.findall(r'components\.host = "([^"]+)"', route)
    require(emitted == ["forma"] and parsed == ["forma"], "WidgetRoute must emit and accept forma://")
    require(host == ["widget"], "WidgetRoute host changed; update the app URL handling together")
    require(emitted[0] in schemes, "App Info.plist CFBundleURLTypes no longer registers forma://")


def check_widget_declaration(widget_info):
    """TrainingWidget keeps its six families and one kind; no extension declares Live Activity support."""
    declaration = source("FORMAWidgets/TrainingWidget.swift")
    block = re.search(r"supportedFamilies\(\[(.*?)\]\)", declaration, re.DOTALL)
    require(block, "TrainingWidget no longer declares supportedFamilies")
    families = set(re.findall(r"\.(system\w+|accessory\w+)", block.group(1)))
    require(families == FAMILIES, f"Supported widget families changed: {sorted(families)}")
    require(len(re.findall(r"AppIntentConfiguration\(", declaration)) == 1, "TrainingWidget has one kind")
    require("@main" not in declaration, "@main moved to the WidgetBundle; TrainingWidget must not have it")
    kind = re.search(
        r'static let kind = "([^"]+)"', source("Sources/FORMASurfaces/TrainingSnapshot.swift"))
    require(kind and kind.group(1) == "dev.raoufabedini.forma.training", "Widget kind changed")
    # NSSupportsLiveActivities belongs to the host app (checked in `check_live_activity`), not the extension.
    require("NSSupportsLiveActivities" not in widget_info, 'Check failed: "NSSupportsLiveActivities" not in widget_info')


def check_single_main(folder, bundle_file):
    for path in pathlib.Path(SOURCES, folder).glob("*.swift"):
        if path.name != bundle_file:
            require("@main" not in path.read_text(encoding="utf-8"), f"{path.name} must not declare @main")


def check_live_activity(app_info):
    """The workout Live Activity lives in its own extension, local only, and taps open the workout."""
    require(app_info.get("NSSupportsLiveActivities") is True, "The app Info.plist must set NSSupportsLiveActivities to true")
    # Frequent updates and push stay out: there is no server, and the app sends nothing per second.
    require("NSSupportsLiveActivitiesFrequentUpdates" not in app_info, 'Check failed: "NSSupportsLiveActivitiesFrequentUpdates" not in app_info')
    training = source("FORMAWidgets/FORMAWidgetBundle.swift")
    require(re.search(r":\s*WidgetBundle\b", training), "The widget extension no longer declares a WidgetBundle")
    require(len(re.findall(r"@main\b", training)) == 1, "Exactly one @main entry point is expected")
    require("TrainingWidget()" in training, "The widget bundle no longer lists TrainingWidget()")
    require("WorkoutLiveActivity" not in training, "The Live Activity must stay out of the Complete-protected widget extension")
    check_single_main("FORMAWidgets", "FORMAWidgetBundle.swift")
    require(not list(pathlib.Path(SOURCES, "FORMAWidgets").glob("WorkoutLiveActivity*.swift")), 'Check failed: not list(pathlib.Path(SOURCES, "FORMAWidgets").glob("WorkoutLiveActivity*.swift"))')

    bundle = source("FORMAWorkoutActivity/WorkoutActivityBundle.swift")
    require(re.search(r":\s*WidgetBundle\b", bundle), "The activity extension no longer declares a WidgetBundle")
    require(len(re.findall(r"@main\b", bundle)) == 1, "Exactly one @main entry point is expected")
    for name in ("WorkoutLiveActivity()", "WorkoutLiveActivityWithSmallFamily()"):
        require(name in bundle, f"The activity bundle no longer lists {name}")
    require("TrainingWidget" not in bundle, "The Training widget must stay in its protected extension")
    check_single_main("FORMAWorkoutActivity", "WorkoutActivityBundle.swift")
    live = source("FORMAWorkoutActivity/WorkoutLiveActivity.swift")
    require("ActivityConfiguration(for: WorkoutActivityAttributes.self)" in live, 'Check failed: "ActivityConfiguration(for: WorkoutActivityAttributes.self)" in live')
    # iOS 18 only: the compact family must stay behind an availability check on a 17.0 target.
    require(re.search(r"@available\(iOS 18\.0, \*\)\s*struct WorkoutLiveActivityWithSmallFamily", live), 'Check failed: re.search(r"@available\\(iOS 18\\.0, \\*\\)\\s*struct WorkoutLiveActivityWithSmallFamily", live)')
    require(live.count("supplementalActivityFamilies") == 2, 'Check failed: live.count("supplementalActivityFamilies") == 2')
    # One link per hierarchy (Lock Screen root and Dynamic Island), to the workout route that the
    # app checks against the active session and owner, not the widget-sharing `active` route.
    require(live.count(".widgetURL(workoutLink(context.attributes))") == 2, "Both Live Activity hierarchies must link to the workout")
    require("WidgetRoute.workout(id: attributes.sessionID, epoch: attributes.ownerEpoch)" in live, 'Check failed: "WidgetRoute.workout(id: attributes.sessionID, epoch: attributes.ownerEpoch)" in live')
    route = source("Sources/FORMASurfaces/WidgetRoute.swift")
    require('components.path = "/workout"' in route and '"/workout"' in route.split("init?(url")[1], 'Check failed: \'components.path = "/workout"\' in route and \'"/workout"\' in route.split("init?(url")[1]')
    routing = source("FORMA/App/AppModel+WidgetRouting.swift")
    require("case .workout(let id, let epoch):" in routing, "The app no longer routes the workout link")
    # The activity extension reads nothing: no App Group container, no snapshot file.
    for folder in ("FORMAWorkoutActivity",):
        for file in (SOURCES / folder).glob("*.swift"):
            text = file.read_text(encoding="utf-8")
            for word in ("containerURL", "TrainingSnapshot", "UserDefaults(suiteName"):
                require(word not in text, f"{file.name} reads storage ({word}); the extension must not")
    # The app starts activities locally: no push token.
    controller = source("FORMA/App/WorkoutLiveActivityController.swift")
    require("pushType: nil" in controller, "Live Activities must be local only (no push)")
    # iOS 27 symbols only behind the compiler gate, so the iOS 26.2 SDK in CI still builds.
    for folder in ("WidgetPresentation", "FORMAWidgets", "FORMAWorkoutActivity", "FORMA/App"):
        for file in (SOURCES / folder).glob("*.swift"):
            text = file.read_text(encoding="utf-8")
            if "isDynamicIslandLimitedInWidth" not in text:
                continue
            gated = "".join(re.findall(r"#if compiler\(>=6\.4\)(.*?)#endif", text, re.DOTALL))
            outside = text.count("isDynamicIslandLimitedInWidth") - gated.count(
                "isDynamicIslandLimitedInWidth")
            require(outside == 0, f"{file.name} uses an iOS 27 symbol outside `#if compiler(>=6.4)`; CI uses the iOS 26.2 SDK")


# SnapshotReader uses the owned App Group file's modification time to back off locked reads.
# contentModificationDateKey is a required-reason API; this container-local use is C617.1.
FILE_TIMESTAMP_REASONS = [{
    "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryFileTimestamp",
    "NSPrivacyAccessedAPITypeReasons": ["C617.1"],
}]
WIDGET_API_REASONS = FILE_TIMESTAMP_REASONS
# The app and the Live Activity statically link FORMASurfaces, but only the widget calls
# SnapshotReader; a Release link dead-strips the timestamp read from the other two (checked on
# 30 November 2026: no NSURLContentModificationDateKey reference in their Release binaries).
# The app keeps one value in its own standard UserDefaults (WatchRecordingMarker in
# FORMA/App/AppModel.swift): CA92.1, data only this app reads and writes.
USER_DEFAULTS_REASONS = [{
    "NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults",
    "NSPrivacyAccessedAPITypeReasons": ["CA92.1"],
}]
APP_API_REASONS = USER_DEFAULTS_REASONS
ACTIVITY_API_REASONS = []
# `--distribution` looks for these imported symbols (`nm -u`) in every executable and requires
# the matching category in that bundle's manifest, so a future caller cannot slip through.
# Limits: only symbols an executable imports are seen. Objective-C selectors sent through
# objc_msgSend (for example ProcessInfo.systemUptime, UITextInputMode.activeInputModes) and APIs
# reached inside a system framework are not, so a source review still has to cover those.
REQUIRED_REASON_SYMBOLS = {
    "NSPrivacyAccessedAPICategoryUserDefaults": (
        "_OBJC_CLASS_$_NSUserDefaults", "7SwiftUI10AppStorageV",
    ),
    "NSPrivacyAccessedAPICategoryFileTimestamp": (
        "_NSURLContentModificationDateKey", "_NSURLCreationDateKey",
        "_NSURLContentAccessDateKey", "_NSURLAttributeModificationDateKey",
        "_NSFileModificationDate", "_NSFileCreationDate", "contentModificationDate",
        "_getattrlist", "_fgetattrlist", "_getattrlistat", "_getattrlistbulk",
    ),
    "NSPrivacyAccessedAPICategorySystemBootTime": ("_mach_absolute_time",),
    "NSPrivacyAccessedAPICategoryDiskSpace": (
        "_statfs", "_statvfs", "_fstatfs", "_fstatvfs",
        "_NSURLVolumeAvailableCapacityKey", "_NSURLVolumeAvailableCapacityForImportantUsageKey",
        "_NSURLVolumeAvailableCapacityForOpportunisticUsageKey", "_NSURLVolumeTotalCapacityKey",
        "_NSFileSystemFreeSize", "_NSFileSystemSize",
    ),
    "NSPrivacyAccessedAPICategoryActiveKeyboards": ("_OBJC_CLASS_$_UITextInputMode",),
}
# Plain stat-family calls are also file-timestamp APIs; match them as whole symbols only.
FILE_STAT_SYMBOLS = {"_stat", "_fstat", "_lstat", "_fstatat", "_stat$INODE64", "_fstat$INODE64",
                     "_lstat$INODE64"}

APP_ID = "dev.raoufabedini.forma"
WATCH_ID = "dev.raoufabedini.forma.watchkitapp"
# What the iPhone app's manifest must declare: all linked to the member, App Functionality only,
# never tracking. Keep in step with ios/docs/app-store-submission.md (App Privacy answers).
APP_COLLECTED_TYPES = {
    "NSPrivacyCollectedDataTypeEmailAddress",
    "NSPrivacyCollectedDataTypeName",
    "NSPrivacyCollectedDataTypeHealth",
    "NSPrivacyCollectedDataTypeFitness",
    "NSPrivacyCollectedDataTypeOtherUserContent",
    "NSPrivacyCollectedDataTypeOtherDataTypes",
    "NSPrivacyCollectedDataTypeUserID",
}
APP_FUNCTIONALITY = ["NSPrivacyCollectedDataTypePurposeAppFunctionality"]


def check_extension(appex, api_reasons=()):
    """Shared checks: a WidgetKit extension on the 17.0 floor, a privacy manifest declaring exactly
    the expected required-reason APIs, and no database or Health linkage."""
    info = read_plist(appex / "Info.plist")
    name = appex.name
    require(info["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.widgetkit-extension",
            f"{name} is not a WidgetKit extension")
    require(info["MinimumOSVersion"] == "17.0", f"{name} must keep the iOS 17.0 floor")
    privacy = read_plist(appex / "PrivacyInfo.xcprivacy")
    require(privacy["NSPrivacyTracking"] is False, f"{name} privacy manifest must not declare tracking")
    require(privacy["NSPrivacyCollectedDataTypes"] == [], f"{name} must declare no collected data")
    require(privacy["NSPrivacyAccessedAPITypes"] == list(api_reasons),
            f"{name} must declare exactly these required-reason APIs: {list(api_reasons)}")
    links = subprocess.run(
        ["otool", "-L", str(appex / info["CFBundleExecutable"])],
        check=True, capture_output=True, text=True,
    ).stdout
    require("libsqlite3" not in links and "HealthKit.framework" not in links,
            f"{name} must not link SQLite or HealthKit")
    return info


def check_app_privacy(app):
    """The iPhone app declares the account data it collects and the reasons for linked APIs."""
    privacy = read_plist(app / "PrivacyInfo.xcprivacy")
    require(privacy.get("NSPrivacyTracking") is False, "The app privacy manifest must not declare tracking")
    require(privacy.get("NSPrivacyTrackingDomains") == [], "The app must declare no tracking domains")
    collected = privacy.get("NSPrivacyCollectedDataTypes", [])
    types = [entry.get("NSPrivacyCollectedDataType") for entry in collected]
    require(len(types) == len(set(types)), f"Duplicate collected data types: {types}")
    require(set(types) == APP_COLLECTED_TYPES,
            f"App collected data types changed: {sorted(types)}; update the App Privacy answers too")
    for entry in collected:
        kind = entry.get("NSPrivacyCollectedDataType")
        require(entry.get("NSPrivacyCollectedDataTypeLinked") is True, f"{kind} must be linked")
        require(entry.get("NSPrivacyCollectedDataTypeTracking") is False, f"{kind} must not be tracking")
        require(entry.get("NSPrivacyCollectedDataTypePurposes") == APP_FUNCTIONALITY,
                f"{kind} must be for App Functionality only")
    require(privacy.get("NSPrivacyAccessedAPITypes") == APP_API_REASONS,
            f"The app must declare exactly these required-reason APIs: {APP_API_REASONS}")


def check_watch(app, app_info):
    """The companion Watch app is embedded, names this iPhone app and ships a privacy manifest."""
    watch = app / "Watch/FORMAWatch.app"
    require(watch.is_dir(), "The Watch app is not embedded at Watch/FORMAWatch.app")
    info = read_plist(watch / "Info.plist")
    require(info.get("CFBundleIdentifier") == WATCH_ID, f"Watch bundle ID must be {WATCH_ID}")
    require(info.get("WKCompanionAppBundleIdentifier") == app_info.get("CFBundleIdentifier") == APP_ID,
            f"WKCompanionAppBundleIdentifier must be the iPhone app's bundle ID, {APP_ID}")
    require(info.get("WKApplication") is True, "The Watch app must be a single-target WKApplication")
    for key in ("NSHealthShareUsageDescription", "NSHealthUpdateUsageDescription"):
        require(str(info.get(key, "")).strip(), f"The Watch app needs a {key} purpose string")
    privacy_path = watch / "PrivacyInfo.xcprivacy"
    require(privacy_path.is_file(), "The Watch app must ship PrivacyInfo.xcprivacy")
    privacy = read_plist(privacy_path)
    require(privacy.get("NSPrivacyTracking") is False, "The Watch privacy manifest must not declare tracking")
    require(privacy.get("NSPrivacyTrackingDomains") == [], "The Watch app must declare no tracking domains")
    return watch, info


def check_versions(bundles):
    """App Store Connect rejects an upload whose embedded bundles disagree on version or build."""
    versions = {
        name: (info.get("CFBundleShortVersionString"), info.get("CFBundleVersion"))
        for name, info in bundles.items()
    }
    for name, (short, build) in versions.items():
        require(short and build and "$(" not in short + build, f"{name} has an unresolved version: {short} ({build})")
    require(len(set(versions.values())) == 1, f"Bundle versions and builds must match: {versions}")
    return next(iter(versions.values()))


def check_distribution(signed):
    """A distribution build must not be debuggable."""
    for name, values in signed.items():
        require(values.get("get-task-allow") is not True,
                f"{name} carries get-task-allow; this is not a distribution build")


def required_reason_categories(executable):
    """Required-reason API categories whose symbols this executable imports."""
    imported = subprocess.run(
        ["nm", "-u", str(executable)], check=True, capture_output=True, text=True,
    ).stdout.split()
    found = {
        category
        for category, symbols in REQUIRED_REASON_SYMBOLS.items()
        if any(pattern in name for name in imported for pattern in symbols)
    }
    if FILE_STAT_SYMBOLS.intersection(imported):
        found.add("NSPrivacyAccessedAPICategoryFileTimestamp")
    return found


def check_required_reasons(bundles):
    """Every executable that imports a required-reason API must declare its category (ITMS-91053)."""
    report = {}
    for bundle in bundles:
        info = read_plist(bundle / "Info.plist")
        found = required_reason_categories(bundle / info["CFBundleExecutable"])
        declared = {
            entry.get("NSPrivacyAccessedAPIType")
            for entry in read_plist(bundle / "PrivacyInfo.xcprivacy").get("NSPrivacyAccessedAPITypes", [])
            if entry.get("NSPrivacyAccessedAPITypeReasons")
        }
        missing = sorted(found - declared)
        require(not missing, f"{bundle.name} imports required-reason APIs it does not declare: {missing}")
        report[bundle.name] = sorted(found)
    return report


def main():
    arguments = sys.argv[1:]
    distribution = "--distribution" in arguments
    paths = [argument for argument in arguments if argument != "--distribution"]
    if len(paths) != 1 or len(arguments) - len(paths) > 1:
        raise ValueError(
            "Usage: python3 scripts/check-ios-widget-bundle.py /path/FORMA.app [--distribution]")
    app = pathlib.Path(paths[0])
    app_info = read_plist(app / "Info.plist")
    require(app_info.get("CFBundleIdentifier") == APP_ID, f"App bundle ID must be {APP_ID}")
    widget = app / "PlugIns/FORMAWidgets.appex"
    activity = app / "PlugIns/FORMAWorkoutActivity.appex"
    info = check_extension(widget, WIDGET_API_REASONS)
    activity_info = check_extension(activity, ACTIVITY_API_REASONS)
    require(info["CFBundleIdentifier"] == "dev.raoufabedini.forma.widgets",
            "The widget extension bundle ID changed")
    require(activity_info["CFBundleIdentifier"] == "dev.raoufabedini.forma.workoutactivity",
            "The Live Activity extension bundle ID changed")
    check_app_privacy(app)
    watch, watch_info = check_watch(app, app_info)
    version = check_versions({
        "FORMA.app": app_info, "FORMAWatch.app": watch_info,
        "FORMAWidgets.appex": info, "FORMAWorkoutActivity.appex": activity_info,
    })
    check_link_contract(app_info)
    check_widget_declaration(info)
    check_widget_declaration(activity_info)
    check_live_activity(app_info)
    group = "group.dev.raoufabedini.forma"
    app_signed = entitlements(app)
    require(group in app_signed["com.apple.security.application-groups"],
            "The app must carry the shared App Group")
    require(app_signed.get("com.apple.developer.healthkit") is True, "The app must carry HealthKit")
    signed = entitlements(widget)
    require(signed["com.apple.security.application-groups"] == [group],
            "The widget must carry only the shared App Group")
    require(signed["com.apple.developer.default-data-protection"] == "NSFileProtectionComplete",
            "The widget must use Complete data protection")
    require("com.apple.developer.healthkit" not in signed, "The widget must not carry HealthKit")
    # The Live Activity must run while the iPhone is locked: no Complete protection, and with no
    # App Group it cannot read the widget's snapshot even if code to do so were added.
    activity_signed = entitlements(activity, expects_group=False)
    for key in (
        "com.apple.security.application-groups",
        "com.apple.developer.default-data-protection",
        "com.apple.developer.healthkit",
    ):
        require(key not in activity_signed, f"The Live Activity extension must not carry {key}")
    watch_signed = entitlements(watch, expects_group=False)
    require(watch_signed.get("com.apple.developer.healthkit") is True, "The Watch app must carry HealthKit")
    if distribution:
        reasons = check_required_reasons([app, watch, widget, activity])
        check_distribution({
            "FORMA.app": app_signed, "FORMAWatch.app": watch_signed,
            "FORMAWidgets.appex": signed, "FORMAWorkoutActivity.appex": activity_signed,
        })
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
    print(json.dumps({"extensions": [info["CFBundleIdentifier"], activity_info["CFBundleIdentifier"]],
                      "watch_app": watch_info["CFBundleIdentifier"], "version": "%s (%s)" % version,
                      "minimum_iOS": "17.0", "protected_group": "widgets only",
                      "live_activity_unprotected": True, "no_database_or_health_link": True,
                      "privacy_manifests": "app, Watch, widget, Live Activity",
                      "distribution": ({"get_task_allow": "absent",
                                       "imported_required_reason_apis_declared": reasons}
                                      if distribution else "not checked"),
                      "embedded_signature": "verified", "link_scheme": "forma",
                      "families": sorted(FAMILIES), "live_activity": "local, own extension, linked"},
                     indent=2))


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, TypeError, CheckFailure, ExpatError,
            subprocess.CalledProcessError) as error:
        raise SystemExit(f"Widget bundle validation failed: {error}") from error
