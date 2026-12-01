class_name BallSpotConfig
extends Resource
## Where the ball is spotted across the field (BallSpot), and the hash marks
## the field paints. Edit res://tuning/ball_spot.tres in the inspector.
##
## The field is 160 ft (53 1/3 yd) wide. Offsets are meters from the middle of
## the field (the hash marks' distance from the middle). The posts are always
## in the middle, so a spot off center kicks at an angle (real geometry: the
## opening between the uprights looks narrower and the ball travels a little
## farther). The official kick distance stays the yard-line distance.
##
## The goalposts' width per level is CareerTuning "Goalposts" (goal_width_*).

const PATH := "res://tuning/ball_spot.tres"

const LEVEL_HIGH_SCHOOL := "high_school"
const LEVEL_COLLEGE := "college"
const LEVEL_PRO := "pro"
const LEVELS := [LEVEL_HIGH_SCHOOL, LEVEL_COLLEGE, LEVEL_PRO]

@export_group("Hash marks")
## High school: hashes 53 ft 4 in apart (the field in thirds): 26 ft 8 in each side.
@export var hash_offset_high_school_m: float = 8.128
## College: hashes 40 ft apart: 20 ft each side.
@export var hash_offset_college_m: float = 6.096
## Pro: hashes 18 ft 6 in apart (in line with regulation uprights): 9 ft 3 in each side.
@export var hash_offset_pro_m: float = 2.819

@export_group("Field goal spot roll")
## Share of field goals spotted in the middle of the field.
@export_range(0.0, 1.0) var weight_center: float = 0.35
## Share spotted somewhere between the middle and a hash (either side, even split).
@export_range(0.0, 1.0) var weight_between: float = 0.40
## Share spotted on a hash (left / right, even split).
@export_range(0.0, 1.0) var weight_hash: float = 0.25
## A "between" spot lands this share of the way from the middle to the hash,
## uniformly (so it never looks like the middle or the hash itself).
@export_range(0.0, 1.0) var between_min_frac: float = 0.15
@export_range(0.0, 1.0) var between_max_frac: float = 0.85

@export_group("Simulated kicks")
## Simulated kicks without a distance model (the backup kicker when you're
## benched): make chance lost per yard the angle adds (BallSpot.equivalent_yards
## minus the yard-line distance). A 20-yarder from a high school hash plays
## about 3.8 yards longer: -3.8% at 0.01.
@export_range(0.0, 0.1) var sim_make_cost_per_yard: float = 0.01

@export_group("Stats")
## My Stats buckets: a spot at least this share of the way to a hash counts
## as that hash ("Left Hash" / "Right Hash"); closer to the middle: "Middle".
@export_range(0.0, 1.0) var stats_hash_frac: float = 0.5

static var _default: BallSpotConfig


static func get_default() -> BallSpotConfig:
	if _default == null:
		var r: Variant = load(PATH) if ResourceLoader.exists(PATH) else null
		_default = r if r is BallSpotConfig else BallSpotConfig.new()
	return _default


## The hash marks' distance from the middle (m) for a level ("" = pro).
func hash_offset(level: String) -> float:
	match level:
		LEVEL_HIGH_SCHOOL:
			return hash_offset_high_school_m
		LEVEL_COLLEGE:
			return hash_offset_college_m
	return hash_offset_pro_m


## The level of a Career stage (CareerData.STAGE_*): juco plays college rules,
## free agents pro rules.
static func level_for_stage(stage: String) -> String:
	match stage:
		CareerData.STAGE_HIGH_SCHOOL:
			return LEVEL_HIGH_SCHOOL
		CareerData.STAGE_COLLEGE, CareerData.STAGE_JUCO:
			return LEVEL_COLLEGE
	return LEVEL_PRO
