extends "res://tests/test_case.gd"
## OverallRating: the player's Overall. The ceilings (high school 55, college
## 80, pro 99) are never reached: property tests over extreme and random
## attributes, perks, weights and attribute lists, at every stage; the real
## upgrade path with unlimited skill points and every perk; stage re-rates never
## drop; game-day effects never change it; aging lowers it and maintenance holds it.

const SIM := preload("res://tools/career_sim.gd")
const STAGES := [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO, CareerData.STAGE_COLLEGE,
	CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT]

var t := CareerTuning.get_default()


func _career(stage := CareerData.STAGE_HIGH_SCHOOL) -> CareerData:
	var c := CareerData.create("Overall Test", t)
	c.team = Progression.team_from(CareerContent.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	c.stage = stage
	return c


func _all_perk_ids() -> Array:
	return Perks.defs().map(func(d: Dictionary) -> String: return str(d.get("id", "")))


## Raw below the ceiling, the shown number at most ceiling - 1, finite.
func _assert_below(v: float, scale: String, tun: CareerTuning, what: String) -> bool:
	var cap := OverallRating.ceiling(scale, tun)
	var ok := is_finite(v) and v < cap and OverallRating.shown(v) <= roundi(cap) - 1
	if not ok:
		check(false, "%s: %s Overall %.6f vs ceiling %.0f" % [what, scale, v, cap])
	return ok


## Corners and 20,000 random states per run: attribute values 0..100 (and
## the stage's cap corners), perk counts 0..all and far past it.
func _property(tun: CareerTuning, label: String, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var keys: Array = OverallRating.weights(tun).keys()
	var n_all := Perks.defs().size()
	var perk_counts := [0, 1, 2, n_all, n_all * 10, 100000]
	var failures := 0
	for scale in OverallRating.SCALES:
		var stage: String = OverallRating._stage_of(scale)
		var corners := [0.0, 30.0, Leveling.attribute_cap(stage), Leveling.overall_cap(stage), 100.0]
		for v in corners:
			for n in perk_counts:
				var vals := {}
				for k in keys:
					vals[k] = v
				if not _assert_below(OverallRating.value_of(vals, n, scale, tun), scale, tun, "%s corner %.0f/%d" % [label, v, n]):
					failures += 1
		for i in 20000:
			var vals := {}
			for k in keys:
				vals[k] = rng.randf_range(0.0, 100.0) if rng.randf() < 0.8 else [0.0, 100.0][rng.randi() % 2]
			var n := rng.randi_range(0, n_all) if rng.randf() < 0.9 else rng.randi_range(0, 100000)
			if not _assert_below(OverallRating.value_of(vals, n, scale, tun), scale, tun, "%s random %d" % [label, i]):
				failures += 1
				if failures > 5:
					return


func test_freshman_starts_at_35() -> void:
	var c := _career()
	check(absf(OverallRating.value(c, t) - 35.0) < 0.01, "freshman %.3f" % OverallRating.value(c, t))
	eq(OverallRating.display(c, t), 35, "shown as 35")


func test_tuning_is_valid() -> void:
	eq(Array(OverallRating.problems(t)), [], "no problems in the Overall tuning")
	eq(Array(t.overall_attributes), ["power", "accuracy", "resilience", "toughness"], "four attributes")


func test_property_ceilings_never_reached() -> void:
	_property(t, "default", 1)


## The guarantee doesn't depend on the attribute list: add Consistency and
## Composure (attributes that don't exist yet) with big weights.
func test_property_with_extra_attributes() -> void:
	var tun := t.duplicate() as CareerTuning
	tun.overall_attributes = PackedStringArray(["power", "accuracy", "resilience", "toughness", "consistency", "composure"])
	tun.overall_weights = PackedFloat32Array([0.25, 0.25, 0.1, 0.1, 0.15, 0.15])
	eq(OverallRating.weights(tun).size(), 6, "six attributes in the blend")
	_property(tun, "extra attributes", 2)
	# Only an extra attribute weighted.
	tun.overall_weights = PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 1.0, 1.0])
	_property(tun, "extra only", 3)


## ...nor on the weights, the perk bonus size or the sharpness.
func test_property_with_random_tuning() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 6:
		var tun := t.duplicate() as CareerTuning
		var w := PackedFloat32Array()
		for k in tun.overall_attributes:
			w.append(rng.randf_range(0.0, 1.0))
		tun.overall_weights = w
		tun.overall_perk_points = rng.randf_range(0.0, 20.0)
		tun.overall_perk_half = rng.randf_range(0.5, 10.0)
		tun.overall_sharpness = rng.randf_range(2.0, 20.0)
		_property(tun, "random tuning %d" % i, 100 + i)


## The real upgrade path: unlimited skill points, every perk, every stage.
func test_unlimited_upgrades_and_every_perk_stay_below() -> void:
	for stage in STAGES:
		var c := _career(stage)
		c.perks = _all_perk_ids()
		SkillPoints.earn(c, 1000000, "Test")
		var bought := true
		while bought:
			bought = false
			for s in Leveling.STATS:
				if SkillPoints.upgrade(c, s, t):
					bought = true
		var scale := OverallRating.scale_of(c)
		_assert_below(OverallRating.value(c, t), scale, t, "maxed " + stage)
		# The realistic best is close to (not at) the ceiling.
		check(OverallRating.value(c, t) > OverallRating.ceiling(scale, t) - 6.0,
			"%s: maxing out gets close (%.2f)" % [stage, OverallRating.value(c, t)])


## A full high school through the real loop with absurd effort and every perk.
func test_max_effort_high_school_stays_below_55() -> void:
	var sim: Node = SIM.new()
	sim._kt = load("res://tuning/kick_tuning.tres")
	sim._rng.seed = 4
	var c := _career()
	c.perks = _all_perk_ids()
	var m := CareerManager.new(c)
	m.rng.seed = 4
	m._start_season(false)
	var worst := 0.0
	var guard := 0
	while c.stage == CareerData.STAGE_HIGH_SCHOOL and guard < 5000:
		guard += 1
		match c.phase:
			CareerManager.PHASE_WEEK_START:
				m.begin_week()
			CareerManager.PHASE_SCENARIO, CareerManager.PHASE_OFFSEASON, CareerManager.PHASE_EPILOGUE:
				m.choose(sim._choose(c, m.current_scenario(), "always-train", m.tuning))
			CareerManager.PHASE_OUTLOOK:
				m.start_game()
			CareerManager.PHASE_GAME:
				m.finish_game(sim._play_game(m))
			CareerManager.PHASE_TRYOUT:
				m.finish_tryout(sim._tryout(c))
			CareerManager.PHASE_RESULTS:
				SkillPoints.earn(c, 2000, "Test")
				CareerStats.apply(c, {"football": {"power": 10.0, "accuracy": 10.0, "resilience": 10.0, "toughness": 10.0}}, t)
				for s in Leveling.STATS:
					while SkillPoints.upgrade(c, s, t):
						pass
				m.end_week()
			CareerManager.PHASE_SEASON_END:
				m.end_season()
			CareerManager.PHASE_RECRUITING:
				if m._stage_done():
					break
				m.continue_recruiting()
			_:
				break
		worst = maxf(worst, OverallRating.value(c, t))
	check(m._stage_done(), "played all of high school")
	check(worst < 55.0, "never 55 in high school (max %.3f)" % worst)
	check(OverallRating.display(c, t) <= 54, "shows at most 54")
	sim.free()


## Same attributes, next scale: never lower (random states, every step).
func test_rerate_never_drops() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var keys: Array = OverallRating.weights(t).keys()
	for i in 5000:
		var vals := {}
		for k in keys:
			vals[k] = rng.randf_range(0.0, 100.0)
		var n := rng.randi_range(0, 20)
		var hs := OverallRating.value_of(vals, n, "high_school", t)
		var col := OverallRating.value_of(vals, n, "college", t)
		var pro := OverallRating.value_of(vals, n, "pro", t)
		if col < hs - 0.000001 or pro < col - 0.000001:
			check(false, "drop at %s: %.3f / %.3f / %.3f" % [vals, hs, col, pro])
			return


func test_bad_tuning_is_reported() -> void:
	var tun := t.duplicate() as CareerTuning
	tun.overall_ceiling_college = 50.0
	check(OverallRating.problems(tun).size() > 0, "college ceiling below high school's is a problem")
	tun = t.duplicate() as CareerTuning
	tun.overall_weights = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	check(OverallRating.problems(tun).size() > 0, "no weights is a problem")


func test_stage_change_rerates_once_with_a_notice() -> void:
	var c := _career()
	for s in Leveling.STATS:
		c.set_stat(s, 50.0)
	var before := OverallRating.display(c, t)
	c.stage = CareerData.STAGE_COLLEGE
	OverallRating.on_stage_change(c, t, CareerData.STAGE_HIGH_SCHOOL)
	var after := OverallRating.display(c, t)
	check(after > before, "college re-rates up (%d -> %d)" % [before, after])
	eq(str(c.flags.get("overall_rerate", "")), "College scale: Overall %d -> %d." % [before, after], "notice (the ceiling stays hidden)")
	c.flags.erase("overall_rerate")
	c.stage = CareerData.STAGE_JUCO
	OverallRating.on_stage_change(c, t, CareerData.STAGE_COLLEGE)
	check(not c.flags.has("overall_rerate"), "same scale: no notice")
	c.stage = CareerData.STAGE_FREE_AGENT
	OverallRating.on_stage_change(c, t, CareerData.STAGE_COLLEGE)
	check(str(c.flags.get("overall_rerate", "")).begins_with("Pro scale"), "undrafted: pro scale")


func test_no_notice_when_the_shown_number_stays() -> void:
	var c := _career(CareerData.STAGE_COLLEGE)
	for s in Leveling.STATS:
		c.set_stat(s, 30.0)  # a freshman's attributes: 35 on every scale
	c.stage = CareerData.STAGE_PRO
	OverallRating.on_stage_change(c, t, CareerData.STAGE_COLLEGE)
	check(not c.flags.has("overall_rerate"), "no 'Overall 35 -> 35' notice")


func test_manager_stage_entry_sets_the_notice() -> void:
	var c := _career()
	for s in Leveling.STATS:
		c.set_stat(s, 50.0)
	var m := CareerManager.new(c)
	m._enter_stage(CareerData.STAGE_COLLEGE, Progression.team_from(CareerContent.high_schools()[0], CareerData.STAGE_COLLEGE), "Test")
	check(str(c.flags.get("overall_rerate", "")).begins_with("College scale"), "set on entering college")


func test_rerate_weeks_blends() -> void:
	var tun := t.duplicate() as CareerTuning
	tun.overall_rerate_weeks = 10
	var c := _career()
	for s in Leveling.STATS:
		c.set_stat(s, 50.0)
	var hs := OverallRating.value(c, tun)
	c.stage = CareerData.STAGE_COLLEGE
	OverallRating.on_stage_change(c, tun, CareerData.STAGE_HIGH_SCHOOL)
	c.season_in_stage = 0
	c.week = 0
	check(absf(OverallRating.value(c, tun) - hs) < 0.0001, "starts where high school left off")
	c.season_in_stage = 1
	c.week = 5
	var mid := OverallRating.value(c, tun)
	c.week = 10
	var full := OverallRating.value(c, tun)
	check(mid > hs and mid < full, "halfway (%.2f < %.2f < %.2f)" % [hs, mid, full])
	check(absf(full - OverallRating.value(c, t)) < 0.0001, "then the college value")
	_assert_below(full, "college", tun, "blend")


## Energy, health, injuries, brand deals, game-day modifiers: game day only.
func test_temporary_effects_do_not_change_it() -> void:
	var c := _career(CareerData.STAGE_COLLEGE)
	for s in Leveling.STATS:
		c.set_stat(s, 60.0)
	var base := OverallRating.value(c, t)
	c.set_stat("energy", 0.0)
	c.set_stat("health", 5.0)
	c.injury = {"weeks_left": 4, "severity": 1.0}
	c.social["deals"] = [{"kind": "range", "value": 3.0, "name": "Test deal"}]
	c.flags["modifiers"] = ["sore_leg"]
	eq(OverallRating.value(c, t), base, "unchanged by game-day effects")
	check(KickRange.fg_range(c, t) != KickRange.fg_from_power(60.0, t), "(the brand deal does change range)")


func test_aging_lowers_it_and_maintenance_holds_it() -> void:
	var a := _career(CareerData.STAGE_PRO)
	a.age = 34
	for s in Leveling.STATS:
		a.set_stat(s, 80.0)
	var b := CareerData.from_dict(a.to_dict())
	var before := OverallRating.value(a, t)
	Aging.apply_season_end(a, t)
	check(OverallRating.value(a, t) < before, "aging lowers it (%.2f -> %.2f)" % [before, OverallRating.value(a, t)])
	for s in Aging.STATS:
		b.maintained[s] = b.season
	Aging.apply_season_end(b, t)
	check(absf(OverallRating.value(b, t) - before) < 0.0001, "preserving everything holds it")


func test_skills_preview_shows_overall_with_one_decimal() -> void:
	var c := _career()
	var lines := SkillPoints.preview(c, "power", t)
	check(not lines.is_empty() and str(lines[0]["label"]) == "Overall", "Overall line first")
	check(str(lines[0]["now"]).contains(".") and float(lines[0]["next"]) > float(lines[0]["now"]),
		"one decimal and rising (%s -> %s)" % [lines[0]["now"], lines[0]["next"]])


func test_old_save_loads_and_peak_works() -> void:
	var c := _career(CareerData.STAGE_PRO)
	for s in Leveling.STATS:
		c.set_stat(s, 70.0)
	var d := c.to_dict()
	d["history"] = [{"stage": "college", "season": 1, "overall": 60.0}]  # an old season: no "rating"
	var back := CareerData.from_dict(d)
	check(is_finite(OverallRating.value(back, t)), "computed for an old save")
	eq(OverallRating.peak(back, t), OverallRating.value(back, t), "peak from now when history has no ratings")
	back.history.append({"stage": "pro", "season": 2, "rating": 99.0 - 10.0})
	eq(OverallRating.peak(back, t), 89.0, "peak from the history")


func test_retired_keeps_its_last_scale() -> void:
	var c := _career(CareerData.STAGE_RETIRED)
	c.retirement = {"stage": CareerData.STAGE_HIGH_SCHOOL}
	eq(OverallRating.scale_of(c), "high_school", "retired after high school: high school scale")
	c.retirement = {}
	eq(OverallRating.scale_of(c), "pro", "default pro")
