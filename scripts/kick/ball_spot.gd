class_name BallSpot
extends RefCounted
## Where the ball is spotted across the field for a field goal / extra point.
## Offsets are meters from the middle of the field, + = the kicker's right.
## The posts never move: a spot off the middle kicks at an angle (the kick
## scene moves the ball, the formation and the camera sideways). The official
## distance (the "42 YD" label, stats, records) stays the yard-line distance.
## Every number: BallSpotConfig (res://tuning/ball_spot.tres).
##
## A spot spec (KickSituation.spot, Daily / Challenge scenarios, Career calls):
##   null / "" / "CENTER"       the middle of the field
##   "LEFT_HASH" / "RIGHT_HASH" on that hash
##   {"offset_ft": -12.5}       an exact offset in feet (+ = right)
##   {"offset_m": 3.0}          an exact offset in meters (+ = right)
## Resolved against the field's hash marks and never outside them.

const CENTER := "CENTER"
const LEFT_HASH := "LEFT_HASH"
const RIGHT_HASH := "RIGHT_HASH"
const FOOT := 0.3048
## Spots closer than this (m) count as the middle / exactly on the hash.
const SNAP_M := 0.01

## Debug (Career Debug > Try Kicks, tests): a spot spec forced on every field
## goal and extra point the kick scene plays (null = off). "ROLL" = roll a
## field goal spot every kick (Practice-style kicks off the middle).
static var debug_force: Variant = null


## The spot (offset in m) for a spec on a field whose hashes sit hash_m from
## the middle. Clamped to the hashes.
static func resolve(spec: Variant, hash_m: float) -> float:
	var x := 0.0
	if spec is String or spec is StringName:
		match str(spec).to_upper():
			LEFT_HASH:
				x = -hash_m
			RIGHT_HASH:
				x = hash_m
	elif spec is Dictionary:
		var d: Dictionary = spec
		if d.has("offset_m"):
			x = float(d["offset_m"])
		elif d.has("offset_ft"):
			x = float(d["offset_ft"]) * FOOT
	elif spec is float or spec is int:
		x = float(spec)
	return clampf(x, -absf(hash_m), absf(hash_m))


## The spec for an exact offset (stored on Career calls and saved).
static func spec_m(x: float) -> Dictionary:
	return {"offset_m": snappedf(x, 0.001)}


## Seed for one field goal's spot: the save's seed, season, week and the
## attempt's number in the game, so reloading never rerolls it.
static func seed_for(save_seed: int, season: int, week: int, attempt: int) -> int:
	return hash("ball_spot|%d|%d|%d|%d" % [save_seed, season, week, attempt])


## A field goal's spot (m) for a field with hashes hash_m from the middle:
## center / between / on a hash (BallSpotConfig weights), sides split evenly.
## Uses its own generator, so nothing else's random numbers move.
static func roll_fg(seed: int, hash_m: float, cfg: BallSpotConfig = null) -> float:
	if cfg == null:
		cfg = BallSpotConfig.get_default()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var total := maxf(cfg.weight_center + cfg.weight_between + cfg.weight_hash, 0.0001)
	var u := rng.randf() * total
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var frac := rng.randf_range(cfg.between_min_frac, cfg.between_max_frac)
	if u < cfg.weight_center:
		return 0.0
	if u < cfg.weight_center + cfg.weight_between:
		return snappedf(side * frac * hash_m, 0.001)
	return side * hash_m


## "Middle", "Left Hash", "Right Hash", "Left of Center", "Right of Center".
static func label(x: float, hash_m: float) -> String:
	if absf(x) < SNAP_M:
		return "Middle"
	var side := "Left" if x < 0.0 else "Right"
	if absf(absf(x) - absf(hash_m)) < SNAP_M:
		return side + " Hash"
	return side + " of Center"


## My Stats bucket: "left" / "middle" / "right" (BallSpotConfig.stats_hash_frac).
static func bucket(x: float, hash_m: float, cfg: BallSpotConfig = null) -> String:
	if cfg == null:
		cfg = BallSpotConfig.get_default()
	if absf(x) < SNAP_M or absf(hash_m) < SNAP_M or absf(x) < cfg.stats_hash_frac * absf(hash_m) - SNAP_M:
		return "middle"
	return "left" if x < 0.0 else "right"


# --- geometry (posts centered at x = 0, distance_m downfield) ---------------------

## Yaw (degrees, + = right) from the ball at x straight at the middle of the posts.
static func aim_yaw_deg(x: float, distance_m: float) -> float:
	return rad_to_deg(atan2(-x, maxf(distance_m, 0.01)))


## The straight-line distance to the middle of the posts, in yards (what the
## ball really has to carry; the official distance is still `yards`).
static func true_yards(yards: float, x: float) -> float:
	var d := yards * KickSituation.YARD_TO_M
	return sqrt(d * d + x * x) / KickSituation.YARD_TO_M


## The center kick that leaves the same opening between the uprights as this
## spot (yards): the angle makes the posts look narrower and farther away.
## half_width: half the gap between the uprights (m).
static func equivalent_yards(yards: float, x: float, half_width: float) -> float:
	var ax := absf(x)
	if ax < SNAP_M or half_width <= 0.0:
		return yards
	var d := maxf(yards * KickSituation.YARD_TO_M, 0.01)
	var opening := atan((ax + half_width) / d) - atan((ax - half_width) / d)
	return half_width / tan(opening * 0.5) / KickSituation.YARD_TO_M


## The two edges of the make window from this spot, as yaw offsets (degrees)
## from the line at the middle of the posts: [left edge (negative), right edge].
## Off the middle they're uneven (the far upright is the tighter side).
static func make_window_deg(x: float, distance_m: float, half_width: float) -> Vector2:
	var d := maxf(distance_m, 0.01)
	var mid := atan2(-x, d)
	return Vector2(rad_to_deg(atan2(-half_width - x, d) - mid), rad_to_deg(atan2(half_width - x, d) - mid))
