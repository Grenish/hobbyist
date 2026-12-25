"""Packs one pose's frames into the app's pictures. Needs Pillow and NumPy.

    python3 pack.py <pose> <frames folder> <output folder>

<pose>.webp         the loop, without its shadow
<pose>-still.webp   its first frame, for people who want less motion
<pose>-shadow.webp  the shadow on the floor, if there is one

The shadow hardly moves, so one still picture of it does. That keeps the loop
small, and lets the shadow stay on the floor when Sprout jumps.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image

pose, frames, out = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
files = sorted(frames.glob(f"{pose}-[0-9][0-9][0-9].png"))
assert len(files) == 80, f"{len(files)} frames of {pose}, expected 80"


def without_shadow(file):
    px = np.asarray(Image.open(file)).copy()
    # The shadow is black and see-through. The eyes are dark, but solid.
    px[(px[..., :3].max(axis=2) < 6) & (px[..., 3] < 250)] = 0
    return Image.fromarray(px)


first, *rest = [without_shadow(f) for f in files]
first.save(out / f"{pose}-still.webp", quality=90, method=6)
first.save(
    out / f"{pose}.webp",
    save_all=True,
    append_images=rest,
    duration=50,
    loop=0,
    quality=75,
    method=4,
)
shadow = frames / f"{pose}-shadow.png"
if shadow.exists():
    Image.open(shadow).save(out / f"{pose}-shadow.webp", quality=80, method=6)
