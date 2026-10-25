#!/usr/bin/env python3
"""Warm the blue-lavender greys of Kenney's palettes (tools/palettes/<kit>.png) into
assets/kenney/<kit>/Textures/colormap.png; saturated colours stay. Run: python3 tools/warm_palettes.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
KITS = ["roads", "city", "suburban"]


def warm(c):
    r, g, b = c[:3]
    hi, lo = max(r, g, b), min(r, g, b)
    if hi == 0 or (hi - lo) / hi > 0.3 or b < r:
        return c
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    lum = min(255.0, lum * 1.06 + 6)
    return (min(255, int(lum * 1.02 + 3)), min(255, int(lum)), int(lum * 0.94)) + tuple(c[3:])


for kit in KITS:
    src = Image.open(ROOT / "tools" / "palettes" / f"{kit}.png").convert("RGBA")
    out = src.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            px[x, y] = warm(px[x, y])
    out.save(ROOT / "assets" / "kenney" / kit / "Textures" / "colormap.png")
    print("warmed", kit)
