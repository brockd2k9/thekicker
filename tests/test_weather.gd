extends "res://tests/test_case.gd"
## Career weather: where and when (WeatherRoll, data/weather_zones.json), the
## seeded roll, roofs, the week -> calendar date, and old saves.
## The big frequency check is tools/weather_sim.tscn (10,000 seasons); a
## smaller run of the same simulation is checked here.

const WeatherSim := preload("res://tools/weather_sim.gd")

var t := CareerTuning.get_default()


func _loc(zone: String, roof := "outdoor", key := "x") -> Dictionary:
	return {"key": key, "zone": zone, "roof": roof}


func _sday(mmdd: String) -> int:
	return WeatherRoll.season_day(mmdd)


# --- where -------------------------------------------------------------------------

func test_zones_from_team_data() -> void:
	eq(WeatherRoll.zone_for(TeamDatabase.team("miami_sharks")), "SOUTHEAST_GULF", "Miami")
	eq(WeatherRoll.zone_for(TeamDatabase.team("buffalo_bisons")), "COLD_NORTH", "Buffalo (city override)")
	eq(WeatherRoll.zone_for(TeamDatabase.team("new_york_guardians")), "NORTHEAST_MIDATLANTIC", "New York")
	eq(WeatherRoll.zone_for(TeamDatabase.team("green_bay_blizzard")), "COLD_NORTH", "Green Bay")
	eq(WeatherRoll.zone_for(TeamDatabase.team("seattle_thunder")), "PACIFIC_NW", "Seattle")
	eq(WeatherRoll.zone_for(TeamDatabase.team("arizona_scorpions")), "SOUTHWEST_DESERT", "Arizona")
	eq(WeatherRoll.zone_for(TeamDatabase.team("san_diego_breakers")), "CALIFORNIA", "San Diego")
	eq(WeatherRoll.zone_for(TeamDatabase.team("hoboken_hs")), "SOUTHEAST_GULF", "Hoboken HS (GA)")
	eq(WeatherRoll.zone_for(TeamDatabase.team("riverbend_cc")), "", "a placeholder without a state")
	# A save's team record (Progression.team_from) has no state: found by id.
	var rec := Progression.team_from(TeamDatabase.team("buffalo_bisons"), CareerData.STAGE_PRO)
	check(not rec.has("state"), "save records don't carry the state")
	eq(WeatherRoll.zone_for(rec), "COLD_NORTH", "looked up by id")
	eq(WeatherRoll.roof_for(rec), "outdoor", "roof by id")
	eq(WeatherRoll.zone_for({"name": "Made Up", "state": "fl"}), "SOUTHEAST_GULF", "not in the database: its own state")


func test_every_state_has_a_zone_with_every_month() -> void:
	var d := WeatherRoll.data()
	for st in d["states"]:
		var z := str(d["states"][st])
		check(d["zones"].has(z), "%s -> %s is a zone" % [st, z])
	for z in d["zones"]:
		for m in [8, 9, 10, 11, 12, 1, 2]:
			var row: Dictionary = d["zones"][z]["months"].get(str(m), {})
			check(not row.is_empty(), "%s has month %d" % [z, m])
			var p := 0.0
			for k in WeatherRoll.TYPES:
				p += float(row.get(k, 0.0))
			check(p <= 1.0, "%s month %d chances add up to %.2f" % [z, m, p])
	for z in ["SOUTHEAST_GULF", "SOUTHWEST_DESERT", "CALIFORNIA"]:
		eq(str(d["zones"][z]["snow_from"]), "", z + " never snows")


# --- when --------------------------------------------------------------------------

func test_calendar_dates() -> void:
	eq(_sday("08-01"), 0, "Aug 1 = day 0")
	eq(WeatherRoll.date_of(_sday("11-15")), Vector2i(11, 15), "round trip")
	eq(WeatherRoll.date_of(_sday("01-12")), Vector2i(1, 12), "into January")
	eq(WeatherRoll.date_of(_sday("02-28")), Vector2i(2, 28), "February")
	var hs := WeatherSim.schedule("high_school")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("high_school", hs, hs[0])), Vector2i(8, 22), "HS week 1")
	var last_hs := WeatherRoll.date_of(WeatherRoll.season_day_for("high_school", hs, hs[10]))
	eq(last_hs.x, 10, "HS regular season ends in late October / early November (%s)" % last_hs)
	var hs_final := WeatherRoll.date_of(WeatherRoll.season_day_for("high_school", hs, hs[-1]))
	check(hs_final.x == 12, "HS state final in early December (%s)" % hs_final)
	var col := WeatherSim.schedule("college")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("college", col, col[12])).x, 11, "college regular season ends in November")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("college", col, col[13])).x, 11, "conference title game a week later")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("college", col, col[14])), Vector2i(12, 20), "bowls from Dec 20")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("college", col, col[-1])).x, 12, "the title game late Dec")
	var pro := WeatherSim.schedule("pro")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("pro", pro, pro[0])), Vector2i(9, 8), "pro week 1")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("pro", pro, pro[17])).x, 1, "pro regular season into January")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("pro", pro, pro[-1])).x, 2, "pro title game in February")
	eq(WeatherRoll.date_of(WeatherRoll.season_day_for("free_agent", pro, pro[0])), Vector2i(9, 8), "free agents: pro calendar")


# --- the roll ----------------------------------------------------------------------

func test_roll_is_seeded() -> void:
	var a := WeatherRoll.roll(42, 3, 12, _loc("COLD_NORTH"), _sday("12-10"), false)
	for i in 5:
		eq(WeatherRoll.roll(42, 3, 12, _loc("COLD_NORTH"), _sday("12-10"), false), a, "same inputs, same weather")
	var differ := 0
	for s in 40:
		if WeatherRoll.roll(s, 3, 12, _loc("COLD_NORTH"), _sday("12-10"), false)["temp_f"] != a["temp_f"]:
			differ += 1
	check(differ > 30, "another career seed rolls other weather (%d / 40 differ)" % differ)
	check(str(a["type"]) in WeatherRoll.TYPES, "a known type")
	eq(a["month"], 12, "date on the result")


func test_snow_only_where_and_when_it_can() -> void:
	var warm := 0
	var early := 0
	var north_dec := 0
	var north_oct := 0
	for s in 2000:
		for z in ["SOUTHEAST_GULF", "SOUTHWEST_DESERT", "CALIFORNIA"]:
			for d in ["12-15", "01-10", "02-05"]:
				if WeatherRoll.roll(s, 1, 1, _loc(z), _sday(d), true)["type"] in WeatherRoll.SNOW:
					warm += 1
		for z in ["MIDWEST_PLAINS", "NORTHEAST_MIDATLANTIC"]:
			if WeatherRoll.roll(s, 1, 1, _loc(z), _sday("11-10"), false)["type"] in WeatherRoll.SNOW:
				early += 1
		var w := WeatherRoll.roll(s, 1, 1, _loc("COLD_NORTH"), _sday("12-15"), false)
		if w["type"] in WeatherRoll.SNOW:
			north_dec += 1
			check(int(w["temp_f"]) <= 33, "snow only at or below freezing-ish (%s)" % w)
		if WeatherRoll.roll(s, 1, 1, _loc("COLD_NORTH"), _sday("10-25"), false)["type"] in WeatherRoll.SNOW:
			north_oct += 1
		var r := WeatherRoll.roll(s, 1, 1, _loc("COLD_NORTH"), _sday("12-15"), false)
		if r["type"] == WeatherRoll.RAIN:
			check(int(r["temp_f"]) >= 34, "rain above freezing (%s)" % r)
	eq(warm, 0, "never snow in the Southeast, the desert or California")
	eq(early, 0, "no snow in the Midwest / Northeast before mid-November")
	check(north_dec > 120 and north_dec < 450, "the cold north in December: snow is common (%d / 2000)" % north_dec)
	check(north_oct > 0 and north_oct < 150, "the cold north in late October: occasionally (%d / 2000)" % north_oct)


func test_cold_clear_days_happen() -> void:
	var cold_clear := 0
	for s in 1000:
		var w := WeatherRoll.roll(s, 1, 1, _loc("COLD_NORTH"), _sday("12-15"), false)
		if w["type"] == WeatherRoll.CLEAR and int(w["temp_f"]) <= 20:
			cold_clear += 1
	check(cold_clear > 50, "a clear, bitter December day in the north (%d / 1000 at 20°F or colder)" % cold_clear)
	var night := 0.0
	var day := 0.0
	for s in 500:
		night += float(WeatherRoll.roll(s, 1, 1, _loc("MIDWEST_PLAINS"), _sday("10-01"), true)["temp_f"])
		day += float(WeatherRoll.roll(s, 1, 1, _loc("MIDWEST_PLAINS"), _sday("10-01"), false)["temp_f"])
	check(night < day - 1000.0, "night games are colder")


func test_roofs() -> void:
	for s in 300:
		var d := WeatherRoll.roll(s, 1, 1, _loc("COLD_NORTH", "dome"), _sday("01-05"), false)
		eq(d["type"], WeatherRoll.CLEAR, "a dome never has weather")
		eq(d["temp_f"], 70, "a dome is 70°F")
		check(WeatherRoll.indoors(d), "a dome is indoors")
	var closed := 0
	var opened := 0
	for s in 300:
		var w := WeatherRoll.roll(s, 1, 1, _loc("NORTHEAST_MIDATLANTIC", "retractable"), _sday("11-20"), false)
		var outside := WeatherRoll.roll(s, 1, 1, _loc("NORTHEAST_MIDATLANTIC", "outdoor"), _sday("11-20"), false)
		if outside["type"] != WeatherRoll.CLEAR or int(outside["temp_f"]) < 40:
			closed += 1
			eq(w["roof"], "closed", "closed for bad weather or cold")
			eq(w["type"], WeatherRoll.CLEAR, "clear under a closed roof")
			eq(w["outside"]["type"], outside["type"], "what it's doing outside is kept")
		else:
			opened += 1
			eq(w["roof"], "open", "open on a nice day")
			eq(w["temp_f"], outside["temp_f"], "open roof: the real temperature")
	check(closed > 0 and opened > 0, "both happen in late November (%d closed, %d open)" % [closed, opened])


func test_no_location_no_weather() -> void:
	var w := WeatherRoll.roll(1, 1, 1, _loc(""), _sday("12-20"), false)
	eq(w["type"], WeatherRoll.CLEAR, "clear")
	eq(w["zone"], "", "no zone")
	eq(WeatherRoll.text(w), "Clear", "no temperature shown")


func test_debug_force() -> void:
	WeatherRoll.forced = {"type": WeatherRoll.HEAVY_SNOW, "temp_f": 12}
	var w := WeatherRoll.roll(1, 1, 1, _loc("SOUTHEAST_GULF"), _sday("09-01"), false)
	WeatherRoll.forced = {}
	eq(w["type"], WeatherRoll.HEAVY_SNOW, "forced type")
	eq(w["temp_f"], 12, "forced temperature")
	check(bool(w.get("forced", false)), "marked forced")
	eq(WeatherRoll.roll(1, 1, 1, _loc("SOUTHEAST_GULF"), _sday("09-01"), false).get("forced", false), false,
		"cleared: back to the real roll")


func test_text() -> void:
	eq(WeatherRoll.text({"type": "HEAVY_SNOW", "temp_f": 18, "zone": "COLD_NORTH", "roof": "outdoor"}),
		"Heavy Snow, 18°F", "heavy snow")
	eq(WeatherRoll.text({"type": "CLEAR", "temp_f": 70, "zone": "X", "roof": "dome"}), "Dome", "dome")
	eq(WeatherRoll.text({"type": "CLEAR", "temp_f": 70, "zone": "X", "roof": "closed",
		"outside": {"type": "RAIN", "temp_f": 45}}), "Roof closed (Rain, 45°F outside)", "closed roof")
	eq(WeatherRoll.date_text({"month": 12, "day": 14}), "Dec 14", "date")


# --- the career --------------------------------------------------------------------

func _manager(stage := CareerData.STAGE_PRO, team_id := "green_bay_blizzard") -> CareerManager:
	var c := CareerData.create("Weather Test", t)
	c.created = 1794983149
	c.weather_seed = 777
	c.stage = stage
	c.team = Progression.team_from(TeamDatabase.team(team_id), stage)
	var m := CareerManager.new(c, t)
	m._start_season(false)
	return m


func test_week_weather_is_stable() -> void:
	var m := _manager()
	var c := m.data
	# A game week late in the season (December in the pros).
	var wk := 0
	for e in c.schedule:
		if str(e.get("type", "")) == "regular" and int(e["week"]) >= 15:
			wk = int(e["week"])
			break
	check(wk > 0, "a late game week")
	c.week = wk
	c.phase = CareerManager.PHASE_WEEK_START
	m.begin_week()
	var w: Dictionary = m.entry()["weather"]
	check(w.has("wind") and w.has("type") and w.has("temp_f"), "wind and weather together: %s" % [w])
	var again := WeatherRoll.for_week(c, m.entry(), t)
	for k in ["type", "temp_f", "zone", "month", "day"]:
		eq(again[k], w[k], "rolling the week again gives the same " + k)
	# Through a save and a load.
	var loaded := CareerData.from_dict(c.to_dict())
	eq(loaded.weather_seed, 777, "weather seed saved")
	eq(WeatherRoll.for_week(loaded, loaded.schedule[wk - 1], t)["temp_f"], w["temp_f"], "same after a reload")
	# The host decides: home at Green Bay, away at the opponent's stadium.
	var e: Dictionary = m.entry()
	var host: Dictionary = c.team if bool(e.get("home", true)) else e["opponent"]
	eq(w["zone"], WeatherRoll.zone_for(host), "the home team's zone")


func test_old_save_gets_a_seed_and_new_weather() -> void:
	var m := _manager()
	var d := m.data.to_dict()
	d.erase("weather_seed")
	var a := CareerData.from_dict(d)
	var b := CareerData.from_dict(d)
	check(a.weather_seed != 0, "a seed from slot + creation time")
	eq(a.weather_seed, b.weather_seed, "the same on every load")
	# This week rolled the old way: upgraded on load, wind kept.
	a.week = 16
	a.phase = CareerManager.PHASE_OUTLOOK
	a.schedule[15]["type"] = "regular"
	a.schedule[15]["weather"] = {"wind": 7.0, "gusty": true, "temp": "snow", "chill": 3}
	var m2 := CareerManager.new(a, t)
	m2._upgrade_week_weather()
	var w: Dictionary = a.schedule[15]["weather"]
	eq(w["wind"], 7.0, "wind kept")
	check(w.has("type") and not w.has("temp") and not w.has("chill"), "the new kind of weather: %s" % [w])


func test_simulated_seasons() -> void:
	var r := WeatherSim.simulate(150, 3)
	eq(WeatherSim.problems(r), PackedStringArray(), "Miami never snows, Buffalo does in December")
	var all: Dictionary = r["all"]
	var clear := float(all["CLEAR"]) / float(all["n"])
	check(clear >= 0.86 and clear <= 0.93, "about 90% of games are clear (%.1f%%)" % (clear * 100.0))
	var heavy := float(all["HEAVY_SNOW"]) / float(all["n"])
	check(heavy > 0.0 and heavy < 0.01, "heavy snow is rare (%.2f%%)" % (heavy * 100.0))


# --- effects -----------------------------------------------------------------------

func _w(type: String, temp: int, roof := "outdoor") -> Dictionary:
	return {"type": type, "temp_f": temp, "zone": "COLD_NORTH", "roof": roof}


func test_cold_costs_distance_steadily() -> void:
	var wt := WeatherTuning.new()
	eq(WeatherEffects.cold_loss(70.0, wt), 0.0, "warm: nothing")
	eq(WeatherEffects.cold_loss(50.0, wt), 0.0, "50°F: nothing")
	eq(WeatherEffects.cold_loss(30.0, wt), 0.05, "30°F: halfway, -5%")
	eq(WeatherEffects.cold_loss(10.0, wt), 0.10, "10°F: -10%")
	eq(WeatherEffects.cold_loss(-15.0, wt), 0.10, "colder: still -10% (max)")
	var prev := 0.0
	for f in range(50, 9, -5):
		var l := WeatherEffects.cold_loss(float(f), wt)
		check(l >= prev, "more loss as it gets colder (%d°F)" % f)
		prev = l
	eq(WeatherEffects.straightness_add(33.0, wt), 0.0, "above freezing: crooked swipes as usual")
	check(WeatherEffects.straightness_add(31.0, wt) > 0.0, "below freezing: punished more")
	eq(WeatherEffects.straightness_add(0.0, wt), wt.freezing_straightness_max, "the most at 10°F and below")


func test_weather_effects_by_type() -> void:
	var wt := WeatherTuning.new()
	var clear := WeatherEffects.compute(_w("CLEAR", 60), wt)
	check(not bool(clear["any"]), "a mild clear day does nothing")
	var rain := WeatherEffects.compute(_w("RAIN", 60), wt)
	eq(rain["distance_loss"], 0.03, "rain -3%")
	check(float(rain["aim_noise_deg"]) > 0.0 and float(rain["slip_chance"]) > 0.0, "rain: aim noise and slips")
	eq(WeatherEffects.compute(_w("LIGHT_SNOW", 60), wt)["distance_loss"], 0.03, "light snow -3%")
	eq(WeatherEffects.compute(_w("MEDIUM_SNOW", 60), wt)["distance_loss"], 0.07, "snow -7%")
	var heavy := WeatherEffects.compute(_w("HEAVY_SNOW", 60), wt)
	eq(heavy["distance_loss"], 0.12, "heavy snow -12%")
	check(float(heavy["slip_chance"]) > float(rain["slip_chance"]), "heavy snow slips more than rain")
	check(float(heavy["aim_noise_deg"]) > float(rain["aim_noise_deg"]), "heavy snow: the most aim noise")
	# Cold + heavy snow: -10% + -12% capped at -20%.
	eq(WeatherEffects.compute(_w("HEAVY_SNOW", 5), wt)["distance_loss"], 0.20, "capped at -20%")
	# Indoors / no location: nothing, however bad it is outside.
	check(not bool(WeatherEffects.compute(_w("HEAVY_SNOW", 5, "dome"), wt)["any"]), "dome")
	check(not bool(WeatherEffects.compute(_w("HEAVY_SNOW", 5, "closed"), wt)["any"]), "closed roof")
	var nowhere := _w("RAIN", 5)
	nowhere["zone"] = ""
	check(not bool(WeatherEffects.compute(nowhere, wt)["any"]), "no location")
	# The perk keeps a share.
	eq(WeatherEffects.compute(_w("MEDIUM_SNOW", 60), wt, 0.25)["distance_loss"], 0.0175, "Cold Weather Kicker keeps 25%")


func _profile_career() -> CareerData:
	var c := CareerData.create("Weather Kick", t)
	c.created = 1794983149
	c.range_physics = true
	c.team = Progression.team_from(TeamDatabase.team("green_bay_blizzard"), CareerData.STAGE_PRO)
	c.set_stat("power", 70.0)
	c.week = 1
	c.schedule = [{"week": 1, "type": "regular", "opponent": {"strength": 50}, "weather": {"wind": 0.0}}]
	return c


func test_profile_uses_weather_range() -> void:
	var c := _profile_career()
	var base := KickProfile.build(c, t, {"weather": _w("CLEAR", 60)})
	var heavy := KickProfile.build(c, t, {"weather": _w("HEAVY_SNOW", 18)})
	var loss := float(WeatherEffects.compute(_w("HEAVY_SNOW", 18))["distance_loss"])
	eq(snappedf(heavy.fg_range, 0.01), snappedf(base.fg_range * (1.0 - loss), 0.01), "range shrinks by the weather loss")
	check(heavy.kickoff_range < base.kickoff_range, "kickoffs too")
	check(heavy.power_mult < base.power_mult, "the ball launches slower")
	eq(heavy.reach_yards(), heavy.max_range_yards(), "a full flick reaches exactly the weather range")
	check(heavy.straightness_penalty_mult > base.straightness_penalty_mult, "below freezing: crooked swipes cost more")
	var m := heavy.to_kick_modifiers()
	check(m.slip_chance > 0.0 and m.slip_hook_accel > 0.0, "slips reach the kick")
	eq(base.to_kick_modifiers().slip_chance, 0.0, "no slips on a clear day")
	# The coach's "are you good?" check reads today's range: a kick at the clear
	# day's max range is past the snowy day's.
	var d := float(base.max_range_yards())
	eq(CoachAsk.band(d, base.fg_range, false, t), CoachAsk.NEAR, "clear: at max range")
	check(CoachAsk.band(d, heavy.fg_range, false, t) != CoachAsk.NEAR, "heavy snow: the same kick is past it")
	eq(CoachAsk.band(float(heavy.max_range_yards()) + 1.0, heavy.fg_range, false, t), CoachAsk.OUTSIDE,
		"heavy snow: a yard past the snowy range is 'outside'")
	# The game uses the week's weather (the schedule), the same numbers.
	c.schedule[0]["weather"] = _w("HEAVY_SNOW", 18)
	eq(KickProfile.build(c, t).fg_range, heavy.fg_range, "this week's weather from the schedule")
	var mgr := CareerManager.new(c, t)
	eq(mgr.profile().fg_range, heavy.fg_range, "CareerManager.profile")


func test_slip_pushes_the_kick_sideways() -> void:
	var kc := KickController.new()
	var kt := KickTuning.new()
	var swipe := Swipe.new()
	swipe.screen_height = 1280.0
	swipe.start = Vector2(360, 1100)
	swipe.end = Vector2(360, 500)
	swipe.points = PackedVector2Array([swipe.start, Vector2(360, 800), swipe.end])
	swipe.duration = 0.15
	swipe.flick_speed_px = 4000.0
	var mods := KickModifiers.new()
	mods.slip_chance = 1.0
	mods.slip_aim_deg = 3.0
	mods.slip_hook_accel = 0.8
	mods.slip_power_loss = 0.05
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var slipped := kc.build_shot(swipe, kt, mods, 0.0, rng)
	var clean := kc.build_shot(swipe, kt, KickModifiers.new(), 0.0, rng)
	check(slipped.slipped != 0, "slipped")
	check(absf(slipped.final_aim_deg - clean.final_aim_deg) >= 1.5, "aim pushed to one side")
	eq(signf(slipped.hook_accel), float(slipped.slipped), "the hook curls the same way")
	check(slipped.power < clean.power, "and costs a little power")
	eq(clean.slipped, 0, "no slip without weather")
	kc.free()


# --- visuals and UI ----------------------------------------------------------------

func test_score_bug_badge() -> void:
	var s := ScoreBugState.new()
	eq(s.weather_badge(), ["", ""], "no weather, nothing shown")
	s.set_weather(_w("HEAVY_SNOW", 18))
	eq(s.weather_badge(), ["snow", "18°F"], "snow")
	s.set_weather(_w("RAIN", 50))
	eq(s.weather_badge()[0], "rain", "rain")
	var night := _w("CLEAR", 40)
	night["night"] = true
	s.set_weather(night)
	eq(s.weather_badge(), ["moon", "40°F"], "a clear night")
	s.set_weather(_w("CLEAR", 70, "dome"))
	eq(s.weather_badge(), ["stadium", "DOME"], "a dome")
	for n in ["sun", "moon", "rain", "snow"]:
		check(BrandIcons.texture(n, Color.WHITE, 24) != null, "icon %s draws" % n)


func test_pre_game_line() -> void:
	var m := _manager()
	var c := m.data
	var e: Dictionary = {}
	for x in c.schedule:
		if str(x.get("type", "")) == "regular":
			e = x
			break
	e["home"] = false
	e["opponent"] = Progression.team_from(TeamDatabase.team("buffalo_bisons"), CareerData.STAGE_PRO)
	e["weather"] = {"wind": 5.0, "type": "HEAVY_SNOW", "temp_f": 18, "zone": "COLD_NORTH", "roof": "outdoor"}
	eq(WeatherRoll.game_line(c, e, t), "@ Buffalo  —  Heavy Snow, 18°F", "away, rolled")
	e["home"] = true
	e.erase("weather")
	var line := WeatherRoll.game_line(c, e, t)
	check(line.begins_with("Green Bay  —  "), "home, forecast from the seed: %s" % line)
	eq(line, WeatherRoll.game_line(c, e, t), "the forecast is the same every time")
	eq(WeatherRoll.game_line(c, {"type": "bye"}, t), "", "bye: no line")


func _visuals(w: Dictionary, progress: float, q: VisualQuality) -> Dictionary:
	var field := FieldBuilder.new()
	field._field_mat = ShaderMaterial.new()
	var cam := Node3D.new()
	var v := WeatherVisuals.new()
	v.weather = w
	v.game_progress = progress
	v.build(cam, field, q)
	var out := {"particles": v.precipitation.amount if v.precipitation != null else 0,
		"breath": v.breath != null, "cover": v.snow_cover,
		"shader_cover": field._field_mat.get_shader_parameter("snow_cover")}
	v.free()
	cam.free()
	field.free()
	return out


func test_weather_visuals() -> void:
	var wt := WeatherTuning.get_default()
	var high := VisualQuality.make(VisualQuality.HIGH)
	var low := VisualQuality.make(VisualQuality.LOW)
	var heavy_hi := _visuals(_w("HEAVY_SNOW", 18), 1.0, high)
	var heavy_lo := _visuals(_w("HEAVY_SNOW", 18), 1.0, low)
	eq(heavy_hi["particles"], wt.particles_high, "heavy snow, HIGH: every particle")
	eq(heavy_lo["particles"], wt.particles_low, "heavy snow, LOW: fewer")
	check(int(_visuals(_w("LIGHT_SNOW", 30), 0.5, high)["particles"]) < int(heavy_hi["particles"]) / 2,
		"light snow: far fewer than heavy")
	check(int(_visuals(_w("RAIN", 50), 0.5, high)["particles"]) > 0, "rain falls")
	eq(_visuals(_w("CLEAR", 60), 0.5, high)["particles"], 0, "clear: nothing falls")
	eq(heavy_hi["cover"], wt.heavy_snow_cover, "heavy snow: full cover at the end")
	eq(heavy_hi["shader_cover"], wt.heavy_snow_cover, "set on the field shader")
	eq(_visuals(_w("HEAVY_SNOW", 18), 0.0, high)["cover"], 0.0, "no snow on the field at kickoff")
	eq(_visuals(_w("MEDIUM_SNOW", 25), 0.5, high)["cover"], wt.medium_snow_cover * 0.5, "medium snow: half way")
	eq(_visuals(_w("LIGHT_SNOW", 25), 1.0, high)["cover"], 0.0, "light snow doesn't stick")
	check(bool(heavy_hi["breath"]), "breath at 18°F")
	check(not bool(_visuals(_w("RAIN", 50), 0.5, high)["breath"]), "no breath at 50°F")
	var dome := _visuals(_w("HEAVY_SNOW", 18, "dome"), 1.0, high)
	check(int(dome["particles"]) == 0 and not bool(dome["breath"]) and float(dome["cover"]) == 0.0, "a dome: nothing")
	var off := VisualQuality.make(VisualQuality.HIGH, {VisualQuality.WEATHER: false})
	var o := _visuals(_w("HEAVY_SNOW", 18), 1.0, off)
	check(int(o["particles"]) == 0 and not bool(o["breath"]), "Weather Effects off: no particles or breath")
	eq(o["cover"], wt.heavy_snow_cover, "the snow on the field stays (free)")


# --- stats and modes ---------------------------------------------------------------

func _report(made: bool, yards: int, w: Dictionary, kind := KickSituation.KickType.FIELD_GOAL) -> KickReport:
	var s := KickSituation.new()
	s.distance_yards = yards
	s.kick_type = kind
	var r := KickReport.create(KickResult.Outcome.GOOD if made else KickResult.Outcome.SHORT, s, 0.0, &"career")
	r.set_weather(w)
	return r


func test_stats_by_condition() -> void:
	var k := KickStats.new()
	k.record_kick(_report(true, 41, _w("RAIN", 50)))
	k.record_kick(_report(false, 48, _w("RAIN", 50)))
	k.record_kick(_report(true, 44, _w("HEAVY_SNOW", 18)))
	k.record_kick(_report(true, 38, _w("LIGHT_SNOW", 30)))
	k.record_kick(_report(false, 52, _w("MEDIUM_SNOW", 25)))
	k.record_kick(_report(true, 30, _w("CLEAR", 15)))
	k.record_kick(_report(true, 55, _w("CLEAR", 60)))
	k.record_kick(_report(true, 20, _w("RAIN", 50), KickSituation.KickType.EXTRA_POINT))
	k.record_kick(_report(true, 60, _w("HEAVY_SNOW", 10, "dome")))
	eq([k.rain_made, k.rain_att], [1, 2], "rain: field goals only")
	eq([k.snow_made, k.snow_att], [2, 3], "snow: every kind")
	eq([k.freezing_made, k.freezing_att], [3, 4], "below 32°F (clear 15°F counts)")
	eq(k.longest_snow_make_yards, 44, "longest FG in snow")
	var back := KickStats.new()
	back.from_dict(k.to_dict())
	eq(back.to_dict(), k.to_dict(), "saved and loaded")
	var old := KickStats.new()
	old.from_dict({"attempts": 5, "makes": 3})
	eq(old.snow_att, 0, "old stats files: zero")


func test_daily_weather_is_fixed_for_the_day() -> void:
	var tune := DailyTuning.new()
	var seen := {}
	for day in range(20000, 20400):
		var sc := DailyScenario.generate(day, 1, tune)
		var a := DailyScenario.sky(sc)
		eq(DailyScenario.sky(DailyScenario.generate(day, 3, tune)), a, "every tier sees the same weather")
		seen[a["type"]] = true
		if str(sc["weather"]) == "snow":
			eq(a["type"], "MEDIUM_SNOW", "snow")
		if str(sc["weather"]) == "rain":
			eq(a["type"], "RAIN", "rain")
	check(seen.has("RAIN") and seen.has("CLEAR"), "rain and clear days: %s" % [seen.keys()])
	var forced := DailyScenario.sky({"weather": "clear", "day": 20000, "sky": {"type": "HEAVY_SNOW", "temp_f": 12}})
	eq([forced["type"], forced["temp_f"]], ["HEAVY_SNOW", 12], "a scenario can set its own weather")


func test_practice_and_challenge_have_no_weather() -> void:
	var s := KickSituation.new()
	var r := KickReport.create(KickResult.Outcome.GOOD, s, 0.0, &"challenge")
	r.set_weather({})
	eq(r.weather_type, "", "no weather")
	eq(KickModifiers.new().slip_chance, 0.0, "no slips")


func test_miami_never_freezes() -> void:
	var miami := WeatherRoll.location(TeamDatabase.team("miami_sharks"))
	eq(miami["temp_floor"], 45.0, "Miami's floor from the data")
	check(is_inf(float(WeatherRoll.location(TeamDatabase.team("miami_valley_university"))["temp_floor"])),
		"Miami Valley (Oxford, OH) has no floor")
	eq(WeatherRoll.location(TeamDatabase.team("miami_atlantic_university"))["temp_floor"], 45.0,
		"Miami, FL colleges too")
	var coldest := 999
	var gulf_cold := 999
	for s in 4000:
		for d in ["12-20", "01-10", "01-25", "02-05"]:
			coldest = mini(coldest, int(WeatherRoll.roll(s, 1, 1, miami, _sday(d), true)["temp_f"]))
			gulf_cold = mini(gulf_cold, int(WeatherRoll.roll(s, 1, 1, _loc("SOUTHEAST_GULF"), _sday(d), true)["temp_f"]))
	check(coldest >= 45, "Miami: never below 45°F (coldest %d)" % coldest)
	check(gulf_cold < 32, "the rest of the zone can still freeze (coldest %d)" % gulf_cold)
	# Same seed, same draws: a floor never changes the sky.
	for s in 200:
		eq(WeatherRoll.roll(s, 2, 9, miami, _sday("01-10"), false)["type"],
			WeatherRoll.roll(s, 2, 9, _loc("SOUTHEAST_GULF", "outdoor", "miami_sharks"), _sday("01-10"), false)["type"],
			"the floor only lifts the temperature")


# --- wind --------------------------------------------------------------------------

func test_wind_push_curve() -> void:
	var kt := KickTuning.new()
	eq(Wind.push_mph(0.0, kt), 0.0, "calm: no push")
	eq(Wind.push_mph(10.0, kt), 10.0 * kt.wind_push_scale, "a breeze: straight scale")
	eq(Wind.push_mph(-10.0, kt), -10.0 * kt.wind_push_scale, "signed")
	var per_mph_low := Wind.push_mph(15.0, kt) - Wind.push_mph(14.0, kt)
	var per_mph_high := Wind.push_mph(25.0, kt) - Wind.push_mph(24.0, kt)
	check(per_mph_high > per_mph_low * 1.5, "above 15 mph each mph pushes much harder (%.2f vs %.2f)" % [per_mph_high, per_mph_low])
	var prev := 0.0
	for m in range(1, 70):
		var p := Wind.push_mph(float(m), kt)
		check(p > prev, "more wind always pushes more (%d mph)" % m)
		prev = p
	check(Wind.push_mph(200.0, kt) <= kt.wind_push_ceiling_mph, "never past the ceiling")
	# Rain / snow: more above 20 mph, nothing extra below it.
	var wet := KickModifiers.new()
	wet.wet_wind_extra = 0.5
	wet.wet_wind_from_mph = 20.0
	eq(Wind.push_mph(18.0, kt, wet), Wind.push_mph(18.0, kt), "wet below 20 mph: the same")
	check(Wind.push_mph(30.0, kt, wet) > Wind.push_mph(30.0, kt) + 3.0, "wet at 30 mph: pushes harder")
	# A 55 mph blizzard on a weak kicker still leaves a perfect 30-yarder makeable:
	# the push stays under the ceiling (about 18-19 degrees of aim, max 20).
	wet.wind_mult = 1.3
	check(Wind.push_mph(55.0 + 22.0, kt, wet) <= kt.wind_push_ceiling_mph, "gale + gust: capped")


func test_wind_roll_by_weather() -> void:
	var counts := {}
	var over_35 := {}
	var top := {}
	for type in WeatherRoll.TYPES:
		var n15 := 0
		over_35[type] = 0
		top[type] = 0.0
		for i in 5000:
			var mph := WeatherRoll.roll_wind(type, float(i % 100) / 100.0 + 0.005, fmod(i * 0.61803398875, 1.0))
			if mph > 15.0:
				n15 += 1
			if mph > 35.0:
				over_35[type] += 1
			top[type] = maxf(top[type], mph)
		counts[type] = n15
	for type in WeatherRoll.TYPES:
		if type != WeatherRoll.HEAVY_SNOW:
			eq(over_35[type], 0, type + ": never over 35 mph")
	check(int(over_35[WeatherRoll.HEAVY_SNOW]) > 0, "heavy snow can blow past 35")
	check(float(over_35[WeatherRoll.HEAVY_SNOW]) / 5000.0 < 0.05, "even then it's rare (%d / 5000)" % over_35[WeatherRoll.HEAVY_SNOW])
	check(float(top[WeatherRoll.HEAVY_SNOW]) <= 55.0 and float(top[WeatherRoll.HEAVY_SNOW]) >= 50.0, "up to 55 mph (%s)" % top[WeatherRoll.HEAVY_SNOW])
	check(int(counts[WeatherRoll.CLEAR]) < int(counts[WeatherRoll.HEAVY_SNOW]), "storms are windier than clear days")
	# Seeded with the rest of the weather; a dome has none.
	var a := WeatherRoll.roll(9, 2, 14, _loc("COLD_NORTH"), _sday("12-20"), false)
	eq(WeatherRoll.roll(9, 2, 14, _loc("COLD_NORTH"), _sday("12-20"), false)["wind"], a["wind"], "same seed, same wind")
	for s in 100:
		eq(WeatherRoll.roll(s, 1, 1, _loc("COLD_NORTH", "dome"), _sday("01-05"), false)["wind"], 0.0, "dome: no wind")


func test_strong_wind_outlook_and_line() -> void:
	var c := _profile_career()
	var w := _w("RAIN", 50)
	w["wind"] = 26.0
	var p := KickProfile.build(c, t, {"weather": w})
	check(_has_line(p, "Strong wind, 26 mph", "wet ball"), "Outlook warns: %s" % [p.outlook])
	check(p.to_kick_modifiers().wet_wind_extra > 0.0, "rain: the wet-ball wind extra reaches the kick")
	w["type"] = "CLEAR"
	eq(KickProfile.build(c, t, {"weather": w}).to_kick_modifiers().wet_wind_extra, 0.0, "clear: no extra")
	w["wind"] = 8.0
	check(not _has_line(KickProfile.build(c, t, {"weather": w}), "wind", ""), "a breeze: no warning")


func _has_line(p: KickProfile, label: String, detail: String) -> bool:
	for l in p.outlook:
		if str(l["label"]).contains(label) and str(l["detail"]).contains(detail):
			return true
	return false


## The balance simulator's careers take their weather from the run's seed
## (tools/career_sim.gd _new_career): the same seed gives the same weather, so
## the same report; before, CareerData.create's unseeded randi() changed it
## every run.
func test_career_sim_weather_follows_its_seed() -> void:
	var seeds := []
	for run in 2:
		var sim: Node = preload("res://tools/career_sim.gd").new()
		sim._rng.seed = 1
		seeds.append([sim._new_career(1).weather_seed, sim._new_career(2).weather_seed])
		sim.free()
	eq(seeds[0], seeds[1], "same run seed: same weather for each career")
	check(seeds[0][0] != seeds[0][1], "careers in one run get their own weather")
	var other: Node = preload("res://tools/career_sim.gd").new()
	other._rng.seed = 2
	check(other._new_career(1).weather_seed != seeds[0][0], "another run seed: other weather")
	other.free()
