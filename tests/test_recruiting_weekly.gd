extends "res://tests/test_case.gd"
## Each game pays its own recruiting points (Progression.game_recruiting), the
## season formula pays once at season end, and
## the Recruiting screen lists every college (CareerRecords.all_schools).

var t := CareerTuning.get_default()


## A fixed creation time: the league's schedule is seeded from it (League.create),
## so with the clock every run (and every second) got a different schedule.
const CREATED := 1700000000


func _hs() -> CareerManager:
	var c := CareerData.create("Recruit Test", t)
	c.created = CREATED
	c.team = Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	c.season_in_stage = 3  # junior year: full weight
	var m := CareerManager.new(c)
	m.rng.seed = 3
	m._start_season(false)
	return m


## Moves to the first week that is a game with no multiplier: not a bye, and
## not a rivalry game (x2, Progression.game_multiplier), which these tests
## don't expect. The multipliers have their own tests (test_game_multipliers,
## test_rivalry_from_team_data).
func _to_plain_game(m: CareerManager) -> void:
	var c := m.data
	while m.is_bye() or Progression.is_rivalry(c.team, m.entry().get("opponent", {})):
		c.week += 1
	c.phase = CareerManager.PHASE_GAME


func test_a_game_pays_only_its_own_points() -> void:
	var m := _hs()
	var c := m.data
	c.set_stat("power", 80.0)
	c.set_stat("accuracy", 80.0)
	c.flags["overall_recruit"] = [40, 45, 50, 55]  # Overall milestones already paid: only the game moves points
	_to_plain_game(m)
	var before := c.recruiting_score
	m.finish_game({"outcome": "W", "us": 24, "them": 7, "kicks": [
		{"kind": "fg", "yards": 44, "made": true, "pressure": 0.3, "label": ""},
		{"kind": "pat", "yards": 20, "made": true, "pressure": 0.1, "label": ""}]})
	# 40-49 field goal 4 + extra point 1 + perfect game 5 + win 3 (scaled and rounded), nothing else.
	var want := 4.0 + _p(1.0) + _p(5.0) + _p(3.0)
	eq(c.recruiting_score - before, want, "exactly this game's points")
	eq(float(c.last_week["recruiting"]), want, "Results shows the change made")
	var sum := 0.0
	for p in c.last_week.get("recruiting_parts", []):
		sum += float(p[1])
	eq(sum, want, "the breakdown adds up to the number shown")
	for p in c.last_week.get("recruiting_parts", []):
		eq(float(p[1]), roundf(float(p[1])), "each line is a whole number (%s)" % [p])
	eq(float(c.flags.get("_recruit_credit", 0.0)), 0.0, "no season projection during the season")


func test_a_miss_costs_only_the_miss() -> void:
	var m := _hs()
	var c := m.data
	c.flags["overall_recruit"] = [40, 45, 50, 55]
	_to_plain_game(m)
	c.recruiting_score = 400.0
	m.finish_game({"outcome": "W", "us": 21, "them": 7, "kicks": [
		{"kind": "fg", "yards": 35, "made": true, "pressure": 0.3, "label": ""},
		{"kind": "fg", "yards": 38, "made": false, "pressure": 0.3, "label": ""}]})
	# 30-39 make 3, miss -5 (scaled), win 3 (scaled), however earlier games went.
	eq(c.recruiting_score, 400.0 + 3.0 + _p(-5.0) + _p(3.0), "one make, one miss, a win")


func test_benched_week_moves_nothing() -> void:
	var m := _hs()
	var c := m.data
	c.recruiting_score = 400.0
	c.record = {"w": 5, "l": 0, "t": 0}
	c.season_stats = {"fg_att": 6, "fg_made": 6, "pat_att": 10, "pat_made": 10, "long": 50, "games": 5,
		"points": 28, "game_winners": 0}
	c.flags["overall_recruit"] = [40, 45, 50, 55]
	_to_plain_game(m)
	m._bench_game()  # the week's game played without you
	eq(c.recruiting_score, 400.0, "a game you sat out moves no recruiting points")
	check(not c.last_week.has("recruiting"), "nothing to show on Results")


func test_season_formula_once_at_season_end() -> void:
	var m := _hs()
	var c := m.data
	c.recruiting_score = 300.0
	c.season_stats = {"fg_att": 14, "fg_made": 11, "pat_att": 30, "pat_made": 29, "long": 47, "games": 10,
		"points": 62, "game_winners": 1}
	for g in t.games_for(c.stage):
		c.record["w" if g % 3 != 0 else "l"] += 1
	c.phase = CareerManager.PHASE_SEASON_END
	c.week = m.weeks_in_season() + 1
	c.postseason = {"kind": "none", "status": "missed", "w": 0, "l": 0, "games": []}
	var formula := Progression.recruiting_gain(c, t) - Progression.coach_rec(c, t)
	m.end_season()
	var upd: Dictionary = c.flags.get("recruiting_update", {})
	eq(float(upd["season_formula"]), formula, "the season formula, as its own line")
	eq(c.recruiting_score, maxf(300.0 + float(upd["gain"]), 0.0), "the whole season gain added once")
	eq(float(upd["gain"]), float(upd["season_formula"]) + float(upd["coach_rec"]) + float(upd["followers"])
		+ float(upd["postseason"]), "the update's parts add up")


func test_old_save_credit_is_subtracted_once() -> void:
	var m := _hs()
	var c := m.data
	c.recruiting_score = 300.0
	c.flags["_recruit_credit"] = 40.0  # an old save: part of the formula already paid during the season
	c.phase = CareerManager.PHASE_SEASON_END
	c.week = m.weeks_in_season() + 1
	c.postseason = {"kind": "none", "status": "missed", "w": 0, "l": 0, "games": []}
	m.end_season()
	var upd: Dictionary = c.flags.get("recruiting_update", {})
	eq(c.recruiting_score, maxf(300.0 + float(upd["gain"]) - 40.0, 0.0), "no double pay")
	eq(float(c.flags["_recruit_credit"]), 0.0, "cleared")


func test_every_college_is_listed() -> void:
	var c := _hs().data
	c.recruiting_score = 60.0
	var total := 0
	for div in ["FBS", "FCS", "D2"]:
		var list := CareerRecords.all_schools(c, div)
		var want := TeamDatabase.colleges().filter(func(s: Dictionary) -> bool: return s["division"] == div).size()
		eq(list.size(), want, div + ": every school")
		total += list.size()
		for i in range(1, list.size()):
			check(snappedf(float(list[i - 1]["interest"]), 0.01) >= snappedf(float(list[i]["interest"]), 0.01),
				div + ": most interested first")
		for e in list:
			check(float(e["interest"]) >= 0.0 and float(e["interest"]) <= 100.0, "interest 0-100")
	eq(total, TeamDatabase.colleges().size(), "all four-year colleges")
	eq(CareerRecords.all_schools(c).size(), TeamDatabase.colleges().size(), "no level: every school")


# --- recruiting units (0-1000) ---------------------------------------------------------------

func test_unmarked_scenario_file_is_scaled_once() -> void:
	var doc := {"scenarios": [{"id": "x", "requires": {"min": {"recruiting": 25}},
		"choices": [{"text": "a", "recruiting": 3, "kick_challenge": {"on_pass": {"recruiting": 4}}},
			{"text": "b", "draft": 2}]}]}
	eq(CareerContent.to_recruiting_units(doc), 3, "three recruiting values scaled")
	var s: Dictionary = doc["scenarios"][0]
	eq(float(s["requires"]["min"]["recruiting"]), 250.0, "gate x10")
	eq(float(s["choices"][0]["recruiting"]), 30.0, "choice x10")
	eq(float(s["choices"][0]["kick_challenge"]["on_pass"]["recruiting"]), 40.0, "kick challenge x10")
	eq(float(s["choices"][1]["draft"]), 2.0, "draft untouched")
	eq(CareerContent.to_recruiting_units(doc), 0, "marked: never scaled twice")
	eq(float(s["choices"][0]["recruiting"]), 30.0, "still x10")


func test_marked_scenario_file_is_read_as_written() -> void:
	var doc := {"recruiting_units": 1000, "scenarios": [{"id": "y", "choices": [{"text": "a", "recruiting": 30}]}]}
	eq(CareerContent.to_recruiting_units(doc), 0, "nothing scaled")
	eq(float(doc["scenarios"][0]["choices"][0]["recruiting"]), 30.0, "as written")


func test_every_loaded_scenario_file_is_in_new_units() -> void:
	CareerContent.scenarios()
	for f in CareerContent.SCENARIO_FILES:
		eq(int(CareerContent.file(f).get("recruiting_units", 0)), CareerContent.RECRUITING_UNITS, f + " in 0-1000 units")


func test_old_save_recruiting_points_x10() -> void:
	var d := {"career_version": 12, "stage": CareerData.STAGE_HIGH_SCHOOL, "recruiting_score": 48.5,
		"flags": {"_recruit_credit": 2.0, "recruiting_update": {"gain": 7.5, "coach_rec": 6.0}},
		"last_week": {"recruiting": 0.4}, "bench": {"progress_lost": -1.5},
		"history": [{"stage": "high_school", "recruiting": 20.0, "follower_bonus": 0.5},
			{"stage": "college", "draft": 14.0}]}
	CareerSave._migrate_recruiting_units(d)
	eq(float(d["recruiting_score"]), 485.0, "score")
	eq(float(d["flags"]["_recruit_credit"]), 20.0, "credit")
	eq(float(d["flags"]["recruiting_update"]["gain"]), 75.0, "season gain")
	eq(float(d["flags"]["recruiting_update"]["coach_rec"]), 60.0, "coach's word")
	eq(float(d["last_week"]["recruiting"]), 4.0, "last week")
	eq(float(d["bench"]["progress_lost"]), -15.0, "bench")
	eq(float(d["history"][0]["recruiting"]), 200.0, "HS history")
	eq(float(d["history"][1]["draft"]), 14.0, "college history untouched")
	var old := {"recruiting_score": 100.0}
	CareerSave._migrate_recruiting_units(old)
	eq(float(old["recruiting_score"]), 1000.0, "x10, no cap")


# --- recruiting per game ------------------------------------------------------------------

## One achievement's recruiting points (scaled, rounded per achievement).
func _p(v: float) -> float:
	return Progression.rec_pay(t, v)


func _k(kind: String, yards: int, made: bool, backup := false) -> Dictionary:
	return {"kind": kind, "yards": yards, "made": made, "backup": backup, "label": ""}


func test_game_points_by_kick() -> void:
	var c := _hs().data
	# 2 extra points (1 each), field goals of 25 / 35 / 45 / 55 / 61 (2, 3, 4, 5, 6), a perfect game, a win.
	var g := Progression.game_recruiting(c, t, [_k("pat", 20, true), _k("pat", 20, true), _k("fg", 25, true),
		_k("fg", 35, true), _k("fg", 45, true), _k("fg", 55, true), _k("fg", 61, true), _k("kickoff", 0, true),
		_k("fg", 50, false, true)], "W", false, false)
	eq(float(g["total"]), 2.0 * _p(1.0) + 3.0 + 3.0 + 4.0 + 5.0 + 6.0 + _p(t.rec_perfect_game)
		+ _p(t.rec_win), "made kicks + perfect + win (%s)" % [g["parts"]])
	# A missed field goal and a missed extra point: -5 each, no perfect game, a loss.
	g = Progression.game_recruiting(c, t, [_k("fg", 42, true), _k("fg", 38, false), _k("pat", 20, false)], "L",
		false, false)
	eq(float(g["total"]), 4.0 + 2.0 * _p(-5.0), "misses cost 5 each (times rec_hs_scale), no win points")
	eq(float(t.rec_miss), -5.0, "a miss is -5")
	eq(float(t.rec_perfect_game), 5.0, "a perfect game is +5")


func test_field_goal_points_by_distance() -> void:
	var c := _hs().data
	for pair in [[10, 3.0], [20, 3.0], [25, 3.0], [30, 3.0], [39, 3.0], [40, 4.0], [49, 4.0], [50, 5.0], [60, 6.0]]:
		var g := Progression.game_recruiting(c, t, [_k("fg", int(pair[0]), true)], "L", false, false)
		eq(float(g["parts"][0][1]), float(pair[1]), "%d yd field goal (%s)" % [pair[0], g["parts"]])


func test_warmups_pay_a_point_each() -> void:
	var c := _hs().data
	var g := Progression.game_recruiting(c, t, [], "L", false, false, "", ["pure", "loose"])
	eq(float(g["total"]), 2.0, "two warmups: +1 each (%s)" % [g["parts"]])
	g = Progression.game_recruiting(c, t, [], "L", false, false, "", ["skipped", "pure"])
	eq(float(g["total"]), 1.0, "a skipped warmup pays nothing")
	for st in [CareerData.STAGE_COLLEGE, CareerData.STAGE_PRO]:
		c.stage = st
		eq(float(Progression.game_recruiting(c, t, [], "L", false, false, "", ["pure"])["total"]), 1.0,
			"%s: a warmup pays 1 too" % st)


func test_game_multipliers() -> void:
	var c := _hs().data
	var kicks := [_k("fg", 35, true), _k("pat", 20, true)]
	var base := float(Progression.game_recruiting(c, t, kicks, "W", false, false)["total"])
	eq(base, 3.0 + _p(1.0) + _p(5.0) + _p(3.0), "a regular game")
	var g := Progression.game_recruiting(c, t, kicks, "W", false, false, "", [], true)
	eq(float(g["total"]), base * 2.0, "rivalry game x2 (%s)" % [g["parts"]])
	eq(str(g["parts"][-1][0]), "Rivalry game x2", "its own line")
	var po := Progression.game_recruiting(c, t, kicks, "W", true, false, "", [], true)
	eq(float(po["total"]), (3.0 + _p(1.0) + _p(5.0) + _p(5.0)) * 3.0, "playoff game x3 (not stacked with rivalry)")
	var fin := Progression.game_recruiting(c, t, kicks, "W", true, true, "", [], true)
	eq(float(fin["total"]), (3.0 + _p(1.0) + _p(5.0) + _p(10.0)) * 5.0, "championship game x5")
	var lost := Progression.game_recruiting(c, t, [_k("fg", 35, false)], "L", true, false)
	eq(float(lost["total"]), _p(-5.0) * 3.0, "a playoff miss counts x3 too")
	for st in [CareerData.STAGE_COLLEGE, CareerData.STAGE_PRO]:
		c.stage = st
		eq(float(Progression.game_recruiting(c, t, kicks, "W", false, false, "", [], true)["total"]), base * 2.0,
			"%s: rivalry x2 too" % st)


func test_rivalry_from_team_data() -> void:
	var a := {}
	for e in TeamDatabase.colleges():
		var rv: Variant = e.get("rival", {})
		if rv is Dictionary and str((rv as Dictionary).get("id", "")) != "":
			a = e
			break
	check(not a.is_empty(), "some college has a rival")
	var b := TeamDatabase.team(str(a["rival"]["id"]))
	check(Progression.is_rivalry(a, b), "%s vs its rival %s" % [a["id"], b.get("id", "")])
	check(Progression.is_rivalry(b, a), "either side")
	var other: Dictionary = TeamDatabase.colleges().filter(func(e: Dictionary) -> bool:
		return str(e["id"]) != str(a["id"]) and str(e["id"]) != str(b["id"]) \
			and not Progression.is_rivalry(a, e))[0]
	check(not Progression.is_rivalry(a, other), "not a rival")


func test_hoboken_rivals() -> void:
	var hob := TeamDatabase.team("hoboken_hs")
	for id in ["timber_creek_hs", "okefenokee_ridge_hs"]:
		check(Progression.is_rivalry(hob, TeamDatabase.team(id)), "Hoboken vs %s: a rivalry game" % id)
		check(Progression.is_rivalry(TeamDatabase.team(id), hob), "%s vs Hoboken too" % id)
	for e in TeamDatabase.high_schools():
		if not (str(e["id"]) in ["hoboken_hs", "timber_creek_hs", "okefenokee_ridge_hs"]):
			check(not Progression.is_rivalry(hob, e), "Hoboken vs %s: not a rivalry" % e["id"])


func test_individual_awards_pay_five() -> void:
	eq(float(t.glory_award), 5.0, "an individual award is 5")
	for id in ["hs_all_region", "hs_all_state", "col_all_conference", "col_all_american", "col_golden_boot",
			"pro_all_star", "pro_all_pro", "pro_kicker_of_year", "pro_game_ball"]:
		check(Progression.is_individual_award(id), id)
	check(not Progression.is_individual_award("hs_state_champs"), "team titles aren't")
	var m := _hs()
	var c := m.data
	var before := c.recruiting_score
	m._trophies([{"id": "hs_all_state", "name": "All-State Kicker"}])
	eq(c.recruiting_score - before, 5.0, "high school: 5 recruiting points")
	c.stage = CareerData.STAGE_COLLEGE
	var d := c.draft_score
	m._trophies([{"id": "col_golden_boot", "name": "Golden Boot Award"}])
	eq(c.draft_score - d, 5.0, "college: 5 Draft Points")
	c.stage = CareerData.STAGE_PRO
	var gp := c.glory_points
	m._trophies([{"id": "pro_kicker_of_year", "name": "Kicker of the Year"}])
	eq(c.glory_points - gp, 5.0, "pro: 5 Glory Points")


func test_college_games_pay_draft_points() -> void:
	var m := _hs()
	var c := m.data
	c.stage = CareerData.STAGE_COLLEGE
	c.flags["overall_milestones"] = range(40, 101, 5)  # milestones already paid
	_to_plain_game(m)
	var rec_before := c.recruiting_score
	var before := c.draft_score
	m.finish_game({"outcome": "W", "us": 24, "them": 7, "kicks": [_k("fg", 44, true), _k("pat", 20, true)],
		"warmups": ["pure"]})
	var want := 4.0 + _p(1.0) + _p(5.0) + _p(3.0) + 1.0
	var parts: Array = c.last_week.get("draft_parts", [])
	var sum := 0.0
	for p in parts:
		sum += float(p[1])
	check(sum >= want - 0.001, "this game's Draft Points (%s)" % [parts])
	eq(snappedf(c.draft_score - before, 0.01), float(c.last_week["draft"]), "Results shows the whole change")
	eq(c.recruiting_score, rec_before, "no recruiting points in college")


func test_playoff_and_title_points() -> void:
	var c := _hs().data
	var none: Array = []
	eq(float(Progression.game_recruiting(c, t, none, "W", false, false)["total"]), _p(3.0), "regular-season win 3")
	eq(float(Progression.game_recruiting(c, t, none, "W", true, false)["total"]), _p(5.0) * t.mult_playoff, "playoff win 4, playoff game x3")
	eq(float(Progression.game_recruiting(c, t, none, "W", true, true)["total"]), _p(10.0) * t.mult_championship, "championship 8, championship game x5")
	eq(float(Progression.game_recruiting(c, t, none, "L", true, true)["total"]), 0.0, "a loss: nothing")
	c.stage = CareerData.STAGE_COLLEGE
	eq(float(Progression.game_recruiting(c, t, [_k("fg", 45, true)], "W", false, false)["total"]),
		4.0 + _p(t.rec_perfect_game) + _p(t.rec_win), "college: the same values (Draft Points)")


func test_game_points_added_after_a_game() -> void:
	var m := _hs()
	var c := m.data
	_to_plain_game(m)
	var before := c.recruiting_score
	m.finish_game({"outcome": "W", "us": 24, "them": 7, "kicks": [_k("fg", 44, true), _k("pat", 20, true)]})
	var parts: Array = c.last_week.get("recruiting_parts", [])
	var game := 0.0
	for p in parts:
		game += float(p[1])
	check(game >= 4.0 + _p(1.0) + _p(5.0) + _p(3.0) - 0.001, "kick, extra point, perfect game and win counted (%s)" % [parts])
	eq(snappedf(c.recruiting_score - before, 0.01), float(c.last_week["recruiting"]), "Results shows the whole change")


func test_game_winner_and_overtime_field_goals() -> void:
	var c := _hs().data
	var gw := _k("fg", 35, true)
	gw["label"] = "GAME WINNER"
	var ot := _k("fg", 35, true)
	ot["ot"] = true
	var both := _k("fg", 35, true)
	both["ot"] = true
	both["label"] = "GAME WINNER"
	for k in [gw, ot, both]:
		eq(float(Progression.game_recruiting(c, t, [k], "L", false, false)["total"]),
			3.0 + _p(t.rec_clutch_fg) + _p(t.rec_perfect_game), "35 yd + clutch +3 once + perfect (%s)" % [k])
	eq(float(t.rec_clutch_fg), 3.0, "clutch field goal +3")
	var missed := _k("fg", 35, false)
	missed["label"] = "GAME WINNER"
	eq(float(Progression.game_recruiting(c, t, [missed], "L", false, false)["total"]), _p(-5.0), "a missed one: just the miss")


func _set_overall(c: CareerData, target: int) -> void:
	# Raise every attribute together until the shown Overall reaches target.
	var guard := 0
	while OverallRating.display(c, t) < target and guard < 200:
		guard += 1
		for k in OverallRating.weights(t):
			c.set_stat(str(k), minf(c.stat(str(k)) + 1.0, 100.0))


func test_overall_milestones_pay_once() -> void:
	var c := _hs().data
	c.stage = CareerData.STAGE_HIGH_SCHOOL
	eq(t.rec_overall_milestones, {40: 9.0, 45: 9.0, 50: 18.0, 55: 18.0}, "milestones (x0.37 retune)")
	var start := OverallRating.display(c, t)
	check(start < 40, "a new player starts under 40 (%d)" % start)
	eq(Progression.overall_recruiting(c, t), 0.0, "nothing below 40")
	_set_overall(c, 40)
	var before := c.recruiting_score
	var got := Progression.overall_recruiting(c, t)
	var m: Dictionary = t.rec_overall_milestones
	var want := float(m[40]) + (float(m[45]) if OverallRating.display(c, t) >= 45 else 0.0)
	eq(got, want, "reaching 40 pays its milestone (Overall %d)" % OverallRating.display(c, t))
	eq(c.recruiting_score - before, got, "added to recruiting")
	check(str(c.flags.get("overall_recruit_note", "")).contains("Overall 40"), "Hub note")
	eq(Progression.overall_recruiting(c, t), 0.0, "paid once")
	_set_overall(c, 55)
	# The high school Overall stays under its ceiling (overall_ceiling_high_school 55), so the top
	# shown value is 54: 45 and 50 pay now, 55 can't be reached in high school.
	check(OverallRating.display(c, t) < int(t.overall_ceiling_high_school), "high school tops out under the ceiling")
	got = Progression.overall_recruiting(c, t)
	eq(got, float(m[45]) + float(m[50]) - (want - float(m[40])), "a jump pays every milestone passed (45 and 50)")
	eq(Progression.overall_recruiting(c, t), 0.0, "all reachable ones paid")


func test_overall_milestones_junior_college_pay_recruiting() -> void:
	var c := _hs().data
	c.stage = CareerData.STAGE_JUCO
	c.flags["overall_milestones"] = [40]  # paid in high school
	var rec := c.recruiting_score
	_set_overall(c, 55)
	var got := Progression.overall_recruiting(c, t)
	check(got > 0.0, "junior college: milestones missed in high school pay recruiting points (%d)" % roundi(got))
	eq(c.recruiting_score - rec, got, "as recruiting points")
	if OverallRating.display(c, t) >= 55:
		var m: Dictionary = t.rec_overall_milestones
		eq(got, float(m[45]) + float(m[50]) + float(m[55]), "45, 50, 55 at the high school amounts; 40 isn't paid twice")


func test_overall_milestone_in_a_game_shows_on_results() -> void:
	var m := _hs()
	var c := m.data
	c.stage = CareerData.STAGE_HIGH_SCHOOL
	_set_overall(c, 40)
	_to_plain_game(m)
	var before := c.recruiting_score
	m.finish_game({"outcome": "L", "us": 7, "them": 10, "kicks": [_k("pat", 20, true)]})
	var parts: Array = c.last_week.get("recruiting_parts", [])
	check(parts.any(func(p: Array) -> bool: return str(p[0]) == "Overall milestone"), "milestone in the breakdown (%s)" % [parts])
	eq(snappedf(c.recruiting_score - before, 0.01), float(c.last_week["recruiting"]), "Results shows the whole change")


func test_overall_milestone_in_a_junior_college_game_shows_on_results() -> void:
	var m := _hs()
	var c := m.data
	c.stage = CareerData.STAGE_JUCO
	_set_overall(c, 40)
	_to_plain_game(m)
	var before := c.recruiting_score
	m.finish_game({"outcome": "L", "us": 7, "them": 10, "kicks": [_k("pat", 20, true)]})
	var parts: Array = c.last_week.get("recruiting_parts", [])
	check(parts.any(func(p: Array) -> bool: return str(p[0]) == "Overall milestone"), "milestone in the breakdown (%s)" % [parts])
	eq(snappedf(c.recruiting_score - before, 0.01), float(c.last_week["recruiting"]), "Results shows the whole change")


# --- draft points (x15, no cap) ------------------------------------------------------------

func test_draft_tiers() -> void:
	eq(Progression.draft_tier_name(0.0), "Unwanted", "nothing: unwanted")
	eq(Progression.draft_tier_name(549.0), "Unwanted", "under 550")
	eq(Progression.draft_tier_name(550.0), "Undrafted Free Agent", "550")
	eq(Progression.draft_tier_name(1000.0), "7th Round", "1000")
	eq(Progression.draft_tier_name(1150.0), "6th Round", "1150")
	eq(Progression.draft_tier_name(1300.0), "5th Round", "1300")
	eq(Progression.draft_tier_name(1500.0), "4th Round", "1500")
	eq(Progression.draft_tier_name(1700.0), "3rd Round", "1700")
	eq(Progression.draft_tier_name(2000.0), "2nd Round", "2000")
	eq(Progression.draft_tier_name(2500.0), "1st Round", "2500")
	eq(Progression.draft_tier_name(9000.0), "1st Round", "no cap")
	var c := CareerData.create("Draft", t)
	c.stage = CareerData.STAGE_COLLEGE
	var rng := RandomNumberGenerator.new()
	for pair in [[2600.0, "drafted", 1], [2100.0, "drafted", 2], [1000.0, "drafted", 7], [700.0, "camp", 0],
			[400.0, "unwanted", 0]]:
		c.draft_score = float(pair[0])
		var d := Progression.draft(c, rng)
		eq(str(d["kind"]), str(pair[1]), "%d points: %s" % [int(pair[0]), pair[1]])
		eq(int(d["round"]), int(pair[2]), "%d points: round %d" % [int(pair[0]), int(pair[2])])
	for r in [1, 2]:
		check(int(Progression.contract("", "drafted", r).get("salary", 0)) > 0, "round %d has a rookie deal" % r)


func test_unwanted_ends_the_career() -> void:
	var c := CareerData.create("Unwanted", t)
	var m := CareerManager.new(c)
	c.stage = CareerData.STAGE_COLLEGE
	c.draft_result = {"kind": "unwanted", "round": 0, "team": "", "team_name": ""}
	c.phase = CareerManager.PHASE_DRAFT
	m.take_tryout()
	eq(c.stage, CareerData.STAGE_RETIRED, "career over")
	eq(str(c.retirement.get("reason", "")), "unwanted", "reason: unwanted")


func test_draft_units_in_scenarios_and_saves() -> void:
	var doc := {"scenarios": [{"id": "x", "draft": true, "requires": {"min": {"draft": 40}},
		"choices": [{"text": "a", "draft": 6}, {"text": "b", "kick_challenge": {"on_fail": {"draft": -4}}}]}]}
	eq(CareerContent.to_draft_units(doc), 3, "three draft numbers scaled (the bool flag isn't)")
	var s: Dictionary = doc["scenarios"][0]
	eq(s["draft"], true, "draft scenario flag untouched")
	eq(float(s["requires"]["min"]["draft"]), 600.0, "gate x15")
	eq(float(s["choices"][0]["draft"]), 90.0, "choice x15")
	eq(float(s["choices"][1]["kick_challenge"]["on_fail"]["draft"]), -60.0, "challenge x15")
	eq(CareerContent.to_draft_units(doc), 0, "marked: never twice")
	var marked := {"draft_units": 2500, "scenarios": [{"id": "y", "choices": [{"text": "a", "draft": 150}]}]}
	eq(CareerContent.to_draft_units(marked), 0, "marked file read as written")
	var d := {"career_version": 13, "stage": CareerData.STAGE_COLLEGE, "draft_score": 56.0,
		"bench": {"progress_lost": -1.5}, "draft_result": {"character": -20.0},
		"history": [{"stage": "college", "draft": 40.0, "draft_gain": 12.0}, {"stage": "high_school", "recruiting": 300.0}]}
	CareerSave._migrate_draft_units(d)
	eq(float(d["draft_score"]), 840.0, "score x15")
	eq(float(d["bench"]["progress_lost"]), -22.5, "college bench x15")
	eq(float(d["draft_result"]["character"]), -300.0, "character x15")
	eq(float(d["history"][0]["draft"]), 600.0, "college history x15")
	eq(float(d["history"][1]["recruiting"]), 300.0, "high school untouched")


func test_college_overall_milestones_pay_draft_points() -> void:
	var c := _hs().data
	c.stage = CareerData.STAGE_COLLEGE
	c.flags["overall_milestones"] = [40, 45]  # paid in high school
	c.draft_score = 500.0
	var rec := c.recruiting_score
	_set_overall(c, 60)
	var shown := OverallRating.display(c, t)
	check(shown >= 60, "college Overall reached 60 (%d)" % shown)
	var want := 0.0
	for k in [50, 55, 60, 65, 70, 75]:  # 50 and 55 weren't reached in high school: they pay now
		if shown >= k:
			want += float(k)
	eq(Progression.overall_recruiting(c, t), want, "Draft Points = each milestone's number (Overall %d)" % shown)
	eq(c.draft_score, 500.0 + want, "added to Draft Points")
	eq(c.recruiting_score, rec, "not to recruiting")
	check(str(c.flags.get("overall_recruit_note", "")).contains("Draft Points"), "Hub note says Draft Points")
	eq(Progression.overall_recruiting(c, t), 0.0, "paid once")


func test_pro_overall_milestones_pay_glory_points() -> void:
	var c := _hs().data
	c.stage = CareerData.STAGE_PRO
	c.flags["overall_milestones"] = [40, 45, 50, 55, 60]  # earlier stages
	_set_overall(c, 75)
	var shown := OverallRating.display(c, t)
	check(shown >= 75, "pro Overall reached 75 (%d)" % shown)
	var want := 0.0
	var m := 65
	while m <= shown and m <= 100:
		want += float(m)
		m += 5
	eq(Progression.overall_recruiting(c, t), want, "Glory Points = each milestone's number (Overall %d)" % shown)
	eq(c.glory_points, want, "kept as Glory Points")
	var hof := HallOfFame.evaluate(c, t)
	check((hof["lines"] as Array).any(func(l: Dictionary) -> bool:
		return str(l["label"]) == "Overall milestones" and int(l["points"]) == roundi(want)), "the Hall of Fame counts them")
	var back := CareerData.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	eq(back.glory_points, want, "saved")


func test_a_maxed_pro_can_reach_overall_100() -> void:
	var vals := {}
	for k in OverallRating.weights(t):
		vals[k] = 100.0
	var best := OverallRating.rate(OverallRating.score(vals, 30, t), "pro", t)
	check(OverallRating.shown(best) >= 100, "every attribute 100: Overall %.1f reaches the 100 milestone" % best)
	check(best < OverallRating.ceiling("pro", t), "still under the ceiling")


# --- Glory Points (pros) -----------------------------------------------------------------

func test_pro_games_pay_glory_points() -> void:
	var c := _hs().data
	c.stage = CareerData.STAGE_PRO
	var g := Progression.game_recruiting(c, t, [_k("fg", 45, true), _k("pat", 20, true)], "W", false, false)
	eq(float(g["total"]), 4.0 + _p(1.0) + _p(5.0) + _p(3.0), "exactly the recruiting values")
	eq(float(Progression.game_recruiting(c, t, [], "W", true, false, "Divisional Round")["total"]), _p(5.0) * t.mult_playoff,
		"playoff win (x3)")
	eq(float(Progression.game_recruiting(c, t, [], "W", true, false, "Conference Championship")["total"]), _p(5.0) * t.mult_playoff,
		"conference championship: a playoff win (x3)")
	eq(float(Progression.game_recruiting(c, t, [], "W", true, true, "Gridiron Championship")["total"]), _p(10.0) * t.mult_championship,
		"league championship: the championship (x5)")


func test_contracts_pay_glory_points() -> void:
	var c := _hs().data
	c.stage = CareerData.STAGE_PRO
	var lo := int(Progression.rules().get("contracts", {}).get("min_salary", 750000))
	c.contract = {"salary": lo}
	eq(Progression.contract_glory(c, t), 15.0, "minimum contract: 15 a year")
	c.contract = {"salary": t.glory_contract_max_salary}
	eq(Progression.contract_glory(c, t), 50.0, "max contract: 50 a year")
	c.contract = {"salary": t.glory_contract_max_salary * 3}
	eq(Progression.contract_glory(c, t), 50.0, "never more than 50")
	c.contract = {}
	eq(Progression.contract_glory(c, t), 0.0, "no contract, no Glory")


func test_glory_in_a_pro_game_and_the_hall() -> void:
	var m := _hs()
	var c := m.data
	c.stage = CareerData.STAGE_PRO
	c.flags["overall_milestones"] = [40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100]
	_to_plain_game(m)
	var rec := c.recruiting_score
	m.finish_game({"outcome": "W", "us": 24, "them": 7, "kicks": [_k("fg", 52, true), _k("pat", 20, true)]})
	eq(c.glory_points, 5.0 + _p(1.0) + _p(5.0) + _p(3.0) + t.glory_award, "Glory Points from the game (a 50+ make: Kicker of the Week too)")
	eq(float(c.last_week["glory"]), c.glory_points, "Results shows it")
	eq(c.recruiting_score, rec, "no recruiting points as a pro")
	var hof := HallOfFame.evaluate(c, t)
	check((hof["lines"] as Array).any(func(l: Dictionary) -> bool: return str(l["label"]) == "Games"),
		"the Hall of Fame lists Glory from games")


func test_awards() -> void:
	var c := _hs().data
	c.stage = CareerData.STAGE_PRO
	check(Progression.kicker_of_the_week(c, t, [_k("fg", 30, true), _k("fg", 35, true), _k("fg", 40, true)]),
		"3 makes, no misses: Kicker of the Week")
	check(Progression.kicker_of_the_week(c, t, [_k("fg", 52, true)]), "a 50+ make, no misses")
	check(not Progression.kicker_of_the_week(c, t, [_k("fg", 52, true), _k("pat", 20, false)]), "a miss: no")
	check(not Progression.kicker_of_the_week(c, t, [_k("fg", 30, true)]), "one short make: no")
	c.season_stats = {"fg_att": 30, "fg_made": 29, "long": 54}
	eq(Progression.season_awards(c, t), ["Pro Bowl", "All-Pro"], "97% on 30 with a 54: All-Pro and Pro Bowl")
	c.season_stats = {"fg_att": 22, "fg_made": 20, "long": 47}
	eq(Progression.season_awards(c, t), ["Pro Bowl"], "91% on 22: Pro Bowl")
	c.season_stats = {"fg_att": 30, "fg_made": 25, "long": 55}
	eq(Progression.season_awards(c, t), [], "83%: none")
	c.stage = CareerData.STAGE_COLLEGE
	c.season_stats = {"fg_att": 30, "fg_made": 29, "long": 54}
	eq(Progression.season_awards(c, t), [], "college: no pro awards")


func test_kicker_of_the_week_in_a_game() -> void:
	var m := _hs()
	var c := m.data
	c.stage = CareerData.STAGE_PRO
	c.flags["overall_milestones"] = [40, 45, 50, 55, 60, 65, 70, 75, 80, 85, 90, 95, 100]
	_to_plain_game(m)
	m.finish_game({"outcome": "L", "us": 9, "them": 10, "kicks": [_k("fg", 30, true), _k("fg", 35, true),
		_k("fg", 40, true)]})
	eq(str(c.last_week.get("award", "")), "Kicker of the Week", "named")
	eq(int(c.flags["awards"]["Kicker of the Week"]), 1, "counted")
	eq(c.glory_points, 3.0 + 3.0 + 4.0 + _p(5.0) + t.glory_award, "kicks (30, 35, 40 yd), perfect game and the award")
