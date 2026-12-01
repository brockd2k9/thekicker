extends "res://tests/test_case.gd"
## Ball placement across the field (BallSpot, BallSpotConfig): the spot roll,
## the hash marks per level, the kick scene's geometry (the real field-goal
## scene: ball, formation, camera, launch), Career calls and My Stats.

const FIELD_GOAL := preload("res://scenes/field_goal.tscn")
const YARD := 0.9144
## One stadium per level: its hash marks (StadiumSpec reads BallSpotConfig).
const LEVEL_STADIUM := {"high_school": "hs_2", "college": "college_mid", "pro": "pro_2"}
const LEVEL_STAGE := {"high_school": "high_school", "college": "college", "pro": "pro"}

var cfg := BallSpotConfig.get_default()
var t := CareerTuning.get_default()


## A kick mode that serves one fixed place kick.
class SpotMode:
	extends KickMode
	var yards := 30
	var spot: Variant = null
	var type := KickSituation.KickType.FIELD_GOAL

	func next_situation(_rng: RandomNumberGenerator, _tuning: KickTuning, wind: Wind) -> KickSituation:
		var s := KickSituation.new()
		s.kick_type = type
		s.distance_yards = yards
		s.spot = spot
		s.label = "TEST"
		wind.set_conditions(RandomNumberGenerator.new(), KickTuning.new(), 0.0, 0.0)
		return s

	func kick_type() -> int:
		return type

	func wants_next_kick() -> bool:
		return false


func _half(level: String) -> float:
	return t.goal_width_for(LEVEL_STAGE[level]) * 0.5


# --- config and hash marks ----------------------------------------------------------------

func test_hash_widths_are_regulation() -> void:
	# 53 ft 4 in, 40 ft and 18 ft 6 in apart.
	eq(snappedf(cfg.hash_offset("high_school") * 2.0 / 0.3048, 0.01), 53.33, "high school hashes 53'4\" apart")
	eq(snappedf(cfg.hash_offset("college") * 2.0 / 0.3048, 0.01), 40.0, "college hashes 40' apart")
	eq(snappedf(cfg.hash_offset("pro") * 2.0 / 0.3048, 0.01), 18.5, "pro hashes 18'6\" apart")
	eq(cfg.weight_center + cfg.weight_between + cfg.weight_hash, 1.0, "spot weights add up to 1")


func test_stadiums_paint_the_config_hashes() -> void:
	for id in StadiumSpec.preset_ids():
		var st := StadiumSpec.preset(id)
		check(st.level in BallSpotConfig.LEVELS, "%s has a level" % id)
		eq(st.hash_x, cfg.hash_offset(st.level), "%s paints its level's hashes" % id)
	eq(StadiumSpec.new().level, "", "the practice field has no level")


func test_level_for_stage() -> void:
	eq(BallSpotConfig.level_for_stage(CareerData.STAGE_HIGH_SCHOOL), "high_school", "high school")
	eq(BallSpotConfig.level_for_stage(CareerData.STAGE_JUCO), "college", "juco plays college hashes")
	eq(BallSpotConfig.level_for_stage(CareerData.STAGE_FREE_AGENT), "pro", "free agent plays pro hashes")


# --- the roll -----------------------------------------------------------------------------

func test_rolls_never_leave_the_hashes() -> void:
	for level in BallSpotConfig.LEVELS:
		var hash_m := cfg.hash_offset(level)
		var n := 20000
		var counts := {"center": 0, "between": 0, "left_hash": 0, "right_hash": 0, "outside": 0}
		for i in n:
			var x := BallSpot.roll_fg(BallSpot.seed_for(7, 2, 5, i), hash_m)
			if absf(x) > hash_m + 1e-6:
				counts["outside"] += 1
			elif absf(x) < BallSpot.SNAP_M:
				counts["center"] += 1
			elif absf(x + hash_m) < 1e-6:
				counts["left_hash"] += 1
			elif absf(x - hash_m) < 1e-6:
				counts["right_hash"] += 1
			else:
				counts["between"] += 1
				var frac := absf(x) / hash_m
				check(frac >= cfg.between_min_frac - 0.001 and frac <= cfg.between_max_frac + 0.001,
					"%s: between spot %.3f inside the between band" % [level, frac])
		eq(counts["outside"], 0, "%s: no spot outside the hashes" % level)
		check(absf(counts["center"] / float(n) - 0.35) < 0.02, "%s: ~35%% center (%d)" % [level, counts["center"]])
		check(absf(counts["between"] / float(n) - 0.40) < 0.02, "%s: ~40%% between (%d)" % [level, counts["between"]])
		check(absf(counts["left_hash"] / float(n) - 0.125) < 0.015, "%s: ~12.5%% left hash" % level)
		check(absf(counts["right_hash"] / float(n) - 0.125) < 0.015, "%s: ~12.5%% right hash" % level)


func test_specs_resolve_inside_the_hashes() -> void:
	var h := cfg.hash_offset("college")
	eq(BallSpot.resolve(null, h), 0.0, "no spot = the middle")
	eq(BallSpot.resolve("CENTER", h), 0.0, "CENTER")
	eq(BallSpot.resolve("LEFT_HASH", h), -h, "LEFT_HASH")
	eq(BallSpot.resolve("right_hash", h), h, "RIGHT_HASH (any case)")
	eq(BallSpot.resolve({"offset_ft": -10.0}, h), -10.0 * 0.3048, "exact offset in feet")
	eq(BallSpot.resolve({"offset_m": 2.5}, h), 2.5, "exact offset in meters")
	eq(BallSpot.resolve({"offset_ft": 60.0}, h), h, "an exact offset never past the hash")
	eq(BallSpot.label(0.0, h), "Middle", "label middle")
	eq(BallSpot.label(-h, h), "Left Hash", "label left hash")
	eq(BallSpot.label(1.0, h), "Right of Center", "label between")
	eq(BallSpot.bucket(-h, h), "left", "stats bucket left hash")
	eq(BallSpot.bucket(0.6 * h, h), "right", "stats: most of the way to the hash counts as the hash")
	eq(BallSpot.bucket(0.3 * h, h), "middle", "stats: near the middle counts as middle")


# --- geometry -----------------------------------------------------------------------------

func test_angle_hurts_short_kicks_more_than_long() -> void:
	for level in BallSpotConfig.LEVELS:
		var h := cfg.hash_offset(level)
		var half := _half(level)
		var short := BallSpot.equivalent_yards(20, h, half) - 20.0
		var long := BallSpot.equivalent_yards(50, h, half) - 50.0
		check(short > long, "%s: a hash costs more at 20 yd (%.2f) than at 50 (%.2f)" % [level, short, long])
		eq(BallSpot.equivalent_yards(35, 0.0, half), 35.0, "%s: the middle costs nothing" % level)
		check(BallSpot.true_yards(50, h) > 50.0, "%s: the posts are farther from a hash" % level)
	# High school 20 yards from the hash: the opening is noticeably narrower.
	var hs := BallSpot.make_window_deg(cfg.hash_offset("high_school"), 20 * YARD, _half("high_school"))
	var mid := BallSpot.make_window_deg(0.0, 20 * YARD, _half("high_school"))
	check((hs.y - hs.x) / (mid.y - mid.x) < 0.88, "HS 20 yd from the hash: >12% narrower window")
	var hs50 := BallSpot.make_window_deg(cfg.hash_offset("high_school"), 50 * YARD, _half("high_school"))
	var mid50 := BallSpot.make_window_deg(0.0, 50 * YARD, _half("high_school"))
	check((hs50.y - hs50.x) / (mid50.y - mid50.x) > 0.95, "HS 50 yd from the hash: only slightly narrower")


## The real field-goal scene for a level and spot (in the tree, ball placed).
func _scene(level: String, yards: int, spot: Variant, type := KickSituation.KickType.FIELD_GOAL) -> Node:
	var mode := SpotMode.new()
	mode.yards = yards
	mode.spot = spot
	mode.type = type
	var game := FIELD_GOAL.instantiate()
	game.mode = mode
	game.set_look({"posts": level, "width": _half(level) * 2.0, "stadium": StadiumSpec.preset(LEVEL_STADIUM[level])})
	(Engine.get_main_loop() as SceneTree).root.add_child(game)
	return game


## Launch the scene's ball from its hold, `aim` degrees off the line to the
## posts (0 = a straight swipe), and step its flight to the posts' plane.
## Returns the outcome, or -1 if it never got there.
func _kick(game: Node, aim_deg: float, speed := 34.0) -> int:
	var ball: Ball = game.ball
	var kt := KickTuning.new()
	var e := deg_to_rad(kt.launch_elevation_deg)
	var yaw := deg_to_rad(aim_deg)
	var v := Vector3(sin(yaw) * cos(e), sin(e), -cos(yaw) * cos(e)) * speed
	ball.global_position = ball.hold_position()
	var hit := []
	var on_cross := func(at: Vector3) -> void: hit.append(at)
	ball.reached_goal_plane.connect(on_cross)
	ball.launch(game.kick_velocity(v), kt.gravity, Vector3.ZERO, 1.0, -game.situation.distance_m(), 0.0)
	for i in 1200:
		ball._physics_process(1.0 / 120.0)
		if not hit.is_empty() or not ball.in_flight:
			break
	ball.reached_goal_plane.disconnect(on_cross)
	ball.in_flight = false
	if hit.is_empty():
		return -1
	return KickResult.judge_at_goal_plane(hit[0], game.field.goal_posts.inner_width * 0.5)


func test_scene_places_ball_formation_and_camera() -> void:
	begin()
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame  # never add to the root while it sets up
	for level in BallSpotConfig.LEVELS:
		var h := cfg.hash_offset(level)
		var game := _scene(level, 30, "LEFT_HASH")
		await tree.process_frame
		var s: KickSituation = game.situation
		eq(s.spot_x, -h, "%s: ball on the left hash" % level)
		eq(s.spot_label, "Left Hash", "%s: label" % level)
		eq(game.field.hold_spot().x, -h, "%s: the hold is on the hash" % level)
		eq((game.field.get_node("Formation") as Node3D).position.x, -h, "%s: both lines moved with the ball" % level)
		eq(game.field.goal_posts.global_position.x, 0.0, "%s: the posts stay in the middle" % level)
		eq(Hud.spot_text(s), "30 YD FG  ·  LEFT HASH", "%s: pre-kick spot line" % level)
		# The camera stands behind the ball and looks along the line to the posts.
		var cam: Camera3D = game.cam
		var fwd := -cam.global_basis.z
		var cam_yaw := rad_to_deg(atan2(fwd.x, -fwd.z))
		check(absf(cam_yaw - game.base_yaw_deg()) < 1.5, "%s: camera faces the posts (%.1f vs %.1f)" % [
			level, cam_yaw, game.base_yaw_deg()])
		check(cam.global_position.x < -h + 0.1, "%s: camera behind the ball, not at the middle (%.2f)" % [
			level, cam.global_position.x])
		check(game.base_yaw_deg() > 0.0, "%s: from the left hash the posts are to the right" % level)
		game.free()
	# Extra points: the middle, whatever the mode doesn't say.
	var pat := _scene("college", 20, null, KickSituation.KickType.EXTRA_POINT)
	await tree.process_frame
	eq(pat.situation.spot_x, 0.0, "extra point from the middle")
	eq(Hud.spot_text(pat.situation), "20 YD PAT  ·  MIDDLE", "extra point spot line")
	pat.free()
	Engine.time_scale = 1.0
	end()


## A straight kick from each hash at 20, 35 and 50 yards, every level, in the
## real scene: straight at the posts is good; straight downfield (parallel to
## the sideline) is good only if the hash is inside the uprights; just inside
## either edge of the window is good and just outside is wide, where the
## window's edges come from the real geometry (uneven from a hash).
func test_straight_kicks_from_each_hash() -> void:
	begin()
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame  # never add to the root while it sets up
	for level in BallSpotConfig.LEVELS:
		var half := _half(level)
		for side in ["LEFT_HASH", "RIGHT_HASH"]:
			for yards in [20, 35, 50]:
				var game := _scene(level, yards, side)
				await tree.process_frame
				var x: float = game.situation.spot_x
				var d: float = game.situation.distance_m()
				var tag := "%s %s %d yd" % [level, side, yards]
				eq(_kick(game, 0.0), KickResult.Outcome.GOOD, tag + ": straight at the posts is good")
				var parallel := _kick(game, -game.base_yaw_deg())
				var inside := absf(x) <= half
				if inside:
					eq(parallel, KickResult.Outcome.GOOD, tag + ": straight downfield (hash inside the uprights)")
				else:
					eq(parallel, KickResult.Outcome.WIDE_LEFT if x < 0.0 else KickResult.Outcome.WIDE_RIGHT,
						tag + ": straight downfield misses on the hash's side")
				var w := BallSpot.make_window_deg(x, d, half)
				eq(_kick(game, w.x + 0.15), KickResult.Outcome.GOOD, tag + ": just inside the left upright")
				eq(_kick(game, w.x - 0.15), KickResult.Outcome.WIDE_LEFT, tag + ": just outside the left upright")
				eq(_kick(game, w.y - 0.15), KickResult.Outcome.GOOD, tag + ": just inside the right upright")
				eq(_kick(game, w.y + 0.15), KickResult.Outcome.WIDE_RIGHT, tag + ": just outside the right upright")
				# The far upright is the tighter side.
				if x < 0.0:
					check(w.y < -w.x, tag + ": the far (right) upright is closer to the line")
				else:
					check(-w.x < w.y, tag + ": the far (left) upright is closer to the line")
				game.free()
	Engine.time_scale = 1.0
	end()


func test_debug_force_spot() -> void:
	begin()
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame  # never add to the root while it sets up
	BallSpot.debug_force = "RIGHT_HASH"
	var game := _scene("high_school", 40, null)
	await tree.process_frame
	eq(game.situation.spot_x, cfg.hash_offset("high_school"), "debug forces the right hash")
	game.free()
	BallSpot.debug_force = {"offset_ft": -5.0}
	game = _scene("pro", 40, null)
	await tree.process_frame
	eq(game.situation.spot_x, -5.0 * 0.3048, "debug forces an exact spot")
	game.free()
	BallSpot.debug_force = "ROLL"
	game = _scene("college", 40, null)
	await tree.process_frame
	check(absf(game.situation.spot_x) <= cfg.hash_offset("college") + 1e-6, "a debug roll stays inside the hashes")
	game.free()
	BallSpot.debug_force = null
	Engine.time_scale = 1.0
	end()


# --- Career -------------------------------------------------------------------------------

func _career_sim(stage: String, seed: int) -> GameSim:
	var c := CareerData.create("Spot Test", t)
	c.created = 1700000000
	c.stage = stage
	c.team = Progression.team_from(TeamDatabase.high_schools()[1], CareerData.STAGE_HIGH_SCHOOL)
	var sim := GameSim.new()
	var params := Progression.game_params(c, t)
	sim.setup(c, {"opponent": {"name": "Opp", "strength": 40}}, t, seed, 60, params)
	return sim


## Every kick's call in a game (all made).
func _calls(sim: GameSim) -> Array:
	var out := []
	for i in 400:
		var e := sim.next()
		if e.get("type", "") == "end":
			break
		if e.get("type", "") == "call":
			out.append(e)
			sim.resolve_call({"made": true, "quality": 0.8, "carry": 60.0})
		elif e.get("type", "") == "warmup":
			sim.set_warmup("pure")
	return out


func test_career_calls_carry_a_stable_spot() -> void:
	for stage in [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_COLLEGE, CareerData.STAGE_PRO]:
		var h := cfg.hash_offset(BallSpotConfig.level_for_stage(stage))
		var spots := []
		var seen_off_middle := false
		for seed in range(1, 25):
			for e in _calls(_career_sim(stage, seed)):
				match str(e["kind"]):
					"pat":
						eq(float(e["spot_x"]), 0.0, "%s: extra points from the middle" % stage)
					"fg":
						var x := float(e["spot_x"])
						check(absf(x) <= h + 1e-6, "%s: field goal spot inside the hashes" % stage)
						eq(BallSpot.resolve(e["spot"], h), x, "%s: the call's spec is its spot" % stage)
						seen_off_middle = seen_off_middle or absf(x) > 0.01
						spots.append(x)
		check(seen_off_middle, "%s: some field goals come off the middle" % stage)
		# Reloading (the same game seed) gives the same spots.
		var again := []
		for seed in range(1, 25):
			for e in _calls(_career_sim(stage, seed)):
				if str(e["kind"]) == "fg":
					again.append(float(e["spot_x"]))
		eq(again, spots, "%s: the same game, the same spots" % stage)


func test_call_carries_spot_into_the_scene() -> void:
	var m := CareerGameMode.from_call({"kind": "fg", "yards": 42, "spot": {"offset_m": -2.0}}, 0.0)
	eq(m.situation.spot, {"offset_m": -2.0}, "the call's spot rides on the situation")


func test_coach_range_check_measures_to_the_posts() -> void:
	var h := cfg.hash_offset("high_school")
	# 50 from the middle is inside a 50.5-yard range; from the hash the posts are 50.8 away.
	eq(CoachAsk.band(BallSpot.true_yards(50, 0.0), 50.5, false, t), CoachAsk.NEAR, "middle: near")
	eq(CoachAsk.band(BallSpot.true_yards(50, h), 50.5, false, t), CoachAsk.OUTSIDE, "hash: past the range")
	var sim := _career_sim(CareerData.STAGE_HIGH_SCHOOL, 3)
	sim.backup_make = 0.8
	eq(sim.backup_spot_make(40, 0.0), 0.8, "backup from the middle: unchanged")
	check(sim.backup_spot_make(20, h) < sim.backup_spot_make(50, h), "backup: short hash kicks cost more")
	check(sim.backup_spot_make(20, h) < 0.8, "backup: a hash costs something")


# --- stats --------------------------------------------------------------------------------

func test_my_stats_by_spot() -> void:
	var s := KickStats.new()
	var h := cfg.hash_offset("college")
	for row in [[-h, true], [-h, false], [0.0, true], [h * 0.2, true], [h, false]]:
		var sit := KickSituation.new()
		sit.spot_x = row[0]
		sit.hash_m = h
		var r := KickReport.create(KickResult.Outcome.GOOD if row[1] else KickResult.Outcome.WIDE_LEFT, sit, 0.0,
			&"practice")
		s.record_kick(r)
	eq([s.left_hash_made, s.left_hash_att], [1, 2], "left hash")
	eq([s.middle_made, s.middle_att], [2, 2], "middle (a spot near the middle counts as middle)")
	eq([s.right_hash_made, s.right_hash_att], [0, 1], "right hash")
	var back := KickStats.new()
	back.from_dict(s.to_dict())
	eq(back.to_dict(), s.to_dict(), "saved and loaded")
	var old := KickStats.new()
	old.from_dict({"attempts": 3})
	eq(old.middle_att, 0, "a save from before spots starts at 0")


func test_challenge_and_daily_spots() -> void:
	eq(ChallengeRules.spot_for(0), null, "Challenge: no table = the middle")
	eq(ChallengeRules.spot_for(1, ["CENTER", "LEFT_HASH"]), "LEFT_HASH", "Challenge: the table's spot")
	eq(ChallengeRules.spot_for(5, ["CENTER"]), null, "Challenge: past the table = the middle")
	var dm := DailyMode.new({"kick": "fg", "yards": 40, "spot": "RIGHT_HASH"})
	var w := Wind.new()
	var s := dm.next_situation(RandomNumberGenerator.new(), KickTuning.new(), w)
	eq(s.spot, "RIGHT_HASH", "Daily: the scenario's spot")
	dm.scenario = {"kick": "fg", "yards": 40}
	s = dm.next_situation(RandomNumberGenerator.new(), KickTuning.new(), w)
	eq(s.spot, null, "Daily: no spot = the middle")
	w.free()
	eq(DailyScenario.headline({"kick": "fg", "yards": 40, "spot": "LEFT_HASH"}), "40-YARD FIELD GOAL - LEFT HASH",
		"Daily headline names the spot")
	eq(DailyScenario.headline({"kick": "fg", "yards": 40}), "40-YARD FIELD GOAL", "Daily headline unchanged")
