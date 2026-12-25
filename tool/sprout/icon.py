"""Makes every app icon out of the icon render. Needs Pillow.

    python3 icon.py <icon-000.png>

The one-colour icon for Android's themed icons is drawn by hand, in
android/app/src/main/res/drawable/ic_launcher_monochrome.xml.
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[2]
res = root / "android/app/src/main/res"
xcassets = root / "ios/Runner/Assets.xcassets"

# The same colours as res/drawable/ic_launcher_background.xml.
TOP, BOTTOM = (0xCB, 0xB9, 0xFF), (0x95, 0x76, 0xFF)

sprout = Image.open(sys.argv[1]).convert("RGBA")
size = sprout.width
strip = Image.new("RGB", (1, size))
for y in range(size):
    t = y / (size - 1)
    strip.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
full = strip.resize((size, size)).convert("RGBA")
full.alpha_composite(sprout)
edge = size // 6
icon = full.crop((edge, edge, size - edge, size - edge)).convert("RGB")


def sized(image, side):
    return image.resize((side, side), Image.LANCZOS)


def rounded(side, radius):
    big = side * 4
    mask = Image.new("L", (big, big))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), big * radius, 255)
    image = sized(icon, side).convert("RGBA")
    image.putalpha(mask.resize((side, side), Image.LANCZOS))
    return image


# Android 8 and newer lay the foreground over the background and cut the shape
# themselves. Older versions get a finished picture.
sized(sprout, 432).save(
    res / "mipmap-xxxhdpi/ic_launcher_foreground.webp", quality=95, method=6
)
for density, side in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
    rounded(side, 0.22).save(res / f"mipmap-{density}/ic_launcher.png", optimize=True)

# iOS rounds the corners itself and does not allow see-through icons.
folder = xcassets / "AppIcon.appiconset"
for entry in json.loads((folder / "Contents.json").read_text())["images"]:
    side = round(float(entry["size"].split("x")[0]) * int(entry["scale"][0]))
    sized(icon, side).save(folder / entry["filename"], optimize=True)

# The iOS launch screen.
for scale, suffix in ((1, ""), (2, "@2x"), (3, "@3x")):
    rounded(96 * scale, 0.225).save(
        xcassets / f"LaunchImage.imageset/LaunchImage{suffix}.png", optimize=True
    )
