"""Draws the habit icons for Android's widgets, from the same font the app uses.

    python3 tool/widget_icons.py <flutter folder>

Needs fontTools. Writes res/drawable/habit_<name>.xml. The iOS widgets use
Apple's own symbols.
"""

import re
import sys
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

root = Path(__file__).resolve().parents[1]
flutter = Path(sys.argv[1])
font = TTFont(
    flutter / "bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf"
)
glyphs, cmap = font.getGlyphSet(), font.getBestCmap()
scale = 24 / font["head"].unitsPerEm
top = font["hhea"].ascent * scale

names = dict(
    re.findall(r"'(\w+)': Icons\.(\w+)", (root / "lib/shared/habit_icons.dart").read_text())
)
icons = (flutter / "packages/flutter/lib/src/material/icons.dart").read_text()
out = root / "android/app/src/main/res/drawable"

for habit, icon in names.items():
    code = int(re.search(rf"IconData {icon} = IconData\((0x\w+)", icons)[1], 16)
    pen = SVGPathPen(glyphs, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
    glyphs[cmap[code]].draw(TransformPen(pen, (scale, 0, 0, -scale, 0, top)))
    (out / f"habit_{habit}.xml").write_text(
        f"""<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFF"
        android:pathData="{pen.getCommands()}" />
</vector>
"""
    )
print(len(names), "icons")
