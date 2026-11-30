#!/usr/bin/env python3
"""Draft points: the old 0-100 draft score x15 (no upper limit; tiers in progression.json "draft":
Unwanted below 550, Undrafted Free Agent 550, 7th Round 1000 ... 1st Round 2500).

    python3 tools/convert_draft_units.py            # convert (once per file)
    python3 tools/convert_draft_units.py --check    # exit 1 if any file still needs it

Every numeric "draft" value is multiplied by 15 (CareerData.DRAFT_SCALE): choice gains and losses,
kick-challenge blocks, requires min / max. A scenario's "draft": true (an unwritten graph entry) is a
bool and is left alone. A converted file gets "draft_units": 2500 at the top
(CareerContent.DRAFT_UNITS); files without it are read by the engine at the old scale (x15), so a
file is never converted without the marker, and never twice. Same files as
tools/convert_recruiting_units.py; progression.json is gameplay's and is not touched.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import convert_recruiting_units as conv  # noqa: E402

UNITS = 2500
FACTOR = 15
conv.configure("draft", UNITS, FACTOR)
convert_text = conv.convert_text

if __name__ == "__main__":
    sys.exit(conv.main(sys.argv[1:]))
