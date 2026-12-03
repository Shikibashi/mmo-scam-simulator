#!/usr/bin/env python3
"""Verify Steam package file shape and report which gameplay frames exist."""

import argparse
import csv
from pathlib import Path

from PIL import Image

from export_achievements import read_catalog
from export_graphics import STORE

DIRECTORY = Path(__file__).resolve().parent
SCREENSHOTS = ("books", "roadmap", "dossier", "internet", "reckoning")
GRAPHICS = {
    **STORE,
    "library-hero.png": (3840, 1240),
    "shortcut-icon.png": (512, 512),
    "app-icon.jpg": (184, 184),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def csv_rows(filename):
    with (DIRECTORY / "achievements" / filename).open(encoding="utf-8", newline="") as file:
        return list(csv.DictReader(file))


def verify_image(path, size):
    with Image.open(path) as file:
        require(file.size == size, f"{path.name}: {file.size} instead of {size}")
        file.load()


def verify_achievements():
    rows = read_catalog()
    definitions = csv_rows("achievements-definitions.csv")
    translations = csv_rows("achievements-localization.csv")
    require(len(rows) == 20, "Expected 20 achievement definitions in the game catalog")
    require([row["api_name"] for row in definitions] == [row["id"] for row in rows],
            "Steam achievement keys differ from the game catalog")
    require(len(translations) == len(rows) * 2, "Expected a name and description per achievement")
    localized = {(row["api_name"], row["field"]): row["english"] for row in translations}
    for definition, row in zip(definitions, rows, strict=True):
        for field in ("name", "description"):
            require(localized.get((row["id"], field)) == row[field],
                    f"{row['id']}: localized {field} differs from the game catalog")
        require(definition["spoiler"] == str(row["hidden"]).lower(), f"{row['id']}: spoiler flag differs")
        for state in ("ACHIEVED", "UNACHIEVED"):
            verify_image(DIRECTORY / "achievements" / f"{row['id']}_{state}.png", (256, 256))


def verify_graphics():
    for filename, size in GRAPHICS.items():
        verify_image(DIRECTORY / "graphics" / filename, size)
    with Image.open(DIRECTORY / "graphics" / "library-logo.png") as file:
        require(file.width == 1280 and "A" in file.getbands(), "Expected a 1280px transparent library logo")
        alpha = file.getchannel("A")
        require(alpha.getextrema() == (0, 255), "Library logo has no transparent or opaque pixels")


def verify_copy():
    for filename in ("full-game.md", "demo.md"):
        document = (DIRECTORY / filename).read_text(encoding="utf-8")
        short = document.split("## Short description\n\n", maxsplit=1)[1].split("\n\n", maxsplit=1)[0]
        require(0 < len(short) <= 300, f"{filename}: short description must be 1 to 300 characters")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--require-screenshots", action="store_true")
    args = parser.parse_args()
    verify_achievements()
    verify_graphics()
    verify_copy()
    pending = []
    for name in SCREENSHOTS:
        path = DIRECTORY / "screenshots" / f"{name}.png"
        if path.exists():
            verify_image(path, (1920, 1080))
        else:
            pending.append(name)
    print("Verified 20 achievement definitions, 40 icons, ten Steam graphics, and both short descriptions")
    if pending:
        print(f"Gameplay captures pending: {', '.join(pending)}")
    if args.require_screenshots:
        require(not pending, f"Missing {len(pending)} gameplay captures")
        print("Verified five screenshot files at 1920 × 1080")


if __name__ == "__main__":
    main()
