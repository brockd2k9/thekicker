#!/usr/bin/env python3
"""Team logo import: a folder of logo PNGs -> assets/logos/<level>/<team_id>.png

The game finds logos only through TeamLogos (scripts/teams/team_logos.gd),
which looks for res://assets/logos/<level>/<team_id>.png. Adding college or
pro logos needs no code change, only files in the right folder. This tool
makes those files:

    python3 tools/logos/normalize_logos.py high_school ~/Downloads/hs_logos            # dry run: match table
    python3 tools/logos/normalize_logos.py high_school ~/Downloads/hs_logos --apply    # write the logos
    python3 tools/logos/normalize_logos.py college ~/Downloads/cfb --map "UF.png=florida_university" --apply

    python3 tools/logos/normalize_logos.py college ~/Downloads/d2 --map-file tools/logos/maps/college_d2.csv --fill-see-through --apply

The originals are only read, never changed. PNGs in subfolders are found too
(zips often hold a folder); file names must be unique across them.

Matching (file name -> team id in data/teams/<level>.json), loosest last:
  exact      the file is named <team_id>.png
  matched    after ignoring case, spaces, punctuation, "High School" / "HS" /
             "University", the file name is the school (or club) name, the
             name plus the nickname or mascot, or the town plus the nickname
  uncertain  only one team's name starts the file name, but the rest isn't
             its nickname: listed, not imported (confirm it with --map)
  unmatched  no team; and teams with no logo
  map        listed in --map / --map-file (FILE=TEAM_ID, or a CSV with
             columns file,team_id[,note]); team_id "skip" leaves a file out
--apply imports exact, matched and map files only.

Normalizing (each copy):
  * erases the rectangles listed for the team in tools/logos/cleanup.json
    (slivers fused to the emblem's outline, found by eye)
  * keeps the emblem and drops stray slivers of neighboring logos: pieces
    that aren't the largest shape and touch the edge of the cropped area
    (logos cut from a sheet often carry bits of the logo next to them)
  * --keep-large-pieces SHARE: edge pieces at least that share of the emblem
    stay (a letter's separate outer outline, a scene's foreground); only
    small slivers of neighbors are removed
  * --fill-see-through: for art whose dark fill was erased along with the
    background (it looks right on black, but shows through on lighter rows
    and team-color panels): holes ringed by dark pixels become the UI's
    black and faded interior pixels turn opaque; outline-ringed design gaps
    and the soft outer edge stay
  * crops to the emblem, centers it on a transparent square canvas with
    PAD of empty space on every side, at most MAX_SIZE px (never upscaled:
    upscaling only blurs)
  * writes a PNG (RGBA) and its .import file: lossless, mipmaps on, so
    logos stay crisp when drawn small on a phone. (TeamLogos draws them
    with mipmapped linear filtering.)
"""
import argparse
import csv
import json
import os
import re
import sys
from collections import deque

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LEVELS = ("high_school", "college", "pro")
MAX_SIZE = 512
PAD = 0.06            # empty space on each side, as a share of the canvas
SOLID = 64            # alpha at or above this is part of a shape (for finding pieces)
EDGE_TOL = 3          # px: a piece this close to the cropped area's edge "touches" it
KEEP_HALO = 2         # px: faint edge pixels kept around the kept shapes
IGNORE_WORDS = {"high", "school", "hs", "the", "university", "univ", "college", "logo",
                "emblem", "color", "colour", "corrected", "final", "fc", "png"}

IMPORT_FILE = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/logos/{level}/{name}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""


# ---------------------------------------------------------------- matching

def norm_words(s):
    s = re.sub(r"\.png$", "", s, flags=re.I)
    words = re.sub(r"[^a-z0-9]+", " ", s.lower()).split()
    return [w for w in words if w not in IGNORE_WORDS]


def key(s):
    return "".join(norm_words(s))


def load_teams(level):
    with open(os.path.join(ROOT, "data", "teams", level + ".json"), encoding="utf-8") as f:
        return json.load(f).get("teams", [])


def match(files, teams, overrides):
    """-> rows [(file, status, team_id or "", note)], teams without a logo."""
    by_id = {t["id"]: t for t in teams}
    rows = []
    for fn in files:
        stem = os.path.splitext(fn)[0]
        if fn in overrides:
            tid = overrides[fn]
            if tid == "skip":
                rows.append((fn, "skipped", "", "map: skip"))
            elif tid in by_id:
                rows.append((fn, "map", tid, "--map"))
            else:
                rows.append((fn, "unmatched", "", "--map names unknown team " + tid))
            continue
        if stem in by_id:
            rows.append((fn, "exact", stem, "file name is the id"))
            continue
        fk = key(stem)
        hits, partial = [], []
        for t in teams:
            name = key(t.get("name", ""))
            tails = {"", key(t.get("nickname", "")), key(t.get("mascot", ""))}
            heads = {name, key(t.get("city", "")), key(t["id"])}
            if any(h and fk == h + tail for h in heads for tail in tails):
                hits.append(t["id"])
            elif name and fk.startswith(name):
                partial.append(t["id"])
        if len(hits) == 1:
            rows.append((fn, "matched", hits[0], "name + nickname"))
        elif len(hits) > 1:
            rows.append((fn, "uncertain", hits[0], "also fits " + ", ".join(hits[1:])))
        elif len(partial) == 1:
            t = by_id[partial[0]]
            rows.append((fn, "uncertain", partial[0],
                         "school name fits, rest isn't its nickname (%s)" % t.get("nickname", "")))
        else:
            rows.append((fn, "unmatched", "", "no team"))
    used = {r[2] for r in rows if r[1] in ("exact", "matched", "map")}
    missing = [t["id"] for t in teams if t["id"] not in used]
    return rows, missing


# --------------------------------------------------------------- normalize

def _pieces(solid):
    """8-connected pieces of a bool mask -> (label image, [(area, x1, y1, x2, y2)])."""
    h, w = solid.shape
    lab = np.zeros((h, w), np.int32)
    out = [None]
    n = 0
    ys, xs = np.nonzero(solid)
    for y0, x0 in zip(ys.tolist(), xs.tolist()):
        if lab[y0, x0]:
            continue
        n += 1
        lab[y0, x0] = n
        q = deque([(y0, x0)])
        area, x1, y1, x2, y2 = 0, x0, y0, x0, y0
        while q:
            y, x = q.popleft()
            area += 1
            x1, y1, x2, y2 = min(x1, x), min(y1, y), max(x2, x), max(y2, y)
            for yy in (y - 1, y, y + 1):
                if yy < 0 or yy >= h:
                    continue
                for xx in (x - 1, x, x + 1):
                    if 0 <= xx < w and solid[yy, xx] and not lab[yy, xx]:
                        lab[yy, xx] = n
                        q.append((yy, xx))
        out.append((area, x1, y1, x2, y2))
    return lab, out


def _dilate(mask, r):
    out = mask.copy()
    for _ in range(r):
        m = out.copy()
        m[1:, :] |= out[:-1, :]
        m[:-1, :] |= out[1:, :]
        m[:, 1:] |= out[:, :-1]
        m[:, :-1] |= out[:, 1:]
        out = m
    return out


def _erode(mask, r):
    return ~_dilate(~mask, r)


def _split(solid, box, keep_share=None):
    """Pieces of solid -> (kept mask, dropped mask, dropped count): the largest
    piece and pieces clear of the cropped area's edges stay; edge pieces go,
    except (keep_share) ones at least that share of the largest piece's area."""
    lab, pieces = _pieces(solid)
    if len(pieces) < 2:
        return solid.copy(), np.zeros_like(solid), 0
    cx1, cy1, cx2, cy2 = box
    main = max(range(1, len(pieces)), key=lambda i: pieces[i][0])
    m_area, mx1, my1, mx2, my2 = pieces[main]
    keep = np.zeros(len(pieces), bool)
    dropped = 0
    for i in range(1, len(pieces)):
        area, x1, y1, x2, y2 = pieces[i]
        touches = (x1 - cx1 <= EDGE_TOL or y1 - cy1 <= EDGE_TOL
                   or cx2 - x2 <= EDGE_TOL or cy2 - y2 <= EDGE_TOL)
        # a speck (tiny piece) outside the emblem's box is a leftover too
        speck = area < m_area * SPECK and (x2 < mx1 or x1 > mx2 or y2 < my1 or y1 > my2
                                           or x1 < mx1 or x2 > mx2 or y1 < my1 or y2 > my2)
        big = keep_share is not None and area >= m_area * keep_share
        if i == main or big or not (touches or speck):
            keep[i] = True
        else:
            dropped += 1
    keep[0] = False
    kept = keep[lab]
    return kept, solid & ~kept, dropped


ERODE = 3  # px: thin joins this narrow (x2) are cut when looking for slivers
SPECK = 0.01  # pieces under 1% of the emblem's area, outside its box, are dropped


def clean_emblem(im, keep_share=None):
    """RGBA image -> (RGBA image without stray slivers, number of pieces dropped).

    Pass 1 erodes the shapes so a sliver that only touches the emblem's
    outline comes loose; slivers found there are removed (thin parts of the
    emblem that vanish in the erosion, like antennae, are left alone).
    Pass 2 drops whatever loose edge pieces remain."""
    a = np.array(im)
    alpha = a[:, :, 3]
    solid = alpha >= SOLID
    if not solid.any():
        return im, 0
    ys, xs = np.nonzero(solid)
    box = (xs.min(), ys.min(), xs.max(), ys.max())  # the cropped area
    total = 0
    core = _erode(solid, ERODE)
    if core.any():
        kept_c, drop_c, n = _split(core, box, keep_share)
        if n:
            grow = ERODE + 1
            remove = _dilate(drop_c, grow) & ~_dilate(kept_c, grow) & solid
            solid = solid & ~remove
            total += n
    kept, _, n = _split(solid, box, keep_share)
    total += n
    near = _dilate(kept, KEEP_HALO)
    # Faint pixels survive only beside kept shapes; removed ones go entirely.
    a[:, :, 3] = np.where(near & (kept | (alpha < SOLID)), alpha, 0)
    return Image.fromarray(a, "RGBA"), total


FILL_MIN_ALPHA = 24  # fainter than this counts as a hole
FILL_EDGE = 3        # px: the emblem's outer edge band stays soft
FILL_DARK = 90       # a hole ringed by pixels darker than this (0-255) was dark fill
FILL_COLOR = (6, 6, 7)  # what the keyed-out fill becomes (the UI's black, Brand.INK_0)


def _components(mask):
    """4-connected pieces of mask -> label image, count."""
    h, w = mask.shape
    lab = np.zeros((h, w), np.int32)
    n = 0
    for y0, x0 in zip(*np.nonzero(mask)):
        if lab[y0, x0]:
            continue
        n += 1
        lab[y0, x0] = n
        q = deque([(y0, x0)])
        while q:
            y, x = q.popleft()
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < h and 0 <= xx < w and mask[yy, xx] and not lab[yy, xx]:
                    lab[yy, xx] = n
                    q.append((yy, xx))
    return lab, n


def fill_see_through(im):
    """-> (image, holes filled): art whose dark fill was erased with the
    background. Holes inside the emblem ringed by dark pixels become the UI's
    black, and partly see-through pixels inside the emblem are flattened onto
    that black and made opaque: the emblem then looks the way it does on a
    black screen, on any background. Holes ringed by the light outline are
    real gaps in the design and stay; the outer edge band stays soft."""
    a = np.array(im).astype(np.float32)
    alpha = a[:, :, 3]
    clear = alpha < FILL_MIN_ALPHA
    lab, n = _components(clear)
    h, w = clear.shape
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]])).tolist())
    lum = a[:, :, :3].mean(axis=2)
    fill = np.zeros((h, w), bool)
    holes = 0
    for k in range(1, n + 1):
        if k in border:
            continue
        hole = lab == k
        ring = _dilate(hole, 2) & ~hole & ~clear
        if ring.any() and lum[ring].mean() < FILL_DARK:
            fill |= hole
            holes += 1
    inside = _erode(~(np.isin(lab, list(border - {0}))), FILL_EDGE) | fill
    partial = inside & (alpha < 255)
    t = (alpha / 255.0)[..., None]
    flat = a[:, :, :3] * t + np.array(FILL_COLOR, np.float32) * (1.0 - t)
    a[:, :, :3] = np.where(partial[..., None], flat, a[:, :, :3])
    a[:, :, 3] = np.where(partial, 255, alpha)
    return Image.fromarray(a.round().clip(0, 255).astype(np.uint8), "RGBA"), holes


def load_map_file(path):
    """CSV file,team_id[,note] -> {file: team_id}."""
    out = {}
    with open(path, encoding="utf-8", newline="") as f:
        for row in csv.DictReader(f):
            if row.get("file"):
                out[row["file"].strip()] = row["team_id"].strip()
    return out


def load_cleanup(level):
    path = os.path.join(ROOT, "tools", "logos", "cleanup.json")
    if not os.path.exists(path):
        return {}
    with open(path, encoding="utf-8") as f:
        return json.load(f).get(level, {})


def normalize(src_path, erase=(), fill_holes=False, keep_share=None):
    """-> (square RGBA image, number of stray pieces removed). erase: rectangles
    [x1, y1, x2, y2] (inclusive, original pixels) cleared first (cleanup.json)."""
    im = Image.open(src_path).convert("RGBA")
    if erase:
        a = np.array(im)
        for x1, y1, x2, y2 in erase:
            a[y1:y2 + 1, x1:x2 + 1, 3] = 0
        im = Image.fromarray(a, "RGBA")
    if fill_holes:  # first: an emblem full of holes would break into "stray" pieces
        im, _ = fill_see_through(im)
    im, dropped = clean_emblem(im, keep_share)
    box = im.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()
    if box is None:
        raise ValueError("no visible pixels")
    im = im.crop(box)
    w, h = im.size
    side = int(np.ceil(max(w, h) / (1.0 - 2 * PAD)))
    if side > MAX_SIZE:
        s = MAX_SIZE / side
        im = im.resize((max(1, round(w * s)), max(1, round(h * s))), Image.LANCZOS)
        side = MAX_SIZE
        w, h = im.size
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - w) // 2, (side - h) // 2), im)
    return canvas, dropped


# --------------------------------------------------------------------- main

def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("level", choices=LEVELS)
    ap.add_argument("src", help="folder of logo PNGs (only read)")
    ap.add_argument("--apply", action="store_true", help="write the logos (default: just print the match table)")
    ap.add_argument("--map", action="append", default=[], metavar="FILE=TEAM_ID",
                    help="match a file to a team by hand (repeatable)")
    ap.add_argument("--map-file", default=None, metavar="CSV",
                    help="CSV with columns file,team_id[,note] (team_id 'skip' leaves the file out)")
    ap.add_argument("--fill-see-through", action="store_true",
                    help="refill dark fill that was erased with the background (see fill_see_through)")
    ap.add_argument("--keep-large-pieces", type=float, default=None, metavar="SHARE",
                    help="keep edge pieces at least SHARE (e.g. 0.1) of the emblem's area: a letter's "
                         "outer outline or a scene's foreground that only touches the rest at the edge")
    ap.add_argument("--out", default=None, help="output folder (default assets/logos/<level>)")
    args = ap.parse_args(argv)

    overrides = load_map_file(args.map_file) if args.map_file else {}
    for m in args.map:
        f, _, tid = m.partition("=")
        overrides[f.strip()] = tid.strip()
    paths = {}
    for dp, _, fs in os.walk(args.src):
        for f in fs:
            if f.lower().endswith(".png"):
                if f in paths:
                    sys.exit("two files named %s (%s, %s)" % (f, paths[f], os.path.join(dp, f)))
                paths[f] = os.path.join(dp, f)
    files = sorted(paths)
    teams = load_teams(args.level)
    rows, missing = match(files, teams, overrides)

    print("%-36s %-10s %s" % ("FILE", "STATUS", "TEAM / NOTE"))
    for fn, st, tid, note in rows:
        print("%-36s %-10s %s%s" % (fn, st, tid, ("  (" + note + ")") if st != "matched" else ""))
    print("teams with no logo: %s" % (", ".join(missing) if missing else "none"))

    if not args.apply:
        print("\ndry run: nothing written (add --apply)")
        return 0
    out = args.out or os.path.join(ROOT, "assets", "logos", args.level)
    os.makedirs(out, exist_ok=True)
    cleanup = load_cleanup(args.level)
    for fn, st, tid, _ in rows:
        if st not in ("exact", "matched", "map"):
            continue
        img, dropped = normalize(paths[fn], cleanup.get(tid, []), args.fill_see_through, args.keep_large_pieces)
        name = tid + ".png"
        img.save(os.path.join(out, name), optimize=True)
        imp = os.path.join(out, name + ".import")
        if not os.path.exists(imp):  # keep Godot's own (it adds the uid)
            with open(imp, "w", encoding="utf-8") as f:
                f.write(IMPORT_FILE.format(level=args.level, name=name))
        print("wrote %s (%dx%d%s)" % (name, img.size[0], img.size[1],
                                       ", %d stray piece(s) removed" % dropped if dropped else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
