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
