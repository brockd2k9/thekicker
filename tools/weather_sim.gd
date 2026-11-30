extends Node
## Weather simulator (dev tool, not part of the game). Rolls the real Career
## weather (WeatherRoll + data/weather_zones.json) for many seasons and prints
## how often each kind of weather happens, by climate zone and month, plus a
## few spotlight teams (Miami: never snow; Buffalo in December: snow).
##
##   godot --headless --path . res://tools/weather_sim.tscn
##   godot --headless --path . res://tools/weather_sim.tscn -- seasons=2000 seed=7
##
## Each simulated season is a different career (its own weather seed). Every
## season rolls every high school and pro team's home games and the home games
## of COLLEGE_SAMPLE colleges, for a full schedule: the regular season plus
## every postseason week (as if every team made a deep run), so late-season
## months are well covered. Exit code 1 if Miami ever gets snow or Buffalo
## never does in December, or if Miami ever freezes.

const COLLEGE_SAMPLE := 40
## Regular weeks (games + bye) and postseason games per level.
const SEASONS := {
	"high_school": {"regular": 11, "post": 5, "conference": false},
	"college": {"regular": 13, "post": 2, "conference": true},
	"pro": {"regular": 18, "post": 4, "conference": false},
}
const SPOTLIGHT := ["miami_sharks", "buffalo_bisons", "green_bay_blizzard", "seattle_thunder",
	"arizona_scorpions", "hoboken_hs"]


func _ready() -> void:
	var seasons := 10000
	var seed := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seasons="):
			seasons = int(a.substr(8))
		elif a.begins_with("seed="):
			seed = int(a.substr(5))
	var t0 := Time.get_ticks_msec()
	var r := simulate(seasons, seed)
	print(report(r, seasons))
	print("(%d games in %.1f s)" % [int(r["games"]), (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(0 if problems(r).is_empty() else 1)


## A full season's schedule entries for a level (WeatherRoll.season_day_for).
static func schedule(level: String) -> Array:
	var s: Dictionary = SEASONS[level]
	var out: Array = []
	for w in range(1, int(s["regular"]) + 1):
		out.append({"week": w, "type": "regular"})
	if bool(s["conference"]):
		out.append({"week": out.size() + 1, "type": "playoff", "postseason": "conference", "final": false})
	for i in int(s["post"]):
		out.append({"week": out.size() + 1, "type": "playoff", "postseason": "playoff", "round": i,
			"final": i == int(s["post"]) - 1})
	return out


## Rolls `seasons` seasons. Returns {games, zones: {zone: {month: counts}},
## teams: {id: {month: counts}}, levels: {level: counts}, all: counts}; counts =
## {n, CLEAR, RAIN, LIGHT_SNOW, MEDIUM_SNOW, HEAVY_SNOW, temp_sum, freezing}.
static func simulate(seasons: int, seed: int) -> Dictionary:
	var t := CareerTuning.get_default()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var where := {}  # id -> WeatherRoll.location
	var level_teams := {}
	for lv in TeamDatabase.LEVELS:
		level_teams[lv] = []
		for team in TeamDatabase.teams(lv):
			where[team["id"]] = WeatherRoll.location(team)
			level_teams[lv].append(team["id"])
	var days := {}
	for lv in SEASONS:
		var sch := schedule(lv)
		days[lv] = []
		for e in sch:
			days[lv].append(WeatherRoll.season_day_for(lv, sch, e))
	var out := {"games": 0, "zones": {}, "teams": {}, "levels": {}, "all": _counts(), "wind": {}}
	for season in range(1, seasons + 1):
		var career_seed := rng.randi()
		for lv in SEASONS:
			var ids: Array = level_teams[lv]
			if lv == "college":
				var pick: Array = []
				for i in COLLEGE_SAMPLE:
					pick.append(ids[rng.randi_range(0, ids.size() - 1)])
				ids = pick
			var stage: String = lv
			for id in ids:
				var loc: Dictionary = where[id]
				for wi in (days[lv] as Array).size():
					var week := wi + 1
					var night := Stadiums.night_game(stage, season, week, str(id), t)
					var w := WeatherRoll.roll(career_seed, season, week, loc, int(days[lv][wi]), night)
					_add(out, lv, str(id), w)
	return out


static func _counts() -> Dictionary:
	var c := {"n": 0, "temp_sum": 0.0, "freezing": 0}
	for k in WeatherRoll.TYPES:
		c[k] = 0
	return c


static func _bump(c: Dictionary, w: Dictionary) -> void:
	c["n"] = int(c["n"]) + 1
	c[w["type"]] = int(c[w["type"]]) + 1
	c["temp_sum"] = float(c["temp_sum"]) + float(w["temp_f"])
	if int(w["temp_f"]) < 32:
		c["freezing"] = int(c["freezing"]) + 1


static func _add(out: Dictionary, level: String, id: String, w: Dictionary) -> void:
	out["games"] = int(out["games"]) + 1
	var zone := str(w["zone"]) if str(w["zone"]) != "" else "(no location)"
	if WeatherRoll.indoors(w):
		zone = "(indoors)"
	var m := int(w["month"])
	for pair in [[out["zones"], zone], [out["teams"], id]]:
		var table: Dictionary = pair[0]
		if pair[1] == id and not (id in SPOTLIGHT):
			continue
		if not table.has(pair[1]):
			table[pair[1]] = {}
		if not table[pair[1]].has(m):
			table[pair[1]][m] = _counts()
		_bump(table[pair[1]][m], w)
	if not out["levels"].has(level):
		out["levels"][level] = _counts()
	_bump(out["levels"][level], w)
	_bump(out["all"], w)
	# Wind by weather type: games over 15 / 20 / 35 mph, the strongest.
	var wt := str(w["type"])
	if not out["wind"].has(wt):
		out["wind"][wt] = {"n": 0, "over_15": 0, "over_20": 0, "over_35": 0, "max": 0.0}
	var ws: Dictionary = out["wind"][wt]
	var mph := absf(float(w.get("wind", 0.0)))
	ws["n"] = int(ws["n"]) + 1
	for cut in [15, 20, 35]:
		if mph > cut:
			ws["over_%d" % cut] = int(ws["over_%d" % cut]) + 1
	ws["max"] = maxf(float(ws["max"]), mph)


static func _row(name: String, c: Dictionary) -> String:
	var n := maxf(float(c["n"]), 1.0)
	var pct := func(k: String) -> String: return "%5.1f" % (100.0 * float(c[k]) / n)
	return "| %s | %d | %s | %s | %s | %s | %s | %4.0f | %s |" % [name, int(c["n"]), pct.call("CLEAR"),
		pct.call("RAIN"), pct.call("LIGHT_SNOW"), pct.call("MEDIUM_SNOW"), pct.call("HEAVY_SNOW"),
		float(c["temp_sum"]) / n, pct.call("freezing")]


const HEADER := "| %s | games | clear %% | rain %% | light snow %% | snow %% | heavy snow %% | avg °F | below 32°F %% |\n|---|---|---|---|---|---|---|---|---|"
const MONTH_ORDER := [8, 9, 10, 11, 12, 1, 2]


static func report(r: Dictionary, seasons: int) -> String:
	var out := PackedStringArray()
	out.append("# Weather simulation: %d seasons, %d games\n" % [seasons, int(r["games"])])
	out.append("## Overall\n")
	out.append(HEADER % "level")
	for lv in r["levels"]:
		out.append(_row(lv, r["levels"][lv]))
	out.append(_row("**all**", r["all"]))
	for section in [["Zones", r["zones"]], ["Spotlight teams", r["teams"]]]:
		out.append("\n## %s by month" % section[0])
		var names: Array = (section[1] as Dictionary).keys()
		names.sort()
		for name in names:
			out.append("\n### %s\n" % name)
			out.append(HEADER % "month")
			for m in MONTH_ORDER:
				if (section[1][name] as Dictionary).has(m):
					out.append(_row(WeatherRoll.MONTH_NAMES[m], section[1][name][m]))
	out.append("\n## Wind by weather type\n")
	out.append("| weather | games | over 15 mph % | over 20 mph % | over 35 mph % | strongest |\n|---|---|---|---|---|---|")
	for type in WeatherRoll.TYPES:
		if r["wind"].has(type):
			var ws: Dictionary = r["wind"][type]
			var n := maxf(float(ws["n"]), 1.0)
			out.append("| %s | %d | %.1f | %.1f | %.3f | %d |" % [type, int(ws["n"]), 100.0 * float(ws["over_15"]) / n,
				100.0 * float(ws["over_20"]) / n, 100.0 * float(ws["over_35"]) / n, int(ws["max"])])
	var p := problems(r)
	out.append("\n## Checks\n")
	out.append("- Miami snow games: %d" % _snow(r["teams"].get("miami_sharks", {}), []))
	out.append("- Miami games below 32°F: %d" % _freezing(r["teams"].get("miami_sharks", {})))
	out.append("- Buffalo December snow games: %d" % _snow(r["teams"].get("buffalo_bisons", {}), [12]))
	for zone in ["SOUTHEAST_GULF", "SOUTHWEST_DESERT", "CALIFORNIA"]:
		out.append("- %s snow games: %d" % [zone, _snow(r["zones"].get(zone, {}), [])])
	out.append("- overall clear: %.1f%%" % (100.0 * float(r["all"]["CLEAR"]) / maxf(float(r["all"]["n"]), 1.0)))
	out.append("RESULT: " + ("OK" if p.is_empty() else "PROBLEMS: " + ", ".join(p)))
	return "\n".join(out)


## Snow games in a {month: counts} table (months: [] = all).
static func _snow(table: Dictionary, months: Array) -> int:
	var n := 0
	for m in table:
		if months.is_empty() or m in months:
			for k in WeatherRoll.SNOW:
				n += int(table[m][k])
	return n


## Games below 32°F in a {month: counts} table.
static func _freezing(table: Dictionary) -> int:
	var n := 0
	for m in table:
		n += int(table[m]["freezing"])
	return n


## What's wrong with a simulation (empty = fine).
static func problems(r: Dictionary) -> PackedStringArray:
	var p := PackedStringArray()
	if _snow(r["teams"].get("miami_sharks", {}), []) > 0:
		p.append("Miami got snow")
	if _freezing(r["teams"].get("miami_sharks", {})) > 0:
		p.append("Miami froze")
	if _snow(r["teams"].get("buffalo_bisons", {}), [12]) == 0:
		p.append("Buffalo never got snow in December")
	for zone in ["SOUTHEAST_GULF", "SOUTHWEST_DESERT", "CALIFORNIA"]:
		if _snow(r["zones"].get(zone, {}), []) > 0:
			p.append(zone + " got snow")
	for type in r.get("wind", {}):
		var ws: Dictionary = r["wind"][type]
		if type != WeatherRoll.HEAVY_SNOW and int(ws["over_35"]) > 0:
			p.append(type + " wind over 35 mph")
		if float(ws["max"]) > 55.0:
			p.append(type + " wind over 55 mph")
	return p
