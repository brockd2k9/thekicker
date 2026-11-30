#!/usr/bin/env python3
"""Recruiting points: the old 0-100 scale x10 (150 = one star, 750 = five stars; no upper limit).

    python3 tools/convert_recruiting_units.py            # convert (once per file)
    python3 tools/convert_recruiting_units.py --check    # exit 1 if any file still needs it

Every numeric "recruiting" value is multiplied by 10: choice gains and losses,
kick-challenge blocks (on_pass / on_fail), requires min / max (also inside
any_of), trait passives. A converted file gets "recruiting_units": 1000 at the
top; files without it are still read by the engine at the old scale (x10), so
a file is never converted without the marker, and never twice.
Covers data/career/scenarios_*.json and the authoring sources that feed them
(tools/authoring/*.json, tools/authoring/work/*.json), so a re-import can't bring
old values back. progression.json is gameplay's and is not touched.
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
UNITS = 1000
FACTOR = 10
KEY = "recruiting"


## The same conversion for another points metric (tools/convert_draft_units.py).
def configure(key, units, factor):
    global KEY, UNITS, FACTOR, NUM
    KEY, UNITS, FACTOR = key, units, factor
    NUM = re.compile(r'("%s"\s*:\s*)(-?\d+(?:\.\d+)?)' % key)


def marker():
    return KEY + "_units"


def scale(x):
    n = 0
    if isinstance(x, dict):
        for k, v in x.items():
            if k == KEY and isinstance(v, (int, float)) and not isinstance(v, bool):
                nv = v * FACTOR
                x[k] = int(round(nv)) if float(nv).is_integer() else nv
                n += 1
            else:
                n += scale(v)
    elif isinstance(x, list):
        for i in x:
            n += scale(i)
    return n


def files():
    out = sorted(glob.glob(os.path.join(ROOT, "data", "career", "scenarios_*.json")))
    out += sorted(glob.glob(os.path.join(ROOT, "tools", "authoring", "*.json")))
    out += sorted(glob.glob(os.path.join(ROOT, "tools", "authoring", "work", "*.json")))
    return out


NUM = re.compile(r'("recruiting"\s*:\s*)(-?\d+(?:\.\d+)?)')


def _times(m):
    v = float(m.group(2)) * FACTOR
    return m.group(1) + (str(int(round(v))) if v.is_integer() else repr(v))


## Text-preserving conversion: only the numbers change, plus one marker line,
## so hand-formatted files keep their layout. Returns (new text, values) or None.
def convert_text(raw):
    new, n = NUM.subn(_times, raw)
    i = raw.find("{")
    nl = new.find("\n", i)
    if nl < 0:
        return None
    indent = new[nl + 1:len(new) - len(new[nl + 1:].lstrip(" \t"))]
    new = new[:nl + 1] + indent + '"%s": %d,\n' % (marker(), UNITS) + new[nl + 1:]
    return new, n


def main(argv):
    check = "--check" in argv
    todo = 0
    for path in files():
        with open(path, encoding="utf-8") as f:
            raw = f.read()
        doc = json.loads(raw)
        if not isinstance(doc, dict) or doc.get(marker()) == UNITS:
            continue
        data_file = os.path.basename(os.path.dirname(path)) == "career"
        expected = json.loads(raw)
        n = scale(expected)
        if n == 0 and not data_file:
            continue  # an authoring source with no values for this metric: nothing to change
        todo += 1
        if check:
            print("needs converting:", os.path.relpath(path, ROOT))
            continue
        res = convert_text(raw)
        got = json.loads(res[0]) if res else None
        if got is not None:
            got.pop(marker(), None)
        if res is None or got != expected or res[1] != n:
            print("ERROR: text conversion didn't match for", os.path.relpath(path, ROOT))
            return 1
        with open(path, "w", encoding="utf-8") as f:
            f.write(res[0])
        print(f"{os.path.relpath(path, ROOT)}: {n} value(s) x{FACTOR}")
    if check:
        print("all converted" if todo == 0 else f"{todo} file(s) to convert")
        return 1 if todo else 0
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
