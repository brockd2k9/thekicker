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
	check(north_dec > 300 and north_dec < 800, "the cold north in December: often snow (%d / 2000)" % north_dec)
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
	check(clear >= 0.70 and clear <= 0.82, "most games are clear (%.1f%%)" % (clear * 100.0))
	var heavy := float(all["HEAVY_SNOW"]) / float(all["n"])
	check(heavy > 0.0 and heavy < 0.01, "heavy snow is rare (%.2f%%)" % (heavy * 100.0))
