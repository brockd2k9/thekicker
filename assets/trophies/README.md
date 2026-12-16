# Trophy art

One PNG per trophy, named by its trophy id (`TrophyArt`, `scripts/ui/career/trophy_art.gd`).
A missing file shows a generic placeholder, so add them in any order. Locked trophies use
the same PNG as a dark silhouette (shader), so a transparent background matters: the
silhouette is the image's alpha.

Suggested: square, transparent background, about 512x512, the trophy centered with a little
margin. Shown at 140 px in the room and 220 px in the detail panel (720-wide base screen).

| File | Trophy |
|---|---|
| hs_region_champs.png | Region Champions |
| hs_state_champs.png | State Champions |
| hs_all_region.png | All-Region Kicker |
| hs_all_state.png | All-State Kicker |
| hs_hall_of_honor.png | Hoboken Hall of Honor |
| col_conf_champs.png | Conference Champions (college) |
| col_bowl_champs.png | Bowl Game Champions |
| col_national_champs.png | National Champions |
| col_all_conference.png | All-Conference |
| col_all_american.png | All-American |
| col_golden_boot.png | Golden Boot Award |
| pro_conf_champs.png | Conference Champions (pro) |
| pro_league_champs.png | League Champions |
| pro_league_ring.png | The championship ring shown next to League Champions |
| pro_all_star.png | All-Star Selection |
| pro_all_pro.png | First-Team All-Pro |
| pro_kicker_of_year.png | Kicker of the Year |
| pro_game_ball.png | Game Ball |
| legacy_jersey_hs.png | Jersey Retired – High School |
| legacy_jersey_col.png | Jersey Retired – College |
| legacy_jersey_pro.png | Jersey Retired – Pro |
| legacy_hall_of_fame.png | Hall of Fame |

Images are kept at 512 px on the longest side. After adding new ones, run
`python3 tools/shrink_art.py --apply` so a full-size original doesn't bloat the app download.
