"""Generate illustrated creator, founder, and employee dossiers."""
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageColor

from draw_brand import Ink

OUT = Path(__file__).resolve().parents[1] / "portraits"
SIZE = (192, 192)
OUTLINE = "#242622"


@dataclass(frozen=True)
class Portrait:
    paper: str
    skin: str
    hair: str
    clothes: str
    cut: str
    outfit: str
    detail: str
    face: tuple[int, int, int]
    expression: str


PORTRAITS = {
    "vesper": Portrait("#b4a2ba", "#deb592", "#44343f", "#51465b", "round", "cardigan", "pins", (43, 34, -4), "smile"),
    "quill": Portrait("#b6ae99", "#cfaa86", "#4d4740", "#656f64", "swept", "jacket", "glasses", (34, 39, 5), "raised"),
    "rusk": Portrait("#b89b64", "#ad7655", "#503e35", "#555e47", "waves", "work", "studs", (45, 33, -3), "calm"),
    "flint": Portrait("#cd7d65", "#e2b580", "#633c2c", "#594644", "crop", "sport", "headset", (39, 26, 6), "shout"),
    "trace": Portrait("#8caa9c", "#d4aa82", "#2e3531", "#466355", "shag", "jacket", "earring", (37, 28, -7), "calm"),
    "vale": Portrait("#9b9a82", "#a97358", "#352f30", "#655d4d", "crop", "suit", "stubble", (41, 34, 4), "tired"),
    "gloss": Portrait("#d2a38c", "#ebba90", "#794d37", "#73483d", "bob", "jacket", "studs", (36, 26, 2), "smile"),
    "morrow": Portrait("#abb9a5", "#d5a37c", "#59594a", "#597063", "waves", "cardigan", "glasses", (43, 33, -6), "smile"),
    "engineer": Portrait("#9eb496", "#c48e66", "#3d3a34", "#5b6e56", "swept", "work", "glasses", (36, 27, 2), "calm"),
    "promoter": Portrait("#cd9678", "#a6684d", "#412f33", "#705457", "bob", "suit", "earring", (41, 32, -5), "smile"),
    "producer": Portrait("#b8a57e", "#deb391", "#65513a", "#4c6a65", "shag", "jacket", "badge", (38, 30, 2), "raised"),
    "marta": Portrait("#afbb97", "#b57e5b", "#51423a", "#57624a", "waves", "work", "glasses", (43, 36, 1), "calm"),
    "heath": Portrait("#b7ab86", "#dfba90", "#766040", "#6c5a4a", "swept", "cardigan", "stubble", (38, 30, -2), "tired"),
    "suri": Portrait("#cba18d", "#be886a", "#362c2e", "#695858", "shag", "jacket", "earring", (37, 27, -6), "raised"),
    "len": Portrait("#b3bb95", "#daa780", "#754a36", "#60624d", "crop", "sport", "studs", (39, 31, 4), "smile"),
    "della": Portrait("#a7b6ae", "#e1c398", "#574d44", "#647261", "bob", "jacket", "glasses", (43, 33, 1), "calm"),
    "nikki": Portrait("#b4a3b7", "#ba845e", "#513b47", "#665067", "crop", "work", "badge", (36, 27, -3), "raised"),
    "anika": Portrait("#c49c7e", "#a56c55", "#564334", "#5c6350", "round", "cardigan", "pins", (41, 30, 6), "smile"),
    "merritt": Portrait("#a7b091", "#dfb990", "#645240", "#645347", "shag", "sport", "headset", (39, 27, 2), "tired"),
}


def blend(color, other, weight):
    first, second = ImageColor.getrgb(color), ImageColor.getrgb(other)
    return tuple(round(x + (y - x) * weight) for x, y in zip(first, second))


def backdrop(draw, p, index):
    draw.rect((2, 2, 189, 189), p.paper, 1, blend(p.paper, OUTLINE, .6))
    draw.rect((12, 12, 180, 180), None, 0, blend(p.paper, OUTLINE, .39))
    wash = blend(p.paper, "#f4e5ba", .35)
    draw.ellipse((30, 16, 163, 150), wash)
    draw.ellipse((34, 20, 159, 145), None, blend(p.paper, OUTLINE, .3))
    ink = blend(p.paper, OUTLINE, .54)
    for y in range(18, 174, 6):
        for x in range(18 + (y // 6 % 2) * 3, 179, 6):
            if (x - 93) ** 2 + (y - 83) ** 2 > 61 ** 2:
                draw.ellipse((x, y, x + 1, y + 1), ink)
    draw.line([(9, 23), (9, 9), (24, 9)], "#efdebe")
    draw.line([(166, 182), (182, 182), (182, 167)], "#efdebe")
    draw.text((18, 20), "ID", ink, 10)
    draw.text((173, 21), f"{index+1:02d}", ink, 10, anchor="ra")


def outfit(draw, p, middle, jaw):
    shadow = blend(p.clothes, OUTLINE, .45)
    light = blend(p.clothes, "#d8c7a5", .42)
    draw.polygon([(10, 190), (22, 167), (38, 156), (middle-26, 149), (middle-14, 137), (middle+16, 138), (middle+31, 148), (153, 154), (173, 166), (184, 190)], OUTLINE)
    draw.polygon([(13, 190), (26, 167), (40, 159), (middle-26, 152), (middle-16, 139), (middle+15, 140), (middle+28, 151), (151, 156), (169, 167), (181, 190)], p.clothes)
    draw.polygon([(13, 190), (26, 167), (57, 156), (55, 190)], shadow)
    draw.polygon([(140, 163), (151, 156), (169, 167), (181, 190), (157, 190)], shadow)
    draw.polygon([(middle-17, jaw-12), (middle+13, jaw-12), (middle+14, 146), (middle+26, 156), (middle+1, 171), (middle-24, 153), (middle-15, 144)], p.skin)
    draw.polygon([(middle-16, jaw), (middle+12, jaw-8), (middle+11, 148), (middle-12, 143)], blend(p.skin, OUTLINE, .36))
    if p.outfit in ("jacket", "suit"):
        draw.polygon([(middle-20, 144), (middle-34, 151), (middle-49, 175), (middle-26, 169), (middle-35, 184), (middle-9, 190)], light)
        draw.polygon([(middle+16, 144), (middle+34, 152), (middle+46, 174), (middle+28, 167), (middle+33, 183), (middle+8, 190)], light)
    else:
        draw.line([(middle-29, 151), (middle-13, 170), (middle-8, 190)], light, 2)
        draw.line([(middle+29, 151), (middle+11, 171), (middle+7, 190)], light, 2)
    if p.outfit == "suit":
        draw.polygon([(middle-15, 148), (middle+18, 151), (middle+9, 190), (middle-9, 190)], "#c6b795")
        draw.polygon([(middle-4, 157), (middle+5, 156), (middle+8, 163), (middle+4, 169), (middle+13, 189), (middle+1, 190), (middle-1, 167), (middle-9, 162)], "#8b5649")
    if p.outfit == "cardigan":
        for x in (46, 54, 133, 141):
            draw.line([(x, 160), (x+3, 190)], shadow, 1)
    if p.outfit == "sport":
        draw.line([(45, 161), (38, 189)], light, 3)
        draw.line([(148, 160), (156, 189)], light, 3)
    if p.outfit == "work":
        draw.rect((115, 166, 138, 180), shadow)
        draw.line([(116, 168), (137, 168)], light)
    if p.detail == "pins":
        draw.ellipse((122, 155, 133, 166), "#b8a3bc", OUTLINE)
        draw.rect((130, 166, 139, 172), "#c4b18c", 1, OUTLINE)
    if p.detail == "badge":
        draw.rect((116, 163, 139, 177), "#dacfaa", 2, OUTLINE)
        draw.line([(122, 171), (134, 171)], "#756951")


def hair_base(draw, p, mid, wide):
    if p.cut in ("round", "shag", "waves", "bob"):
        draw.polygon([(mid-wide-7, 95), (mid-wide-11, 63), (mid-wide+1, 42), (mid-17, 29), (mid+13, 27), (mid+38, 34), (mid+wide+8, 58), (mid+wide+10, 106), (mid+wide+4, 134), (mid+10, 145), (mid-16, 142), (mid-wide-8, 130)], OUTLINE)
        draw.polygon([(mid-wide-4, 94), (mid-wide-7, 64), (mid-wide+4, 43), (mid-16, 32), (mid+14, 30), (mid+37, 36), (mid+wide+4, 57), (mid+wide+6, 105), (mid+wide, 131), (mid+10, 141), (mid-16, 139), (mid-wide-4, 127)], p.hair)


def hair_top(draw, p, mid, wide, top):
    hi = blend(p.hair, "#dfbe98", .35)
    shapes = {
        "swept": [(-43, 24), (-42, 7), (-28, -4), (-1, -11), (25, -8), (42, 2), (35, 10), (43, 22), (34, 34), (28, 14), (13, 14), (-2, 7), (-22, 16), (-31, 31)],
        "crop": [(-42, 26), (-43, 8), (-32, 1), (-17, -3), (-4, -8), (9, -4), (20, -7), (38, 2), (42, 12), (40, 28), (31, 17), (16, 14), (3, 17), (-13, 13), (-27, 16), (-33, 27)],
        "bob": [(-42, 70), (-46, 25), (-37, 5), (-16, -5), (13, -5), (32, 1), (43, 16), (43, 78), (30, 75), (34, 43), (31, 18), (7, 18), (-9, 11), (-25, 24), (-32, 69)],
        "shag": [(-44, 62), (-46, 27), (-39, 7), (-19, -5), (6, -9), (28, -5), (45, 9), (48, 49), (39, 69), (30, 68), (36, 51), (29, 20), (15, 14), (-5, 25), (-21, 32), (-30, 27), (-31, 55), (-34, 63)],
        "round": [(-45, 54), (-47, 29), (-42, 15), (-31, 2), (-20, -5), (7, -8), (24, -3), (36, 8), (45, 24), (45, 64), (35, 72), (27, 51), (27, 33), (30, 20), (11, 23), (-7, 14), (-22, 25), (-29, 40), (-31, 63)],
        "waves": [(-46, 57), (-46, 35), (-48, 22), (-37, 4), (-22, -5), (-8, -3), (9, -10), (29, -4), (40, 6), (47, 22), (47, 47), (39, 61), (28, 66), (30, 37), (36, 26), (22, 14), (12, 18), (-3, 12), (-18, 24), (-29, 28), (-32, 58)],
    }
    offsets = shapes[p.cut]
    stretch = wide / 42
    draw.polygon([(mid+x*stretch, top+y) for x, y in offsets], p.hair)
    draw.line([(mid-wide*.74, top+9), (mid-wide*.44, top+1), (mid-wide*.18, top+1)], hi, 1)
    draw.line([(mid+wide*.12, top-1), (mid+wide*.43, top+4), (mid+wide*.63, top+10)], hi, 1)


def face(draw, p, middle, wide, jaw_width):
    top, jaw = 37, 139
    hair_base(draw, p, middle, wide)
    outfit(draw, p, middle, jaw)
    dark = blend(p.skin, OUTLINE, .46)
    shade = blend(p.skin, "#814e3e", .47)
    light = blend(p.skin, "#ffe8b8", .36)
    draw.ellipse((middle-wide-7, 82, middle-wide+10, 112), shade, OUTLINE)
    draw.ellipse((middle+wide-10, 81, middle+wide+6, 111), p.skin, OUTLINE)
    points = [(middle-wide, 73), (middle-wide+6, 55), (middle-14, 43), (middle+20, 44), (middle+wide-3, 60), (middle+wide, 83), (middle+jaw_width, 119), (middle+17, 132), (middle+2, jaw), (middle-18, 133), (middle-jaw_width, 122)]
    draw.polygon(points, OUTLINE)
    draw.polygon([(middle-wide+2, 73), (middle-wide+8, 57), (middle-14, 45), (middle+20, 46), (middle+wide-5, 61), (middle+wide-2, 83), (middle+jaw_width-2, 118), (middle+16, 130), (middle+2, jaw-2), (middle-16, 131), (middle-jaw_width+2, 120)], p.skin)
    draw.polygon([(middle-wide+2, 75), (middle-wide+10, 58), (middle-17, 50), (middle-22, 67), (middle-17, 88), (middle-29, 106), (middle-23, 118), (middle-13, 124), (middle+3, 136), (middle-14, 131), (middle-jaw_width+3, 120)], shade)
    draw.polygon([(middle+4, 59), (middle+20, 56), (middle+31, 67), (middle+29, 76), (middle+14, 72)], light)
    draw.polygon([(middle+17, 98), (middle+32, 95), (middle+26, 111), (middle+15, 113)], light)
    hair_top(draw, p, middle, wide, top)
    expression(draw, p, middle, dark, light)
    details(draw, p, middle, wide, dark)


def expression(draw, p, mid, dark, light):
    left, right = mid-17, mid+16
    eyebrow = p.hair
    up = 6 if p.expression == "raised" else 0
    pinch = 3 if p.expression == "shout" else 0
    draw.line([(left-8, 81-up), (left-1, 78-up), (left+8, 80+pinch)], eyebrow, 2)
    draw.line([(right-8, 79+pinch), (right+1, 77), (right+8, 79)], eyebrow, 2)
    lid = 2 if p.expression == "tired" else 0
    for x in (left, right):
        draw.line([(x-7, 90), (x-2, 87+lid), (x+3, 87+lid), (x+7, 89)], dark, 1)
        draw.ellipse((x-1, 88+lid, x+4, 93), OUTLINE)
        if p.expression == "tired":
            draw.line([(x-6, 96), (x+4, 96)], dark)
    draw.line([(mid+1, 89), (mid-3, 104), (mid+2, 107), (mid+7, 104)], dark, 1)
    draw.line([(mid+4, 96), (mid+6, 101)], light, 2)
    if p.expression == "smile":
        draw.polygon([(mid-10, 114), (mid-5, 115), (mid+8, 115), (mid+13, 112), (mid+8, 120), (mid+1, 122), (mid-6, 120)], dark)
        draw.polygon([(mid-7, 115), (mid+9, 115), (mid+6, 118), (mid-3, 118)], "#eaddbb")
    elif p.expression == "shout":
        draw.ellipse((mid-9, 112, mid+13, 126), "#623d34")
        draw.polygon([(mid-6, 114), (mid+10, 114), (mid+8, 117), (mid-5, 117)], "#dbcaab")
    else:
        draw.line([(mid-8, 116), (mid-2, 115), (mid+5, 117), (mid+10, 116)], dark, 2)
        draw.line([(mid-3, 121), (mid+5, 121)], light)


def details(draw, p, middle, wide, dark):
    if p.detail == "glasses":
        for x in (middle-17, middle+16):
            draw.rect((x-12, 83, x+13, 98), None, 3, OUTLINE, 2)
            draw.line([(x-8, 87), (x-3, 85)], "#dfcba7")
        draw.line([(middle-4, 88), (middle+4, 88)], OUTLINE, 2)
        draw.line([(middle-30, 88), (middle-wide, 84)], OUTLINE, 1)
        draw.line([(middle+29, 88), (middle+wide, 84)], OUTLINE, 1)
    if p.detail in ("earring", "studs"):
        draw.ellipse((middle+wide-3, 106, middle+wide+3, 112), "#efd29c", dark)
        if p.detail == "earring":
            draw.ellipse((middle+wide-5, 109, middle+wide+6, 126), None, "#d8be80", 2)
        else:
            draw.ellipse((middle-wide-3, 105, middle-wide+2, 110), "#efd29c", dark)
    if p.detail == "headset":
        draw.line([(middle-wide-4, 86), (middle-wide-5, 64), (middle-26, 45), (middle, 40), (middle+28, 46), (middle+wide+3, 65), (middle+wide+3, 93)], "#352c2e", 4)
        draw.rect((middle+wide-4, 80, middle+wide+9, 105), "#a45e4b", 4, OUTLINE, 2)
        draw.rect((middle-wide-9, 82, middle-wide+3, 103), "#a45e4b", 4, OUTLINE, 2)
        draw.line([(middle+wide+5, 96), (middle+wide-1, 110), (middle+15, 113)], OUTLINE, 2)
        draw.rect((middle+9, 110, middle+16, 115), "#533d37", 2)
    if p.detail == "stubble":
        for row in range(3):
            for x in range(-19+row*3, 21-row*3, 5):
                draw.ellipse((middle+x, 123+row*3, middle+x+1, 124+row*3), dark)


def main():
    OUT.mkdir(exist_ok=True)
    for index, (identifier, style) in enumerate(PORTRAITS.items()):
        draw = Ink(SIZE)
        backdrop(draw, style, index)
        wide, jaw, shift = style.face
        face(draw, style, 96 + shift, wide, jaw)
        draw.finish(SIZE).convert("RGB").save(OUT / f"{identifier}.png", optimize=True)


if __name__ == "__main__":
    main()
