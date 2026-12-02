# Team logos

`<level>/<team_id>.png`: `high_school/`, `college/`, `pro/` (junior colleges are `college`).
The game reads logos only through `TeamLogos` (`scripts/teams/team_logos.gd`); a team without
a file gets a drawn fallback emblem (its initials on a shield), never a blank.

Adding a level's logos is a file drop, no code change:

    python3 tools/logos/normalize_logos.py college <folder of PNGs>            # match table only
    python3 tools/logos/normalize_logos.py college <folder of PNGs> --apply    # write them here
    godot --headless --path . res://tools/check_logos.tscn -- level=college   # who's still missing

The tool matches file names to team ids, removes stray bits of neighboring logos, centers each
logo on a transparent square (512 px max, never upscaled) and writes its `.import` (lossless,
mipmaps on: crisp when drawn small). `.png.import` files here are committed on purpose
(`.gitignore` exception) so those settings travel with the repo.

## What's in here

- `high_school/`: all 21 teams.
- `college/`: Division II, 134 of 160 teams, from the D2 emblem packs via
  `tools/logos/maps/college_d2.csv` (which file is which team; `skip` rows are generic letter
  monograms that didn't match their school, so those 26 schools keep the drawn initials shield).
  The D2 nicknames were renamed to fit the emblem art (`data/teams/source/college_d2.csv`).
  Rebuild with:

      python3 tools/logos/normalize_logos.py college <D2 emblem folder> --map-file tools/logos/maps/college_d2.csv --fill-see-through --apply

  `--fill-see-through` refills dark fill the generator erased with the background (those
  emblems looked fine on black but showed holes on lighter rows and panels).
- `college/`: FCS, all 128 teams, from the FCS RESTART emblem packs via
  `tools/logos/maps/college_fcs.csv` (the first 48 files are numbered only, in program-guide order).
  The emblems are generic mascots, so 123 FCS nicknames were renamed to fit them
  (`data/teams/source/college_fcs.csv`; regional prefixes such as "Bluegrass" kept). Rebuild with:

      python3 tools/logos/normalize_logos.py college <FCS emblem folder> --map-file tools/logos/maps/college_fcs.csv --fill-see-through --apply

- `college/`: FBS, 118 of 138 teams, from the corrected FBS emblem pack via
  `tools/logos/maps/college_fbs.csv`. 94 FBS nicknames were renamed to fit their emblem
  (`data/teams/source/college_fbs.csv`); 15 already fit. 9 letter emblems that are the school's or
  city's initial are kept; 20 generic letters are skipped (those schools keep the drawn initials
  shield). Rebuild with:

      python3 tools/logos/normalize_logos.py college <FBS emblem folder> --map-file tools/logos/maps/college_fbs.csv --keep-large-pieces 0.1 --apply

- `pro/`: all 32 clubs, via `tools/logos/maps/pro.csv`. Seven clubs were renamed to their emblem's
  mascot (Baltimore Vultures, Green Bay Wreckers, Nashville Stars, New York Bombers, Philadelphia
  Birds, Tampa Bay Floridians, St. Louis Arches); `data/teams/source/pro_kpfl.csv` now has an `ID`
  column so every club keeps its id (saves, rivalries, the record book). Rebuild with:

      python3 tools/logos/normalize_logos.py pro <pro emblem folder> --map-file tools/logos/maps/pro.csv --apply

- JUCO: none yet (drawn fallback).
