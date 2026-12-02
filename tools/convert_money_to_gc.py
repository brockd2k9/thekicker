#!/usr/bin/env python3
"""Money in Glory Cash: scenario "money" (a choice's gain or cost) and "savings"
(a requires min / max) were whole league dollars; Glory Cash is now the game's
only currency. Each value is divided by DOLLARS_PER_GC (the old league minimum
salary, $750K, = 45 GC: contracts pay Glory Cash at the same rate) and rounded,
never to 0 (a choice that moved money still moves at least 1 GC). "savings"
requirements then test the Glory Cash in hand.

    python3 tools/convert_money_to_gc.py            # convert (once per file)
    python3 tools/convert_money_to_gc.py --check    # exit 1 if any file still needs it

A converted file gets "money_units": "gc" at the top, so a file is never
converted twice. Only numbers are touched (formatting and every other key stay
as they are).
"""
import glob
import os
import re
import sys

DOLLARS_PER_GC = 16667
MARKER = '"money_units": "gc"'
HERE = os.path.dirname(os.path.abspath(__file__))
FILES = sorted(glob.glob(os.path.join(HERE, "..", "data", "career", "scenarios_*.json")))
PAT = re.compile(r'("(?:money|savings)"\s*:\s*)(-?\d+(?:\.\d+)?)')


def to_gc(dollars: float) -> int:
    if dollars == 0:
        return 0
    n = int(round(abs(dollars) / DOLLARS_PER_GC))
    n = max(n, 1)
    return n if dollars > 0 else -n


def convert_text(text: str) -> str:
    if MARKER in text:
        return text
    out = PAT.sub(lambda m: m.group(1) + str(to_gc(float(m.group(2)))), text)
    # The marker goes first in the top-level object.
    return out.replace("{", "{\n\t" + MARKER + ",", 1) if out != text else out


def main(args):
    check = "--check" in args
    todo = 0
    for f in FILES:
        text = open(f, encoding="utf-8").read()
        new = convert_text(text)
        if new == text:
            continue
        todo += 1
        if check:
            print("needs converting:", os.path.relpath(f))
        else:
            with open(f, "w", encoding="utf-8") as fh:
                fh.write(new)
            print("converted:", os.path.relpath(f))
    return 1 if check and todo else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
