extends "res://tests/test_case.gd"
## Game Glory Cash (GloryCash.game_lines / apply_lines): every rule, the
## floor at 0, no game GC when benched / suspended / in a kick challenge, the
## scenario award limit, perk prices and the Results lines.

var t := CareerTuning.get_default()


func _manager() -> CareerManager:
	var c := CareerData.create("Game GC Test", t)
	c.created = 1794983149
	c.slot = 0
	c.team = Progression.team_from(TeamDatabase.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	var m := CareerManager.new(c, t)
	m.rng.seed = 11
	m._start_season(false)
	while m.is_bye():
		c.week += 1
	return m


func _fg(yards: int, made: bool, label := "", ot := false) -> Dictionary:
	return {"kind": "fg", "yards": yards, "made": made, "label": label, "ot": ot}


func _pat(made: bool, ot := false) -> Dictionary:
	return {"kind": "pat", "yards": 20, "made": made, "label": "", "ot": ot}


func _sum(lines: Array, src := "") -> int:
	var n := 0
	for l in lines:
		if src == "" or str(l["src"]) == src:
			n += int(l["gc"])
	return n


## The lines without the big-game multiplier's extra.
func _base(lines: Array) -> int:
	return _sum(lines) - _sum(lines, GloryCash.SRC_MULT)


func _texts(lines: Array) -> Array:
	return lines.map(func(l: Dictionary) -> String: return str(l["text"]))


# --- each rule ----------------------------------------------------------------------------

func test_field_goal_distance_bands() -> void:
	for pair in [[22, t.gc_fg_under_30], [29, t.gc_fg_under_30], [30, t.gc_fg_30s], [39, t.gc_fg_30s],
			[40, t.gc_fg_40s], [49, t.gc_fg_40s], [50, t.gc_fg_50s], [59, t.gc_fg_50s], [60, t.gc_fg_60_plus],
			[64, t.gc_fg_60_plus]]:
		var lines := GloryCash.game_lines([_fg(pair[0], true)], {"outcome": "L"}, t)
		eq(_sum(lines), int(pair[1]), "%d yd make" % pair[0])
		eq(str(lines[0]["text"]), "Made %d-yd field goal" % pair[0], "line text")
	eq([t.gc_fg_under_30, t.gc_fg_30s, t.gc_fg_40s, t.gc_fg_50s, t.gc_fg_60_plus], [3, 3, 4, 5, 6],
		"the bands as specified")


func test_extra_points_and_misses() -> void:
	var lines := GloryCash.game_lines([_pat(true), _pat(true), _pat(true)], {"outcome": "L"}, t)
	eq(_sum(lines), 3 * t.gc_pat_made, "+1 per extra point")
	check("Extra points made (3)" in _texts(lines), "one line for the extra points")
	lines = GloryCash.game_lines([_fg(44, false), _pat(false)], {"outcome": "L"}, t)
	eq(t.gc_miss, -5, "a miss is -5")
	eq(_sum(lines), 2 * t.gc_miss, "both misses cost")
	check("Missed 44-yd field goal" in _texts(lines), "Results: 'Missed 44-yd field goal'")
	check("Missed extra point" in _texts(lines), "Results: 'Missed extra point'")


func test_overtime_and_game_winner_extras() -> void:
	var plain := _sum(GloryCash.game_lines([_fg(35, true)], {"outcome": "L"}, t))
	var ot := GloryCash.game_lines([_fg(35, true, "OT - TIED", true)], {"outcome": "L"}, t)
	eq(_sum(ot) - plain, t.gc_overtime_make, "overtime make: +3 extra")
	var gw := GloryCash.game_lines([_fg(35, true, "0:20 - DOWN 1 - GAME WINNER")], {"outcome": "L"}, t)
	eq(_sum(gw) - plain, t.gc_game_winner, "game-winning make: +3 extra")
	var both := GloryCash.game_lines([_fg(35, true, "OT - GAME WINNER", true)], {"outcome": "L"}, t)
	eq(_sum(both) - plain, t.gc_overtime_make + t.gc_game_winner, "overtime game winner: both (+6)")
	var miss := GloryCash.game_lines([_fg(35, false, "OT - GAME WINNER", true)], {"outcome": "L"}, t)
	eq(_sum(miss), t.gc_miss, "a missed overtime game winner: only the miss")
	var ot_pat := GloryCash.game_lines([_pat(true, true)], {"outcome": "L"}, t)
	eq(_sum(ot_pat), t.gc_pat_made + t.gc_overtime_make, "an overtime extra point counts as an overtime kick")
	check(GloryCash.is_overtime({"label": "2OT - TIED"}), "old summaries: the clock label")
	check(not GloryCash.is_overtime({"label": "Q4 0:20 - DOWN 1"}), "regulation isn't overtime")


func test_perfect_game() -> void:
	var two := [_fg(30, true), _fg(41, true), _pat(true)]
	check(GloryCash.SRC_PERFECT in GloryCash.game_lines(two, {}, t).map(func(l): return l["src"]),
		"2 field goals, no misses: perfect")
	eq(_sum(GloryCash.game_lines(two, {}, t), GloryCash.SRC_PERFECT), 5, "+5")
	var one := [_fg(30, true), _pat(true), _pat(true)]
	eq(_sum(GloryCash.game_lines(one, {}, t), GloryCash.SRC_PERFECT), 0, "one field goal isn't enough")
	var missed_pat := [_fg(30, true), _fg(41, true), _pat(false)]
	eq(_sum(GloryCash.game_lines(missed_pat, {}, t), GloryCash.SRC_PERFECT), 0, "a missed extra point spoils it")


func test_wins_one_line_per_game() -> void:
	var k := [_pat(true)]
	eq(_sum(GloryCash.game_lines(k, {"outcome": "W"}, t), GloryCash.SRC_WIN), 3, "team win +3")
	eq(_sum(GloryCash.game_lines(k, {"outcome": "L"}, t)), 1, "a loss: nothing")
	eq(_sum(GloryCash.game_lines(k, {"outcome": "T"}, t)), 1, "a tie: nothing")
	var po := GloryCash.game_lines(k, {"outcome": "W", "postseason": "playoff"}, t)
	eq(_base(po) - 1, 5, "playoff win +5 (instead of +3)")
	eq(_sum(po, GloryCash.SRC_WIN), 0, "not also a team win")
	eq(_base(GloryCash.game_lines(k, {"outcome": "W", "postseason": "bowl", "final": true}, t)) - 1, 5,
		"a bowl win is a postseason win, not a title")
	eq(_base(GloryCash.game_lines(k, {"outcome": "W", "postseason": "conference"}, t)) - 1, 5,
		"a conference title game win: +5")
	var title := GloryCash.game_lines(k, {"outcome": "W", "postseason": "playoff", "final": true}, t)
	eq(_base(title) - 1, 10, "championship +10 (instead of +5)")
	check("Championship win" in _texts(title), "Results line")
	eq(_base(GloryCash.game_lines(k, {"outcome": "L", "postseason": "playoff", "final": true}, t)), 1,
		"losing the final: nothing")


func test_big_game_multipliers() -> void:
	# Same rules as Glory Points (Progression.game_multiplier): rivalry x2,
	# playoff x3, championship x5, the biggest only; records aren't multiplied.
	var k := [_fg(35, true), _pat(true)]
	var reg := GloryCash.game_lines(k, {"outcome": "W"}, t)
	var base := _sum(reg)
	eq(_sum(reg, GloryCash.SRC_MULT), 0, "a regular game: no multiplier")
	var riv := GloryCash.game_lines(k, {"outcome": "W", "rivalry": true}, t)
	eq(_sum(riv), base * 2, "rivalry game x2")
	check("Rivalry game x2" in _texts(riv), "its own Results line")
	var po := GloryCash.game_lines(k, {"outcome": "W", "postseason": "playoff", "rivalry": true}, t)
	eq(_sum(po), _base(po) * 3, "playoff game x3 (not stacked with the rivalry)")
	var fin := GloryCash.game_lines(k, {"outcome": "W", "postseason": "playoff", "final": true}, t)
	eq(_sum(fin), _base(fin) * 5, "championship game x5")
	var miss := GloryCash.game_lines([_fg(35, false)], {"outcome": "L", "postseason": "playoff"}, t)
	eq(_sum(miss), t.gc_miss * 3, "a playoff miss costs x3 too")
	var rec := {"kind": "record", "text": "Longest field goal", "headline": "Record"}
	var with_rec := GloryCash.game_lines(k, {"outcome": "W", "rivalry": true, "records": [rec]}, t)
	eq(_sum(with_rec), base * 2 + t.gc_record, "records aren't multiplied")


func test_records() -> void:
	var rec := {"kind": "record", "headline": "NEW RECORD", "text": "NEW RECORD: Long FG, season (State), 52 yd"}
	var tie := {"kind": "tie", "headline": "RECORD TIED", "text": "RECORD TIED: x"}
	var entered := {"kind": "entered", "headline": "Entered top 25", "text": "Entered top 25: x"}
	var lines := GloryCash.game_lines([], {"records": [tie, entered]}, t)
	eq(_sum(lines), 0, "ties and top-N entries don't pay")
	lines = GloryCash.game_lines([], {"records": [rec, rec, rec]}, t)
	eq(_sum(lines), t.gc_record * t.gc_record_max_per_game, "+3 a game, capped")
	eq(str(lines[0]["text"]), "New record: Long FG, season (State), 52 yd", "Results line names it")


func test_backup_kicks_dont_count() -> void:
	var k := [_fg(40, true), _fg(40, false)]
	for x in k:
		x["backup"] = true
	eq(GloryCash.game_lines(k, {}, t).size(), 0, "the backup's kicks pay and cost nothing")


# --- the floor ------------------------------------------------------------------------------

func test_balance_floors_at_zero() -> void:
	var c := CareerData.create("Floor", t)
	c.glory_cash = 4
	var lines := GloryCash.game_lines([_fg(44, false), _fg(31, false), _fg(25, true)], {"outcome": "L"}, t)
	eq(_sum(lines), -7, "net -7")
	var r := GloryCash.apply_lines(c, lines)
	eq(c.glory_cash, 0, "never below 0")
	eq(int(r["applied"]), -4, "only what there was")
	check(r["floored"], "floored")
	check(c.gc_week.back().get("floor", false), "a Results line says so")
	eq(int(c.gc_sources[GloryCash.SRC_MISS]), -10, "the misses are counted in full")
	eq(int(c.gc_sources[GloryCash.SRC_FLOOR]), 3, "and the part not taken")
	eq(c.gc_season, -4, "season net")
	c.glory_cash = 20
	GloryCash.apply_lines(c, lines)
	eq(c.glory_cash, 13, "with a balance: the whole loss")
	var gain := GloryCash.apply_lines(c, GloryCash.game_lines([_fg(52, true)], {"outcome": "W"}, t))
	eq(int(gain["applied"]), 8, "a good game adds up")


# --- in a career --------------------------------------------------------------------------

func test_finish_game_pays_the_lines_first_on_results() -> void:
	var m := _manager()
	var c := m.data
	c.phase = CareerManager.PHASE_GAME
	c.glory_cash = 10
	m.finish_game({"outcome": "W", "us": 13, "them": 7, "warmups": [], "kicks": [
		_fg(44, true), _fg(38, false), _pat(true)]})
	var texts := c.gc_week.map(func(e: Dictionary) -> String: return str(e["text"]))
	eq(str(texts[0]), "Made 44-yd field goal", "game lines come first")
	check("Missed 38-yd field goal" in texts and "Team win" in texts, "every line on Results")
	var net := 0
	for e in c.gc_week:
		net += int(e["gc"])
	eq(c.glory_cash, 10 + net, "the balance moved by the week's lines")
	var rows: Array = CareerUi.gc_lines(c)["rows"]
	eq(rows.size(), c.gc_week.size(), "one Results row per line")
	check(rows.any(func(r: Dictionary) -> bool: return r["value"] == "-5" and not r["good"]), "a miss shows -5 in red")


func test_benched_week_no_game_gc() -> void:
	var m := _manager()
	var c := m.data
	c.bench = {"weeks_left": 1, "this_week": true, "backup": Relationships.TYLER}
	c.phase = CareerManager.PHASE_GAME
	m.finish_game({"outcome": "W", "us": 10, "them": 3, "warmups": [], "kicks": [
		{"kind": "fg", "made": true, "yards": 40, "backup": true, "label": ""}, _pat(true)]})
	for src in [GloryCash.SRC_FG, GloryCash.SRC_PAT, GloryCash.SRC_WIN, GloryCash.SRC_MISS,
			GloryCash.SRC_PERFECT]:
		check(not c.gc_sources.has(src), "benched: no %s" % src)


func test_suspended_week_no_game_gc() -> void:
	var m := _manager()
	var c := m.data
	Reputation.suspend(c, 1, "test", t)
	check(Reputation.suspended(c), "suspended")
	c.phase = CareerManager.PHASE_GAME
	m._bench_game()
	for src in [GloryCash.SRC_FG, GloryCash.SRC_PAT, GloryCash.SRC_WIN, GloryCash.SRC_MISS]:
		check(not c.gc_sources.has(src), "suspended: no %s" % src)


## (Kick challenges: test_kick_challenge.test_no_game_gc_trust_or_season_stats.)


# --- scenario choices: awarded less often -----------------------------------------------------

func test_scenario_awards_per_season() -> void:
	var c := CareerData.create("Choices", t)
	var n := t.gc_scenario_awards_per_season
	check(n > 0, "a limit is set")
	for i in n:
		check(GloryCash.from_choice(c, 2, t) > 0, "award %d pays" % (i + 1))
	var before := c.glory_cash
	eq(GloryCash.from_choice(c, 2, t), 0, "past the limit: no GC")
	eq(c.glory_cash, before, "balance unchanged")
	check(GloryCash.from_choice(c, 2, t, false) > 0, "kick challenge rewards aren't limited")
	check(GloryCash.from_choice(c, -1, t) < 0, "skipped practice still costs")
	var m := _manager()
	m.data.flags[GloryCash.CHOICE_AWARDS] = n
	m.data.phase = CareerManager.PHASE_SEASON_END
	m.end_season()
	eq(int(m.data.flags.get(GloryCash.CHOICE_AWARDS, -1)), 0, "the limit starts over each season")


# --- costs ------------------------------------------------------------------------------------

func test_perk_prices_use_the_multiplier() -> void:
	var d: Dictionary = Perks.defs()[0]
	eq(Perks.cost(d, t), int(ceilf(float(d["cost"]) * t.perk_cost_mult - 0.0001)), "data cost x perk_cost_mult")
	var t2 := CareerTuning.new()
	t2.perk_cost_mult = 2.0
	eq(Perks.cost(d, t2), int(d["cost"]) * 2, "x2")


func test_maintenance_and_buyback_use_the_curve() -> void:
	var c := CareerData.create("Aging", t)
	c.stage = CareerData.STAGE_PRO
	c.age = t.aging_start_age + 3
	c.set_stat("power", 80.0)
	var d := Aging.decline(c, "power", t)
	eq(Aging.maintain_cost(c, "power", t), int(ceilf(d * GloryCash.cost_at(80.0, t) * t.maintain_cost_mult)),
		"maintenance = decline x the curve's price x maintain_cost_mult")
	eq(GloryCash.cost(c, "power", t), GloryCash.cost_at(80.0, t), "buying a lost point back: the curve's price")


# --- pro tryouts --------------------------------------------------------------------------------

func test_pro_tryouts_stay_inside_your_range() -> void:
	var m := _manager()
	var range := m.profile().fg_range
	m.start_tryout("free_agent", "")
	var cap := floori(range + 0.001) - 1
	check((m.data.tryout["distances"] as Array).all(func(d: Variant) -> bool: return int(d) <= maxi(cap, t.challenge_min_yards)),
		"free agent tryout: no kick past range - 1 (%.1f yd)" % range)
	m.start_tryout("walk_on", "")
	var raw: Array = Progression.rules()["tryouts"]["walk_on"]["distances"]
	eq(m.data.tryout["distances"], raw, "walk-on tryouts use the data's distances")
	var t2 := t.duplicate() as CareerTuning
	t2.tryout_clamp_to_range = false
	var m2 := CareerManager.new(m.data, t2)
	m2.start_tryout("free_agent", "")
	eq(m2.data.tryout["distances"], Progression.rules()["tryouts"]["free_agent"]["distances"], "off: the data's distances")


func test_late_go_ahead_from_a_tie_is_a_game_winner() -> void:
	# A field goal with 0:27 left: tied -> GAME WINNER (was untagged), down 2
	# -> GAME WINNER, down 3 -> TO TIE, up 1 -> no tag. The tag pays Glory
	# Points and Glory Cash.
	var c := CareerData.create("Late", CareerTuning.get_default())
	c.team = Progression.team_from(TeamDatabase.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	var sim := GameSim.new()
	var e := {"opponent": Progression.team_from(TeamDatabase.high_schools()[1], CareerData.STAGE_HIGH_SCHOOL),
		"home": true, "weather": {}}
	sim.setup(c, e, t, 7, 40, {"fg_min": 30, "fg_max": 30, "pat": 20, "pressure_bonus": 0.0, "ot": "hs"})
	sim.elapsed = sim._quarter_sec() * 4.0 - 27.0
	for pair in [[10, 10, "GAME WINNER"], [8, 10, "GAME WINNER"], [7, 10, "TO TIE"], [11, 10, ""]]:
		sim.score_us = int(pair[0])
		sim.score_them = int(pair[1])
		var lbl := str(sim._situation_pressure("fg")["label"])
		if str(pair[2]) == "":
			check(not ("GAME WINNER" in lbl or "TO TIE" in lbl), "%d-%d: no tag (%s)" % [pair[0], pair[1], lbl])
		else:
			check(str(pair[2]) in lbl, "%d-%d: %s (%s)" % [pair[0], pair[1], pair[2], lbl])
	sim.score_us = 10
	sim.score_them = 10
	var k := {"kind": "fg", "yards": 30, "made": true, "label": str(sim._situation_pressure("fg")["label"])}
	check(_sum(GloryCash.game_lines([k], {"outcome": "W"}, t), GloryCash.SRC_GW) > 0, "Glory Cash: game winner")
	var g := Progression.game_recruiting(c, t, [k], "W", false, false)
	check((g["parts"] as Array).any(func(p: Array) -> bool: return "Game-winning" in str(p[0])),
		"Glory Points: game winner (%s)" % [g["parts"]])
