class_name TrophyConfig
extends Resource
## Every number for the Career Mode Trophy Room (Trophies), in one place.
## Edit the defaults here, or save a TrophyConfig as res://tuning/trophies.tres
## and edit it in the Inspector (the file wins when it exists).
## Read through Trophies.config().
##
## Team trophies need no numbers: they come straight from the league standings
## and the postseason (League, Postseason).
##
## SEASON HONORS (All-Region ... Kicker of the Year) are judged when the season
## ends (after the postseason), on the season's kicking stats, postseason games
## included. The game doesn't simulate the other kickers' seasons, so each
## honor is a set of minimums, ALL of which must be met:
##   games     share of the stage's regular-season games played (0.7 = 7 of 10)
##   fg_made   field goals made
##   fg_pct    field goal % (0..1)
##   min_att   field goal attempts (so 3 of 3 is not "100%")
##   long      longest field goal made (yards)
##   clutch    clutch makes: game-winning or game-tying field goals (kick log)
## Honors are tiered and cumulative: a kicker who clears a higher bar also gets
## the lower honors of that stage (an All-American is also All-Conference).
## Starting values were set against the fictional record book's seasons
## (data/records), share of all past seasons that clear each bar:
##   High school  All-Region ~8%     All-State under 1.7% (before clutch)
##   College      All-Conference ~9%  All-American under 1.3%  Golden Boot under 0.3%
##   Pro          All-Star ~9%       All-Pro under 3.5%  Kicker of the Year under 0.7%
## (For scale: a 90th-percentile season is 11 FG made in high school, 15 in
## college, 28 in the pros.)
##
## CAREER BARS (Hall of Honor, Jersey Retired) are judged when the player
## leaves a stage, on that stage's seasons (history): every key must be met.
##   fg_made, fg_pct, min_att, long   career totals at that stage
##   seasons   seasons played at that stage
##   honors    {trophy id: count}: the honor trophies already won at that
##             stage (ALL must be met)
##   titles    team titles at that stage (any of the stage's championship
##             trophies: state / bowl / national / league), at least this many
## The pro jersey and the Hall of Fame use the Hall of Fame vote
## (HallOfFame.evaluate, its Glory Points; CareerTuning "Hall of Fame").
##
## CHARACTER: coach trust (the head coach at that stage, 0-100; 50 = neutral)
## below min_coach_trust, character concerns that were never rebuilt (story
## flag), more suspensions than max_suspensions, or ever being dismissed block
## the Hall of Honor, every retired jersey and the Hall of Fame (as they hurt
## draft chances).

@export_group("Season honors: high school")
@export var hs_all_region: Dictionary = {"games": 0.7, "fg_made": 11, "fg_pct": 0.78, "min_att": 12, "long": 0, "clutch": 0}
@export var hs_all_state: Dictionary = {"games": 0.8, "fg_made": 15, "fg_pct": 0.85, "min_att": 16, "long": 45, "clutch": 1}

@export_group("Season honors: college")
@export var col_all_conference: Dictionary = {"games": 0.7, "fg_made": 15, "fg_pct": 0.80, "min_att": 16, "long": 0, "clutch": 0}
@export var col_all_american: Dictionary = {"games": 0.8, "fg_made": 19, "fg_pct": 0.86, "min_att": 20, "long": 50, "clutch": 1}
@export var col_golden_boot: Dictionary = {"games": 0.9, "fg_made": 21, "fg_pct": 0.90, "min_att": 22, "long": 52, "clutch": 2}

@export_group("Season honors: pro")
@export var pro_all_star: Dictionary = {"games": 0.75, "fg_made": 27, "fg_pct": 0.86, "min_att": 29, "long": 0, "clutch": 0}
@export var pro_all_pro: Dictionary = {"games": 0.85, "fg_made": 29, "fg_pct": 0.89, "min_att": 31, "long": 52, "clutch": 1}
@export var pro_kicker_of_year: Dictionary = {"games": 0.95, "fg_made": 32, "fg_pct": 0.92, "min_att": 33, "long": 55, "clutch": 2}

@export_group("Career bars")
## Leaving high school: the town's Hall of Honor.
@export var hs_hall_of_honor: Dictionary = {"seasons": 3, "fg_made": 30, "fg_pct": 0.75, "min_att": 36, "long": 0,
	"honors": {"hs_all_region": 1}, "titles": 0}
## Leaving high school: the number is retired ("legendary": a far higher bar).
@export var legacy_jersey_hs: Dictionary = {"seasons": 4, "fg_made": 45, "fg_pct": 0.84, "min_att": 50, "long": 50,
	"honors": {"hs_all_state": 2}, "titles": 1}
## Leaving college (drafted, signed, or out of football).
@export var legacy_jersey_col: Dictionary = {"seasons": 3, "fg_made": 55, "fg_pct": 0.85, "min_att": 62, "long": 52,
	"honors": {"col_all_american": 2}, "titles": 0}
## Retired by the club he played the most pro seasons for: Hall of Fame vote
## Glory Points (HallOfFame) and seasons with that club. Above the draft's
## 1st-round bar (Glory Points only add up) and out of reach before 15 pro
## seasons, like the Hall of Fame tiers.
@export var pro_jersey_glory: int = 5250
@export var pro_jersey_club_seasons: int = 7

@export_group("Character")
@export_range(0.0, 100.0) var min_coach_trust: float = 40.0
## More suspensions than this (career) blocks every career trophy.
@export var max_suspensions: int = 1
## Character concerns (never rebuilt) block career trophies.
@export var concerns_block: bool = true
## Ever dismissed blocks career trophies.
@export var dismissed_block: bool = true

@export_group("Game Ball")
## A made field goal that takes the lead (or wins it) in the last this-many
## seconds of the 4th quarter, or in overtime, in a game your team wins.
@export var game_ball_seconds: float = 120.0
## Which stages can earn it (the trophy is on the pro shelf).
@export var game_ball_stages: PackedStringArray = PackedStringArray(["pro"])


## The honor's minimums by trophy id ({} = not a season honor).
func honor(id: String) -> Dictionary:
	var v: Variant = get(id) if id in HONOR_IDS else null
	return v if v is Dictionary else {}


## The career bar by trophy id ({} = none).
func bar(id: String) -> Dictionary:
	var v: Variant = get(id) if id in BAR_IDS else null
	return v if v is Dictionary else {}


const HONOR_IDS := ["hs_all_region", "hs_all_state", "col_all_conference", "col_all_american", "col_golden_boot",
	"pro_all_star", "pro_all_pro", "pro_kicker_of_year"]
const BAR_IDS := ["hs_hall_of_honor", "legacy_jersey_hs", "legacy_jersey_col"]
