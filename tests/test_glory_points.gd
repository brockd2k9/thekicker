extends "res://tests/test_case.gd"
## One currency: recruiting points, Draft Points and Glory Points are one
## Glory Points total that carries over from high school to retirement, with
## its own bars for college offers, the draft and the Hall of Fame.

var t := CareerTuning.get_default()


func _hs() -> CareerManager:
	var c := CareerData.create("Glory Test", t)
	c.team = Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	var m := CareerManager.new(c)
	m.rng.seed = 5
	m._start_season(false)
	return m


func test_old_names_are_the_same_total() -> void:
	var c := CareerData.create("Alias", t)
	c.glory_points = 120.0
	eq(c.recruiting_score, 120.0, "recruiting points read the total")
	eq(c.draft_score, 120.0, "Draft Points read the total")
	c.draft_score = 300.0
	eq(c.glory_points, 300.0, "and write it")


func test_add_glory_tracks_sources_and_never_goes_below_zero() -> void:
	var c := CareerData.create("Sources", t)
	eq(Progression.add_glory(c, 50.0, "Games"), 50.0, "+50")
	eq(Progression.add_glory(c, -80.0, "Benched"), -50.0, "only what there was")
	eq(c.glory_points, 0.0, "never below 0")
	var src: Dictionary = c.flags["glory_sources"]
	eq(float(src["Games"]), 50.0, "games")
	eq(float(src["Benched"]), -50.0, "benched: the change made")


func test_high_school_points_carry_into_college() -> void:
	var m := _hs()
	var c := m.data
	c.glory_points = 640.0
	var offer := {"school": str(TeamDatabase.colleges()[0]["id"]), "tier": "mid", "type": Progression.OFFER_FULL,
		"name": "Test U"}
	c.offers = [offer]
	c.phase = CareerManager.PHASE_COLLEGE_CHOICE
	m.choose_college({"kind": "offer", "offer": offer})
	eq(c.stage, CareerData.STAGE_COLLEGE, "signed")
	eq(c.glory_points, 640.0, "the total carries over (no reset, no head start)")
	eq(float(c.flags.get("gp_stage_start", -1.0)), 640.0, "college counts from here for the draft metric")
	eq(c.metric("draft"), 0.0, "scenario 'draft' metric: this stage's points")
	c.glory_points = 700.0
	eq(c.metric("draft"), 60.0, "60 earned in college")
	eq(c.metric("recruiting"), 700.0, "scenario 'recruiting' metric: the total")


func test_every_stage_pays_glory_points() -> void:
	for st in [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO, CareerData.STAGE_COLLEGE, CareerData.STAGE_PRO]:
		eq(Progression.game_currency(st), "glory", st)
	eq(Progression.game_currency(CareerData.STAGE_RETIRED), "", "retired: none")


func test_draft_uses_the_career_total() -> void:
	var c := CareerData.create("Draft", t)
	c.stage = CareerData.STAGE_COLLEGE
	var rounds: Array = Progression.rules()["draft"]["rounds"]
	var first := float(rounds[0]["min"])
	c.glory_points = first
	eq(int(Progression.draft(c, RandomNumberGenerator.new())["round"]), 1, "first-round bar on the total")
	c.glory_points = float(Progression.rules()["draft"]["udfa_min"]) - 1.0
	eq(str(Progression.draft(c, RandomNumberGenerator.new())["kind"]), "unwanted", "under the camp bar")


func test_hall_of_fame_counts_every_stage() -> void:
	var c := CareerData.create("Hall", t)
	Progression.add_glory(c, 400.0, "Seasons")  # high school / college seasons
	Progression.add_glory(c, 30.0, "Choices")
	Progression.add_glory(c, 200.0, "Games")
	c.history.append({"stage": CareerData.STAGE_PRO, "team": "Club", "stats": {"games": 17, "fg_made": 30,
		"fg_att": 35, "game_winners": 1, "long": 52}})
	var hof := HallOfFame.evaluate(c, t)
	var labels: Array = (hof["lines"] as Array).map(func(l: Dictionary) -> String: return str(l["label"]))
	for want in ["Seasons", "Choices", "Games"]:
		check(want in labels, "lists %s (%s)" % [want, labels])
	var gp := 0.0
	for l in hof["lines"]:
		if str(l["label"]) in ["Seasons", "Choices", "Games"]:
			gp += float(l["points"])
	eq(gp, 630.0, "every Glory Point counts")
	check(t.hof_ring_of_honor < t.hof_finalist and t.hof_finalist < t.hof_inducted
		and t.hof_inducted < t.hof_first_ballot, "tiers in order")
	check(HallOfFame.pace_text(c, t) != "", "Hub pace text")


func test_pro_bars_are_above_every_college_bar() -> void:
	# Glory Points only add up: a pro bar at or below a draft bar would be
	# cleared on draft day.
	var d: Dictionary = Progression.rules()["draft"]
	var top := float(d["udfa_min"])
	for r in d["rounds"]:
		top = maxf(top, float(r["min"]))
	for pair in [["Ring of Honor", t.hof_ring_of_honor], ["Finalist", t.hof_finalist],
			["Hall of Fame", t.hof_inducted], ["First ballot", t.hof_first_ballot],
			["Retired pro jersey", Trophies.config().pro_jersey_glory]]:
		check(float(pair[1]) > top, "%s (%d) above the 1st-round bar (%d)" % [pair[0], int(pair[1]), int(top)])


func test_pro_bars_take_fifteen_seasons() -> void:
	# The balance simulator's best career under 15 pro seasons scored 4,970.
	for pair in [["Ring of Honor", t.hof_ring_of_honor], ["Retired pro jersey", Trophies.config().pro_jersey_glory]]:
		check(int(pair[1]) > 4970, "%s (%d) out of reach before 15 seasons" % [pair[0], int(pair[1])])


func test_save_migration_adds_the_three_together() -> void:
	var d := {"career_version": 16, "stage": CareerData.STAGE_COLLEGE, "recruiting_score": 500.0,
		"draft_score": 300.0, "glory_points": 0.0, "flags": {},
		"last_week": {"draft": 12.0, "draft_parts": [["Win", 2.0]]}}
	CareerSave._migrate_glory_points(d)
	eq(float(d["glory_points"]), 800.0, "recruiting + draft + glory")
	check(not d.has("recruiting_score") and not d.has("draft_score"), "old keys gone")
	eq(float(d["flags"]["gp_stage_start"]), 500.0, "college counts from the recruiting total")
	eq(float(d["last_week"]["glory"]), 12.0, "the last week's points move to glory")
	eq((d["last_week"]["glory_parts"] as Array).size(), 1, "with their breakdown")


func test_every_screen_adds_up_through_real_seasons() -> void:
	# Two high school seasons through the real loop: at each Results screen the
	# last total shown plus every line on it (earlier this week + this game)
	# is the new total; the Recruiting Update the same; all whole points.
	# The kicks aren't the same every run, so some runs have a bad first game
	# at 0 points, or a benching and its audition: both are played through.
	var sim = preload("res://tools/career_sim.gd").new()
	sim._kt = load("res://tuning/kick_tuning.tres")
	sim._rng.seed = 3
	var c := CareerData.create("Adds Up", t)
	c.created = 1700000000
	c.team = Progression.team_from(TeamDatabase.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	var m := CareerManager.new(c)
	m.rng.seed = 9
	m._start_season(false)
	var shown := 0.0
	var screens := 0
	var guard := 0
	while c.history.size() < 2 and guard < 3000:
		guard += 1
		var ph := c.phase
		match ph:
			"week_start": m.begin_week()
			"scenario", "offseason": m.choose(sim._choose(c, m.current_scenario(), "mixed", m.tuning))
			"outlook": m.start_game()
			"game": m.finish_game(sim._play_game(m))
			"results": m.end_week()
			"season_end": m.end_season()
			"recruiting": m.continue_recruiting()
			# Benched long enough: the audition to win the job back.
			"tryout": m.finish_tryout(sim._tryout(c))
			_: break
		eq(c.glory_points, roundf(c.glory_points), "whole points (%s)" % ph)
		# Every Results screen that shows Glory Points: a game you kicked in, or
		# a week on the bench. (A bye week's shows none: points earned then are
		# on the next screen that does.)
		if ph != "results" and c.phase == "results" and c.last_week.has("glory"):
			screens += 1
			var lw := c.last_week
			var lines := 0.0
			for key in ["glory_week_parts", "glory_parts"]:
				for p in lw.get(key, []):
					lines += float(p[1])
			eq(float(lw.get("glory", 0.0)), lines, "week %d: lines add up to the change" % c.week)
			eq(shown + float(lw.get("glory", 0.0)), c.glory_points, "week %d: last total + change = total" % c.week)
			shown = c.glory_points
		elif ph == "season_end" and c.phase == "recruiting":
			screens += 1
			var u: Dictionary = c.flags["recruiting_update"]
			eq(shown + float(u.get("gp_total", 0.0)), c.glory_points, "recruiting update: last total + this update")
			shown = c.glory_points
	check(screens >= 20, "%d screens checked" % screens)


## A bad game at 0 Glory Points: the total stays at 0, and the Results lines
## still add up to the change shown (the part that couldn't be taken is its
## own line). The real-seasons test above only met this when the first game
## went badly, which made it fail now and then.
func test_a_bad_game_at_zero_still_adds_up() -> void:
	var m := _hs()
	var c := m.data
	eq(c.glory_points, 0.0, "a new career starts at 0")
	c.last_week = {}
	var d := Progression.add_glory(c, -6.0, "Games")
	eq(d, 0.0, "nothing to take at 0")
	m._add_week_points(d, [["Field goals (1)", 3.0], ["Misses (2)", -8.0], ["Warmups (1)", -1.0]])
	var lines := 0.0
	var parts: Array = c.last_week["glory_parts"]
	for p in parts:
		lines += float(p[1])
	eq(float(c.last_week["glory"]), 0.0, "the change shown is 0")
	eq(lines, 0.0, "and the lines add up to it")
	eq(str(parts[parts.size() - 1][0]), CareerManager.FLOOR_LINE, "with a line for the floor")
	eq(float(parts[parts.size() - 1][1]), 6.0, "worth what couldn't be taken")
	# Part of a bad game taken: 4 points held, 6 lost.
	c.glory_points = 4.0
	c.last_week = {}
	d = Progression.add_glory(c, -6.0, "Games")
	eq(d, -4.0, "down to 0")
	m._add_week_points(d, [["Misses (2)", -6.0]])
	parts = c.last_week["glory_parts"]
	eq(float(c.last_week["glory"]), -4.0, "the change shown")
	eq(float(parts[parts.size() - 1][1]), 2.0, "the floor line makes up the rest")
	# Away from 0 nothing is added.
	c.glory_points = 50.0
	c.last_week = {}
	d = Progression.add_glory(c, -6.0, "Games")
	m._add_week_points(d, [["Misses (2)", -6.0]])
	eq((c.last_week["glory_parts"] as Array).size(), 1, "no floor line when the points were there to take")
