#!/usr/bin/env python3
"""Bring the website's exercise media and display font into the native app.

Run from the repository root on macOS (it uses `sips` and fontTools):

    python3 scripts/build-ios-media.py          # regenerate
    python3 scripts/build-ios-media.py --check  # fail on drift, never write

Generated paths (do not hand-edit):

    ios/FORMA/Media/media.json          what the app reads: per exercise, its
                                        sheet, crop and caption; demos; credits
    ios/FORMA/Media/sheets/*.heic       the web's original illustration sheets,
                                        full resolution, as HEIC
    ios/FORMA/Media/demos/*.mp4, *.jpg  selected native demo clips and posters
    ios/FORMA/Media/animations/*.mp4    the web's animated SVG demonstrations,
                                        recorded frame by frame (see
                                        scripts/render-ios-animations.mjs), and
             *.heic                     their still start poses
    ios/FORMA/Media/photos/*.heic       the web's hero photo and its three
                                        routine photos, split from one strip
    ios/FORMA/Resources/Fonts/*.ttf     the web's display font, from its WOFF2

The web catalogues (src/catalog/media.json, demos.json) stay authoritative.
Native demos use a subset of their sources. Review unexpected files in the
bundled demos folder manually before regenerating.
The manifest is deterministic and checked in CI. HEIC encoding varies by
macOS release. The read-only check verifies each sheet's dimensions, source
checksum and generation stamp without re-encoding the image.
"""

from __future__ import annotations

import hashlib
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PUBLIC = ROOT / "public"
MEDIA = ROOT / "ios" / "FORMA" / "Media"
FONTS = ROOT / "ios" / "FORMA" / "Resources" / "Fonts"
# Which source each generated file was made from. Kept outside the bundled
# folder: it is build bookkeeping, not app data.
STAMPS = ROOT / "ios" / "media-sources.json"
# Keep unapproved source footage and posters out of the native distribution.
# New sources need an explicit decision before inclusion in the app.
NATIVE_DEMO_SOURCES = frozenset({"cdc", "us-army"})
# HEIC quality. 0.5 keeps a 1536x1024 sheet near 90 KB, against 1.9 MB as PNG,
# with no visible loss at the sizes the guide shows a cell.
HEIC_QUALITY = "50"
# The legacy routine strip remains available for existing saved image indexes.
ROUTINE_PHOTO_FOCUS = [0.30, 0.57, 0.35]
FONT_SOURCES = {
    # web file -> (bundled file, licence copied beside it)
    "barlow-condensed-700.woff2": ("BarlowCondensed-Bold.ttf", "barlowcondensed-OFL.txt"),
}


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def public_file(src: str) -> Path:
    return PUBLIC / src.split("?", 1)[0].lstrip("/")


def manifest() -> tuple[dict, dict[str, Path], dict[str, Path]]:
    media = json.loads((ROOT / "src/catalog/media.json").read_text())
    demos = json.loads((ROOT / "src/catalog/demos.json").read_text())

    sheet_files: dict[str, Path] = {}
    sheets: dict[str, dict] = {}
    for asset in media["assets"].values():
        source = public_file(asset["src"])
        name = source.stem
        if name not in sheets:
            sheet_files[name] = source
            sheets[name] = {
                "width": asset["width"],
                "height": asset["height"],
                "sha256": asset["sha256"],
            }

    images: dict[str, dict] = {}
    for exercise_id in sorted(media["exercises"]):
        entry = media["exercises"][exercise_id]
        asset = media["assets"][entry["assetId"]]
        region = asset["region"]
        bounds = region.get("bounds") or {
            "x": region["column"] * asset["width"] / region["columns"],
            "y": region["row"] * asset["height"] / region["rows"],
            "width": asset["width"] / region["columns"],
            "height": asset["height"] / region["rows"],
        }
        images[exercise_id] = {
            "sheet": public_file(asset["src"]).stem,
            "x": round(bounds["x"], 2),
            "y": round(bounds["y"], 2),
            "width": round(bounds["width"], 2),
            "height": round(bounds["height"], 2),
            "title": asset["title"],
            "equipment": "equipment" in asset["kind"],
            "caption": entry.get("caption", ""),
        }

    clip_files: dict[str, Path] = {}
    clips: dict[str, dict] = {}
    for clip_id in sorted(demos["clips"]):
        clip = demos["clips"][clip_id]
        if clip["sourceId"] not in NATIVE_DEMO_SOURCES:
            continue
        for field, extension in (("src", "mp4"), ("poster", "jpg")):
            name = f"{clip_id}.{extension}"
            source = public_file(clip[field])
            if Path(name).name != name or source != PUBLIC / "exercise-demos" / name:
                raise ValueError(f"Unexpected {field} path for native demo {clip_id!r}")
            clip_files[name] = source
        clips[clip_id] = {
            "width": clip["width"],
            "height": clip["height"],
            "source": clip["sourceId"],
            "title": clip["title"],
            "author": clip.get("author", ""),
            "url": clip.get("url", ""),
            "sha256": clip["sha256"],
        }
    demo_exercises = {
        exercise_id: {"clip": entry["clipId"], "caption": entry.get("caption", "")}
        for exercise_id, entry in sorted(demos["exercises"].items())
        if entry["clipId"] in clips
    }
    sources = {clip["source"] for clip in clips.values()}

    animations_catalog = json.loads((ROOT / "src/catalog/animations.json").read_text())
    for exercise_id, animation in animations_catalog.items():
        # These keys become output filenames. Only use original local drawings
        # with a matching reduced-motion pose and a bounded render duration.
        src = animation["src"]
        if (
            not re.fullmatch(r"[a-z0-9-]+", exercise_id)
            or not re.fullmatch(r"/exercise-animations/[a-z0-9-]+\.svg", src)
            or animation["still"] != src.removesuffix(".svg") + "-still.svg"
            or not 0 < animation["seconds"] <= 30
        ):
            raise ValueError(f"Unexpected animation record for {exercise_id!r}")
        for path in (public_file(src), public_file(animation["still"])):
            if path.is_symlink() or path.resolve().parent != PUBLIC / "exercise-animations":
                raise ValueError(f"Unexpected animation source for {exercise_id!r}")
        steps = animation["steps"]
        if not isinstance(steps, list) or not 2 <= len(steps) <= 12:
            raise ValueError(f"Invalid study sequence for {exercise_id}")
        previous = -1
        for index, step in enumerate(steps):
            name = f"{exercise_id}-{index}.png"
            source = PUBLIC / "exercise-steps" / name
            if (
                step["src"] != f"/exercise-steps/{name}"
                or not isinstance(step["cue"], str)
                or not 0 < len(step["cue"].strip()) <= 140
                or not 0 <= step["time"] < animation["seconds"]
                or step["time"] <= previous
                or source.resolve() != source
                or not source.is_file()
            ):
                raise ValueError(f"Missing or invalid study pose: {name}")
            previous = step["time"]
    animations = {
        exercise_id: {
            "seconds": entry["seconds"],
            "description": entry["description"],
            "steps": [step["cue"] for step in entry["steps"]],
            "width": 960,
            "height": 720,
            "sha256": hashlib.sha256(
                public_file(entry["src"]).read_bytes() + public_file(entry["still"]).read_bytes()
            ).hexdigest(),
        }
        for exercise_id, entry in sorted(animations_catalog.items())
    }
    photos = {
        "hero": {"file": "training-hero", "sha256": sha256(PUBLIC / "images/training-hero.webp")},
        "routines": [
            {"file": f"routine-{index}", "focusY": focus}
            for index, focus in enumerate(ROUTINE_PHOTO_FOCUS)
        ],
        "routinesSha256": sha256(PUBLIC / "images/routine-photos.webp"),
    }

    document = {
        "schemaVersion": 1,
        "generatedFrom": [
            "src/catalog/media.json", "src/catalog/demos.json", "src/catalog/animations.json",
            "public/images/training-hero.webp", "public/images/routine-photos.webp",
        ],
        "sheets": dict(sorted(sheets.items())),
        "images": images,
        "clips": clips,
        "demos": demo_exercises,
        "sources": {key: demos["sources"][key] for key in sorted(sources)},
        "animations": animations,
        "photos": photos,
    }
    return document, sheet_files, clip_files


def pixel_size(path: Path) -> tuple[int, int]:
    output = subprocess.run(
        ["sips", "-g", "pixelWidth", "-g", "pixelHeight", str(path)],
        check=True, capture_output=True, text=True,
    ).stdout
    values = [int(line.split(":")[1]) for line in output.splitlines() if "pixel" in line]
    return values[0], values[1]


def convert_font(source: Path, target: Path) -> None:
    from fontTools.ttLib import TTFont

    font = TTFont(source, recalcTimestamp=False)
    font.flavor = None
    font.save(target)


def build(check: bool) -> int:
    document, sheet_files, clip_files = manifest()
    text = json.dumps(document, indent=2, ensure_ascii=False) + "\n"
    target = MEDIA / "media.json"
    problems: list[str] = []
    stamps = json.loads(STAMPS.read_text()) if STAMPS.exists() else {}

    # Xcode copies the entire folder, including files omitted from the index.
    # Never overwrite a symlink or remove unrecognised files during regeneration.
    animation_files = {
        f"{exercise_id}.{ext}"
        for exercise_id in document["animations"]
        for ext in ("mp4", "heic")
    }
    study_files = {
        f"{exercise_id}-{index}.heic": PUBLIC / "exercise-steps" / f"{exercise_id}-{index}.png"
        for exercise_id, entry in document["animations"].items()
        for index in range(len(entry["steps"]))
    }
    for folder, allowed in (
        ("demos", set(clip_files)), ("animations", animation_files), ("steps", set(study_files)),
    ):
        directory = MEDIA / folder
        if directory.is_symlink() or (directory.exists() and not directory.is_dir()):
            problems.append(f"Expected a directory at {directory.relative_to(ROOT)}")
            continue
        if directory.is_dir():
            for item in sorted(directory.iterdir()):
                if item.name not in allowed or item.is_symlink() or not item.is_file():
                    problems.append(f"Unexpected native {folder} file: {item.relative_to(ROOT)}")
    if problems:
        for problem in problems:
            print(problem, file=sys.stderr)
        return 1

    if check:
        if not target.exists() or target.read_text() != text:
            problems.append(f"{target.relative_to(ROOT)} is out of date")
        for name, meta in document["sheets"].items():
            source = sheet_files[name]
            sheet = MEDIA / "sheets" / f"{name}.heic"
            if not source.is_file() or sha256(source) != meta["sha256"]:
                problems.append(f"{source.relative_to(ROOT)} does not match its catalogue checksum")
            if stamps.get(name) != meta["sha256"]:
                problems.append(f"{sheet.relative_to(ROOT)} was generated from an older source")
            if not sheet.exists():
                problems.append(f"missing {sheet.relative_to(ROOT)}")
            elif pixel_size(sheet) != (meta["width"], meta["height"]):
                problems.append(f"{sheet.relative_to(ROOT)} is not {meta['width']}x{meta['height']}")
        for name, source in clip_files.items():
            copy = MEDIA / "demos" / name
            if not copy.exists() or sha256(copy) != sha256(source):
                problems.append(f"{copy.relative_to(ROOT)} differs from {source.relative_to(ROOT)}")
        for web, (bundled, licence) in FONT_SOURCES.items():
            for name in (bundled, licence):
                if not (FONTS / name).exists():
                    problems.append(f"missing {(FONTS / name).relative_to(ROOT)}")
        for exercise_id, meta in document["animations"].items():
            for ext in ("mp4", "heic"):
                if not (MEDIA / "animations" / f"{exercise_id}.{ext}").exists():
                    problems.append(f"missing Media/animations/{exercise_id}.{ext}")
            if stamps.get(f"animation:{exercise_id}") != meta["sha256"]:
                problems.append(f"Media/animations/{exercise_id} was recorded from an older SVG")
        for name, source in study_files.items():
            pose = MEDIA / "steps" / name
            if not pose.is_file() or stamps.get(f"step:{name}") != sha256(source):
                problems.append(f"Missing or outdated study pose: {name}")
        photo_names = [document["photos"]["hero"]["file"]] + [
            photo["file"] for photo in document["photos"]["routines"]
        ]
        for name in photo_names:
            if not (MEDIA / "photos" / f"{name}.heic").exists():
                problems.append(f"missing Media/photos/{name}.heic")
        if stamps.get("photo:training-hero") != document["photos"]["hero"]["sha256"] or stamps.get(
            "photo:routines"
        ) != document["photos"]["routinesSha256"]:
            problems.append("Media/photos were made from older web photos")
        for problem in problems:
            print(problem, file=sys.stderr)
        return 1 if problems else 0

    (MEDIA / "sheets").mkdir(parents=True, exist_ok=True)
    (MEDIA / "demos").mkdir(parents=True, exist_ok=True)
    FONTS.mkdir(parents=True, exist_ok=True)

    # Re-encode a sheet only when its source changed, so unchanged sheets keep
    # their bytes and the diff shows real media changes only.
    stamps_path = STAMPS
    with tempfile.TemporaryDirectory() as scratch:
        for name, source in sorted(sheet_files.items()):
            sheet = MEDIA / "sheets" / f"{name}.heic"
            digest = document["sheets"][name]["sha256"]
            if sha256(source) != digest:
                raise SystemExit(f"{source} does not match its catalogue checksum")
            if sheet.exists() and stamps.get(name) == digest:
                continue
            temporary = Path(scratch) / f"{name}.heic"
            subprocess.run(
                ["sips", "-s", "format", "heic", "-s", "formatOptions", HEIC_QUALITY,
                 str(source), "--out", str(temporary)],
                check=True, capture_output=True,
            )
            shutil.move(temporary, sheet)
            stamps[name] = digest
    for stale in (MEDIA / "sheets").glob("*.heic"):
        if stale.stem not in sheet_files:
            stale.unlink()
            stamps.pop(stale.stem, None)

    # Animations: re-record only those whose SVG changed (about 4 s each).
    (MEDIA / "animations").mkdir(parents=True, exist_ok=True)
    pending = [
        exercise_id
        for exercise_id, meta in document["animations"].items()
        if stamps.get(f"animation:{exercise_id}") != meta["sha256"]
        or not (MEDIA / "animations" / f"{exercise_id}.mp4").exists()
        or not (MEDIA / "animations" / f"{exercise_id}.heic").exists()
    ]
    if pending:
        with tempfile.TemporaryDirectory() as scratch:
            subprocess.run(
                ["node", str(ROOT / "scripts/render-ios-animations.mjs"), scratch, *pending],
                check=True,
            )
            for exercise_id in pending:
                shutil.move(Path(scratch) / f"{exercise_id}.mp4",
                            MEDIA / "animations" / f"{exercise_id}.mp4")
                subprocess.run(
                    ["sips", "-s", "format", "heic", "-s", "formatOptions", HEIC_QUALITY,
                     str(Path(scratch) / f"{exercise_id}.png"),
                     "--out", str(MEDIA / "animations" / f"{exercise_id}.heic")],
                    check=True, capture_output=True,
                )
                stamps[f"animation:{exercise_id}"] = document["animations"][exercise_id]["sha256"]

    # Poses decode independently. A paused guide needs only a single bitmap,
    # including when the full motion player has never been mounted.
    steps_dir = MEDIA / "steps"
    steps_dir.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as scratch:
        for name, source in study_files.items():
            digest = sha256(source)
            if stamps.get(f"step:{name}") == digest and (steps_dir / name).exists():
                continue
            draft = Path(scratch) / name
            subprocess.run(
                ["sips", "-s", "format", "heic", "-s", "formatOptions", "74",
                 str(source), "--out", str(draft)],
                check=True, capture_output=True,
            )
            if pixel_size(draft) != (960, 576):
                raise ValueError(f"Unexpected study pose size for {name}")
            shutil.move(draft, steps_dir / name)
            stamps[f"step:{name}"] = digest

    # Photos: the hero as it is; the routine strip cut into its three panels.
    photos_dir = MEDIA / "photos"
    photos_dir.mkdir(parents=True, exist_ok=True)
    hero = document["photos"]["hero"]
    if stamps.get("photo:training-hero") != hero["sha256"]:
        subprocess.run(
            ["sips", "-s", "format", "heic", "-s", "formatOptions", HEIC_QUALITY,
             str(PUBLIC / "images/training-hero.webp"), "--out", str(photos_dir / "training-hero.heic")],
            check=True, capture_output=True,
        )
        stamps["photo:training-hero"] = hero["sha256"]
    if stamps.get("photo:routines") != document["photos"]["routinesSha256"]:
        width, height = pixel_size(PUBLIC / "images/routine-photos.webp")
        panel = width // 3
        with tempfile.TemporaryDirectory() as scratch:
            strip = Path(scratch) / "strip.png"
            subprocess.run(["sips", "-s", "format", "png", str(PUBLIC / "images/routine-photos.webp"),
                            "--out", str(strip)], check=True, capture_output=True)
            from PIL import Image  # sips crops around the centre, not from a corner

            with Image.open(strip) as whole:
                for index, photo in enumerate(document["photos"]["routines"]):
                    part = Path(scratch) / f"{index}.png"
                    whole.crop((index * panel, 0, (index + 1) * panel, height)).save(part)
                    subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", HEIC_QUALITY,
                                    str(part), "--out", str(photos_dir / f"{photo['file']}.heic")],
                                   check=True, capture_output=True)
        stamps["photo:routines"] = document["photos"]["routinesSha256"]

    stamps_path.write_text(json.dumps(dict(sorted(stamps.items())), indent=2) + "\n")

    for name, source in clip_files.items():
        copy = MEDIA / "demos" / name
        if not copy.exists() or sha256(copy) != sha256(source):
            shutil.copyfile(source, copy)

    for web, (bundled, licence) in FONT_SOURCES.items():
        convert_font(PUBLIC / "fonts" / web, FONTS / bundled)
        shutil.copyfile(PUBLIC / "fonts" / licence, FONTS / licence)

    target.write_text(text)
    return 0


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--check"]):
        sys.exit("Usage: python3 scripts/build-ios-media.py [--check]")
    try:
        sys.exit(build("--check" in sys.argv[1:]))
    except (OSError, ValueError, TypeError, KeyError, subprocess.CalledProcessError) as error:
        sys.exit(f"Native media processing failed: {error}")
