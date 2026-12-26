#!/usr/bin/env python3
"""Draw assets/splash.png, the picture while the game starts, from the icon and the game's font."""
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SIZE = (1600, 900)
INK, PINK, SKY = (41, 38, 61), (242, 69, 133), (143, 208, 245)


def font(size: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(ROOT / "assets/fonts/Fredoka.ttf"), size)
    f.set_variation_by_axes([weight if axis["name"] == b"Weight" else axis["default"] for axis in f.get_variation_axes()])
    return f


def main() -> None:
    icon_file = ROOT / "build/icon.png"
    icon_file.parent.mkdir(exist_ok=True)
    subprocess.run(["convert", "-background", "none", "-density", "160", ROOT / "assets/icon.svg", icon_file], check=True)
    icon = Image.open(icon_file).convert("RGBA").resize((330, 330), Image.Resampling.LANCZOS)
    picture = Image.new("RGB", SIZE, SKY)
    picture.paste(icon, ((SIZE[0] - 330) // 2, 130), icon)
    draw = ImageDraw.Draw(picture)
    draw.text((SIZE[0] // 2, 570), "Links, rechts, links!", font=font(104, 650), fill=PINK, anchor="mm", stroke_width=9, stroke_fill="white")
    draw.text((SIZE[0] // 2, 700), "Gleich geht's los ...", font=font(42, 500), fill=INK, anchor="mm")
    picture.quantize(128).save(ROOT / "assets/splash.png", optimize=True)


main()
