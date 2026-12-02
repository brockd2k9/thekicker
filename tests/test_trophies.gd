extends "res://tests/test_case.gd"
## Trophy Room (Trophies, TrophyConfig, TrophyArt, the Trophy Room screen):
## first unlocks, repeat counts (x2, x3), one-time trophies, one award per
## season, Game Ball multiples, team trophies from the real postseason flow,
## season honors, stage-exit and retirement trophies (Hall of Fame never while
## active), save round trips, old saves, image placeholders and the screen.

const SCENE := "res://scenes/screens/career_trophies.tscn"

var t := CareerTuning.get_default()
var _keep_career: CareerManager


func _manager(stage := CareerData.STAGE_HIGH_SCHOOL) -> CareerManager:
	var c := CareerData.create("Trophy Test", t)
	c.slot = 0
	match stage:
		CareerData.STAGE_COLLEGE:
			c.team = Progression.team_from(CareerContent.colleges()[0], stage)
		CareerData.STAGE_PRO:
			c.team = Progression.team_from(CareerContent.pro_clubs()[0], stage)
		_:
			c.team = Progression.team_from(CareerContent.high_schools()[0], stage)
	c.stage = stage
	var m := CareerManager.new(c)
	m.rng.seed = 11
	m._start_season(false)
	return m


## The regular season "played" (record set by hand), then the week past it.
func _end_regular(m: CareerManager, w: int, l: int) -> void:
	m.data.record = {"w": w, "l": l, "t": 0}
	m.data.week = m.weeks_in_season() + 1
	Postseason.advance(m.data, m.rng, t)


## This postseason week's game result, then the week past it.
func _play(m: CareerManager, outcome: String) -> void:
	m.entry()["result"] = {"us": 24 if outcome == "W" else 10, "them": 10 if outcome == "W" else 24, "outcome": outcome}
	m.data.week += 1
	Postseason.advance(m.data, m.rng, t)


## A season whose stats clear every honor of its stage.
func _great_season(c: CareerData) -> void:
	c.season_stats = {"fg_att": 40, "fg_made": 38, "pat_att": 40, "pat_made": 40, "long": 58, "game_winners": 3,
		"points": 154, "games": 17}
	for i in 3:
		c.kick_log.append({"kind": "fg", "yd": 40, "made": 1, "season": c.season, "stage": c.stage, "clutch": 1, "gw": 1})


## A late go-ahead field goal (GameSim kick entry: the score before the kick).
func _late_kick(us: int, them: int, left := 40.0, ot := false) -> Dictionary:
	return {"kind": "fg", "yards": 44, "made": true, "us": us, "them": them, "q": 4, "left": left, "ot": ot,
		"label": "0:40 - DOWN 1 - GAME WINNER"}


# --- unlocks and counts -----------------------------------------------------------------

func test_first_time_unlock_through_the_weekly_loop() -> void:
	var m := _manager()
	var got: Array = []
	m.trophies_earned.connect(func(ev: Array) -> void: got.append_array(ev))
	check(not Trophies.unlocked(m.data, "hs_state_champs"), "starts locked")
	eq(Trophies.unique_count(m.data), 0, "an empty room")
	_end_regular(m, 9, 1)
	var rounds := Postseason.rounds(m.data, "playoff").size()
	for i in rounds - 1:
		_play(m, "W")
	# The final through the real end of week (CareerManager.end_week).
	m.entry()["result"] = {"us": 21, "them": 17, "outcome": "W"}
	m.data.phase = CareerManager.PHASE_RESULTS
	m.end_week()
	eq(m.data.phase, CareerManager.PHASE_SEASON_END, "season over")
	eq(Trophies.count(m.data, "hs_state_champs"), 1, "State Champions unlocked")
	eq(Trophies.unique_count(m.data), 1, "1 unique trophy")
	var ev: Array = got.filter(func(e: Dictionary) -> bool: return e["id"] == "hs_state_champs")
	eq(ev.size(), 1, "announced once")
	if not ev.is_empty():
		check(not bool(ev[0]["repeat"]), "a first unlock, not a repeat")
		var r: Dictionary = ev[0]["record"]
		eq(int(r["season_year"]), RecordBook.year_of(m.data, m.data.season), "season year")
		eq(str(r["stage"]), CareerData.STAGE_HIGH_SCHOOL, "stage")
		eq(str(r["team_name"]), str(m.data.team["name"]), "team")
		eq(str(r["label"]), Postseason.rounds(m.data, "playoff")[rounds - 1], "label: the final's name")
		check(str(r["stats"]).begins_with("9-1"), "stat summary: the record (%s)" % r["stats"])


func test_repeat_wins_count_up() -> void:
	var c := _manager().data
	c.postseason = {"kind": "playoff", "status": "champion", "w": 4, "l": 0, "games": [{"name": "State Championship"}]}
	var counts: Array = []
	var repeats: Array = []
	for season in [1, 2, 3]:
		c.season = season
		var ev := Trophies.check_season(c, false)
		eq(ev.size(), 1, "season %d: one award" % season)
		if not ev.is_empty():
			counts.append(int(ev[0]["count"]))
			repeats.append(bool(ev[0]["repeat"]))
	eq(counts, [1, 2, 3], "x1, x2, x3")
	eq(repeats, [false, true, true], "repeats after the first")
	eq(Trophies.count(c, "hs_state_champs"), 3, "count = records")
	eq(Trophies.unique_count(c), 1, "still one unique trophy")
	# No cap.
	for season in range(4, 12):
		c.season = season
		Trophies.check_season(c, false)
	eq(Trophies.count(c, "hs_state_champs"), 11, "no cap")


func test_one_time_trophies_never_pass_one() -> void:
	var c := _manager().data
	check(not Trophies.repeatable("hs_hall_of_honor"), "Hall of Honor is one-time")
	check(not Trophies.award(c, "hs_hall_of_honor", {"season": 4}).is_empty(), "first award")
	check(Trophies.award(c, "hs_hall_of_honor", {"season": 5}).is_empty(), "second award refused")
	for id in ["legacy_jersey_hs", "legacy_jersey_col", "legacy_jersey_pro", Trophies.HALL_OF_FAME]:
		check(not Trophies.repeatable(id), "%s is one-time" % id)
		Trophies.debug_grant(c, id)
		Trophies.debug_grant(c, id)
		eq(Trophies.count(c, id), 1, "%s: debug grants stop at 1" % id)
	eq(Trophies.count(c, "hs_hall_of_honor"), 1, "Hall of Honor stays 1")
	# A hand-edited save with two records for a one-time trophy loads as one.
	var d := c.to_dict()
	d["trophies"]["legacy_hall_of_fame"] = [{"season": 1}, {"season": 2}]
	eq(Trophies.count(CareerData.from_dict(d), Trophies.HALL_OF_FAME), 1, "loaded as one")


func test_no_duplicate_award_for_the_same_season() -> void:
	var m := _manager()
	var c := m.data
	c.postseason = {"kind": "playoff", "status": "champion", "w": 4, "l": 0, "games": []}
	c.flags["division_champion"] = true
	_great_season(c)
	var first := Trophies.check_season(c, true)
	var ids := first.map(func(e: Dictionary) -> String: return e["id"])
	for id in ["hs_region_champs", "hs_state_champs", "hs_all_region", "hs_all_state"]:
		check(id in ids, "%s awarded" % id)
	eq(Trophies.check_season(c, true).size(), 0, "checking again awards nothing")
	eq(Trophies.check_season(c, false).size(), 0, "nor does a mid-season check")
	for id in ids:
		eq(Trophies.count(c, id), 1, "%s once" % id)
	check(Trophies.award(c, "hs_state_champs", {}).is_empty(), "a direct second award this season is refused")
	c.season += 1
	_great_season(c)  # this season's clutch kicks
	eq(Trophies.check_season(c, true).size(), 4, "next season: all four again")


func test_season_honors_are_tiered() -> void:
	var c := _manager(CareerData.STAGE_COLLEGE).data
	c.postseason = {"kind": "none", "status": "missed"}
	var cfg := Trophies.config()
	# Just the All-Conference bar.
	var h := cfg.honor("col_all_conference")
	var games := ceili(float(h["games"]) * t.games_for(c.stage))
	var made := int(h["fg_made"])
	var att := int(h["min_att"])
	check(float(made) / att >= float(h["fg_pct"]), "the config's minimums fit together")
	c.season_stats = {"fg_att": att, "fg_made": made, "long": 40, "games": games}
	var ids := Trophies.check_season(c, true).map(func(e: Dictionary) -> String: return e["id"])
	eq(ids, ["col_all_conference"], "only All-Conference")
	# One make short: nothing.
	var c2 := _manager(CareerData.STAGE_COLLEGE).data
	c2.postseason = {"kind": "none", "status": "missed"}
	c2.season_stats = {"fg_att": att, "fg_made": made - 1, "long": 40, "games": games}
	eq(Trophies.check_season(c2, true).size(), 0, "under the bar: nothing")
	# A great season: every tier (the Golden Boot includes the rest).
	var c3 := _manager(CareerData.STAGE_COLLEGE).data
	c3.postseason = {"kind": "none", "status": "missed"}
	_great_season(c3)
	ids = Trophies.check_season(c3, true).map(func(e: Dictionary) -> String: return e["id"])
	eq(ids, ["col_all_conference", "col_all_american", "col_golden_boot"], "all three tiers")
	# Clutch kicks matter for the top tier.
	var c4 := _manager(CareerData.STAGE_COLLEGE).data
	c4.postseason = {"kind": "none", "status": "missed"}
	_great_season(c4)
	c4.kick_log.clear()
	ids = Trophies.check_season(c4, true).map(func(e: Dictionary) -> String: return e["id"])
	check(not ("col_golden_boot" in ids), "no Golden Boot without clutch makes")
	# Higher honors have higher bars.
	for tiers in Trophies.HONORS.values():
		for i in range(1, tiers.size()):
			var lo := cfg.honor(tiers[i - 1])
			var hi := cfg.honor(tiers[i])
			check(int(hi["fg_made"]) > int(lo["fg_made"]) and float(hi["fg_pct"]) > float(lo["fg_pct"]),
				"%s is a higher bar than %s" % [tiers[i], tiers[i - 1]])


# --- team trophies from the postseason --------------------------------------------------

func test_pro_conference_and_league_titles_from_the_bracket() -> void:
	var m := _manager(CareerData.STAGE_PRO)
	_end_regular(m, 12, 5)
	var names := League.round_names(m.data)
	var after: Array = []
	for i in names.size():
		_play(m, "W")
		after.append(Trophies.check_season(m.data, false).map(func(e: Dictionary) -> String: return e["id"]))
	check("pro_conf_champs" in after[names.size() - 2], "Conference Champions after the %s" % names[names.size() - 2])
	eq(after[names.size() - 1], ["pro_league_champs"], "League Champions after the final")
	eq(Trophies.count(m.data, "pro_conf_champs"), 1, "conference title once")
	eq(Trophies.count(m.data, "pro_league_champs"), 1, "league title once")


func test_college_bowl_lists_the_bowl_name() -> void:
	var m := _manager(CareerData.STAGE_COLLEGE)
	_end_regular(m, 6, 4)
	var bowl := str(m.entry().get("round_name", ""))
	_play(m, "W")
	Trophies.check_season(m.data, true)
	var recs := Trophies.records(m.data, "col_bowl_champs")
	eq(recs.size(), 1, "Bowl Game Champions")
	if not recs.is_empty():
		eq(str(recs[0]["label"]), bowl, "the bowl's name")
		check(bowl.ends_with("Bowl"), "a bowl name (%s)" % bowl)


## No league results yet (every team tied): no conference champion by the
## tiebreaker's coin flip, whatever the career's seed.
func test_no_conference_title_without_results() -> void:
	for i in 20:
		var c := CareerData.create("Coin %d" % i, t)
		c.slot = 0
		c.created = 1_700_000_000 + i * 7919
		c.stage = CareerData.STAGE_COLLEGE
		c.team = Progression.team_from(CareerContent.colleges()[0], CareerData.STAGE_COLLEGE)
		var m := CareerManager.new(c)
		m.rng.seed = i
		m._start_season(false)
		c.postseason = {"kind": "none", "status": "missed"}
		check(not ("col_conf_champs" in Trophies.check_season(c, true).map(func(e: Dictionary) -> String:
			return e["id"])), "seed %d: no games played, no conference title" % i)


func test_losing_wins_nothing() -> void:
	var m := _manager()
	_end_regular(m, 8, 2)
	_play(m, "L")
	m.data.season_stats = CareerData.empty_kick_totals()
	eq(Trophies.check_season(m.data, true).size(), 0, "eliminated, no kicks: no trophies")


# --- Game Ball ---------------------------------------------------------------------------

func test_game_ball_allows_multiples_in_a_season() -> void:
	var c := _manager(CareerData.STAGE_PRO).data
	c.week = 3
	eq(Trophies.check_game(c, [_late_kick(17, 18)], "W", "Them").size(), 1, "week 3: go-ahead with 0:40 left")
	eq(Trophies.check_game(c, [_late_kick(17, 18)], "W", "Them").size(), 0, "the same game twice: once")
	c.week = 9
	eq(Trophies.check_game(c, [_late_kick(20, 20, 0.0, true)], "W", "Them").size(), 1, "week 9: overtime winner")
	c.week = 12
	var two := Trophies.check_game(c, [_late_kick(10, 12), _late_kick(13, 15, 5.0)], "W", "Them")
	eq(two.size(), 1, "two go-ahead kicks in one game: one Game Ball")
	eq(Trophies.count(c, Trophies.GAME_BALL), 3, "x3 in one season")
	c.week = 13
	eq(Trophies.check_game(c, [_late_kick(17, 18)], "L", "Them").size(), 0, "a loss: none")
	eq(Trophies.check_game(c, [_late_kick(17, 18, 300.0)], "W", "Them").size(), 0, "5:00 left: too early")
	eq(Trophies.check_game(c, [_late_kick(21, 18)], "W", "Them").size(), 0, "already ahead: not go-ahead")
	eq(Trophies.check_game(c, [_late_kick(10, 18)], "W", "Them").size(), 0, "still behind after it: not go-ahead")
	var miss := _late_kick(17, 18)
	miss["made"] = false
	var backup := _late_kick(17, 18)
	backup["backup"] = true
	eq(Trophies.check_game(c, [miss, backup], "W", "Them").size(), 0, "a miss or the backup's kick: none")
	var hs := _manager().data
	eq(Trophies.check_game(hs, [_late_kick(17, 18)], "W", "Them").size(), 0, "high school: not a pro trophy")


# --- stage exits and retirement -------------------------------------------------------

func _hs_career(m: CareerManager, made_per_season: int, att_per_season: int) -> void:
	for s in 4:
		m.data.history.append({"stage": CareerData.STAGE_HIGH_SCHOOL, "season": s + 1, "team": "Hoboken High School",
			"stats": {"fg_made": made_per_season, "fg_att": att_per_season, "long": 52, "games": 10}})
		m.data.season = s + 1
		Trophies.award(m.data, "hs_all_region", {"season": s + 1})
		Trophies.award(m.data, "hs_all_state", {"season": s + 1})
	Trophies.award(m.data, "hs_state_champs", {"season": 4})
	m.data.season = 4


func test_leaving_high_school_judges_once() -> void:
	var m := _manager()
	_hs_career(m, 14, 15)
	Relationships.apply(m.data, {"coach": 20.0})  # a coach who trusts you
	m._enter_stage(CareerData.STAGE_COLLEGE, Progression.team_from(CareerContent.colleges()[0],
		CareerData.STAGE_COLLEGE), "Signed")
	eq(Trophies.count(m.data, "hs_hall_of_honor"), 1, "Hall of Honor")
	eq(Trophies.count(m.data, "legacy_jersey_hs"), 1, "high school jersey retired")
	var r: Dictionary = Trophies.records(m.data, "legacy_jersey_hs")[0] if Trophies.count(m.data, "legacy_jersey_hs") > 0 else {}
	eq(str(r.get("team_name", "")), "Hoboken High School", "by the high school")
	eq(str(r.get("stage", "")), CareerData.STAGE_HIGH_SCHOOL, "on the high school record")
	check(Trophies.on_stage_exit(m.data, CareerData.STAGE_HIGH_SCHOOL).is_empty(), "judged once")


func test_character_and_coach_trust_block_career_trophies() -> void:
	var low := _manager()
	_hs_career(low, 14, 15)
	low.data.people["coach"]["value"] = Trophies.config().min_coach_trust - 5.0
	eq(Trophies.on_stage_exit(low.data, CareerData.STAGE_HIGH_SCHOOL).size(), 0, "a coach who doesn't trust you")
	var bad := _manager()
	_hs_career(bad, 14, 15)
	bad.data.flags[Reputation.CONCERNS] = true
	eq(Trophies.on_stage_exit(bad.data, CareerData.STAGE_HIGH_SCHOOL).size(), 0, "character concerns")
	var ok := _manager()
	_hs_career(ok, 7, 12)
	var ids := Trophies.on_stage_exit(ok.data, CareerData.STAGE_HIGH_SCHOOL).map(func(e: Dictionary) -> String:
		return e["id"])
	check(not ("legacy_jersey_hs" in ids), "a good but not legendary career: no jersey (%s)" % [ids])


func _pro_legend() -> CareerManager:
	var c := CareerData.create("Legend", t)
	c.slot = 0
	c.stage = CareerData.STAGE_PRO
	c.team = Progression.team_from(CareerContent.pro_clubs()[0], CareerData.STAGE_PRO)
	for i in 12:
		c.history.append({"stage": CareerData.STAGE_PRO, "season": 9 + i, "team": "Metro Monarchs",
			"stats": {"fg_made": 30, "fg_att": 34, "game_winners": 2, "long": 58, "games": 17}})
	for i in 25:
		c.kick_log.append({"kind": "fg", "stage": CareerData.STAGE_PRO, "made": 1, "yd": 52})
	# A 12-season legend's Glory Points: games, contracts, awards, milestones.
	Progression.add_glory(c, 3000.0, "Games")
	Progression.add_glory(c, 70.0 + 75.0 + 80.0 + 85.0, "Overall milestones")
	Progression.add_glory(c, 3000.0, "Seasons")  # high school and college (one total)
	c.season = 21
	return CareerManager.new(c, t)


func test_hall_of_fame_not_before_retirement() -> void:
	var m := _pro_legend()
	var hof := HallOfFame.evaluate(m.data, t)
	check(HallOfFame.earned(str(hof["tier"])), "the vote would elect him (%d)" % hof["score"])
	eq(Trophies.on_retire(m.data, hof).size(), 0, "still active: nothing")
	m.data.retirement = {"reason": "chose"}  # retirement data, but still on the field
	eq(Trophies.on_retire(m.data, hof).size(), 0, "not retired yet: nothing")
	m.data.retirement = {}
	check(not Trophies.unlocked(m.data, Trophies.HALL_OF_FAME), "locked while active")
	m.retire("chose")
	check(Trophies.unlocked(m.data, Trophies.HALL_OF_FAME), "Hall of Fame after retiring")
	check(Trophies.unlocked(m.data, "legacy_jersey_pro"), "jersey retired by the club")
	var r: Array = Trophies.records(m.data, "legacy_jersey_pro")
	if not r.is_empty():
		eq(str(r[0]["team_name"]), "Metro Monarchs", "the club of most seasons")
	check(Trophies.on_retire(m.data, m.data.retirement["hof"]).is_empty(), "judged once")


func test_suspensions_block_the_hall_of_fame() -> void:
	var m := _pro_legend()
	m.data.suspensions_total = Trophies.config().max_suspensions + 1
	m.data.glory_points += 400.0  # still elected by the vote
	m.retire("chose")
	check(HallOfFame.earned(str(m.data.retirement["hof"]["tier"])), "the vote elects him")
	check(not Trophies.unlocked(m.data, Trophies.HALL_OF_FAME), "but no Hall of Fame trophy")


# --- save / load --------------------------------------------------------------------------

func test_save_load_round_trip() -> void:
	var m := _manager(CareerData.STAGE_PRO)
	var c := m.data
	c.week = 4
	Trophies.check_game(c, [_late_kick(3, 3)], "W", "Them")
	c.week = 6
	Trophies.check_game(c, [_late_kick(3, 3)], "W", "Them")
	Trophies.award(c, "pro_league_champs", {"label": "Gridiron Championship", "stats": "13-4"})
	Trophies.award(c, "legacy_jersey_hs", {"season": 4, "stage": CareerData.STAGE_HIGH_SCHOOL})
	c.trophy_checks.append("exit:high_school")
	# Through JSON, as the save file stores it (numbers come back as floats).
	var raw: Variant = JSON.parse_string(JSON.stringify(c.to_dict()))
	var back := CareerData.from_dict(CareerSave._migrate(raw))
	eq(JSON.stringify(back.trophies), JSON.stringify(c.trophies), "trophies unchanged")
	eq(Trophies.count(back, Trophies.GAME_BALL), 2, "Game Ball x2")
	eq(Trophies.unique_count(back), 3, "3 unique")
	eq(back.trophy_checks, ["exit:high_school"], "checks kept")
	# Loaded records still dedupe (season numbers read back from floats).
	back.week = 6
	eq(Trophies.check_game(back, [_late_kick(3, 3)], "W", "Them").size(), 0, "same game after a reload: once")
	check(Trophies.award(back, "pro_league_champs", {}).is_empty(), "same season after a reload: once")


func test_save_file_round_trip() -> void:
	var slot := 3
	var keep := CareerSave.summary(slot)
	if not keep.get("empty", true):
		return  # never touch a real career in slot 3
	var keep_last := int(GameState.career_data.get("last_slot", 0))
	var m := _manager()
	m.data.slot = slot
	Trophies.award(m.data, "hs_region_champs", {"stats": "9-1"})
	check(CareerSave.save(m.data), "saved")
	var back := CareerSave.load_slot(slot)
	eq(Trophies.count(back, "hs_region_champs"), 1, "Region Champions in the file")
	CareerSave.delete_slot(slot)
	GameState.career_data["last_slot"] = keep_last


func test_older_save_without_trophy_data_loads_empty() -> void:
	for name in ["career_v0_minimal.json", "career_v5_benched.json", "career_v8_midseason.json"]:
		var d := CareerSave._migrate(fixture(name))
		check(not d.has("trophies"), "%s has no trophy data" % name)
		var c := CareerData.from_dict(d)
		eq(c.trophies, {}, "%s: an empty room" % name)
		eq(c.trophy_checks, [], "%s: nothing judged yet" % name)
		eq(Trophies.unique_count(c), 0, "%s: 0 / %d" % [name, Trophies.total()])
		Trophies.check_season(c, true)  # must not crash
		Trophies.on_stage_exit(c, c.stage)
	# Garbage in the trophy fields falls back to empty.
	var d2 := CareerSave._migrate(fixture("career_v8_midseason.json"))
	d2["trophies"] = {"no_such_trophy": [{"season": 1}], "hs_state_champs": "x3", "pro_all_star": [5, "a"]}
	d2["trophy_checks"] = "nope"
	var c2 := CareerData.from_dict(d2)
	eq(c2.trophies, {}, "unknown ids and bad records dropped")
	eq(c2.trophy_checks, [], "bad checks dropped")


# --- images ----------------------------------------------------------------------------

func test_placeholder_for_missing_images() -> void:
	TrophyArt.clear_cache()
	eq(TrophyArt.path("hs_state_champs"), "res://assets/trophies/hs_state_champs.png", "the expected path")
	eq(TrophyArt.path(Trophies.RING_ID), "res://assets/trophies/pro_league_ring.png", "the ring's path")
	check(not TrophyArt.has_art("no_such_trophy"), "no art for an unknown id")
	var tex := TrophyArt.texture("no_such_trophy")
	check(tex != null, "a missing PNG still gives a texture")
	check(TrophyArt.is_placeholder(tex), "the placeholder")
	check(TrophyArt.texture(Trophies.RING_ID) != null, "the ring always has an image")
	for id in Trophies.ids():
		var tx := TrophyArt.texture(id)
		check(tx != null, "%s has an image" % id)
		check(TrophyArt.has_art(id) != TrophyArt.is_placeholder(tx), "%s: real art or the placeholder" % id)
	var locked := TrophyArt.rect("hs_state_champs", 64.0, true)
	check(locked.material != null or locked.modulate.v < 0.5, "locked: silhouette")
	var open := TrophyArt.rect("hs_state_champs", 64.0, false)
	check(open.material == null and open.modulate == Color.WHITE, "unlocked: full color")
	locked.free()
	open.free()


# --- the screen -------------------------------------------------------------------------

func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_trophy_room_screen() -> void:
	begin()
	var m := _manager()
	for season in [1, 2, 3]:
		Trophies.award(m.data, "hs_state_champs", {"season": season})
	Trophies.award(m.data, "hs_hall_of_honor", {"season": 4})
	Trophies.award(m.data, "pro_league_champs", {"season": 9})
	Trophies.award(m.data, "pro_league_champs", {"season": 10})
	# The x2 / x3 counts show in a Mansion's full trophy room (Lifestyle.trophy_room).
	Lifestyle.grant(m.data, "mansion")
	_keep_career = GameState.career
	GameState.career = m
	var scr: Control = load(SCENE).instantiate()
	tree().root.add_child.call_deferred(scr)
	for i in 6:
		await tree().process_frame
	var texts := _labels(scr)
	check("Trophies Earned: 3 / %d" % Trophies.total() in texts, "the header count")
	for sh in Trophies.SHELVES:
		check("%s Shelf" % sh[1] in texts, "%s shelf" % sh[1])
	var state := scr.find_child("Slot_hs_state_champs", true, false)
	check(state != null, "a slot per trophy")
	if state != null:
		var badge := state.get_node_or_null("Badge")
		check(badge != null and str(badge.get("text")) == "x3", "x3 badge on State Champions")
	var hoh := scr.find_child("Slot_hs_hall_of_honor", true, false)
	check(hoh != null and hoh.get_node_or_null("Badge") == null, "one-time: no badge")
	var champs := scr.find_child("Slot_pro_league_champs", true, false)
	check(champs != null and str(champs.get_node("Badge").get("text")) == "x2", "League Champions x2")
	if champs != null:
		check("x2" in _labels(champs), "the ring shows the same count")
	var golden := scr.find_child("Slot_col_golden_boot", true, false)
	check(golden != null and golden.get_node_or_null("Badge") == null, "locked: no badge")
	if golden != null:
		check(Trophies.short_hint("col_golden_boot") in _labels(golden), "locked: a short hint")
	# Tap: the detail panel lists every season.
	(state as Button).pressed.emit()
	await tree().process_frame
	var modal := scr.get_node_or_null("Modal")
	check(modal != null, "detail panel open")
	if modal != null:
		var mt := _labels(modal)
		check("Total times won: 3" in mt, "times won")
		var years := 0
		for s in [1, 2, 3]:
			if mt.any(func(x: String) -> bool: return x.begins_with("%d  ·" % RecordBook.year_of(m.data, s))):
				years += 1
		eq(years, 3, "one row per season won")
		modal.queue_free()
	(golden as Button).pressed.emit()
	await tree().process_frame
	modal = scr.get_node_or_null("Modal")
	if modal != null:
		check(Trophies.hint("col_golden_boot") in _labels(modal), "locked: how to earn")
	scr.queue_free()
	await tree().process_frame
	# Without a Mansion: no counts, and past the small shelf's space the rest
	# wait in storage.
	Lifestyle.sell(m.data, "mansion", CareerTuning.get_default())
	for id in ["hs_region_champs", "hs_all_region", "hs_all_state", "col_conf_champs", "col_bowl_champs"]:
		Trophies.award(m.data, id, {"season": 2})
	scr = load(SCENE).instantiate()
	tree().root.add_child.call_deferred(scr)
	for i in 6:
		await tree().process_frame
	state = scr.find_child("Slot_hs_state_champs", true, false)
	check(state != null and state.get_node_or_null("Badge") == null, "no Mansion: no count badge")
	var stored := 0
	for id in Trophies.ids():
		var slot := scr.find_child("Slot_" + id, true, false)
		if slot != null and "In storage" in _labels(slot):
			stored += 1
	eq(stored, Trophies.unique_count(m.data) - CareerTuning.get_default().ls_trophy_shelf_small, "the rest in storage")
	scr.queue_free()
	await tree().process_frame
	GameState.career = _keep_career
	end()


static func _labels(n: Node) -> Array:
	var out: Array = []
	if n is Label:
		out.append((n as Label).text)
	for ch in n.get_children():
		out.append_array(_labels(ch))
	return out
