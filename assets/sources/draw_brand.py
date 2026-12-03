"""Render the original game identity and the illustrated founding office."""
from pathlib import Path
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "brand"
FONTS = ROOT / "fonts"
PAPER = "#eee2be"
RED = "#ed785b"
LIME = "#d1e77b"
INK = "#151b1b"
TEAL = "#233c39"
SIZE = (1280, 720)
SCALE = 2


def font(size, name="JetBrainsMono-Regular.otf"):
    return ImageFont.truetype(str(FONTS / name), size)


class Ink:
    """Draw at twice output resolution for crisp diagonal edges."""

    def __init__(self, size=SIZE, color=(0, 0, 0, 0), show_labels=True):
        self.image = Image.new("RGBA", tuple(side * SCALE for side in size), color)
        self.draw = ImageDraw.Draw(self.image)
        self.show_labels = show_labels

    def coords(self, points):
        return [round(value * SCALE) for value in points]

    def polygon(self, points, fill):
        self.draw.polygon([tuple(self.coords(point)) for point in points], fill=fill)

    def line(self, points, fill, width=1):
        self.draw.line([tuple(self.coords(point)) for point in points], fill=fill, width=round(SCALE * width), joint="curve")

    def rect(self, box, fill, radius=0, outline=None, width=1):
        self.draw.rounded_rectangle(self.coords(box), radius=round(SCALE * radius), fill=fill, outline=outline, width=round(SCALE * width))

    def ellipse(self, box, fill, outline=None, width=1):
        self.draw.ellipse(self.coords(box), fill=fill, outline=outline, width=round(SCALE * width))

    def text(self, position, label, fill, size=11, name="JetBrainsMono-Regular.otf", anchor=None):
        if self.show_labels:
            self.draw.text(self.coords(position), label, fill=fill, font=font(size * SCALE, name), anchor=anchor)

    def finish(self, size=SIZE):
        return self.image.resize(size, Image.Resampling.LANCZOS)


def desktop_background():
    bg = Ink(color="#151b1c")
    for y in range(0, SIZE[1], 2):
        shade = 1 - abs(y - 365) / 365
        bg.line([(0, y), (1280, y)], (20 + round(8 * shade), 24 + round(12 * shade), 25 + round(11 * shade), 255), 2)
    for x in range(22, 1280, 30):
        bg.line([(x, 0), (x, 720)], "#263432" if x > 525 else "#1e2726")
    for y in range(17, 720, 30):
        bg.line([(0, y), (1280, y)], "#263432" if y > 500 else "#232e2c")
    bg.ellipse((620, 18, 1361, 691), None, "#45584a")
    bg.ellipse((646, 44, 1335, 665), None, "#354b43")
    for x, y in [(669, 125), (1210, 98), (1208, 611), (649, 551)]:
        bg.line([(x-13, y), (x+13, y)], "#607564")
        bg.line([(x, y-13), (x, y+13)], "#607564")
        bg.ellipse((x-5, y-5, x+5, y+5), None, "#607564")
    bg.line([(576, 631), (1279, 631)], "#4d5949")
    bg.line([(576, 635), (1279, 635)], "#293b33")
    bg.text((1221, 649), "PROMISE PRODUCTION OFFICE", "#82907a", 11, anchor="ra")
    bg.text((1221, 666), "DESKTOP IMAGE NO. 001", "#546858", 10, anchor="ra")
    return bg.finish()


def monitor(desk):
    # Side shell, stepped molding, glass, and ventilation slots.
    desk.polygon([(748, 132), (1123, 111), (1189, 150), (1183, 435), (1121, 467), (739, 456)], "#8c866f")
    desk.polygon([(747, 127), (1124, 106), (1190, 149), (1107, 185), (743, 170)], "#d3c5a2")
    desk.polygon([(1124, 106), (1190, 149), (1184, 432), (1122, 461)], "#9c9277")
    desk.line([(1139, 123), (1175, 150), (1170, 422)], "#afa486", 2)
    for y in range(175, 268, 12):
        desk.line([(1144, y), (1175, y-14)], "#615e50", 3)
        desk.line([(1144, y+3), (1175, y-11)], "#ae9f80", 1)
    desk.rect((725, 132, 1127, 464), "#514d41", 24)
    desk.rect((721, 124, 1122, 454), "#b3a786", 24)
    desk.rect((721, 121, 1122, 445), "#d9cba8", 24)
    desk.line([(749, 134), (1091, 134), (1106, 146)], "#faecc5", 2)
    desk.rect((745, 151, 1096, 397), "#a59878", 19)
    desk.rect((752, 158, 1089, 390), "#555d45", 15)
    desk.rect((759, 163, 1082, 383), "#1b2926", 13)
    desk.rect((766, 170, 1075, 376), "#223f33", 8)
    for y in range(175, 376, 4):
        desk.line([(774, y), (1068, y)], "#284636")
    for x in range(788, 1057, 25):
        desk.line([(x, 217), (x, 314)], "#3c5641")
    for y in range(222, 317, 18):
        desk.line([(788, y), (1058, y)], "#3c5641")
    desk.text((785, 184), "ROADMAP / PRINT PREVIEW", LIME, 13)
    desk.text((1057, 184), "01-36", "#8ea569", 11, anchor="ra")
    desk.line([(785, 207), (1057, 207)], "#739359")
    desk.line([(790, 304), (826, 299), (856, 291), (887, 293), (918, 279), (952, 270), (984, 271), (1021, 251), (1055, 246)], "#9fbe69", 2)
    desk.line([(790, 289), (826, 267), (856, 276), (887, 251), (918, 261), (952, 235), (984, 241), (1021, 223), (1055, 230)], RED, 3)
    for x, y in [(826, 267), (887, 251), (952, 235), (1021, 223)]:
        desk.rect((x-2, y-2, x+2, y+2), RED)
    desk.line([(788, 330), (806, 330)], RED, 2)
    desk.text((815, 323), "ANNOUNCED", RED, 10)
    desk.line([(932, 330), (950, 330)], "#9fbe69", 2)
    desk.text((959, 323), "DELIVERED", "#a9c77b", 10)
    desk.rect((781, 347, 1060, 364), "#304b37", 2)
    desk.text((787, 348), "PRINT QUEUE: ALL FUTURE MONTHS", "#9ab17b", 9)
    desk.text((755, 416), "FOUNDING OFFICE", "#504a3b", 12, "BarlowCondensed-ExtraBold.ttf")
    desk.text((855, 419), "SV–04  /  DIGITAL OPERATIONS", "#7c735a", 8)
    desk.ellipse((1054, 416, 1063, 425), "#6c7551")
    desk.ellipse((1056, 417, 1062, 423), LIME)
    desk.rect((1074, 412, 1095, 428), "#958d6f", 3)
    desk.rect((1075, 412, 1096, 425), "#bdb092", 3)
    desk.polygon([(851, 450), (1012, 451), (1047, 484), (820, 484)], "#8f856c")
    desk.polygon([(856, 448), (998, 448), (1038, 473), (829, 473)], "#b8ac8c")
    desk.polygon([(829, 473), (1038, 473), (1047, 484), (820, 484)], "#645d4b")


def printer(desk):
    # Dot-matrix printer, edge perforations, and an impossible backlog.
    desk.polygon([(646, 470), (780, 457), (824, 485), (795, 538), (639, 526)], "#746d58")
    desk.polygon([(643, 461), (783, 453), (822, 484), (655, 493)], "#c2b592")
    desk.polygon([(655, 493), (822, 484), (806, 525), (642, 534)], "#9b8f70")
    desk.polygon([(654, 468), (782, 461), (806, 479), (665, 486)], "#555545")
    desk.line([(666, 477), (782, 470)], "#343d33", 5)
    desk.line([(656, 504), (814, 496)], "#716750", 2)
    desk.ellipse((790, 505, 795, 510), LIME)
    desk.text((728, 505), "MATRIX 300", "#403e2f", 8)

    mail = Ink(size=(245, 150), show_labels=desk.show_labels)
    mail.polygon([(7, 11), (225, 4), (236, 140), (13, 144)], "#958c6d")
    mail.polygon([(4, 6), (225, 0), (229, 134), (8, 138)], "#e2d0a8")
    mail.polygon([(10, 8), (215, 4), (218, 130), (15, 132)], "#efddb2")
    for y in range(17, 133, 9):
        mail.ellipse((12, y, 16, y+4), "#9f9374")
        mail.ellipse((215, y-3, 219, y+1), "#a79b79")
    mail.text((26, 19), "CURRENT OBLIGATIONS", "#383d34", 18, "BarlowCondensed-ExtraBold.ttf")
    mail.line([(27, 42), (208, 40)], "#a39c7c")
    for y, label, amount in [
        (52, "Living weather", "ON HOLD"),
        (68, "Cross-shard marriage", "Q4"),
        (84, "Player-owned coastlines", "Q5"),
        (100, "Dynamic debt system", "LIVE"),
    ]:
        mail.text((27, y), label, "#53634e", 9)
        mail.text((203, y-2), amount, "#79594a", 8, anchor="ra")
    mail.rect((115, 114, 204, 129), None, 1, "#a4503d")
    mail.text((158, 121), "TOTAL PENDING", "#a4503d", 8, anchor="mm")
    overlay = mail.image.rotate(-13, resample=Image.Resampling.BICUBIC, expand=True)
    desk.image.alpha_composite(overlay, (595*SCALE, 485*SCALE))


def keyboard(desk):
    desk.polygon([(836, 516), (1132, 502), (1193, 551), (884, 579)], "#4d4a39")
    desk.polygon([(836, 511), (1133, 498), (1194, 547), (886, 567)], "#ac9f7f")
    desk.polygon([(836, 504), (1133, 490), (1195, 540), (884, 557)], "#d2c4a0")
    desk.polygon([(854, 512), (1129, 500), (1174, 536), (884, 549)], "#9c916f")
    for row in range(4):
        for column in range(15):
            x = 858 + 18 * column + 9 * row
            y = 511 + 9 * row - .8 * column
            if row == 3 and 3 <= column <= 8:
                if column == 3:
                    desk.polygon([(x, y), (x+103, y-4), (x+110, y+2), (x+7,y+6)], "#ece0bb")
                continue
            key = "#eee0b9" if (column + row) % 5 else "#b9a982"
            desk.polygon([(x, y), (x+14, y-.4), (x+20, y+4.5), (x+6,y+5.5)], key)
    desk.text((1160, 551), "SV", "#625b46", 8)


def accessories(desk):
    for dx, dy in [(7, 7), (3, 3), (0, 0)]:
        desk.polygon([(1060+dx, 555+dy), (1190+dx, 561+dy), (1178+dx, 622+dy), (1048+dx, 617+dy)], "#7d755e" if dx == 7 else "#d9c59a")
    desk.polygon([(1054, 551), (1188, 555), (1177, 615), (1045, 612)], RED)
    desk.line([(1062, 562), (1176, 566)], "#9a473d", 1)
    desk.text((1063, 568), "BOARD PACKET", "#442d28", 17, "BarlowCondensed-ExtraBold.ttf")
    desk.text((1061, 589), "STRATEGIC OPTIONS", "#693a32", 8)
    desk.text((1060, 603), "REVISED BEFORE REVIEW", "#703b31", 7)
    desk.ellipse((1146, 572, 1166, 593), None, "#9b473b", 1)
    desk.ellipse((1149, 575, 1163, 590), None, "#9b473b", 1)
    desk.ellipse((1139, 454, 1226, 478), "#252c26")
    desk.ellipse((1213, 407, 1237, 444), None, "#8b503d", 7)
    desk.rect((1155, 389, 1223, 464), "#a45c47", 13)
    desk.rect((1150, 387, 1215, 464), "#ba7356", 12)
    desk.ellipse((1150, 379, 1217, 402), "#d7976e")
    desk.ellipse((1155, 383, 1212, 398), "#4b332a")
    desk.line([(1163, 387), (1177, 385), (1190, 387)], "#917050")
    desk.text((1182, 430), "Q5", "#f0c99b", 22, "BarlowCondensed-ExtraBold.ttf", "mm")


def build_desk(show_labels=True):
    shadow = Ink()
    shadow.ellipse((605, 433, 1240, 636), (0, 0, 0, 170))
    desk = Ink(show_labels=show_labels)
    desk.image.alpha_composite(shadow.image.filter(ImageFilter.GaussianBlur(21)))
    monitor(desk)
    accessories(desk)
    printer(desk)
    keyboard(desk)
    return desk.finish()


def mark():
    icon = Ink(size=(512, 512))
    icon.rect((35, 41, 483, 491), "#100f0f", 49)
    icon.rect((28, 24, 483, 478), "#2b3e38", 49)
    icon.rect((42, 37, 467, 462), "#263630", 39, "#496354", 2)
    icon.rect((75, 88, 432, 357), "#101e1a", 16)
    icon.rect((82, 79, 429, 346), PAPER, 15)
    icon.rect((100, 96, 411, 328), "#263e35", 8)
    for y in range(121, 316, 22):
        icon.line([(113, y), (397, y)], "#4a5c45")
    for x in range(126, 396, 22):
        icon.line([(x, 119), (x, 312)], "#4a5c45")
    icon.line([(122, 283), (172, 248), (211, 264), (264, 205), (301, 233), (377, 142)], RED, 17)
    icon.polygon([(347, 140), (395, 132), (388, 179)], RED)
    icon.line([(122, 298), (181, 291), (230, 294), (275, 284), (320, 284), (377, 273)], LIME, 9)
    icon.polygon([(198, 348), (321, 348), (330, 375), (193, 375)], "#bca980")
    icon.rect((163, 375, 358, 393), PAPER, 4)
    icon.line([(110, 416), (405, 416)], "#57705b", 2)
    icon.text((256, 427), "OPERATIONS", "#a4ba8a", 18, anchor="ma")
    return icon.finish((512, 512))


def wordmark(show_tagline=True):
    canvas = Ink(size=(840, 490))
    display = "BarlowCondensed-ExtraBold.ttf"
    canvas.text((21, -14), "MMO", "#121918", 167, display)
    canvas.text((16, -21), "MMO", PAPER, 167, display)
    canvas.line([(350, 59), (807, 59)], "#77916b", 3)
    canvas.line([(350, 66), (807, 66)], "#526750", 1)
    if show_tagline:
        canvas.text((351, 77), "A STUDIO MANAGEMENT GAME", "#adba8c", 20)
    canvas.polygon([(17, 154), (815, 147), (819, 289), (19, 299)], "#0e1715")
    canvas.polygon([(11, 141), (803, 137), (808, 278), (13, 287)], RED)
    canvas.text((25, 114), "SCAM", "#242c23", 176, display)
    canvas.line([(468, 232), (742, 232)], "#a84c41", 2)
    canvas.line([(468, 248), (742, 248)], "#a84c41", 2)
    canvas.line([(468, 262), (742, 262)], "#a84c41", 2)
    canvas.line([(655, 231), (678, 209), (701, 215), (766, 158)], "#672f2b", 9)
    canvas.polygon([(745, 157), (772, 154), (769, 180)], "#672f2b")
    canvas.text((19, 269), "SIMULATOR", "#131b18", 151, display)
    canvas.text((14, 263), "SIMULATOR", PAPER, 151, display)
    canvas.line([(16, 450), (799, 450)], "#77916b", 3)
    return canvas.finish((840, 490))


def texture(image):
    random_source = random.Random(51)
    data = image.load()
    for y in range(image.height):
        for x in range(image.width):
            red, green, blue, alpha = data[x, y]
            spread = random_source.randrange(-3, 4)
            data[x, y] = (max(0, min(255, red+spread)), max(0, min(255, green+spread)), max(0, min(255, blue+spread)), alpha)
    return image


def main():
    OUT.mkdir(exist_ok=True)
    desk = build_desk()
    desk.save(OUT / "desk.png", optimize=True)
    build_desk(show_labels=False).save(OUT / "desk_clean.png", optimize=True)
    hero = desktop_background()
    hero.alpha_composite(desk)
    texture(hero).convert("RGB").save(OUT / "hero.png", optimize=True)
    mark().save(OUT / "icon.png", optimize=True)
    wordmark().save(OUT / "wordmark.png", optimize=True)
    wordmark(show_tagline=False).save(OUT / "wordmark_store.png", optimize=True)


if __name__ == "__main__":
    main()
