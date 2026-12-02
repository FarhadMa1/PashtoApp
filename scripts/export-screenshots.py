#!/usr/bin/env python3
"""Copy the screenshot PNGs into one flat directory.

Reads an xcresulttool attachment manifest when one is present, and also
picks up PNGs that the test wrote under their final names.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import sys

SCREENS = (
    "home",
    "home-new-categories",
    "numbers-learn",
    "family",
    "learn",
    "learn-list",
    "learn-list-numbers",
    "learn-list-travel",
    "learn-list-daily-routine",
    "quiz",
    "celebration",
    "word-of-the-day",
    "tabs",
    "profile",
    "speak",
    "reset",
)
VARIANTS = ("light", "dark", "xl")
# Bold Text is the light Greetings list. The long Time word is XL only.
# The Food note is XL (top, the note, and the lower tips) and light.
# The plain note has no letter.
EXTRA = [
    "learn-list-bold-light.png",
    "learn-list-time-xl.png",
    "learn-list-family-light.png",
    "learn-list-family-xl.png",
    "notes-learn-xl-top.png",
    "notes-learn-xl.png",
    "notes-learn-xl-2.png",
    "notes-learn-light.png",
    "notes-plain-xl.png",
    "chi-shay-light.png",
    "food-drinks-learn-light.png",
    "category-overview-light-iphone-se.png",
    "category-overview-dark-iphone-se.png",
    "category-overview-xl-iphone-se.png",
    "category-overview-light-iphone-pro-max.png",
    "category-overview-dark-iphone-pro-max.png",
    "category-overview-xl-iphone-pro-max.png",
    "home-new-categories-xl-daily-routine.png",
    "home-cards-b-se-light.png",
    "home-cards-b-se-dark.png",
    "home-cards-b-se-xl.png",
    "home-cards-b-se-xl-transport.png",
    "home-cards-b-promax-light.png",
    "home-cards-b-promax-dark.png",
    "home-cards-b-promax-xl.png",
    "home-level2-cat12-13-iphone-se-light.png",
    "home-level2-cat12-13-iphone-se-dark.png",
    "home-level2-cat12-13-iphone-se-xl.png",
    "home-level2-cat12-13-iphone-pro-max-light.png",
    "home-level2-cat12-13-iphone-pro-max-dark.png",
    "home-level2-cat12-13-iphone-pro-max-xl.png",
    "learn-list-home-household-iphone-se-light.png",
    "learn-list-home-household-iphone-se-dark.png",
    "learn-list-home-household-iphone-se-xl.png",
    "learn-list-home-household-iphone-pro-max-light.png",
    "learn-list-home-household-iphone-pro-max-dark.png",
    "learn-list-home-household-iphone-pro-max-xl.png",
    "learn-list-shopping-money-iphone-se-light.png",
    "learn-list-shopping-money-iphone-se-dark.png",
    "learn-list-shopping-money-iphone-se-xl.png",
    "learn-list-shopping-money-iphone-pro-max-light.png",
    "learn-list-shopping-money-iphone-pro-max-dark.png",
    "learn-list-shopping-money-iphone-pro-max-xl.png",
    "learn-list-longest-title-iphone-se-light.png",
]
SAVED = [
    "learn-saved-row-iphone-se-light.png",
    "learn-saved-row-iphone-se-dark.png",
    "learn-saved-row-iphone-se-xl.png",
    "learn-saved-row-iphone-pro-max-light.png",
    "learn-saved-row-iphone-pro-max-dark.png",
    "learn-saved-row-iphone-pro-max-xl.png",
    "saved-list-iphone-se-light.png",
    "saved-list-iphone-se-dark.png",
    "saved-list-iphone-se-xl.png",
    "saved-list-iphone-pro-max-light.png",
    "saved-list-iphone-pro-max-dark.png",
    "saved-list-iphone-pro-max-xl.png",
    "saved-empty-iphone-se-light.png",
    "saved-empty-iphone-se-dark.png",
    "saved-empty-iphone-se-xl.png",
    "saved-empty-iphone-pro-max-light.png",
    "saved-empty-iphone-pro-max-dark.png",
    "saved-empty-iphone-pro-max-xl.png",
    "saved-row-expanded-iphone-se-light.png",
    "saved-row-expanded-iphone-se-dark.png",
    "saved-row-expanded-iphone-se-xl.png",
    "saved-row-expanded-iphone-pro-max-light.png",
    "saved-row-expanded-iphone-pro-max-dark.png",
    "saved-row-expanded-iphone-pro-max-xl.png",
    "home-continue-iphone-se-light.png",
    "home-continue-iphone-se-dark.png",
    "home-continue-iphone-se-xl.png",
    "home-continue-iphone-pro-max-light.png",
    "home-continue-iphone-pro-max-dark.png",
    "home-continue-iphone-pro-max-xl.png",
]
AUDIO = [
    f"audio-{screen}-{device}-{variant}.png"
    for screen in ("learn-playing", "saved-list", "daily-word")
    for device in ("iphone-se", "iphone-pro-max")
    for variant in VARIANTS
]
WORD_ROWS = [
    f"word-row-{kind}-{device}-{variant}.png"
    for kind in ("both", "pronunciation", "save", "saved")
    for device in ("iphone-se", "iphone-pro-max")
    for variant in VARIANTS
]
EXPECTED = [f"{screen}-{variant}.png" for screen in SCREENS for variant in VARIANTS] + EXTRA + SAVED + AUDIO + WORD_ROWS
PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
MIN_BYTES = 20_000


def canonical(name: str) -> str | None:
    base = os.path.basename(name).strip()
    if not base:
        return None
    root, ext = os.path.splitext(base)
    if ext.lower() != ".png":
        root = base
    expected = {item[:-4] for item in EXPECTED}
    if root not in expected:
        # xcresulttool appends "_0_<uuid>" to the attachment name.
        root = re.sub(r"_\d+_[0-9A-Fa-f-]{36}$", "", root)
    if root not in expected:
        return None
    return root + ".png"


def load_manifest(path: str) -> list[tuple[str, str]]:
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    found: list[tuple[str, str]] = []

    def walk(node: object) -> None:
        if isinstance(node, dict):
            exported = node.get("exportedFileName")
            human = node.get("suggestedHumanReadableName") or node.get("name")
            if isinstance(exported, str) and isinstance(human, str):
                found.append((exported, human))
            for value in node.values():
                walk(value)
        elif isinstance(node, list):
            for value in node:
                walk(value)

    walk(data)
    return found


def find_file(staging: str, exported: str) -> str | None:
    direct = os.path.join(staging, exported)
    if os.path.isfile(direct):
        return direct
    for root, _dirs, files in os.walk(staging):
        if exported in files:
            return os.path.join(root, exported)
    return None


def copy_png(source: str, dest: str) -> None:
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    shutil.copy2(source, dest)


def valid_png(path: str) -> str | None:
    if not os.path.isfile(path):
        return "missing"
    size = os.path.getsize(path)
    if size < MIN_BYTES:
        return f"too small ({size} bytes)"
    with open(path, "rb") as handle:
        if handle.read(len(PNG_MAGIC)) != PNG_MAGIC:
            return "not a PNG"
    return None


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True)
    parser.add_argument("--manifest-root", action="append", default=[])
    parser.add_argument("--scan", action="append", default=[])
    args = parser.parse_args()

    output = args.output
    os.makedirs(output, exist_ok=True)
    copied: dict[str, str] = {}

    for root in args.scan:
        if not os.path.isdir(root):
            print(f"scan skipped, not a directory: {root}", file=sys.stderr)
            continue
        for dirpath, _dirs, files in os.walk(root):
            for name in files:
                target = canonical(name)
                if target is None or target in copied:
                    continue
                source = os.path.join(dirpath, name)
                dest = os.path.join(output, target)
                copy_png(source, dest)
                copied[target] = source

    manifests: list[str] = []
    for root in args.manifest_root:
        direct = os.path.join(root, "manifest.json")
        if os.path.isfile(direct):
            manifests.append(direct)
        if os.path.isdir(root):
            for dirpath, _dirs, files in os.walk(root):
                if "manifest.json" in files:
                    path = os.path.join(dirpath, "manifest.json")
                    if path not in manifests:
                        manifests.append(path)
    if args.manifest_root and not manifests:
        print("no manifest.json under the attachment export", file=sys.stderr)

    for manifest in manifests:
        root = os.path.dirname(manifest)
        for exported, human in load_manifest(manifest):
            target = canonical(human)
            if target is None or target in copied:
                continue
            source = find_file(root, exported)
            if source is None:
                print(f"manifest entry {exported} was not exported", file=sys.stderr)
                continue
            dest = os.path.join(output, target)
            copy_png(source, dest)
            copied[target] = source

    missing = []
    for name in EXPECTED:
        path = os.path.join(output, name)
        problem = valid_png(path)
        if problem is None:
            print(f"ok {name} {os.path.getsize(path)}")
        else:
            missing.append(f"{name}: {problem}")
            print(f"bad {name}: {problem}", file=sys.stderr)

    if missing:
        print(f"{len(missing)} screenshot(s) missing or unusable", file=sys.stderr)
        return 1
    if len(copied) != len(EXPECTED):
        print(f"expected to copy {len(EXPECTED)} files, copied {len(copied)}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
