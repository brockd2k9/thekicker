extends "res://tests/test_case.gd"
## Save version 13: Fun and Social merged into Mood, Ambition removed. The
## content data still uses the old keys (CareerData.LEGACY_KEYS), so these
## check the aliases, the merge rule, the trait unlock replacements, the old
## save upgrade and where Intelligence is hidden.

var t := CareerTuning.get_default()


func _career() -> CareerData:
	var c := CareerData.create("Merge Test", t)
	c.team = Progression.team_from(CareerContent.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	return c


## A version 12 save: the current layout with the old stat fields.
func _v12(fun: float, social: float, ambition: float) -> Dictionary:
	var d := _career().to_dict()
	d["career_version"] = 12
	var life: Dictionary = d["life"]
	life.erase("mood")
	life["fun"] = fun
	life["social"] = social
	d["personality"]["ambition"] = ambition
	d["traits"] = ["driven"]
	return d


func test_stat_groups() -> void:
	eq(CareerData.GROUP_KEYS[CareerData.LIFE], ["health", "energy", "mood"], "life: health, energy, mood")
	eq(CareerData.GROUP_KEYS[CareerData.PERSONALITY], ["charisma", "leadership", "intelligence"], "personality")
	eq(CareerData.group_of("fun"), CareerData.LIFE, "old keys keep their group (content checks)")
	eq(CareerData.group_of("ambition"), CareerData.PERSONALITY, "ambition too")


func test_old_keys_read_and_write_mood() -> void:
	var c := _career()
	c.set_stat("mood", 33.0)
	eq(c.stat("fun"), 33.0, "fun reads mood")
	eq(c.stat("social"), 33.0, "social reads mood")
	eq(c.metric("social"), 33.0, "requirements too (hs_date_night: social 35+)")
	c.set_stat("social", 44.0)
	eq(c.stat("mood"), 44.0, "setting social sets mood")
	check(not c.life.has("social") and not c.life.has("fun"), "no old keys stored")
	c.set_stat("ambition", 90.0)
	eq(c.stat("ambition"), 0.0, "ambition is gone")
	check(not c.personality.has("ambition"), "and never stored")


func test_merge_rule() -> void:
	eq(CareerStats.merge_mood([10.0, 8.0]), 10.0, "same way: the larger")
	eq(CareerStats.merge_mood([-2.0, -3.0]), -3.0, "same way down: the larger loss")
	eq(CareerStats.merge_mood([3.0, -1.0]), 2.0, "opposite ways: the net")
	eq(CareerStats.merge_mood([1.0, -1.0]), 0.0, "cancel out")
	eq(CareerStats.merge_mood([-6.0]), -6.0, "one alone")


func test_apply_merges_and_drops() -> void:
	var c := _career()
	c.set_stat("mood", 50.0)
	# A choice that changes both (Pay for the whole thing: fun 3, social 6).
	var pv := CareerStats.preview(c, {"life": {"fun": 3, "social": 6}, "personality": {"ambition": 2, "charisma": 2}}, t)
	eq(float(pv["life"]["mood"]), snappedf(6.0 * t.mood_gain_mult, 0.1), "the larger change, with the Mood gain rule")
	check(not pv["life"].has("fun") and not pv["life"].has("social"), "no old keys in the result")
	check(not pv["personality"].has("ambition"), "ambition dropped")
	check(pv["personality"].has("charisma"), "other personality changes kept")
	var applied := CareerStats.apply(c, {"life": {"social": -6}}, t)
	eq(float(applied["life"]["mood"]), -6.0, "a loss is raw")
	eq(c.stat("mood"), 44.0, "applied to Mood")
	var both := CareerStats.preview(c, {"mood": -2, "fun": -4, "social": -1}, t)
	eq(float(both["life"]["mood"]), -6.0, "a direct Mood change adds to the merged old ones")


func test_warmup_ambition_is_dropped() -> void:
	var c := _career()
	var before := c.personality.duplicate()
	var m := CareerManager.new(c)
	var ch := m.game_changes({"outcome": "T", "kicks": [], "warmups": ["pure", "skipped"]})
	var applied := CareerStats.apply(c, ch, t)
	check(not (applied["personality"] as Dictionary).has("ambition"), "warmup ambition ignored")
	eq(c.personality, before, "personality unchanged")


func test_low_mood_rules() -> void:
	var c := _career()
	c.set_stat("resilience", 30.0)
	c.set_stat("mood", 80.0)
	var ok := float(CareerStats.preview(c, {"resilience": 4}, t)["football"].get("resilience", 0.0))
	c.set_stat("mood", 10.0)
	var low := float(CareerStats.preview(c, {"resilience": 4}, t)["football"].get("resilience", 0.0))
	check(low < ok, "low Mood slows Resilience gains")
	var p_low := KickProfile.build(c, t)
	c.set_stat("mood", 80.0)
	var p_ok := KickProfile.build(c, t)
	check(p_low.pressure_sensitivity > p_ok.pressure_sensitivity, "low Mood: more pressure")
	c.set_stat("mood", 0.0)
	var n := KickNerves.breakdown(c, t)
	eq(float(n["life"]), t.nerves_mood_weight * t.nerves_life_max, "nerves: Mood counts nerves_mood_weight times")


func test_trait_gains_alias_to_mood() -> void:
	var c := _career()
	c.traits.append("fan_favorite")  # gains: social 0.2
	check(CareerStats.trait_gain_bonus(c, CareerData.LIFE, "mood") > 0.0, "Fan Favorite boosts Mood gains")
	eq(CareerStats.trait_gain_bonus(c, CareerData.LIFE, "energy"), 0.0, "not Energy")


func test_trait_unlock_replacements() -> void:
	var c := _career()
	var driven := CareerContent.trait_def("driven")
	var conds := CareerStats.unlock_conditions(driven, t)
	eq(conds, [{"stat": "hard_weeks", "min": float(t.trait_unlock_replacements["driven"]["hard_weeks"])}],
		"Driven: hard practice weeks, no Ambition")
	check(not CareerStats.trait_conditions_met(c, driven, t), "locked at the start")
	c.fatigue["hard_weeks"] = int(t.trait_unlock_replacements["driven"]["hard_weeks"])
	check(CareerStats.trait_conditions_met(c, driven, t), "unlocks with enough hard weeks")
	var savvy := CareerContent.trait_def("media_savvy")
	c.set_stat("charisma", 60.0)
	check(not CareerStats.trait_conditions_met(c, savvy, t), "Media Savvy needs followers too")
	c.followers = int(t.trait_unlock_replacements["media_savvy"]["followers"])
	check(CareerStats.trait_conditions_met(c, savvy, t), "Charisma 60 + followers")
	var perf := CareerContent.trait_def("perfectionist")
	c.set_stat("intelligence", 55.0)
	check(not CareerStats.trait_conditions_met(c, perf, t), "Perfectionist needs pure warmups")
	c.flags["pure_warmups"] = int(t.trait_unlock_replacements["perfectionist"]["pure_warmups"])
	check(CareerStats.trait_conditions_met(c, perf, t), "Intelligence 55 + pure warmups")
	check("Hard practice weeks" in CareerStats.trait_requirement_text(driven, t), "readable requirement")
	# Traits that never used Ambition are unchanged.
	eq(CareerStats.unlock_conditions(CareerContent.trait_def("film_student"), t), [{"stat": "intelligence", "min": 60.0}],
		"Film Student as in the data")


func test_habit_counters() -> void:
	var c := _career()
	Fatigue.set_practice(c, "hard")
	Fatigue.end_week(c, t)
	Fatigue.end_week(c, t)
	eq(c.metric("hard_weeks"), 2.0, "hard practice weeks counted")
	Fatigue.set_practice(c, "light")
	Fatigue.end_week(c, t)
	eq(c.metric("hard_weeks"), 2.0, "light weeks don't count")
	eq(c.metric("pure_warmups"), 0.0, "no warmups yet")


func test_v12_save_upgrades() -> void:
	var d := CareerSave._migrate(_v12(64.0, 38.0, 58.0))
	eq(int(d["career_version"]), CareerData.VERSION, "current version")
	var c := CareerData.from_dict(d)
	eq(c.stat("mood"), 51.0, "Mood = average of Fun and Social")
	check(not c.life.has("fun") and not c.life.has("social"), "Fun and Social gone")
	check(not c.personality.has("ambition"), "Ambition gone")
	check(c.has_trait("driven"), "unlocked traits stay unlocked")
	var again := CareerData.from_dict(CareerSave._migrate(c.to_dict()))
	eq(again.stat("mood"), 51.0, "a current save round-trips")


func test_intelligence_hidden_after_college() -> void:
	var c := _career()
	check(c.stat_visible("intelligence"), "high school: shown")
	c.stage = CareerData.STAGE_COLLEGE
	check(c.stat_visible("intelligence"), "college: shown")
	for st in [CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT, CareerData.STAGE_RETIRED]:
		c.stage = st
		check(not c.stat_visible("intelligence"), st + ": hidden")
	check(c.stat_visible("charisma") and c.stat_visible("mood"), "the rest stay shown")
	var chips := CareerUi.change_chips({"personality": {"intelligence": 2.0, "charisma": 1.0}}, 24, c)
	eq(chips.get_child_count(), 1, "pro: no Intelligence chip")
	chips.free()
