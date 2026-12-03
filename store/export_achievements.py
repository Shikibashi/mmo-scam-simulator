#!/usr/bin/env python3
"""Generate the Steamworks upload files from the game's achievement catalog."""

import csv
import json
import re
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "store" / "achievements"
CATALOG = ROOT / "content" / "achievements.json"

INK = "#101C1C"
TEAL = "#254846"
PAPER = "#F5E8CD"
ORANGE = "#FF854B"
MINT = "#76C9B4"

# Coordinates are in the final 256px square. Paths stay legible at small sizes.
STROKES = {
    "calendar": [[(75, 85), (181, 85), (181, 176), (75, 176), (75, 85)],
                 [(75, 111), (181, 111)], [(99, 74), (99, 96)], [(156, 74), (156, 96)],
                 [(102, 146), (120, 160), (154, 133)]],
    "pledge": [[(83, 70), (151, 70), (177, 96), (177, 183), (83, 183), (83, 70)],
               [(151, 70), (151, 96), (177, 96)], [(101, 119), (151, 119)],
               [(102, 157), (122, 139), (134, 152), (152, 139)]],
    "package": [[(74, 106), (127, 76), (182, 106), (182, 157), (127, 186),
                 (74, 157), (74, 106), (127, 136), (182, 106)],
                [(127, 136), (127, 186)], [(101, 91), (153, 122)]],
    "refund": [[(95, 92), (69, 119), (95, 146)], [(70, 119), (163, 119), (182, 136),
               (182, 154), (164, 172), (117, 172)]],
    "badge": [[(79, 92), (177, 92), (177, 178), (79, 178), (79, 92)],
              [(108, 89), (108, 77), (149, 77), (149, 89)], [(103, 156), (153, 156)]],
    "statement": [[(73, 91), (182, 91), (182, 159), (129, 159), (98, 179),
                  (98, 159), (73, 159), (73, 91)], [(97, 113), (158, 113)],
                 [(97, 135), (143, 135)]],
    "door": [[(86, 180), (86, 77), (155, 77), (155, 180)], [(74, 181), (180, 181)],
             [(158, 120), (187, 120)], [(175, 106), (189, 120), (175, 134)]],
    "launch": [[(111, 151), (97, 137), (110, 109), (166, 76), (169, 119), (141, 157),
                (111, 151)], [(111, 154), (88, 177)], [(99, 154), (78, 160), (86, 138)],
               [(138, 160), (128, 182), (115, 180)]],
    "cash": [[(74, 92), (181, 92), (181, 159), (74, 159), (74, 92)],
             [(84, 175), (172, 175)], [(90, 112), (101, 112)], [(156, 139), (168, 139)]],
    "microphone": [[(104, 123), (104, 143), (117, 157), (140, 157), (153, 143),
                    (153, 123)], [(128, 157), (128, 183)], [(108, 183), (149, 183)]],
    "code": [[(106, 98), (79, 128), (106, 157)], [(149, 98), (177, 128), (149, 157)],
             [(138, 87), (117, 169)]],
    "crowd": [[(72, 166), (72, 149), (90, 137), (105, 141)], [(151, 141), (166, 137),
               (184, 149), (184, 166)], [(103, 176), (103, 157), (115, 146),
               (141, 146), (153, 157), (153, 176)]],
    "checklist": [[(77, 94), (86, 104), (103, 84)], [(77, 130), (86, 140), (103, 120)],
                  [(77, 166), (86, 176), (103, 156)], [(119, 97), (178, 97)],
                  [(119, 133), (178, 133)], [(119, 169), (178, 169)]],
    "medal": [[(97, 132), (82, 185), (113, 174), (127, 185), (139, 174),
               (172, 185), (158, 132)], [(110, 110), (124, 123), (149, 97)]],
    "loop": [[(79, 118), (93, 93), (117, 84), (145, 85), (171, 104), (171, 116)],
             [(152, 105), (171, 119), (185, 101)], [(177, 137), (164, 162),
               (139, 172), (111, 171), (86, 153), (86, 139)],
             [(106, 150), (86, 137), (72, 155)]],
    "handshake": [[(71, 124), (94, 101), (118, 104), (137, 97), (161, 107),
                   (186, 133), (147, 168), (132, 169), (99, 143), (87, 146),
                   (71, 124)], [(117, 104), (102, 121), (112, 131), (124, 130),
                   (137, 119), (169, 150)]],
    "empty": [[(73, 110), (183, 110), (183, 168), (73, 168), (73, 110)], [(73, 110),
               (84, 90), (172, 90), (183, 110)], [(105, 141), (151, 141)]],
    "megaphone": [[(75, 116), (120, 116), (168, 90), (168, 162), (120, 142),
                   (75, 142), (75, 116)], [(98, 142), (111, 177), (132, 177),
                   (120, 142)], [(181, 118), (190, 114)], [(181, 136), (190, 140)]],
    "gavel": [[(98, 77), (143, 77), (143, 103), (98, 103), (98, 77)],
              [(119, 103), (119, 156)], [(106, 156), (131, 156)], [(78, 182), (176, 182)]],
    "trend": [[(75, 80), (75, 177), (186, 177)], [(91, 151), (118, 140),
               (135, 153), (170, 104)], [(149, 103), (172, 103), (173, 125)]],
}

ELLIPSES = {
    "badge": [(117, 111, 140, 136)],
    "cash": [(113, 108, 144, 143)],
    "crowd": [(82, 108, 103, 129), (117, 103, 139, 126), (153, 108, 174, 129)],
    "medal": [(92, 74, 164, 146)],
}


def read_catalog():
    rows = json.loads(CATALOG.read_text(encoding="utf-8"))
    known_ids = set()
    for row in rows:
        item_id = row["id"]
        if not re.fullmatch(r"[a-z][a-z0-9_]+", item_id) or item_id in known_ids:
            raise ValueError(f"Invalid or duplicate achievement id: {item_id}")
        if not row["name"] or not row["description"] or row["icon"] not in STROKES:
            raise ValueError(f"Incomplete achievement {item_id}")
        if not isinstance(row["hidden"], bool):
            raise ValueError(f"Expected a boolean spoiler flag for {item_id}")
        known_ids.add(item_id)
    return rows


def write_csv(filename, columns, rows):
    with (OUTPUT / filename).open("w", encoding="utf-8", newline="") as file:
        writer = csv.writer(file)
        writer.writerow(columns)
        writer.writerows(rows)


def icon_for(symbol, hidden):
    image = Image.new("RGB", (256, 256), INK)
    draw = ImageDraw.Draw(image)
    accent = ORANGE if hidden else MINT
    draw.rounded_rectangle((16, 16, 240, 240), radius=25, fill=TEAL, outline=accent, width=4)
    draw.rounded_rectangle((33, 34, 223, 223), radius=14, fill=INK, outline="#426462", width=2)
    draw.line((45, 211, 95, 211), fill=accent, width=3)
    draw.line((161, 45, 211, 45), fill=accent, width=3)
    for path in STROKES[symbol]:
        draw.line(path, fill=PAPER, width=8, joint="curve")
    for ellipse in ELLIPSES.get(symbol, []):
        draw.ellipse(ellipse, outline=PAPER, width=7)
    if symbol == "microphone":
        draw.rounded_rectangle((115, 76, 142, 143), radius=13, fill=PAPER)
    return image


def main():
    rows = read_catalog()
    OUTPUT.mkdir(parents=True, exist_ok=True)
    definitions = [
        (row["id"], "", "Client", str(row["hidden"]).lower(), "false", "", "", "")
        for row in rows
    ]
    write_csv("achievements-definitions.csv",
              ("api_name", "setid", "permission", "spoiler", "archived",
               "progress_stat_name", "progress_stat_min", "progress_stat_max"),
              definitions)
    localization = [
        (row["id"], field, row[field])
        for row in rows for field in ("name", "description")
    ]
    write_csv("achievements-localization.csv", ("api_name", "field", "english"), localization)
    for row in rows:
        emblem = icon_for(row["icon"], row["hidden"])
        emblem.save(OUTPUT / f"{row['id']}_ACHIEVED.png")
        locked = ImageOps.colorize(ImageOps.grayscale(emblem), "#101010", "#BEBEBE")
        locked.save(OUTPUT / f"{row['id']}_UNACHIEVED.png")
    print(f"Exported {len(rows)} achievements and {len(rows) * 2} icons")


if __name__ == "__main__":
    main()
