#!/usr/bin/env python3
"""Renders the app icon from the look sheet's tokens (docs/look.md §3): a paper card with a red
heart in front of a teal card back, on the blush-sand table with one faint printed circle. Also
the store's 512 px icon and 1024 × 500 feature graphic (fastlane/metadata/android/en-US/images/),
so the listing always matches the app.

Deterministic: rerunning writes the same files with the same Pillow version (made with
Pillow 10.2.0; another version may round pixels differently). Needs Pillow;
the app itself ships only the PNGs and one XML file this script writes.

    python3 tool/make_icon.py
"""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent

# Light tokens from lib/retro/colors.dart (look.md §3.2).
TABLE = (0xEE, 0xDD, 0xD3)
TABLE_PRINT = (0xE6, 0xCF, 0xC3)
PAPER = (0xFF, 0xFC, 0xF6)
PAPER_EDGE = (0xDC, 0xCC, 0xBE)
RED = (0xBC, 0x32, 0x40)
BACK = (0x2D, 0x6A, 0x66)
BACK_EDGE = (0x1C, 0x46, 0x43)
BACK_LINE = (0xF7, 0xE4, 0xDC)
SHADOW = (60, 40, 30)
CHROME = (0x4A, 0x3C, 0x39)
CHROME_SOFT = (0x70, 0x5E, 0x58)
FONT = ROOT / "assets/fonts/Nunito-Latin.ttf"

SS = 4  # supersampling: draw at 4× and scale down for smooth edges
BASE = 1024


# The heart suit of the cards (docs/look.md §6), in its 100-unit box: a start point, then
# cubic Bézier segments (two control points and an end point each).
HEART_START = (50, 90)
HEART_CURVES = (
    ((22, 70), (6, 54), (6, 34)),
    ((6, 19), (17, 9), (30, 9)),
    ((40, 9), (46, 15), (50, 23)),
    ((54, 15), (60, 9), (70, 9)),
    ((83, 9), (94, 19), (94, 34)),
    ((94, 54), (78, 70), (50, 90)),
)


def heart(draw, cx, cy, w, fill):
    """The cards' heart, [w] wide, centred on (cx, cy)."""
    points = []
    x0, y0 = HEART_START
    for (x1, y1), (x2, y2), (x3, y3) in HEART_CURVES:
        for i in range(1, 33):
            t = i / 32
            u = 1 - t
            points.append((
                u**3 * x0 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t**3 * x3,
                u**3 * y0 + 3 * u * u * t * y1 + 3 * u * t * t * y2 + t**3 * y3,
            ))
        x0, y0 = x3, y3
    # The path spans x 6..94 and y 9..90: scale its width to [w], centre its box.
    k = w / 88
    draw.polygon([(cx + (x - 50) * k, cy + (y - 49.5) * k) for x, y in points], fill=fill)


def card(w, h, face):
    """One card layer (RGBA, w × h plus room for its edge strip), drawn at supersampled size."""
    radius = w * 0.11
    edge = h * 0.035
    layer = Image.new("RGBA", (int(w), int(h + edge)), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    edge_colour = BACK_EDGE if face == "back" else PAPER_EDGE
    face_colour = BACK if face == "back" else PAPER
    # The edge strip: the same card shape, shifted down, in the edge colour (look.md §4).
    d.rounded_rectangle([0, edge, w - 1, h + edge - 1], radius, fill=edge_colour)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius, fill=face_colour)
    if face == "back":
        inset = w * 0.09
        d.rounded_rectangle(
            [inset, inset, w - inset, h - inset],
            radius * 0.6,
            outline=BACK_LINE,
            width=max(1, int(w * 0.03)),
        )
    else:
        heart(d, w / 2, h / 2, w * 0.56, RED)
    return layer


def cards_layer(size, content):
    """The two cards, tilted, on a transparent square of [size] px; [content] is the share of
    the square their group fills."""
    s = size * SS
    layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    w = s * content * 0.56
    h = w * 1.4
    for face, angle, dx in (("back", 11, -0.13), ("face", -7, 0.09)):
        c = card(w, h, face).rotate(angle, resample=Image.BICUBIC, expand=True)
        x = int(s / 2 + dx * s * content - c.width / 2)
        y = int(s / 2 - c.height / 2)
        # One soft shadow under each card (look.md §4: `1 3 5 shadow`), scaled up.
        shadow = Image.new("RGBA", c.size, (0, 0, 0, 0))
        shadow.paste((*SHADOW, 70), mask=c.getchannel("A"))
        shadow = shadow.filter(ImageFilter.GaussianBlur(s * 0.012))
        layer.alpha_composite(shadow, (x, y + int(s * 0.012)))
        layer.alpha_composite(c, (x, y))
    return layer.resize((size, size), Image.LANCZOS)


def card_mask(w, h, face):
    """One card as a themed-icon shape (mode L): the silhouette, with the back's inner line and
    the face's heart cut out, so they still read when the launcher tints one colour."""
    radius = w * 0.11
    edge = h * 0.035
    mask = Image.new("L", (int(w), int(h + edge)), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, w - 1, h + edge - 1], radius, fill=255)
    if face == "back":
        inset = w * 0.09
        d.rounded_rectangle(
            [inset, inset, w - inset, h - inset], radius * 0.6, outline=0, width=max(1, int(w * 0.05))
        )
    else:
        heart(d, w / 2, h / 2, w * 0.56, 0)
    return mask


def mono_layer(size, content):
    """The Android 13 themed-icon layer: the two cards of [cards_layer] in one colour, the front
    card parted from the back by a cut-out gap."""
    s = size * SS
    mask = Image.new("L", (s, s), 0)
    w = s * content * 0.56
    h = w * 1.4
    for face, angle, dx in (("back", 11, -0.13), ("face", -7, 0.09)):
        c = card_mask(w, h, face).rotate(angle, resample=Image.BICUBIC, expand=True)
        x = int(s / 2 + dx * s * content - c.width / 2)
        y = int(s / 2 - c.height / 2)
        placed = Image.new("L", (s, s), 0)
        placed.paste(c, (x, y))
        if face == "face":
            # Erase a band around the front card first, so the two cards don't merge.
            outline = Image.new("L", (s, s), 0)
            outline.paste(card_mask(w, h, "back").point(lambda _: 255).rotate(
                angle, resample=Image.BICUBIC, expand=True), (x, y))
            gap = outline.point(lambda a: 255 if a > 128 else 0).filter(
                ImageFilter.MaxFilter(2 * int(s * 0.012) + 1))
            mask = ImageChops.subtract(mask, gap)
        mask = ImageChops.lighter(mask, placed)
    mask = mask.resize((size, size), Image.LANCZOS)
    mono = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    mono.putalpha(mask)
    return mono


def table(size):
    """The table with one faint printed circle (look.md §6), full bleed."""
    s = size * SS
    img = Image.new("RGBA", (s, s), (*TABLE, 255))
    d = ImageDraw.Draw(img)
    r = s * 0.42
    cx, cy = s * 0.66, s * 0.30
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(*TABLE_PRINT, 255))
    return img.resize((size, size), Image.LANCZOS)


def full_icon(size):
    """Table and cards in one opaque square (iOS, and Android before adaptive icons)."""
    img = table(size)
    img.alpha_composite(cards_layer(size, 0.78))
    return img.convert("RGB")


def table_wide(w, h):
    """The table at any size, its printed circle in the top right like the icon's."""
    img = Image.new("RGBA", (w * SS, h * SS), (*TABLE, 255))
    d = ImageDraw.Draw(img)
    r = h * SS * 0.62
    cx, cy = w * SS * 0.86, h * SS * 0.18
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(*TABLE_PRINT, 255))
    return img.resize((w, h), Image.LANCZOS)


def small_caps(draw, x, y, text, size, weight, fill):
    """Upper-case text tracked 0.34 em, like the home screen's wordmark (look.md §5, §7)."""
    font = ImageFont.truetype(str(FONT), size)
    font.set_variation_by_name(weight)
    for ch in text.upper():
        draw.text((x, y), ch, font=font, fill=fill)
        x += font.getlength(ch) + size * 0.34
    return x - size * 0.34


def feature_graphic():
    """The 1024 × 500 store banner: the icon's two cards on the left, the wordmark on the right.
    Google may crop the edges or lay a play button over the middle, so nothing sits close to them."""
    w, h = 1024, 500
    img = table_wide(w, h)
    img.alpha_composite(cards_layer(440, 0.84), (20, 30))
    probe = ImageDraw.Draw(Image.new("L", (1, 1)))
    title_w = small_caps(probe, 0, 0, "Plain & Simple", 40, b"Bold", 0)
    games_w = small_caps(probe, 0, 0, "Games", 30, b"Regular", 0)
    centre = 715  # the middle of the space right of the cards
    d = ImageDraw.Draw(img)
    small_caps(d, centre - title_w / 2, 200, "Plain & Simple", 40, b"Bold", CHROME)
    small_caps(d, centre - games_w / 2, 258, "Games", 30, b"Regular", CHROME_SOFT)
    return img.convert("RGB")


def write(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)


def main():
    res = ROOT / "android/app/src/main/res"
    # Legacy launcher icons (48 dp) and adaptive layers (108 dp). The safe zone is the middle
    # 66 dp circle; the cards fill 53.5 % of the layer (about 51 dp, logo 48–66 dp), so even
    # their tilted corners stay inside it on round launchers.
    for name, scale in (("mdpi", 1), ("hdpi", 1.5), ("xhdpi", 2), ("xxhdpi", 3), ("xxxhdpi", 4)):
        write(full_icon(int(48 * scale)), res / f"mipmap-{name}/ic_launcher.png")
        fg = cards_layer(int(108 * scale), 0.535)
        write(fg, res / f"mipmap-{name}/ic_launcher_foreground.png")
        write(table(int(108 * scale)), res / f"mipmap-{name}/ic_launcher_background.png")
        write(mono_layer(int(108 * scale), 0.535), res / f"mipmap-{name}/ic_launcher_monochrome.png")
    adaptive = res / "mipmap-anydpi-v26/ic_launcher.xml"
    adaptive.parent.mkdir(parents=True, exist_ok=True)
    adaptive.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
        "</adaptive-icon>\n"
    )
    # iOS: every size the asset catalogue lists, opaque (the App Store refuses alpha).
    ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    for path in sorted(ios.glob("Icon-App-*.png")):
        dims = path.stem.removeprefix("Icon-App-")  # e.g. 83.5x83.5@2x
        points, factor = dims.split("@")
        px = round(float(points.split("x")[0]) * int(factor.removesuffix("x")))
        write(full_icon(px), path)
    # Google Play's listing: a full square (Play rounds the corners itself) and the banner.
    store = ROOT / "fastlane/metadata/android/en-US/images"
    write(full_icon(512), store / "icon.png")
    write(feature_graphic(), store / "featureGraphic.png")


if __name__ == "__main__":
    main()
