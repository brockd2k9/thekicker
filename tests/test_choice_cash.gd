extends "res://tests/test_case.gd"
## No dollars: Glory Cash is the only currency. A choice's "money" is Glory
## Cash (ChoiceCash; never below 0), "savings" requirements test the Glory Cash
## in hand, pros are paid in Glory Cash, and old saves drop their dollar
## savings (save v19).

var t := CareerTuning.get_default()


func _career(stage := CareerData.STAGE_HIGH_SCHOOL) -> CareerManager:
	var c := CareerData.create("Money Test", t)
	c.created = 1794983149
	c.slot = 0
	c.team = Progression.team_from(CareerContent.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	var m := CareerManager.new(c, t)
	m.rng.seed = 5
	m._start_season(false)
	if stage == CareerData.STAGE_PRO:
		c.stage = stage
		c.team = Progression.team_from(CareerContent.pro_clubs()[0], stage)
		c.contract = {"team": c.team["id"], "years_left": 3, "salary": 60, "how": "drafted"}  # Glory Cash a season
	return m


func test_pros_are_paid_in_glory_cash() -> void:
	var m := _career(CareerData.STAGE_PRO)
	var c := m.data
	c.glory_cash = 0
	Lifestyle.season_end(c, t, m.rng)
	eq(c.glory_cash, 60, "the contract's 60 GC at the season end")
	c.phase = CareerManager.PHASE_SEASON_END
	m.end_season()
	var h: Dictionary = c.history[-1]
	eq(int(h.get("pay", 0)), 60, "the season's pay (GC) is in the history")
	check(not h.has("savings"), "no savings in the history")


func test_money_choices_and_the_floor() -> void:
	var c := _career().data
	c.glory_cash = 0
	eq(ChoiceCash.from_choice(c, {"money": 5}), 5, "a summer job")
	eq(c.glory_cash, 5, "Glory Cash")
	eq(int(c.gc_sources[ChoiceCash.SOURCE]), 5, "counted under Money")
	eq(ChoiceCash.preview(c, {"money": -20}), -5, "the card shows what you actually lose")
	eq(ChoiceCash.from_choice(c, {"money": -20}), -5, "never below 0")
	eq(c.glory_cash, 0, "broke")
	eq(ChoiceCash.from_choice(c, {"label": "no money"}), 0, "no field, no change")


func test_money_is_not_capped_like_effort_rewards() -> void:
	var c := _career().data
	c.flags[GloryCash.CHOICE_AWARDS] = t.gc_scenario_awards_per_season
	var gc := c.glory_cash
	var out := ScenarioEngine.apply_effects(c, {"money": 30}, t)
	eq(int(out["money"]), 30, "reported")
	eq(c.glory_cash, gc + 30, "paid even with the season's choice awards used up")


func test_savings_requirement_is_glory_cash_in_hand() -> void:
	var c := _career().data
	c.glory_cash = 0
	var req := {"min": {"savings": 60}}
	check(not ScenarioEngine.requirements_met(c, req), "not yet")
	c.glory_cash = 60
	check(ScenarioEngine.requirements_met(c, req), "now")
	check(not ScenarioEngine.requirements_met(c, {"max": {"savings": 59}}), "max works too")
	eq(ScenarioEngine.requirement_text(req), "60 GC in hand", "lock text")
	var problems := PackedStringArray()
	CareerContent._check_requires(problems, "x", req)
	eq(problems.size(), 0, "savings is a known metric")


func test_validator() -> void:
	eq(ChoiceCash.problems("x", {"money": 15}).size(), 0, "Glory Cash")
	eq(ChoiceCash.problems("x", {"money": -90}).size(), 0, "a loss")
	eq(ChoiceCash.problems("x", {"money": 1.5}).size(), 1, "whole numbers")
	eq(ChoiceCash.problems("x", {"money": "lots"}).size(), 1, "a number")
	eq(ChoiceCash.problems("x", {"money": ChoiceCash.MAX_CHOICE + 1}).size(), 1, "within the limit")
	check("money" in KickChallenge.BLOCK_FIELDS, "challenge results can carry money")


func test_text() -> void:
	eq(ChoiceCash.text(-12), "12 GC", "no sign")
	eq(ChoiceCash.change_text(-12), "-12 GC", "a loss")
	eq(ChoiceCash.change_text(4), "+4 GC", "a gain")


func test_data_has_no_dollars() -> void:
	for s in CareerContent.scenarios():
		for ch in s.get("choices", []):
			if (ch as Dictionary).has("money"):
				check(absi(int(ch["money"])) <= ChoiceCash.MAX_CHOICE, "%s: money in Glory Cash" % s.get("id", ""))


func test_old_saves_drop_dollar_savings() -> void:
	var raw := fixture("career_v8_midseason.json")
	raw["savings"] = 1200000  # a save from the dollar days (version 8-17)
	raw["money_log"] = {"salary": 1200000, "peak": 1200000}
	var d := CareerSave._migrate(raw.duplicate(true))
	check(not d.has("savings") and not d.has("money_log"), "dropped")
	var c := CareerData.from_dict(d)
	check(not c.to_dict().has("savings"), "not written back")
	eq(int(c.to_dict()["career_version"]), CareerData.VERSION, "current version")
