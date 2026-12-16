extends Node
## UI check (dev tool, not part of the game): opens every screen in a real
## state, saves a screenshot of each, and checks the layout:
##   * tap targets (buttons, cards, sliders, toggles, text fields) >= 88 px
##     in the 720-wide base viewport, both ways
##   * no cut-off text: one-line labels and button text that don't fit
##     (including "..." truncation), and text pushed outside the screen
##   * nothing outside the visible screen unless it's inside a scroll list
##   * Career Hub shots (hub*): the player card holds the Glory Points / GPA /
##     Followers chips, This Week holds only the game, and there's no Daily
##     Challenge anywhere in a career (it lives on the main menu only)
##
## Run once per window shape (the base viewport is 720x1280; other shapes
## get extra room, see project stretch settings):
##   godot --path . --resolution 720x1280  res://tools/ui_check.tscn -- out=/tmp/shots tag=phone
##   godot --path . --resolution 1080x2400 res://tools/ui_check.tscn -- tag=tall
##   godot --path . --resolution 1536x2048 res://tools/ui_check.tscn -- tag=tablet
##   godot --path . --resolution 1920x1080 res://tools/ui_check.tscn -- tag=desktop
## Options: out=<dir> (screenshots; none = no screenshots), only=hub,results
## Needs a window (not --headless): screens are rendered.
## Prints one line per problem and "UI CHECK <tag>: N problem(s)". Exit code = problems.
##
## Your own saves are backed up first and restored at the end: the career is
## driven with the real CareerManager loop (the balance simulator's choice
## and kick stand-ins) into slot 3 of a scratch save.

const SIM := preload("res://tools/career_sim.gd")
const SKILLS := preload("res://scripts/ui/screens/career_skills.gd")
const MIN_TAP := UiTokens.TAP_MIN
## Every screen this tool knows, in the order it captures them.
const ALL := ["main", "career_menu", "tutorial", "new", "new_web", "name_chooser", "avatar_new", "avatar_career", "hub", "hub_long", "hub_no_popup",
	"scenario_beats", "scenario",
	"scenario_result", "scenario_major", "scenario_toast", "hub_choices", "outlook", "game", "coach_ask", "warmup", "warmup_result", "kickoff", "kickoff_result", "onside",
	"kick_fg", "kick_fg_result", "game_field", "game_field_kick",
	"hud", "hud_result", "results", "stats", "achievements", "settings", "career_stats", "people", "debug",
	"challenge", "season", "recruiting", "recruiting_board", "recruiting_board_senior", "college_choice", "hub_college", "draft", "draft_unwanted",
	"hub_pro", "shop", "shop_homes", "shop_addons", "shop_investments", "shop_staff", "shop_mine", "shop_confirm",
	"records", "records_league_career", "records_college", "records_hs", "records_scope_picker",
	"records_scope_league", "records_scope_conference", "records_scope_division", "records_scope_team",
	"records_scope_hs_team", "records_team_picker", "records_cat_picker", "results_records", "kicking_season", "kicking_hs", "kicking_total",
	"kicking_total_sections", "kicking_season_sections", "kicking_season_misc", "contract", "hall_of_fame", "retired", "trophies", "trophies_pro", "trophies_legacy", "trophy_detail", "trophy_locked",
	"trophy_toast", "pause", "toast", "gallery",
	"standings", "schedule", "schedule_other", "divisions", "pick_team", "standings_picture", "standings_final",
	"standings_bracket", "standings_pro", "schedule_pro", "divisions_pro", "standings_college",
	"daily", "daily_popup", "daily_intro", "daily_kick", "daily_result", "daily_done", "daily_miss", "daily_missed",
	"daily_miss_no_ad", "daily_failed", "daily_saver", "daily_locked", "daily_week", "daily_week_done"]

var _out := ""
var _tag := ""
var _only: Array = []
var _problems := PackedStringArray()
var _backup := {}
var _sim: Node
var _m: CareerManager


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().current_scene = null  # survive scene changes
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	_out = str(args.get("out", ""))
	_tag = str(args.get("tag", "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y]))
	_only = str(args.get("only", "")).split(",", false)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_backup_saves()
	Toast.visible = false  # only the "toast" shot shows toasts
	_sim = SIM.new()
	_sim._kt = load("res://tuning/kick_tuning.tres")
	_sim._rng.seed = 11
	await _capture_all()
	_restore_saves()
	for p in _problems:
		print(p)
	print("UI CHECK %s: %d problem(s)" % [_tag, _problems.size()])
	get_tree().quit(_problems.size())


func _want(id: String) -> bool:
	return _only.is_empty() or id in _only


# --- states ---------------------------------------------------------------------------

func _capture_all() -> void:
	GameState.settings.career_tutorial_seen = true
	GameState.stats.attempts = 162
	GameState.stats.makes = 128
	GameState.stats.challenge_best_makes = 14
	var ach := GameState.achievements
	for i in mini(4, AchievementDefs.ALL.size()):
		ach.unlocked[str(AchievementDefs.ALL[i]["id"])] = int(Time.get_unix_time_from_system()) - i * 86400
	_m = CareerManager.create(3, "Jordan Reyes", 7, {"skin": 2, "hair": 1})
	_m.rng.seed = 5
	GameState.career = _m
	var c := _m.data
	# The Daily Challenge popup only in its own shot ("daily_popup").
	GameState.daily.mark_popup()

	await _shot("main", Screens.MAIN_MENU)
	await _shot("career_menu", Screens.CAREER)
	await _shot("tutorial", Screens.CAREER_TUTORIAL)
	await _shot("new", Screens.CAREER_NEW)
	await _shot("avatar_new", Screens.CAREER_AVATAR, func() -> void:
		CareerAvatarScreen.for_new = true
		CareerAvatarScreen.start_look = AvatarData.new().to_dict())
	# The web/touch name chooser (forced on: this tool runs on desktop).
	if _want("new_web") or _want("name_chooser"):
		CareerNewScreen.force_name_chooser = true
		await _shot("new_web", Screens.CAREER_NEW)
		if _want("name_chooser"):
			var scr := get_tree().current_scene
			if scr != null and scr.has_method("_open_name_chooser"):
				scr._open_name_chooser()
				await _wait(0.6)
				await _capture("name_chooser")
		CareerNewScreen.force_name_chooser = false
	await _shot("achievements", Screens.ACHIEVEMENTS)
	await _shot("settings", Screens.SETTINGS)
	await _shot("stats", Screens.STATS)

	# A few weeks in, then the weekly screens in order.
	GameState.career = _m
	_advance(func() -> bool: return c.week >= 4 and c.phase == CareerManager.PHASE_WEEK_START)
	_m.begin_week()
	_force_locked_scenario("hs_teammate_conflict")
	await _shot("hub", Screens.CAREER_HUB, func() -> void: c.phase = CareerManager.PHASE_WEEK_START,
		func() -> void: c.phase = CareerManager.PHASE_SCENARIO)
	await _hub_card_shots()
	await _shot("avatar_career", Screens.CAREER_AVATAR, func() -> void: CareerAvatarScreen.for_new = false)
	# The setup's first beat (TAP TO CONTINUE), then tapped through to the choices.
	if _want("scenario_beats"):
		await _open(Screens.CAREER_SCENARIO, 2.5)
		await _capture("scenario_beats")
	if _want("scenario"):
		await _open(Screens.CAREER_SCENARIO, 0.3)
		await _read_through()
		await _capture("scenario")
	await _impact_shots()
	if _want("scenario_result"):
		await _open(Screens.CAREER_SCENARIO)
		var scr := get_tree().current_scene
		if scr != null and scr.has_method("_pick"):
			scr._pick(0)
			await _wait(0.7)
			await _capture("scenario_result")
	else:
		_m.choose(0)
	_advance(func() -> bool: return c.phase == CareerManager.PHASE_OUTLOOK)
	# Rested and healthy: the Outlook shows the game-day range lines.
	var life := {"energy": c.stat("energy"), "health": c.stat("health")}
	c.set_stat("energy", 88.0)
	c.set_stat("health", 92.0)
	await _shot("outlook", Screens.CAREER_OUTLOOK)
	await _shot("outlook_snow", Screens.CAREER_OUTLOOK, func() -> void:
		_m.entry()["weather"] = {"wind": 6.0, "gusty": false, "temp": "snow", "chill": 3},
		func() -> void: _m.entry()["weather"] = {"wind": 6.0, "gusty": false})
	await _shot("outlook_doubt", Screens.CAREER_OUTLOOK, func() -> void:
		c.coach_doubt = {"weeks_left": 2, "reason": "3 of your last 5 field goals missed"},
		func() -> void: c.coach_doubt = {})
	for k in life:
		c.set_stat(k, life[k])
	_m.start_game()
	await _shot("game", Screens.CAREER_GAME, Callable(), Callable(), 2.6)
	await _trust_feed_shot()
	await _warmup_shots()
	await _kickoff_shots()
	await _coach_ask_shot()
	await _fg_kick_shots()
	await _field_shots()
	await _hud_shots()
	_m.finish_game(_sim._play_game(_m))
	await _shot("results", Screens.CAREER_RESULTS)
	await _league_shots()
	await _shot("career_stats", Screens.CAREER_STATS)
	await _shot("skills", Screens.CAREER_SKILLS, func() -> void: c.glory_cash = maxi(c.glory_cash, 14))
	# Perks tab: a few attributes high enough that some perks are available.
	var saved := {"power": c.stat("power"), "accuracy": c.stat("accuracy"), "toughness": c.stat("toughness"),
		"resilience": c.stat("resilience"), "gc": c.glory_cash, "age": c.age, "perks": c.perks.duplicate()}
	await _shot("skills_perks", Screens.CAREER_SKILLS, func() -> void:
		c.set_stat("power", 72.0)
		c.set_stat("accuracy", 66.0)
		c.set_stat("resilience", 55.0)
		c.glory_cash = 40
		c.perks = ["short_memory"]
		SKILLS.tab = "perks")
	# Maintenance: the same career at 31.
	await _shot("skills_maint", Screens.CAREER_SKILLS, func() -> void:
		c.age = 31
		SKILLS.tab = "attributes")
	c.set_stat("power", saved["power"])
	c.set_stat("accuracy", saved["accuracy"])
	c.set_stat("resilience", saved["resilience"])
	c.glory_cash = saved["gc"]
	c.age = saved["age"]
	c.perks = saved["perks"]
	await _shot("people", Screens.CAREER_PEOPLE, func() -> void:
		Relationships.apply(c, {"coach": 18, "holder": -12, "rival": -20, "love_interest": 6, "best_friend": 4})
		c.former_people.append({"id": "coach", "name": "Coach Castellano", "value": 72.0,
			"stage": "high_school", "role": "Head Coach"}))
	await _bench_shots()
	await _followers_shots()
	await _challenge_shots()
	await _reputation_shots()
	await _overtime_shots()
	await _fatigue_shots()
	await _stadium_shots()
	await _money_shots()
	await _drill_shots()
	await _gallery_shots()
	await _daily_shots()
	await _shot("debug", Screens.CAREER_DEBUG)
	await _shot("challenge", Screens.CHALLENGE, Callable(), Callable(), 2.0)
	if _want("pause"):
		await _open(Screens.PRACTICE, 2.0)
		var ov := _find(get_tree().current_scene, "PlayOverlay")
		if ov != null:
			ov.pause()
			await _wait(0.6)
			await _capture("pause")
	if _want("toast"):
		await _open(Screens.CAREER_HUB)
		Toast.visible = true
		Toast.show_message("ACHIEVEMENT UNLOCKED", "Ice in Your Veins", "achievements")
		await _wait(0.9)
		await _capture("toast")
		Toast.visible = false

	_advance(func() -> bool: return c.phase == CareerManager.PHASE_WEEK_START and c.week >= 8)
	await _shot("standings_picture", Screens.CAREER_STANDINGS)
	_advance(func() -> bool: return c.phase == CareerManager.PHASE_SEASON_END)
	await _shot("standings_final", Screens.CAREER_STANDINGS)
	if _want("standings_bracket"):
		await _open(Screens.CAREER_STANDINGS)
		await _scroll_down(6000)
		await _capture("standings_bracket")
	await _shot("season", Screens.CAREER_SEASON)
	_advance(func() -> bool: return c.phase == CareerManager.PHASE_RECRUITING)
	await _shot("recruiting", Screens.CAREER_RECRUITING)
	await _shot("recruiting_board", Screens.CAREER_RECRUITING_BOARD)
	_advance(func() -> bool: return c.phase == CareerManager.PHASE_COLLEGE_CHOICE)
	await _shot("recruiting_board_senior", Screens.CAREER_RECRUITING_BOARD)
	await _shot("college_choice", Screens.CAREER_RECRUITING)
	_advance(func() -> bool: return c.stage == CareerData.STAGE_COLLEGE and c.week >= 3 \
		and c.phase == CareerManager.PHASE_WEEK_START)
	await _shot("hub_college", Screens.CAREER_HUB)
	await _shot("standings_college", Screens.CAREER_STANDINGS)
	_advance(func() -> bool: return c.phase == CareerManager.PHASE_DRAFT)
	await _shot("draft", Screens.CAREER_DRAFT)
	if _want("draft_unwanted"):
		# The same draft day as Unwanted (career ends), then back to the real result.
		var real: Dictionary = c.draft_result.duplicate(true)
		c.draft_result = {"kind": "unwanted", "round": 0, "team": real.get("team", ""),
			"team_name": real.get("team_name", "")}
		await _shot("draft_unwanted", Screens.CAREER_DRAFT)
		c.draft_result = real
	_advance(func() -> bool: return c.stage == CareerData.STAGE_PRO and c.week >= 3 \
		and c.phase == CareerManager.PHASE_WEEK_START)
	await _shot("hub_pro", Screens.CAREER_HUB)
	await _shop_shots()
	await _shot("standings_pro", Screens.CAREER_STANDINGS)
	await _shot("schedule_pro", Screens.CAREER_SCHEDULE)
	await _shot("divisions_pro", Screens.CAREER_DIVISIONS)
	await _records_shots()
	# Stats: Season view, then Career with the HS and Total tabs.
	var kicking: GDScript = load("res://scripts/ui/screens/career_kicking.gd")
	await _shot("kicking_season", Screens.CAREER_KICKING, func() -> void: kicking.view = "season")
	await _shot("kicking_hs", Screens.CAREER_KICKING, func() -> void:
		kicking.view = "career"
		kicking.level = CareerRecords.LEVEL_HS)
	await _shot("kicking_total", Screens.CAREER_KICKING, func() -> void: kicking.level = "total")
	# Scrolled down to the sections (distance, extra points, streaks, misc).
	if _want("kicking_total_sections"):
		kicking.open_sections["Misc"] = true
		await _open(Screens.CAREER_KICKING)
		await _scroll_down(560)
		await _capture("kicking_total_sections")
	if _want("kicking_season_sections"):
		kicking.view = "season"
		await _open(Screens.CAREER_KICKING)
		await _scroll_down(380)
		await _capture("kicking_season_sections")
	if _want("kicking_season_misc"):
		await _open(Screens.CAREER_KICKING)
		await _scroll_down(1500)
		await _capture("kicking_season_misc")
	kicking.open_sections["Misc"] = false
	kicking.view = "season"
	kicking.level = ""
	_advance(func() -> bool: return c.phase == CareerManager.PHASE_CONTRACT)
	await _shot("contract", Screens.CAREER_CONTRACT)
	if c.phase == CareerManager.PHASE_CONTRACT:
		_m.retire("chose")
	# The closing scenes (if any are written yet), then the Hall of Fame vote.
	while c.phase == CareerManager.PHASE_EPILOGUE:
		_m.choose(_sim._choose(c, _m.current_scenario(), "always-train", _m.tuning))
	await _shot("hall_of_fame", Screens.CAREER_HALL)
	if c.phase == CareerManager.PHASE_HALL:
		_m.finish_hall_of_fame()
	await _shot("retired", Screens.CAREER_RETIRED)
	await _trophy_shots()


## Shop (a pro with some things owned): every tab, My Stuff with last
## season's Income & Expenses, and the buy confirmation.
func _shop_shots() -> void:
	var c := _m.data
	var keep := c.glory_cash
	c.glory_cash = 700
	for id in ["used_car", "upper_class_home", "home_gym", "car_wash", "kicking_coach"]:
		Lifestyle.grant(c, id)
	Lifestyle.state(c)["report"] = {"season": c.season, "lines": [
		{"text": "Pro salary (minimum deal)", "gc": 45, "kind": "income"},
		{"text": "Car Wash", "gc": 45, "kind": "income"},
		{"text": "Upper Class Home (upkeep)", "gc": -25, "kind": "upkeep"},
		{"text": "Kicking Coach (staff, next season)", "gc": -15, "kind": "staff"},
		{"text": "Lifestyle: +4,500 followers", "gc": 0, "kind": "note"}]}
	var shop := preload("res://scripts/ui/screens/career_shop.gd")
	for tb in [["shop", Lifestyle.VEHICLES], ["shop_homes", Lifestyle.HOMES], ["shop_addons", Lifestyle.ADDONS],
			["shop_investments", Lifestyle.INVESTMENTS], ["shop_staff", Lifestyle.STAFF], ["shop_mine", shop.MY_STUFF]]:
		shop.tab = str(tb[1])
		await _shot(str(tb[0]), Screens.CAREER_SHOP)
	if _want("shop_confirm"):
		shop.tab = Lifestyle.VEHICLES
		await _open(Screens.CAREER_SHOP)
		get_tree().current_scene._ask_buy("sports_car")
		await _wait(0.6)
		await _capture("shop_confirm")
	shop.tab = Lifestyle.VEHICLES
	for id in ["used_car", "upper_class_home", "home_gym", "car_wash", "kicking_coach"]:
		Lifestyle._remove(c, id)
	Lifestyle.state(c)["report"] = {}
	c.glory_cash = keep


## Trophy Room (after retirement, so every shelf can hold something): a few
## trophies (debug grants: repeats for the badges), the shelves scrolled to
## the pros, a won trophy's detail panel, a locked one's, and the unlock banner.
func _trophy_shots() -> void:
	var c := _m.data
	for id in ["hs_state_champs", "hs_state_champs", "hs_state_champs", "hs_all_region", "hs_hall_of_honor",
			"col_bowl_champs", "col_all_american", "pro_league_champs", "pro_league_champs", "pro_game_ball",
			"pro_game_ball", "legacy_jersey_hs", "legacy_jersey_col"]:
		Trophies.debug_grant(c, id)
	await _shot("trophies", Screens.CAREER_TROPHIES)
	if _want("trophies_pro"):
		await _open(Screens.CAREER_TROPHIES)
		await _scroll_down(1300)
		await _capture("trophies_pro")
	if _want("trophies_legacy"):
		await _open(Screens.CAREER_TROPHIES)
		await _scroll_down(99999)
		await _capture("trophies_legacy")
	if _want("trophy_detail"):
		await _open(Screens.CAREER_TROPHIES)
		get_tree().current_scene._open_detail("hs_state_champs")
		await _wait(0.6)
		await _capture("trophy_detail")
	if _want("trophy_locked"):
		await _open(Screens.CAREER_TROPHIES)
		get_tree().current_scene._open_detail("col_golden_boot")
		await _wait(0.6)
		await _capture("trophy_locked")
	if _want("trophy_toast"):
		await _open(Screens.CAREER_TROPHIES)
		var t := 0.0
		while Toast.pending() > 0 and t < 30.0:  # toasts already queued (achievements) go first
			await _wait(0.5)
			t += 0.5
		Toast.visible = true
		GameState.report_trophies([Trophies.debug_grant(c, "hs_state_champs")])
		await _wait(0.9)
		await _capture("trophy_toast")
		Toast.visible = false


## The Hub's player card with long values (a big follower count, a long
## recruiting line, a low GPA, offers) so the chips have to wrap; and the Hub
## and career menu with today's Daily Challenge popup due, which must not
## show inside a career. State restored after.
func _hub_card_shots() -> void:
	var c := _m.data
	if _want("hub_long"):
		var keep := {"phase": c.phase, "followers": c.followers, "recruiting_score": c.recruiting_score,
			"gpa": c.gpa, "offers": c.offers.duplicate(true)}
		c.phase = CareerManager.PHASE_WEEK_START
		c.followers = 1234567
		c.recruiting_score = 100.0
		c.gpa = 1.85
		if c.offers.is_empty():
			c.offers.append({"school": "ui_check", "name": "Ridgeline State", "tier": "small",
				"type": Progression.OFFER_WALK_ON, "season": c.season})
		await _shot("hub_long", Screens.CAREER_HUB)
		for k in keep:
			c.set(k, keep[k])
	if _want("hub_no_popup"):
		var d := GameState.daily
		var keep_phase := c.phase
		c.phase = CareerManager.PHASE_WEEK_START
		d.popup_day = DailyChallenge.NO_DAY
		var due := d.wants_popup()
		await _open(Screens.CAREER, 1.2)
		_check_no_daily("hub_no_popup", get_tree().current_scene)
		await _open(Screens.CAREER_HUB, 1.2)
		await _capture("hub_no_popup")
		if due and not d.wants_popup():
			_add("hub_no_popup", "the Daily Challenge popup fired inside a career")
		d.mark_popup()
		c.phase = keep_phase


## League screens a few weeks in: standings, your schedule and another team's,
## the divisions, the team picker.
func _league_shots() -> void:
	var league: GDScript = load("res://scripts/ui/screens/career_league.gd")
	league.conf_shown = -1
	league.team_shown = -1
	await _shot("standings", Screens.CAREER_STANDINGS)
	await _shot("schedule", Screens.CAREER_SCHEDULE)
	await _shot("schedule_other", Screens.CAREER_SCHEDULE, func() -> void: league.team_shown = 0,
		func() -> void: league.team_shown = -1)
	await _shot("divisions", Screens.CAREER_DIVISIONS)
	if _want("pick_team"):
		await _open(Screens.CAREER_SCHEDULE)
		var scr := get_tree().current_scene
		if scr != null and scr.has_method("_pick_team"):
			scr._pick_team()
			await _wait(0.6)
			await _capture("pick_team")
## Records Book: your pro team's list, the pro league's career top 50, your
## college team, the high school league, the scope / team / category pickers,
## and new records on the Results screen.
func _records_shots() -> void:
	var rec: GDScript = load("res://scripts/ui/screens/career_records.gd")
	rec.level = ""
	rec.scope = {}
	rec.span = RecordBook.SEASON
	rec.cat = "fg_made"
	await _shot("records", Screens.CAREER_RECORDS, Callable(), Callable(), 1.5)
	await _shot("records_league_career", Screens.CAREER_RECORDS, func() -> void:
		rec.scope[RecordBook.LEVEL_PRO] = "level"
		rec.span = RecordBook.CAREER, Callable(), 1.5)
	await _shot("records_college", Screens.CAREER_RECORDS, func() -> void:
		rec.level = RecordBook.LEVEL_COLLEGE
		rec.cat = "points", Callable(), 1.5)
	await _shot("records_hs", Screens.CAREER_RECORDS, func() -> void:
		rec.level = RecordBook.LEVEL_HS
		rec.scope[RecordBook.LEVEL_HS] = "level"
		rec.span = RecordBook.SEASON
		rec.cat = "long", Callable(), 1.5)
	rec.level = RecordBook.LEVEL_PRO
	rec.cat = "fg_made"
	if _want("records_scope_picker"):
		await _open(Screens.CAREER_RECORDS, 1.5)
		get_tree().current_scene._pick_scope()
		await _wait(0.6)
		await _capture("records_scope_picker")
	# The scope picker on each tab (pro: League / Conference / Division / Team;
	# high school: Team, "Your team" first).
	for k in ["level", "division", "conference", "team"]:
		var shot: String = "records_scope_" + {"level": "league", "division": "conference", "conference": "division",
			"team": "team"}[k]
		if _want(shot):
			await _open(Screens.CAREER_RECORDS, 1.5)
			await _scope_tab(RecordBook.KINDS[RecordBook.LEVEL_PRO].find(k))
			await _capture(shot)
	if _want("records_scope_hs_team"):
		rec.level = RecordBook.LEVEL_HS
		await _open(Screens.CAREER_RECORDS, 1.5)
		await _scope_tab(RecordBook.KINDS[RecordBook.LEVEL_HS].find("team"))
		await _capture("records_scope_hs_team")
		rec.level = RecordBook.LEVEL_PRO
	if _want("records_team_picker"):
		rec.level = RecordBook.LEVEL_COLLEGE
		rec.scope[RecordBook.LEVEL_COLLEGE] = "team:" + str(RecordBook.record_teams(RecordBook.LEVEL_COLLEGE)[0]["id"])
		await _open(Screens.CAREER_RECORDS, 1.5)
		get_tree().current_scene._pick_scope()
		await _wait(0.6)
		await _capture("records_team_picker")
		rec.level = RecordBook.LEVEL_PRO
	if _want("records_cat_picker"):
		await _open(Screens.CAREER_RECORDS, 1.5)
		get_tree().current_scene._pick_cat()
		await _wait(0.6)
		await _capture("records_cat_picker")
	rec.level = ""
	rec.scope = {}
	rec.span = RecordBook.SEASON
	rec.cat = "fg_made"
	if _want("results_records"):
		var c := _m.data
		var keep := {"phase": c.phase, "pending": c.records.get("pending", [])}
		var key := "team:" + str(c.team.get("id", ""))
		var ev := {"kind": "record", "headline": "NEW RECORD", "level": RecordBook.LEVEL_PRO, "scope": key,
			"scope_name": str(c.team.get("name", "")), "scope_kind": "team", "span": RecordBook.SEASON,
			"cat": "long", "value": 61.0, "value_text": "61 yd", "rank": 1}
		var ent := ev.duplicate()
		ent.merge({"kind": "entered", "headline": "Entered top 25", "cat": "fg_made", "value_text": "28",
			"rank": 7}, true)
		c.records["pending"] = [ev, ent]
		c.phase = CareerManager.PHASE_RESULTS
		await _shot("results_records", Screens.CAREER_RESULTS)
		c.phase = keep["phase"]
		c.records["pending"] = keep["pending"]


## Opens the Records Book's scope picker on kind tab `i` (as a tap does).
func _scope_tab(i: int) -> void:
	get_tree().current_scene._pick_scope()
	await _wait(0.3)
	var kinds := get_tree().current_scene.find_child("Kinds", true, false) as BrandSegmented
	if kinds == null:
		_problems.append("records: no scope kind tabs")
		return
	kinds.select(i, true)
	await _wait(0.4)


## Followers: the Hub chip and a viral notice, Results lines, the Stats
## section (with a brand deal), fans watching on the Outlook, and a scenario
## card with a followers chip and a tier-locked choice.
func _followers_shots() -> void:
	var c := _m.data
	var t := _m.tuning
	var keep := {"followers": c.followers, "social": c.social.duplicate(true), "phase": c.phase,
		"notice": c.notice, "pending": c.pending_scenarios.duplicate()}
	c.notice = ""
	Followers.add(c, 6400 - c.followers, "Choices", t)
	Followers.add_deal(c, {"id": "ridgeline_sports", "name": "Ridgeline Sports", "kind": "range", "value": 1.0}, t)
	var r := RandomNumberGenerator.new()
	var tt: CareerTuning = t.duplicate()
	tt.viral_chance_game_winner = 1.0
	Followers.from_game(c, [{"kind": "fg", "made": true, "yards": 47, "pressure": 1.0,
		"label": "4Q 0:04 - DOWN 2 - GAME WINNER"}, {"kind": "fg", "made": true, "yards": 31}], 48.0, r, tt)
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_followers", Screens.CAREER_HUB)
	c.phase = CareerManager.PHASE_RESULTS
	await _shot("results_followers", Screens.CAREER_RESULTS)
	await _shot("stats_followers", Screens.CAREER_STATS)
	c.followers = 120000
	c.phase = CareerManager.PHASE_OUTLOOK
	await _shot("outlook_fans", Screens.CAREER_OUTLOOK)
	c.followers = 6400
	if _want("scenario_followers"):
		var s := CareerContent.scenario("hs_showcase")
		var keep_ch: Array = (s.get("choices", []) as Array).duplicate(true)
		s["choices"][1]["followers"] = 3
		s["choices"][2]["conduct"] = "good"
		s["choices"][0]["requires"] = {"followers_tier": "campus_celebrity"}
		c.pending_scenarios = ["hs_showcase"]
		c.phase = CareerManager.PHASE_SCENARIO
		await _shot("scenario_followers", Screens.CAREER_SCENARIO)
		s["choices"] = keep_ch
	c.followers = keep["followers"]
	c.social = keep["social"]
	c.phase = keep["phase"]
	c.notice = keep["notice"]
	c.pending_scenarios = keep["pending"]


## Kick challenges (the proposed hs_showcase conversion, in memory): the
## choice card, the kick scene, the result.
func _challenge_shots() -> void:
	if not (_want("challenge_card") or _want("challenge_kick") or _want("challenge_result")):
		return
	var c := _m.data
	var keep := {"phase": c.phase, "pending": c.pending_scenarios.duplicate(), "tryout": c.tryout.duplicate(true),
		"last": c.last_challenge.duplicate(true)}
	var conv: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://tests/fixtures/kick_challenge_conversions.json"))["conversions"][0]
	var s := CareerContent.scenario(str(conv["scenario"]))
	var orig: Dictionary = (s["choices"][0] as Dictionary).duplicate(true)
	s["choices"][0] = conv["replace"]
	c.pending_scenarios = [str(conv["scenario"])]
	c.phase = CareerManager.PHASE_SCENARIO
	await _shot("challenge_card", Screens.CAREER_SCENARIO)
	_m.choose(0)
	_m.tryout_kick(true)
	await _shot("challenge_kick", Screens.CAREER_TRYOUT, Callable(), Callable(), 2.5)
	if _want("challenge_result"):
		for k in 4:
			_m.tryout_kick(k < 2)
		await _open(Screens.CAREER_TRYOUT, 2.5)
		await _capture("challenge_result")
	s["choices"][0] = orig
	c.phase = keep["phase"]
	c.pending_scenarios = keep["pending"]
	c.tryout = keep["tryout"]
	c.last_challenge = keep["last"]


## Reputation: character concerns on the Hub, a suspension (Hub banner and
## Results), and a reputation change on Results.
func _reputation_shots() -> void:
	var c := _m.data
	var keep := {"flags": c.flags.duplicate(true), "susp": c.suspension.duplicate(), "phase": c.phase,
		"last_week": c.last_week.duplicate(true), "notice": c.notice}
	c.notice = ""
	c.flags[Reputation.CONCERNS] = true
	Reputation.on_flags(c, {Reputation.CONCERNS: true}, _m.tuning)
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_concerns", Screens.CAREER_HUB)
	c.phase = CareerManager.PHASE_RESULTS
	await _shot("results_concerns", Screens.CAREER_RESULTS)
	c.notice = ""
	Reputation.suspend(c, 2, "The Balcony Dare", _m.tuning)
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_suspended", Screens.CAREER_HUB)
	c.last_week = {"type": "benched", "week": c.week, "opponent": "Stonegate High", "us": 17, "them": 14,
		"outcome": "W", "kicks": [], "line": "Sat out (suspended)", "changes": {},
		"suspended": {"reason": "The Balcony Dare", "left": 1}}
	c.phase = CareerManager.PHASE_RESULTS
	await _shot("results_suspended", Screens.CAREER_RESULTS)
	c.suspension = {}
	c.notice = ""
	var stage := c.stage  # a dismissal only acts in college and the pros
	c.stage = CareerData.STAGE_COLLEGE
	c.flags[Reputation.DISMISSED] = true
	Reputation.on_flags(c, {Reputation.DISMISSED: true}, _m.tuning)
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_dismissed", Screens.CAREER_HUB)
	c.phase = CareerManager.PHASE_SEASON_END
	await _shot("season_dismissed", Screens.CAREER_SEASON)
	c.stage = stage
	c.flags = keep["flags"]
	c.suspension = keep["susp"]
	c.phase = keep["phase"]
	c.last_week = keep["last_week"]
	c.notice = keep["notice"]


## Overtime: a college win in three overtimes (two-point rounds: the kicker sat
## out) on Results, and the Hub's recent results with OT tags.
func _overtime_shots() -> void:
	if not (_want("results_ot") or _want("hub_ot")):
		return
	var c := _m.data
	var keep := {"lw": c.last_week.duplicate(true), "rr": c.recent_results.duplicate(true), "phase": c.phase}
	c.last_week = {"type": "game", "week": c.week, "opponent": "Stonegate Rams", "mascot": "Rams", "home": true,
		"us": 29, "them": 27, "outcome": "W", "kicks": [{"kind": "fg", "yards": 42, "made": true,
		"label": "OT - FIELD GOAL", "pressure": 0.9}], "warmups": [], "line": "FG 1/1", "changes": {},
		"ot": {"rule": "college", "rounds": 3, "two_point": true}}
	c.recent_results.append({"week": c.week, "opponent": "Stonegate Rams", "us": 29, "them": 27, "outcome": "W",
		"line": "FG 1/1", "ot": {"rule": "college", "rounds": 3, "two_point": true}})
	c.phase = CareerManager.PHASE_RESULTS
	await _shot("results_ot", Screens.CAREER_RESULTS)
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_ot", Screens.CAREER_HUB)
	c.last_week = keep["lw"]
	c.recent_results = keep["rr"]
	c.phase = keep["phase"]


## Fatigue: the Hub with Running on empty (Hard practice),
## the Outlook banner, Skills with points lost to exhaustion.
func _fatigue_shots() -> void:
	if not (_want("hub_fatigue") or _want("outlook_fatigue") or _want("skills_fatigue")):
		return
	var c := _m.data
	var keep := {"f": c.fatigue.duplicate(true), "phase": c.phase, "energy": c.stat("energy")}
	c.fatigue = {"practice": "hard", "exhausted_weeks": 1, "lost": {"power": 1.0, "toughness": 1.0}}
	c.set_stat("energy", 18.0)
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_fatigue", Screens.CAREER_HUB)
	c.phase = CareerManager.PHASE_OUTLOOK
	await _shot("outlook_fatigue", Screens.CAREER_OUTLOOK)
	await _shot("skills_fatigue", Screens.CAREER_SKILLS)
	c.fatigue = keep["f"]
	c.phase = keep["phase"]
	c.set_stat("energy", keep["energy"])


## Plays the career forward with the real rules until `done` (or it retires).
func _advance(done: Callable) -> void:
	var c := _m.data
	var guard := 0
	while not done.call() and c.phase != CareerManager.PHASE_RETIRED and guard < 60000:
		guard += 1
		match c.phase:
			CareerManager.PHASE_WEEK_START:
				_m.begin_week()
			CareerManager.PHASE_SCENARIO, CareerManager.PHASE_OFFSEASON, CareerManager.PHASE_EPILOGUE:
				_m.choose(_sim._choose(c, _m.current_scenario(), "always-train", _m.tuning))
			CareerManager.PHASE_HALL:
				_m.finish_hall_of_fame()
			CareerManager.PHASE_OUTLOOK:
				_m.start_game()
			CareerManager.PHASE_GAME:
				_m.finish_game(_sim._play_game(_m))
			CareerManager.PHASE_RESULTS:
				_m.end_week()
			CareerManager.PHASE_SEASON_END:
				_m.end_season()
			CareerManager.PHASE_RECRUITING:
				_m.continue_recruiting()
			CareerManager.PHASE_COLLEGE_CHOICE:
				var opts := _m.college_options()
				if opts.is_empty():
					_m.retire("no_options")
				else:
					_m.choose_college(opts[0])
			CareerManager.PHASE_TRYOUT:
				_m.finish_tryout(int(c.tryout.get("need", 3)))  # pass, to reach the pro screens
			CareerManager.PHASE_DRAFT:
				if str(c.draft_result.get("kind", "")) == "drafted":
					_m.sign_drafted()
				else:
					# This tool needs the pro screens: an Unwanted player (career over)
					# gets the camp invite instead.
					if str(c.draft_result.get("kind", "")) == "unwanted":
						c.draft_result["kind"] = "camp"
					_m.take_tryout()
			CareerManager.PHASE_CONTRACT:
				_m.contract_continue()
	if not done.call():
		_problems.append("[%s] state: could not reach the wanted career state (phase %s, stage %s)"
			% [_tag, c.phase, c.stage])


## Taps the open scenario's setup through to its choices.
func _read_through() -> void:
	var scr := get_tree().current_scene
	var n := 0
	while scr != null and scr.has_method("advance") and not scr.reading_done() and n < 20:
		scr.advance()
		await _wait(0.05)
		n += 1
	await _wait(0.6)


## A major moment (dark red frame, speaker strip, "Because you..."), a minor
## choice's toast, and the Hub's Recent choices.
func _impact_shots() -> void:
	if not (_want("scenario_major") or _want("scenario_toast") or _want("hub_choices")):
		return
	var c := _m.data
	var keep := {"phase": c.phase, "pending": c.pending_scenarios.duplicate(), "flags": c.flags.duplicate(),
		"src": c.choice_sources.duplicate(true), "log": c.choice_log.duplicate(true)}
	var big := {"id": "ui_major", "title": "Coach's Office", "category": "team", "stages": [c.stage],
		"impact": "major", "requires": {"flags": ["ui_extra_reps"]},
		"text": "{coach} closes the door behind you and slides a folder across the desk. A scout from a big program called this morning and asked about your work ethic. The coach wants to know what to tell him, and whatever you say now goes straight into that report.",
		"choices": [
			{"label": "Tell the truth about the missed lift", "result": "x", "stats": {"personality": {"leadership": 3}},
				"rel": {"coach": 6}, "recruiting": -2, "modifiers": ["focused"], "conduct": "good"},
			{"label": "Say you never miss a session", "result": "x", "stats": {"personality": {"charisma": 2}},
				"rel": {"coach": -8}, "recruiting": 3, "modifiers": ["stressed"], "conduct": "bad",
				"set_flags": {"ui_lied": true}},
			{"label": "Ask the coach to speak for you", "result": "x", "stats": {"life": {"social": 2}},
				"rel": {"coach": 3}, "modifiers": ["confident"]}]}
	var small := {"id": "ui_minor", "title": "Lunch Line", "category": "social", "stages": [c.stage],
		"impact": "minor", "text": "The lunch line is long and {best_friend} is saving you a seat.",
		"choices": [{"label": "Grab a seat with {best_friend}", "result": "You trade jokes all lunch.",
			"stats": {"life": {"social": 3, "fun": 2}}, "rel": {"best_friend": 2}, "modifiers": ["loose"]},
			{"label": "Eat fast and hit the film room", "result": "x", "stats": {"life": {"social": -2}},
				"glory_cash": 1, "modifiers": ["focused"]}]}
	var all := CareerContent.scenarios().duplicate()
	all.append(big)
	all.append(small)
	CareerContent.use_scenarios(all)
	c.flags["ui_extra_reps"] = true
	c.choice_sources["ui_extra_reps"] = {"title": "Extra Reps", "label": "Stay after practice",
		"callback": "stayed after practice for extra reps", "week_index": c.week_index}
	c.phase = CareerManager.PHASE_SCENARIO
	if _want("scenario_major"):
		c.pending_scenarios = ["ui_major"]
		await _open(Screens.CAREER_SCENARIO, 0.3)
		await _read_through()
		await _capture("scenario_major")
	if _want("scenario_toast") or _want("hub_choices"):
		c.pending_scenarios = ["ui_minor", "ui_minor"]
		await _open(Screens.CAREER_SCENARIO, 0.3)
		await _read_through()
		var scr := get_tree().current_scene
		Toast.visible = true
		scr._pick(0)
		await _wait(1.2)
		await _capture("scenario_toast")
		Toast.visible = false
		if _want("hub_choices"):
			await _open(Screens.CAREER_HUB, 0.6)
			for n in get_tree().current_scene.find_children("*", "ScrollContainer", true, false):
				(n as ScrollContainer).scroll_vertical = 100000
			await _wait(0.4)
			await _capture("hub_choices")
	CareerContent.reload()
	c.phase = keep["phase"]
	c.pending_scenarios = keep["pending"]
	c.flags = keep["flags"]
	c.choice_sources = keep["src"]
	c.choice_log = keep["log"]


## Shows a scenario that has a locked choice (for the locked-card look).
func _force_locked_scenario(id: String) -> void:
	var c := _m.data
	if c.phase == CareerManager.PHASE_SCENARIO and not CareerContent.scenario(id).is_empty():
		c.pending_scenarios[0] = id


## The 3D sideline warmup net, launched from the career game screen.
func _warmup_shots() -> void:
	if not (_want("warmup") or _want("warmup_result")):
		return
	await _open(Screens.CAREER_GAME, 1.0)
	var scr := get_tree().current_scene
	if scr == null or not scr.has_method("_warmup_session"):
		_problems.append("[%s] warmup: career game screen not open" % _tag)
		return
	scr._busy = true
	scr._warmup_session({"type": "warmup", "spot": "opponent 32", "elapsed": 900.0, "us": 7, "them": 3})
	var ks: Node = scr._kick_scene
	var t := 0.0
	while ks.phase != 2 and t < 10.0:
		await _wait(0.1)
		t += 0.1
	await _capture("warmup")
	# Strike until the session ends; capture the first strike's banner.
	var first := true
	t = 0.0
	while is_instance_valid(ks) and t < 40.0:
		if ks.phase == 2:
			var sw := Swipe.new()
			sw.screen_height = 1280.0
			sw.start = Vector2(360, 1100)
			sw.end = Vector2(366, 650)
			sw.duration = 0.2
			sw.flick_speed_px = 2.8 * 1280.0
			ks._try_kick(sw)
			if first and _want("warmup_result"):
				var w := 0.0
				while ks.tee_result.is_empty() and w < 10.0:
					await _wait(0.1)
					w += 0.1
				await _wait(0.4)
				await _capture("warmup_result")
			first = false
		await _wait(0.2)
		t += 0.2
	scr._busy = true


## The coach's "are you good to kick?" dialogue (CoachAsk), late and past range.
func _coach_ask_shot() -> void:
	if not _want("coach_ask"):
		return
	await _open(Screens.CAREER_GAME, 1.0)
	var scr := get_tree().current_scene
	if scr == null or not scr.has_method("_coach_ask"):
		_problems.append("[%s] coach_ask: career game screen not open" % _tag)
		return
	scr._busy = true
	var a := CoachAsk.make(54, 51.0, CoachAsk.OUTSIDE, true, 0.85, 55.0)
	scr._coach_ask({"type": "call", "kind": "fg", "yards": 54, "us": 17, "them": 19, "q": 4, "left": 84.0,
		"elapsed": 2796.0, "label": "Q4 1:24 - DOWN 2 - GAME WINNER", "pressure": 1.0, "ask": a})
	await _wait(0.5)
	await _capture("coach_ask")
	var modal: Node = scr._root.get_node_or_null("Modal")
	if modal != null:
		modal.queue_free()
	await _wait(0.1)


## The 3D kickoff and onside kick, launched from the career game screen.
func _kickoff_shots() -> void:
	if not (_want("kickoff") or _want("kickoff_result") or _want("onside")):
		return
	await _open(Screens.CAREER_GAME, 1.0)
	var scr := get_tree().current_scene
	if scr == null or not scr.has_method("_launch_kick"):
		_problems.append("[%s] kickoff: career game screen not open" % _tag)
		return
	scr._busy = true  # hold the play-by-play while we kick
	for kind in ["kickoff", "onside"]:
		if not (_want(kind) or (kind == "kickoff" and _want("kickoff_result"))):
			continue
		scr._launch_kick({"type": "call", "kind": kind, "yards": 0, "pressure": 0.0, "label": kind.to_upper(),
			"wind": 7.0, "gust": 0.0, "elapsed": 600.0, "us": 7, "them": 3})
		var ks: Node = scr._kick_scene
		var t := 0.0
		while ks.phase != 2 and t < 10.0:
			await _wait(0.1)
			t += 0.1
		await _capture(kind)
		if kind == "kickoff" and _want("kickoff_result"):
			var sw := Swipe.new()
			sw.screen_height = 1280.0
			sw.start = Vector2(360, 1100)
			sw.end = Vector2(372, 560)
			sw.duration = 0.2
			sw.flick_speed_px = 3.0 * 1280.0
			ks._try_kick(sw)
			t = 0.0
			while ks.tee_result.is_empty() and t < 15.0:
				await _wait(0.1)
				t += 0.1
			await _wait(0.8)
			await _capture("kickoff_result")
		# Let the screen take the result and close the kick scene.
		t = 0.0
		while is_instance_valid(ks) and t < 20.0:
			if ks.tee_result.is_empty() and ks.phase == 2:
				ks._try_kick(_soft_swipe())
			await _wait(0.2)
			t += 0.2
		scr._busy = true


## A career field goal in the kick scene, with the score bug over the field:
## before the kick and right after it (score and stats strip updated).
func _fg_kick_shots() -> void:
	if not (_want("kick_fg") or _want("kick_fg_result")):
		return
	await _open(Screens.CAREER_GAME, 1.0)
	var scr := get_tree().current_scene
	if scr == null or not scr.has_method("_launch_kick"):
		_problems.append("[%s] kick_fg: career game screen not open" % _tag)
		return
	scr._busy = true
	scr._set_score(7, 3, 1500.0)
	scr._launch_kick({"type": "call", "kind": "fg", "yards": 32, "pressure": 0.3, "label": "",
		"wind": 3.0, "gust": 0.0, "elapsed": 1500.0, "us": 7, "them": 3, "q": 2, "left": 1500.0})
	var ks: Node = scr._kick_scene
	var t := 0.0
	while ks.phase != 2 and t < 10.0:
		await _wait(0.1)
		t += 0.1
	await _capture("kick_fg")
	var sw := Swipe.new()
	sw.screen_height = 1280.0
	sw.start = Vector2(360, 1100)
	sw.end = Vector2(362, 600)
	sw.duration = 0.18
	sw.flick_speed_px = 3.0 * 1280.0
	ks._try_kick(sw)
	t = 0.0
	while scr._kick_scene != null and scr.bug.stats["fg_att"] == 0 and t < 15.0:
		await _wait(0.1)
		t += 0.1
	await _wait(0.5)
	if _want("kick_fg_result"):
		await _capture("kick_fg_result")
	t = 0.0
	while scr._kick_scene != null and t < 20.0:
		await _wait(0.2)
		t += 0.2
	scr._busy = true


## The sim screen's field tracker: mid-drive, then when your field goal comes
## up (gold frame + distance). Plays the real sim through the screen's own
## field model and score bug, without the coach's pop-ups.
func _field_shots() -> void:
	if not (_want("game_field") or _want("game_field_kick")):
		return
	await _open(Screens.CAREER_GAME, 1.0)
	var scr := get_tree().current_scene
	if scr == null or not ("field" in scr):
		_problems.append("[%s] game_field: career game screen not open" % _tag)
		return
	scr._busy = true
	var shot_drive := not _want("game_field")
	for i in 600:
		var e: Dictionary = scr.sim.next()
		scr.field.apply(e)
		scr.bug.set_possession(str(e.get("poss", "")))
		scr._set_score(int(e.get("us", scr.sim.score_us)), int(e.get("them", scr.sim.score_them)),
			float(e.get("elapsed", scr.sim.elapsed)))
		if e.has("text"):
			scr._add_line(str(e["text"]))
		var st: FieldState = scr.field.state
		if not shot_drive and i > 8 and st.possession != "" and st.down >= 2 and st.kick.is_empty():
			await _wait(0.8)
			await _capture("game_field")
			shot_drive = true
			if not _want("game_field_kick"):
				return
		match str(e.get("type", "")):
			"end":
				break
			"warmup":
				scr.sim.set_warmup("pure")
			"call":
				if str(e.get("kind", "")) == "fg" and shot_drive and _want("game_field_kick"):
					await _wait(0.9)
					await _capture("game_field_kick")
					return
				scr.sim.resolve_call({"made": true, "quality": 0.7, "carry": 60.0, "recovered": false})


func _soft_swipe() -> Swipe:
	var sw := Swipe.new()
	sw.screen_height = 1280.0
	sw.start = Vector2(360, 1100)
	sw.end = Vector2(360, 860)
	sw.duration = 0.2
	sw.flick_speed_px = 1.2 * 1280.0
	return sw


## The game feed after a few kicks: each one's Coach / Team change and reason.
func _trust_feed_shot() -> void:
	if not _want("game_trust"):
		return
	await _open(Screens.CAREER_GAME, 1.0)
	var scr := get_tree().current_scene
	if scr == null or not scr.has_method("_show_trust"):
		return
	scr._busy = true
	var kicks := [
		{"kind": "fg", "yards": 34, "made": true, "q": 2, "us": 7, "them": 3, "pressure": 0.2, "label": ""},
		{"kind": "pat", "yards": 20, "made": false, "q": 3, "us": 16, "them": 10, "pressure": 0.2, "label": ""},
		{"kind": "fg", "yards": 41, "made": false, "q": 4, "us": 17, "them": 19, "pressure": 0.75, "label": ""},
		{"kind": "fg", "yards": 38, "made": true, "q": 4, "us": 17, "them": 19, "pressure": 1.0,
			"label": "0:41 - DOWN 2 - GAME WINNER"}]
	for k in kicks:
		var what := ("%d-yard field goal" % int(k["yards"])) if k["kind"] == "fg" else "Extra point"
		scr._add_line("%s: %s" % [what, "GOOD" if k["made"] else "NO GOOD"])
		scr._show_trust(k)
	await _wait(0.8)
	await _capture("game_trust")


func _hud_shots() -> void:
	if not (_want("hud") or _want("hud_result")):
		return
	await _open(Screens.PRACTICE, 2.5)
	await _capture("hud")
	if _want("hud_result"):
		var hud := _find(get_tree().current_scene, "Hud") as Hud
		if hud != null:
			hud.get_node("%SituationLabel").text = "4th quarter, down 2: GAME WINNER"
			hud.show_result(KickResult.Outcome.GOOD, "47 yards")
			await _wait(0.9)
			await _capture("hud_result")


# --- capture + checks -----------------------------------------------------------------

## before/after: run around the capture (e.g. to show a phase, then restore it).
## Benching: the thin-ice warning (Hub, Outlook), benched (Hub, Results,
## People), and the audition (Hub, the tryout scene). State restored after.
func _bench_shots() -> void:
	var c := _m.data
	var keep := {"bench": c.bench.duplicate(true), "doubt": c.coach_doubt.duplicate(), "phase": c.phase,
		"people": c.people.duplicate(true), "last_week": c.last_week.duplicate(true), "tryout": c.tryout.duplicate(true)}
	c.coach_doubt = {"weeks_left": 2, "reason": "6 of your last 10 field goals missed"}
	Relationships.apply(c, {"coach": 24.0 - Relationships.value(c, "coach"),
		Relationships.TEAM: 30.0 - Relationships.value(c, Relationships.TEAM)})
	c.bench = {"warned": c.week_index}
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_thin_ice", Screens.CAREER_HUB)
	c.phase = CareerManager.PHASE_OUTLOOK
	await _shot("outlook_thin_ice", Screens.CAREER_OUTLOOK)
	# The same warning in a bad season (one miss is enough).
	var season := c.season_stats.duplicate()
	c.season_stats["fg_att"] = maxi(_m.tuning.bench_poor_season_min_att, 8)
	c.season_stats["fg_made"] = floori(float(c.season_stats["fg_att"]) * _m.tuning.bench_poor_season_pct) - 1
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_thin_ice_bad", Screens.CAREER_HUB)
	c.phase = CareerManager.PHASE_OUTLOOK
	await _shot("outlook_thin_ice_bad", Screens.CAREER_OUTLOOK)
	c.season_stats = season
	c.bench = {"weeks_left": 1, "weeks": 1, "this_week": true, "backup": Relationships.TYLER, "season": c.season,
		"season_benches": 1, "reason": "6 of your last 10 field goals missed"}
	c.people[Relationships.TYLER]["known"] = true
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_benched", Screens.CAREER_HUB)
	c.phase = CareerManager.PHASE_OUTLOOK
	await _shot("outlook_benched", Screens.CAREER_OUTLOOK)
	c.phase = CareerManager.PHASE_RESULTS
	c.last_week["bench"] = {"sat": true, "backup": Bench.backup_name(c), "made": 2, "att": 3, "weeks_left": 1}
	await _shot("results_benched", Screens.CAREER_RESULTS)
	await _shot("people_bench", Screens.CAREER_PEOPLE)
	c.bench = {"weeks_left": 0, "audition_due": true, "backup": Relationships.TYLER}
	c.phase = CareerManager.PHASE_WEEK_START
	await _shot("hub_audition", Screens.CAREER_HUB)
	if _want("audition"):
		_m.start_audition()
		await _shot("audition", Screens.CAREER_TRYOUT, Callable(), Callable(), 2.5)
	c.bench = keep["bench"]
	c.coach_doubt = keep["doubt"]
	c.phase = keep["phase"]
	c.people = keep["people"]
	c.last_week = keep["last_week"]
	c.tryout = keep["tryout"]


func _shot(id: String, path: String, before := Callable(), after := Callable(), wait := 0.9) -> void:
	if not _want(id):
		return
	if before.is_valid():
		before.call()
	await _open(path, wait)
	await _capture(id)
	if after.is_valid():
		after.call()


func _open(path: String, wait := 0.9) -> void:
	GameState.career = _m
	Screens.go(path)
	# Slow renderers (big windows, software GL) can take a while to switch.
	var t := 0.0
	while t < 8.0:
		await _wait(0.1)
		t += 0.1
		var cur := get_tree().current_scene
		if cur != null and cur.scene_file_path != "" and not ScreenFade._busy:
			break
	await _wait(wait)


## Scrolls the screen's (first) scroll list down by px.
func _scroll_down(px: int) -> void:
	var sc := _find(get_tree().current_scene, "ScrollContainer") as ScrollContainer
	if sc != null:
		sc.scroll_vertical = px
	await _wait(0.4)


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _capture(id: String) -> void:
	await RenderingServer.frame_post_draw
	if _out != "":
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s_%s.png" % [_out, _tag, id])
	var scene := get_tree().current_scene
	if scene == null:
		_problems.append("[%s] %s: no screen open" % [_tag, id])
		return
	_check(id, scene)
	_check_score_bug(id, scene)
	if id.begins_with("hub") and scene.scene_file_path == Screens.CAREER_HUB:
		_check_hub(id, scene)
	var toast_root := Toast.get_child(0) if Toast.get_child_count() > 0 else null
	if id.ends_with("toast") and toast_root != null:
		_check(id, toast_root)


func _check(id: String, root: Node) -> void:
	var vp := get_viewport().get_visible_rect()
	for n in _all(root):
		if not (n is Control):
			continue
		var c := n as Control
		if not c.is_visible_in_tree() or c.modulate.a < 0.05:
			continue
		var r := c.get_global_rect()
		var in_scroll := _in_scroll(c)
		var where := "%s %s" % [c.get_class(), _short_path(c)]
		# Tap targets.
		if _is_tappable(c):
			if r.size.y < MIN_TAP - 0.5 or r.size.x < MIN_TAP - 0.5:
				_add(id, "tap target %dx%d < %d: %s %s" % [roundi(r.size.x), roundi(r.size.y), MIN_TAP,
					where, _text_of(c)])
		# Off screen (unless it scrolls).
		if not in_scroll and r.size.x > 1.0 and r.size.y > 1.0 \
				and not c.get_parent() is CanvasLayer and _is_content(c):
			if r.position.x < vp.position.x - 1.0 or r.end.x > vp.end.x + 1.0 \
					or r.position.y < vp.position.y - 1.0 or r.end.y > vp.end.y + 1.0:
				_add(id, "outside the screen (%d,%d %dx%d): %s %s" % [roundi(r.position.x),
					roundi(r.position.y), roundi(r.size.x), roundi(r.size.y), where, _text_of(c)])
		# Cut-off text.
		if c is Label:
			_check_label(id, c as Label, where)
		elif c is Button:
			_check_button(id, c as Button, where)


## The score bug (Scoreboard or BrandScoreBug) must not cover the HUD's text and bars or any
## button (pause, controls) on the same screen.
## The Career Hub's cards: the player chips live in the first card (the
## player card), the This Week card has no player chips, and nothing in a
## career mentions the Daily Challenge.
func _check_hub(id: String, root: Node) -> void:
	_check_no_daily(id, root)
	var cards := _all(root).filter(func(n: Node) -> bool: return n is BrandCard)
	if cards.is_empty():
		_add(id, "no cards on the Hub")
		return
	var chips := (cards[0] as Node).find_child("PlayerChips", true, false)
	if chips == null:
		_add(id, "player card has no status chips")
	elif not (chips as Control).is_visible_in_tree():
		_add(id, "player card chips hidden")
	else:
		var texts := _all(chips).filter(func(n: Node) -> bool: return n is BrandChip).map(
			func(n: BrandChip) -> String: return n.text.to_lower())
		if not texts.any(func(x: String) -> bool: return x.contains("followers")):
			_add(id, "player card has no Followers chip")
		var c := _m.data
		var school := c.stage in [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO]
		# Glory Points are the career's one points total: every stage shows the
		# chip ("36 Glory Points · Not on radars yet"); in high school / junior
		# college it opens the recruiting board.
		if not texts.any(func(x: String) -> bool: return x.contains("glory points")):
			_add(id, "Glory Points chip missing")
		if school and chips.find_child("TapChip", true, false) == null:
			_add(id, "Glory Points chip isn't tappable (recruiting board)")
	for card in cards.slice(1):
		for n in _all(card):
			if n is BrandChip:
				var x := (n as BrandChip).text.to_lower()
				if x.begins_with("recruiting") or x.begins_with("gpa") or x.contains("followers"):
					_add(id, "player chip outside the player card: \"%s\"" % (n as BrandChip).text)


func _check_no_daily(id: String, root: Node) -> void:
	if root == null:
		return
	for n in _all(root):
		var txt := ""
		if n is Label:
			txt = (n as Label).text
		elif n is BrandListRow:
			txt = (n as BrandListRow).title
		elif n is Button:
			txt = (n as Button).text
		if txt.to_lower().contains("daily challenge") and (n as Control).is_visible_in_tree():
			_add(id, "Daily Challenge shown inside a career: %s" % _short_path(n))


## Inside a popup (BrandUi.modal's "Modal" root)?
func _in_modal(n: Node) -> bool:
	var p: Node = n
	while p != null:
		if str(p.name) == "Modal":
			return true
		p = p.get_parent()
	return false


func _check_score_bug(id: String, root: Node) -> void:
	for bug in _all(root):
		if not (bug is Scoreboard or bug is BrandScoreBug) or not (bug as Control).is_visible_in_tree():
			continue
		var br := (bug as Control).get_global_rect().grow(-1.0)
		# Inside a scrolling list (the gallery): only the part showing counts.
		var anc: Node = bug.get_parent()
		while anc != null and not (anc is ScrollContainer):
			anc = anc.get_parent()
		if anc != null:
			br = br.intersection((anc as Control).get_global_rect())
			if br.size.x <= 0.0 or br.size.y <= 0.0:
				continue
		for n in _all(root):
			if not (n is Control) or n == bug or (bug as Node).is_ancestor_of(n) or n.is_ancestor_of(bug):
				continue
			var c := n as Control
			if not c.is_visible_in_tree() or c.modulate.a < 0.05 or _in_scroll(c):
				continue
			var hud_bit := (c is Label and (c as Label).text.strip_edges() != "") or c is ProgressBar
			if not (hud_bit or c is BaseButton):
				continue
			# A popup (BrandUi.modal: scrim + opaque card) is drawn over the screen,
			# so a score bug underneath it isn't overlapping the popup's text.
			if _in_modal(c) and not _in_modal(bug):
				continue
			if br.intersects(c.get_global_rect()):
				_add(id, "score bug overlaps %s %s %s" % [c.get_class(), _short_path(c), _text_of(c)])


func _check_label(id: String, l: Label, where: String) -> void:
	if l.text.strip_edges() == "" or l.get_parent() is Panel:
		return  # tickers scroll their text inside a clipped strip
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	var w := l.size.x
	var shown := l.text.to_upper() if l.uppercase else l.text  # what is drawn
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var need := 0.0
		for line in shown.split("\n"):
			need = maxf(need, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		if need > w + 1.5:
			_add(id, "text cut off (%d > %d px): %s \"%s\"" % [roundi(need), roundi(w), where, l.text])
	else:
		var min_h := l.get_minimum_size().y
		if l.size.y + 1.5 < min_h:
			_add(id, "wrapped text clipped (%d < %d px): %s \"%s\"" % [roundi(l.size.y), roundi(min_h), where, l.text])
		# A word longer than the label is wide breaks mid-word.
		for word in l.text.split(" ", false):
			if font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w + 1.5:
				_add(id, "word doesn't fit (%d px wide): %s \"%s\"" % [roundi(w), where, word])
				break


func _check_button(id: String, b: Button, where: String) -> void:
	if b.text == "" or b.autowrap_mode != TextServer.AUTOWRAP_OFF:
		return  # wrapping buttons grow instead of cutting text
	var font := b.get_theme_font("font")
	var fs := b.get_theme_font_size("font_size")
	var sb := b.get_theme_stylebox("normal")
	var avail := b.size.x - (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT) if sb else 0.0)
	if b.icon != null:
		avail -= minf(b.icon.get_width(), float(b.get_theme_constant("icon_max_width"))) \
			+ b.get_theme_constant("h_separation")
	var need := 0.0
	for line in b.text.split("\n"):
		need = maxf(need, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	if need > avail + 1.5:
		_add(id, "button text cut off (%d > %d px): %s \"%s\"" % [roundi(need), roundi(avail), where, b.text])


func _is_tappable(c: Control) -> bool:
	if c is BaseButton or c is Slider or c is LineEdit:
		return true
	# Career cards: panels that pass input and react to taps.
	return c is PanelContainer and c.mouse_filter == Control.MOUSE_FILTER_PASS \
		and not c.gui_input.get_connections().is_empty()


## Containers and decorations that may legitimately hang off the edge.
func _is_content(c: Control) -> bool:
	return c is Label or c is BaseButton or c is PanelContainer or c is TextureRect or c is Slider


func _in_scroll(c: Node) -> bool:
	var n := c.get_parent()
	while n != null:
		if n is ScrollContainer:
			return true
		n = n.get_parent()
	return false


func _all(n: Node) -> Array:
	var out := [n]
	for ch in n.get_children():
		out.append_array(_all(ch))
	return out


func _find(root: Node, cls: String) -> Node:
	if root == null:
		return null
	for n in _all(root):
		if n.get_class() == cls or (n.get_script() != null and n.get_script().get_global_name() == cls):
			return n
	return null


func _short_path(c: Node) -> String:
	var parts := PackedStringArray()
	var n := c
	for i in 3:
		if n == null:
			break
		parts.insert(0, str(n.name))
		n = n.get_parent()
	return "/".join(parts)


func _text_of(c: Control) -> String:
	if c is Button and (c as Button).text != "":
		return "\"%s\"" % (c as Button).text
	if c is Label:
		return "\"%s\"" % (c as Label).text
	return ""


func _add(id: String, msg: String) -> void:
	var line := "[%s] %s: %s" % [_tag, id, msg]
	if not line in _problems:
		_problems.append(line)


# --- saves ----------------------------------------------------------------------------

func _backup_saves() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".json") or f.ends_with(".bak") or f.ends_with(".bad") or f.ends_with(".tmp"):
			_backup[f] = FileAccess.get_file_as_bytes("user://" + f)


func _restore_saves() -> void:
	GameState.career = null
	var d := DirAccess.open("user://")
	if d == null:
		return
	for f in d.get_files():
		if (f.ends_with(".json") or f.ends_with(".bak") or f.ends_with(".bad") or f.ends_with(".tmp")) \
				and not _backup.has(f):
			d.remove(f)
	for f in _backup:
		var fa := FileAccess.open("user://" + f, FileAccess.WRITE)
		if fa != null:
			fa.store_buffer(_backup[f])
			fa.close()


## Every stadium tier through the debug screen's "Try Kicks" preview, by day,
## plus the night versions of one tier per stage.
func _stadium_shots() -> void:
	var shots: Array = [["", false]]
	for id in StadiumSpec.preset_ids():
		shots.append([id, id.begins_with("hs")])
	for id in ["college_mid", "pro_3"]:
		shots.append([id, true])
	for s in shots:
		var shot_id := "stadium_%s%s" % [s[0] if s[0] != "" else "original",
			"_night" if s[1] and not str(s[0]).begins_with("hs") else ""]
		if not _want(shot_id):
			continue
		CareerDebugScreen.stadium_id = str(s[0])
		CareerDebugScreen.stadium_night = bool(s[1])
		await _open(Screens.CAREER_DEBUG_KICKS, 1.6)
		await _capture(shot_id)
		# Frame cost (the engine's own counters), for the performance notes.
		print("STADIUM %s draw calls %d, primitives %d, video memory %.1f MB" % [shot_id,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
	CareerDebugScreen.stadium_id = ""
	CareerDebugScreen.stadium_night = false


## Savings: a choice card carrying money (gain and loss) and its result modal.
## No scenario has money yet, so the first scenario's two choices borrow it.
func _money_shots() -> void:
	if not (_want("money_card") or _want("money_result")):
		return
	# A throwaway copy: the result shot really applies a choice.
	var real := _m
	_m = CareerManager.new(CareerData.from_dict(real.data.to_dict()), real.tuning)
	_m.data.slot = 0
	var c := _m.data
	var s := CareerContent.scenario(str(c.pending_scenarios[0]) if not c.pending_scenarios.is_empty()
		else str(CareerContent.scenarios()[0]["id"]))
	var orig: Array = (s["choices"] as Array).duplicate(true)
	(s["choices"][0] as Dictionary)["money"] = 15
	if (s["choices"] as Array).size() > 1:
		(s["choices"][1] as Dictionary)["money"] = -90
	c.glory_cash = 72
	c.pending_scenarios = [str(s["id"])]
	c.phase = CareerManager.PHASE_SCENARIO
	await _shot("money_card", Screens.CAREER_SCENARIO)
	if _want("money_result"):
		await _open(Screens.CAREER_SCENARIO, 0.9)
		get_tree().current_scene._pick(0)
		await _wait(1.0)
		await _capture("money_result")
	s["choices"] = orig
	_m = real


## The Thumb Drill: a kick in play, and the results screen (made-up kicks).
func _drill_shots() -> void:
	if not (_want("drill") or _want("drill_results")):
		return
	await _shot("drill", Screens.CAREER_DRILL, Callable(), Callable(), 2.5)
	if not _want("drill_results"):
		return
	await _open(Screens.CAREER_DRILL, 1.0)
	var d := get_tree().current_scene
	for i in 60:
		d._rows.append({"yd": d.DISTANCES[i / 20], "made": 1 if i % 3 != 0 else 0, "out": "GOOD",
			"cross_x": 0.4, "cross_y": 11.2, "speed": 4.1, "len": 0.48, "dur": 0.21, "tilt": 2.1, "bow": 0.02,
			"finish": 3.0, "crooked": 0.18, "penalty": 0.0, "power": 0.93, "t_window": 0.6, "window": 1.3,
			"wobble": 0.4, "path": [[0.0, 0.0], [0.01, 0.07], [0.01, 0.14], [0.02, 0.21], [0.02, 0.28],
			[0.02, 0.35], [0.03, 0.42], [0.03, 0.48]]})
	d._finish()
	await _wait(0.8)
	await _capture("drill_results")


## The UI Gallery (the broadcast design system), page by page: gallery_1 ...
## gallery_N, scrolling one screen at a time to the end.
## Daily Challenge on a fixed clock (Wed Nov 25 2026, 3 pm) with the stub ad:
## the streak screen, the main menu popup, the intro card, the kick, the
## day 1-6 success card, the day 7 payout card and its streak screen, the miss cards, the screen after a miss / both misses / success,
## the streak saver and a clock that moved backward.
func _daily_shots() -> void:
	var ids := ["daily", "daily_popup", "daily_intro", "daily_kick", "daily_result", "daily_done", "daily_miss",
		"daily_missed", "daily_miss_no_ad", "daily_failed", "daily_saver", "daily_locked", "daily_week", "daily_week_done"]
	if not ids.any(_want):
		return
	var d := GameState.daily
	var keep := {"data": d.to_dict(), "clock": d.clock, "ads": d.ads}
	var clock := ManualDateSource.new(0, 0)
	clock.set_local(2026, 11, 25, 15)
	var ads := StubAdService.new(d.tuning)
	ads.seconds = 0.0
	d.clock = clock
	d.ads = ads
	var today := d.current_day()
	var base := {"streak": 5, "longest": 9, "last_completed_day": today - 1, "popup_day": today,
		"stats": {"played": 14, "completed": 12, "kicks": 16, "makes": 12, "gc": 41}}
	var reset := func(extra: Dictionary) -> void:
		var dd := base.duplicate(true)
		dd.merge(extra, true)
		d.from_dict(dd)
		d.refresh(GameState.daily_tier())
	reset.call({})
	await _shot("daily", Screens.DAILY)
	if _want("daily_popup"):
		d.popup_day = DailyChallenge.NO_DAY
		await _open(Screens.MAIN_MENU, 1.2)
		await _capture("daily_popup")
		d.mark_popup()
	await _shot("daily_intro", Screens.DAILY_KICK)
	if _want("daily_kick"):
		await _open(Screens.DAILY_KICK)
		get_tree().current_scene._start_kick()
		await _wait(2.6)
		await _capture("daily_kick")
	if _want("daily_result") or _want("daily_done"):
		await _open(Screens.DAILY_KICK)
		var scr := get_tree().current_scene
		scr._start_kick()
		await _wait(0.5)
		scr._on_struck()
		scr._made = true
		scr._on_attempt_finished(KickResult.Outcome.GOOD)
		await _wait(1.0)
		await _capture("daily_result")
		await _shot("daily_done", Screens.DAILY)
	reset.call({})
	if _want("daily_miss") or _want("daily_missed") or _want("daily_failed"):
		await _open(Screens.DAILY_KICK)
		var scr := get_tree().current_scene
		scr._start_kick()
		await _wait(0.5)
		scr._on_struck()
		scr._made = false
		scr._on_attempt_finished(KickResult.Outcome.WIDE_LEFT)
		await _wait(0.6)
		await _capture("daily_miss")
		await _shot("daily_missed", Screens.DAILY)
		if _want("daily_miss_no_ad"):
			ads.fill = false
			await _open(Screens.DAILY)
			await _capture("daily_miss_no_ad")
			ads.fill = true
		d.grant_retry()
		d.begin_kick()
		d.finish_kick(false)
		await _shot("daily_failed", Screens.DAILY)
	# Day 7 of the week: the payout celebration.
	reset.call({"streak": 6, "longest": 9})
	if _want("daily_week") or _want("daily_week_done"):
		await _open(Screens.DAILY_KICK)
		var scr := get_tree().current_scene
		scr._start_kick()
		await _wait(0.5)
		scr._on_struck()
		scr._made = true
		scr._on_attempt_finished(KickResult.Outcome.GOOD)
		await _wait(1.0)
		await _capture("daily_week")
		await _shot("daily_week_done", Screens.DAILY)
	reset.call({"streak": 4, "last_completed_day": today - 2})
	await _shot("daily_saver", Screens.DAILY)
	reset.call({"max_day_seen": today + 1, "last_seen_unix": clock.unix + 86400})
	d.clock_back = true
	await _shot("daily_locked", Screens.DAILY)
	d.clock = keep["clock"]
	d.ads = keep["ads"]
	d.from_dict(keep["data"])
	d.clock_back = false


func _gallery_shots() -> void:
	if not (_want("gallery") or _want("gallery_1")):
		return
	await _open(Screens.UI_GALLERY, 1.2)
	var g := get_tree().current_scene
	if g == null or not ("scroll" in g):
		_problems.append("[%s] gallery: not open" % _tag)
		return
	var sc: ScrollContainer = g.scroll
	await _wait(0.6)
	var page := maxf(sc.size.y - 40.0, 200.0)
	var total := sc.get_v_scroll_bar().max_value
	var n := 0
	var y := 0.0
	while n < 30:
		sc.scroll_vertical = int(y)
		await _wait(0.5)
		n += 1
		await _capture("gallery_%d" % n)
		if y + sc.size.y >= total:
			break
		y += page
