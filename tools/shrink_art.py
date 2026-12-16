#!/usr/bin/env python3
"""Shrink oversized game art in place, so it doesn't bloat the exported app.

Pictures are shown small (base screen is 720 px wide; phones draw it at up to ~2x):
  shop items  banner 240 px tall, thumb 96 px      -> longest side 768 px
  trophies    140 px in the room, 220 px detail    -> longest side 512 px
  logos       already 512 px max (tools/logos/normalize_logos.py)

Never upscales, keeps the aspect and the alpha. Run it after dropping in new art:

    python3 tools/shrink_art.py            # report only
    python3 tools/shrink_art.py --apply    # rewrite the files that are too big
"""
import glob
import os
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIMITS = {
    "assets/shop/items/*.png": 768,
    "assets/trophies/*.png": 512,
}


def main() -> int:
    apply = "--apply" in sys.argv[1:]
    before = after = 0
    changed = 0
    for pattern, limit in LIMITS.items():
        for path in sorted(glob.glob(os.path.join(ROOT, pattern))):
            size = os.path.getsize(path)
            before += size
            with Image.open(path) as im:
                w, h = im.size
                if max(w, h) <= limit:
                    after += size
                    continue
                scale = limit / float(max(w, h))
                new = (max(1, round(w * scale)), max(1, round(h * scale)))
                rel = os.path.relpath(path, ROOT)
                if not apply:
                    print(f"{rel}: {w}x{h} -> {new[0]}x{new[1]}")
                    after += size
                    changed += 1
                    continue
                mode = "RGBA" if ("A" in im.getbands() or "transparency" in im.info) else "RGB"
                out = im.convert(mode).resize(new, Image.LANCZOS)
            out.save(path, optimize=True)
            new_size = os.path.getsize(path)
            after += new_size
            changed += 1
            print(f"{rel}: {w}x{h} -> {new[0]}x{new[1]}, {size // 1024} KB -> {new_size // 1024} KB")
    verb = "shrunk" if apply else "too big (run with --apply)"
    print(f"{changed} file(s) {verb}; total {before / 1e6:.1f} MB -> {after / 1e6:.1f} MB")
    return 0


if __name__ == "__main__":
    sys.exit(main())
