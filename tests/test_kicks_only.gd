extends "res://tests/test_case.gd"
## Kicks Only careers (CareerData.kicks_only): no scenarios (weekly, bye,
## offseason, closing scenes), no Game Day Outlook, saved with the career.

var t := CareerTuning.get_default()


func _career(kicks_only: bool) -> CareerManager:
	var c := CareerData.create("Kicks Only Test", t)
	c.slot = 0
	c.kicks_only = kicks_only
	c.team = Progression.team_from(TeamDatabase.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	var m := CareerManager.new(c, t)
	m.rng.seed = 5
	m._start_season(false)
	return m


func test_week_goes_straight_to_the_game() -> void:
	var m := _career(true)
	# Week 1 is a game unless the schedule says bye: find the first game week.
	while m.is_bye():
		m.data.week += 1
	m.data.phase = CareerManager.PHASE_WEEK_START
	m.begin_week()
	check(m.data.pending_scenarios.is_empty(), "no scenarios")
	eq(m.data.phase, CareerManager.PHASE_GAME, "no outlook: straight to the game")
	check(m.data.game_checkpoint.has("seed"), "the game is checkpointed")


func test_bye_week_has_no_scenarios() -> void:
	var m := _career(true)
	var bye := -1
	for i in m.data.schedule.size():
		if str(m.data.schedule[i].get("type", "")) == "bye":
			bye = i + 1
			break
	check(bye > 0, "the season has a bye")
	m.data.week = bye
	m.data.phase = CareerManager.PHASE_WEEK_START
	m.begin_week()
	check(m.data.pending_scenarios.is_empty(), "no bye scenarios")
	eq(m.data.phase, CareerManager.PHASE_RESULTS, "bye: on to the results")


func test_offseason_and_epilogue_have_no_scenarios() -> void:
	var m := _career(true)
	m._begin_offseason()
	check(m.data.pending_scenarios.is_empty(), "no offseason scenarios")
	eq(m.data.phase, CareerManager.PHASE_WEEK_START, "straight into next season")
	m.retire("chose")
	check(m.data.pending_scenarios.is_empty(), "no closing scenes")
	check(m.data.phase in [CareerManager.PHASE_HALL, CareerManager.PHASE_RETIRED], "on to the summary")


func test_full_career_still_has_the_outlook() -> void:
	var m := _career(false)
	while m.is_bye():
		m.data.week += 1
	m.data.phase = CareerManager.PHASE_WEEK_START
	m.begin_week()
	check(m.data.phase in [CareerManager.PHASE_SCENARIO, CareerManager.PHASE_OUTLOOK],
		"a normal career keeps scenarios / the outlook")


func test_saved_with_the_career() -> void:
	var m := _career(true)
	var back := CareerData.from_dict(JSON.parse_string(JSON.stringify(m.data.to_dict())))
	check(back.kicks_only, "kicks_only survives a save")
	check(not CareerData.from_dict({}).kicks_only, "older saves: a full career")
