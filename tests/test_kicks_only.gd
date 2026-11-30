extends "res://tests/test_case.gd"
## Kicks Only, chosen game by game (CareerData.kicks_only_week): Hub "Kicks
## Only" skips that week's scenarios and the Game Day Outlook; the Outlook's
## "Kicks Only" goes into the game the same way. Cleared at the end of the week.

var t := CareerTuning.get_default()


func _career() -> CareerManager:
	var c := CareerData.create("Kicks Only Test", t)
	c.slot = 0
	c.team = Progression.team_from(TeamDatabase.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	var m := CareerManager.new(c, t)
	m.rng.seed = 5
	m._start_season(false)
	return m


func _game_week(m: CareerManager) -> void:
	while m.is_bye():
		m.data.week += 1
	m.data.phase = CareerManager.PHASE_WEEK_START


func test_hub_kicks_only_goes_straight_to_the_game() -> void:
	var m := _career()
	_game_week(m)
	m.begin_week(true)
	check(m.data.kicks_only_week, "this week is Kicks Only")
	check(m.data.pending_scenarios.is_empty(), "no scenarios")
	eq(m.data.phase, CareerManager.PHASE_GAME, "no outlook: straight to the game")
	check(m.data.game_checkpoint.has("seed"), "the game is checkpointed")


func test_only_that_week() -> void:
	var m := _career()
	_game_week(m)
	m.begin_week(true)
	m.finish_game({"outcome": "W", "us": 3, "them": 0, "kicks": [{"kind": "fg", "made": true, "yards": 30}]})
	m.end_week()
	check(not m.data.kicks_only_week, "cleared at the end of the week")
	_game_week(m)
	m.begin_week()
	check(m.data.phase in [CareerManager.PHASE_SCENARIO, CareerManager.PHASE_OUTLOOK],
		"the next week is a full week again")


func test_outlook_kicks_only() -> void:
	var m := _career()
	_game_week(m)
	m.begin_week()
	m.data.pending_scenarios.clear()
	m.data.phase = CareerManager.PHASE_OUTLOOK
	m.start_game(true)
	eq(m.data.phase, CareerManager.PHASE_GAME, "into the game")
	check(m.data.kicks_only_week, "the game skips to your kicks")


func test_bye_week_is_never_kicks_only() -> void:
	var m := _career()
	for i in m.data.schedule.size():
		if str(m.data.schedule[i].get("type", "")) == "bye":
			m.data.week = i + 1
			break
	check(m.is_bye(), "the season has a bye")
	m.data.phase = CareerManager.PHASE_WEEK_START
	m.begin_week(true)
	check(not m.data.kicks_only_week, "a bye has no kicks")


func test_saved_with_the_week() -> void:
	var m := _career()
	m.data.kicks_only_week = true
	var back := CareerData.from_dict(JSON.parse_string(JSON.stringify(m.data.to_dict())))
	check(back.kicks_only_week, "survives a save (quit mid-game)")
	check(not CareerData.from_dict({}).kicks_only_week, "older saves: a full week")
