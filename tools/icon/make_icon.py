#!/usr/bin/env python3
"""Placeholder app icon, drawn from the brand colors (scripts/ui/brand/brand.gd).

A white goalpost on dark ink with a red ball arcing through the uprights. Writes
assets/icon/ (see assets/icon/README.md for what each file is for):

    python3 tools/icon/make_icon.py

Replace the files with final art whenever it exists; keep the names and sizes.
"""
import os

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "icon")

INK_0 = (6, 6, 7, 255)
INK_2 = (24, 24, 26, 255)
WHITE = (255, 255, 255, 255)
RED = (224, 16, 30, 255)
RED_HOT = (255, 45, 56, 255)

SS = 4  # supersampling for smooth edges


def background(size: int) -> Image.Image:
    """Dark ink with a soft lighter center."""
    im = Image.new("RGBA", (size, size), INK_0)
    d = ImageDraw.Draw(im)
    steps = 40
    for i in range(steps):
        t = i / steps
        r = size * (0.75 - 0.5 * t)
        c = tuple(int(INK_0[k] + (INK_2[k] - INK_0[k]) * t) for k in range(3)) + (255,)
        d.ellipse([size / 2 - r, size / 2 - r, size / 2 + r, size / 2 + r], fill=c)
    return im


def mark(size: int, scale: float) -> Image.Image:
    """The goalpost and ball, transparent, filling `scale` of the square."""
    n = size * SS
    im = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    s = n * scale
    ox = (n - s) / 2
    oy = (n - s) / 2

    def p(x: float, y: float) -> tuple:
        return (ox + x * s, oy + y * s)

    # Crossbar, uprights, base post.
    d.rectangle([*p(0.18, 0.50 - 0.035), *p(0.82, 0.50 + 0.035)], fill=WHITE)
    d.rectangle([*p(0.18 - 0.035, 0.06), *p(0.18 + 0.035, 0.535)], fill=WHITE)
    d.rectangle([*p(0.82 - 0.035, 0.06), *p(0.82 + 0.035, 0.535)], fill=WHITE)
    d.rectangle([*p(0.5 - 0.035, 0.50), *p(0.5 + 0.035, 0.96)], fill=WHITE)
    # Red flags on top of the uprights.
    for x in (0.18, 0.82):
        d.polygon([p(x - 0.035, 0.06), p(x + 0.035, 0.06), p(x + 0.035, 0.0), p(x - 0.035, 0.0)], fill=RED)
    # Ball between the uprights, tilted, with laces.
    ball = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    bd = ImageDraw.Draw(ball)
    cx, cy = p(0.5, 0.27)
    rx, ry = 0.17 * s, 0.11 * s
    bd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=RED)
    bd.ellipse([cx - rx * 0.86, cy - ry * 0.80, cx + rx * 0.5, cy - ry * 0.05], fill=RED_HOT)
    bd.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], outline=INK_0, width=int(0.012 * s))
    lw = int(0.014 * s)
    bd.line([cx - rx * 0.45, cy, cx + rx * 0.45, cy], fill=WHITE, width=lw)
    for i in range(-2, 3):
        x = cx + i * rx * 0.18
        bd.line([x, cy - ry * 0.32, x, cy + ry * 0.32], fill=WHITE, width=lw)
    ball = ball.rotate(28, resample=Image.BICUBIC, center=(cx, cy))
    im.alpha_composite(ball)
    return im.resize((size, size), Image.LANCZOS)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    # Full icon (project icon, iOS, web, store listing): mark fills most of the square.
    full = background(1024)
    full.alpha_composite(mark(1024, 0.74))
    full.save(os.path.join(OUT, "icon.png"), optimize=True)
    full.resize((512, 512), Image.LANCZOS).convert("RGB").save(os.path.join(OUT, "icon_store_512.png"), optimize=True)
    full.resize((192, 192), Image.LANCZOS).save(os.path.join(OUT, "icon_192.png"), optimize=True)
    # Android adaptive icon (432 px layers): the launcher masks to a circle / squircle and
    # only the center 66% is always visible, so the mark sits inside that.
    background(432).save(os.path.join(OUT, "icon_adaptive_background.png"), optimize=True)
    mark(432, 0.56).save(os.path.join(OUT, "icon_adaptive_foreground.png"), optimize=True)
    # Android 13+ themed (monochrome) icon: the mark in one color.
    mono = mark(432, 0.56)
    alpha = mono.getchannel("A")
    white = Image.new("RGBA", mono.size, WHITE)
    white.putalpha(alpha)
    white.save(os.path.join(OUT, "icon_monochrome.png"), optimize=True)
    for f in sorted(os.listdir(OUT)):
        if f.endswith(".png"):
            print(os.path.join("assets/icon", f))


if __name__ == "__main__":
    main()
