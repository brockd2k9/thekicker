#!/usr/bin/env python3
"""School offer bars: tools/recruiting/school_bars.csv -> data/recruiting/school_bars.json.

    python3 tools/recruiting/import_school_bars.py

The CSV is the user's list (Division, School, ..., Recruiting Offer Threshold),
matched to the team database (data/teams/college.json) by school name and
division. Every four-year college must be listed exactly once.
"""
import csv
import json
import os
import sys

# The game's bars are the sheet's thresholds x BAR_SCALE (rounded). 0.7 puts
# Mid-majors from about 455 (3 stars) and Top programs from about 630 (4 stars)
# for the recruiting points retune; the sheet keeps the original numbers.
BAR_SCALE = 0.7

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    teams = json.load(open(os.path.join(ROOT, "data/teams/college.json")))["teams"]
    by_name = {t["name"]: t for t in teams if t["division"] != "JUCO"}
    bars = {}
    errors = []
    with open(os.path.join(ROOT, "tools/recruiting/school_bars.csv"), newline="") as f:
        for row in csv.DictReader(f):
            t = by_name.get(row["School"])
            if t is None:
                errors.append("unknown school: %s" % row["School"])
            elif t["division"] != row["Division"]:
                errors.append("%s is %s, not %s" % (row["School"], t["division"], row["Division"]))
            elif t["id"] in bars:
                errors.append("listed twice: %s" % row["School"])
            else:
                bars[t["id"]] = int(round(int(row["Recruiting Offer Threshold"]) * BAR_SCALE))
    for name, t in by_name.items():
        if t["id"] not in bars:
            errors.append("missing: %s" % name)
    if errors:
        print("\n".join(errors))
        return 1
    out = {"_doc": "Recruiting points each college needs before it can offer (Progression.school_bar). "
           "Meeting the bar makes an offer possible, not automatic (progression.json offers). "
           "Source: tools/recruiting/school_bars.csv x BAR_SCALE (0.7), imported by tools/recruiting/import_school_bars.py.",
           "bars": dict(sorted(bars.items()))}
    os.makedirs(os.path.join(ROOT, "data/recruiting"), exist_ok=True)
    with open(os.path.join(ROOT, "data/recruiting/school_bars.json"), "w") as f:
        json.dump(out, f, indent="\t")
        f.write("\n")
    print("%d schools" % len(bars))
    return 0


if __name__ == "__main__":
    sys.exit(main())
