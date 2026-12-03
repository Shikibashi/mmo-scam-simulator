#!/usr/bin/env python3
"""Compose Steam graphics from the original branding without adding sales copy."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "assets" / "brand"
OUTPUT = ROOT / "store" / "graphics"
PAPER = "#F5E8CD"
INK = "#101919"
GRID = "#233432"
ACCENT = "#D26E49"
RESAMPLE = Image.Resampling.LANCZOS

STORE = {
    "store-header.png": (920, 430),
    "store-small.png": (462, 174),
    "store-main.png": (1232, 706),
    "store-vertical.png": (748, 896),
    "library-capsule.png": (600, 900),
    "library-header.png": (920, 430),
}


def transparent_image(filename):
    with Image.open(BRAND / filename) as source:
        image = source.convert("RGBA")
    boundary = image.getbbox(alpha_only=True)
    if boundary is None:
        raise ValueError(f"Empty source artwork: {filename}")
    return image.crop(boundary)


def fit(image, width, height):
    return ImageOps.contain(image, (round(width), round(height)), method=RESAMPLE)


def desktop_paper(width, height, focal_x):
    image = Image.new("RGBA", (width, height), INK)
    draw = ImageDraw.Draw(image)
    step = max(13, round(min(width, height) / 21))
    for x in range(step // 2, width, step):
        draw.line((x, 0, x, height), fill=GRID)
    for y in range(step // 2, height, step):
        draw.line((0, y, width, y), fill=GRID)
    center_x = round(width * focal_x)
    center_y = round(height * 0.55)
    for fraction in (0.37, 0.43, 0.50):
        radius = round(height * fraction)
        draw.ellipse((center_x - radius, center_y - radius,
                      center_x + radius, center_y + radius),
                     outline="#39514A", width=max(1, height // 500))
    inset = max(5, round(height * 0.032))
    draw.rectangle((inset, inset, width - inset, height - inset), outline="#425851")
    corner = min(round(height * 0.12), width // 7)
    draw.line((inset, inset, inset + corner, inset), fill=ACCENT, width=max(2, height // 200))
    draw.line((width - inset - corner, height - inset, width - inset, height - inset),
              fill=ACCENT, width=max(2, height // 200))
    return image


def place(image, artwork, center_x, center_y):
    x = round(center_x - artwork.width / 2)
    y = round(center_y - artwork.height / 2)
    image.alpha_composite(artwork, (x, y))


def compact_capsule(width, height, illustration):
    image = desktop_paper(width, height, 0.85)
    place(image, fit(illustration, width * 0.27, height * 0.83),
          width * 0.82, height * 0.54)
    draw = ImageDraw.Draw(image)
    font = ROOT / "assets" / "fonts" / "BarlowCondensed-ExtraBold.ttf"
    upper = ImageFont.truetype(font, 68)
    lower = ImageFont.truetype(font, 71)
    draw.rectangle((18, 18, 278, 79), fill=ACCENT)
    draw.text((27, 20), "MMO SCAM", fill=INK, font=upper, anchor="lt")
    draw.text((25, 86), "SIMULATOR", fill=PAPER, font=lower, anchor="lt")
    return image.convert("RGB")


def capsule(width, height, emblem, illustration):
    if width == 462:
        return compact_capsule(width, height, illustration)
    portrait = width < height
    image = desktop_paper(width, height, 0.52 if portrait else 0.73)
    if portrait:
        place(image, fit(illustration, width * 0.91, height * 0.57),
              width * 0.52, height * 0.67)
        place(image, fit(emblem, width * 0.83, height * 0.30),
              width * 0.50, height * 0.235)
    else:
        place(image, fit(illustration, width * 0.52, height * 0.88),
              width * 0.74, height * 0.52)
        place(image, fit(emblem, width * 0.48, height * 0.83),
              width * 0.29, height * 0.49)
    return image.convert("RGB")


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    emblem = transparent_image("wordmark_store.png")
    illustration = transparent_image("desk_clean.png")
    for filename, (width, height) in STORE.items():
        capsule(width, height, emblem, illustration).save(OUTPUT / filename, optimize=True)
    wide = desktop_paper(3840, 1240, 0.53)
    place(wide, fit(illustration, 1200, 1060), 2050, 650)
    wide.convert("RGB").save(OUTPUT / "library-hero.png", optimize=True)
    logo_height = round(emblem.height * 1280 / emblem.width)
    emblem.resize((1280, logo_height), RESAMPLE).save(OUTPUT / "library-logo.png", optimize=True)
    icon = transparent_image("icon.png")
    shortcut = Image.new("RGBA", (512, 512))
    place(shortcut, fit(icon, 512, 512), 256, 256)
    shortcut.save(OUTPUT / "shortcut-icon.png", optimize=True)
    app = Image.new("RGBA", (184, 184), INK)
    place(app, fit(icon, 184, 184), 92, 92)
    app.convert("RGB").save(OUTPUT / "app-icon.jpg", quality=96)
    print(f"Exported {len(STORE) + 4} Steam graphical assets")


if __name__ == "__main__":
    main()
