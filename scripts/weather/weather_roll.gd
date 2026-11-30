class_name WeatherRoll
extends RefCounted
## Career Mode weather: what the sky does at a game, from WHERE the home team
## plays and WHEN (the career week as a calendar date). Every chance and
## temperature is data (data/weather_zones.json); what the weather does to a
## kick is WeatherEffects (tuning/weather_tuning.tres).
##
## A game's weather is a plain Dictionary, saved on its schedule entry
## (schedule[i]["weather"], next to the wind):
##   type     CLEAR / RAIN / LIGHT_SNOW / MEDIUM_SNOW / HEAVY_SNOW
##   temp_f   game-time temperature (deg F, whole degrees)
##   zone     the climate zone ("" = the home team has no location: no weather)
##   roof     outdoor / dome / open / closed (a retractable roof)
##   outside  {type, temp_f} when a roof is closed (what it's doing outside)
##   month, day   the game's calendar date
##   night    a night game (colder)
##   wind     signed crosswind (mph, + = toward the kicker's right) and
##   gusty    gusts on top (data "wind": by weather type; only heavy snow
##            can go past 35 mph, up to 55; domes / closed roofs: 0)
##
## The roll is seeded from the career's weather_seed + season + week + the
## home team, never from a live random number: a reload, a replay or a second
## look at the same week always gets the same weather.
##
## Calendar (data "calendar"): regular week N = start + (N - 1) * 7 days
## (byes count as weeks). Postseason games follow the regular season a week
## apart (a conference title game first), from "postseason_start" when it is
## later (college bowls in late December), "spacing_days" apart, the final
## another "final_extra_days" later (the pro title game's off week).

const DATA := "res://data/weather_zones.json"

const CLEAR := "CLEAR"
const RAIN := "RAIN"
const LIGHT_SNOW := "LIGHT_SNOW"
const MEDIUM_SNOW := "MEDIUM_SNOW"
const HEAVY_SNOW := "HEAVY_SNOW"
## Roll order (CLEAR takes whatever chance is left).
const TYPES := [CLEAR, RAIN, LIGHT_SNOW, MEDIUM_SNOW, HEAVY_SNOW]
const SNOW := [LIGHT_SNOW, MEDIUM_SNOW, HEAVY_SNOW]
const LABELS := {CLEAR: "Clear", RAIN: "Rain", LIGHT_SNOW: "Light Snow", MEDIUM_SNOW: "Snow",
	HEAVY_SNOW: "Heavy Snow"}

## Days in each month of a season, August first (no leap years: weather only).
const MONTHS := [8, 9, 10, 11, 12, 1, 2, 3, 4, 5, 6, 7]
const MONTH_DAYS := [31, 30, 31, 30, 31, 31, 28, 31, 30, 31, 30, 31]
const MONTH_NAMES := ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## Debug (Career Debug screen): when not empty, every roll returns this
## ({type, temp_f}) instead, marked "forced". Never saved.
static var forced: Dictionary = {}

static var _data: Dictionary = {}


## data/weather_zones.json (cached). Tests may swap it with set_data().
static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) \
			if FileAccess.file_exists(DATA) else null
		_data = v if v is Dictionary else {}
	return _data


static func set_data(d: Dictionary) -> void:
	_data = d


# --- where ----------------------------------------------------------------------------

## The team record that has the location: the team database's (by id) when
## the team is there, else the dictionary itself.
static func _located(team: Dictionary) -> Dictionary:
	var id := str(team.get("id", ""))
	if id != "" and TeamDatabase.has_team(id):
		return TeamDatabase.team(id)
	return team


## Climate zone of a team's home stadium ("" = no state, or a state with no zone).
static func zone_for(team: Dictionary) -> String:
	var t := _located(team)
	var state := str(t.get("state", "")).strip_edges().to_upper()
	if state == "":
		return ""
	var city_key := "%s|%s" % [state, str(t.get("city", t.get("town", ""))).strip_edges()]
	var cities: Dictionary = data().get("cities", {})
	if cities.has(city_key):
		return str(cities[city_key])
	return str(data().get("states", {}).get(state, ""))


## outdoor / dome / retractable (blank = outdoor).
static func roof_for(team: Dictionary) -> String:
	var r := str(_located(team).get("roof", ""))
	return r if r in ["outdoor", "dome", "retractable"] else "outdoor"


# --- when -----------------------------------------------------------------------------

## "MM-DD" -> days since August 1 (Aug 1 = 0, Jan 1 = 153). -1 for "".
static func season_day(mmdd: String) -> int:
	var p := mmdd.split("-")
	if p.size() != 2:
		return -1
	var m := int(p[0])
	var d := int(p[1])
	var i := MONTHS.find(m)
	if i < 0:
		return -1
	var n := 0
	for k in i:
		n += int(MONTH_DAYS[k])
	return n + clampi(d, 1, int(MONTH_DAYS[i])) - 1


## Days since August 1 -> Vector2i(month, day). Past July it wraps around.
static func date_of(sday: int) -> Vector2i:
	var n := posmod(sday, 365)
	for i in MONTHS.size():
		if n < int(MONTH_DAYS[i]):
			return Vector2i(int(MONTHS[i]), n + 1)
		n -= int(MONTH_DAYS[i])
	return Vector2i(7, 31)


## The calendar row for a stage (free agents play on the pro calendar).
static func calendar(stage: String) -> Dictionary:
	var cal: Dictionary = data().get("calendar", {})
	var key := "pro" if stage == "free_agent" else stage
	return cal.get(key, cal.get("pro", {"start": "09-08", "spacing_days": 7}))


## The game's date as days since August 1. e: a schedule entry; schedule:
## the season so far (postseason games are counted in order).
static func season_day_for(stage: String, schedule: Array, e: Dictionary) -> int:
	var cal := calendar(stage)
	var start := maxi(season_day(str(cal.get("start", "09-08"))), 0)
	var week := int(e.get("week", 1))
	if not Postseason.is_postseason(e):
		return start + (week - 1) * 7
	var regular := 0
	var has_conf := false
	var k := 0
	for s in schedule:
		if not Postseason.is_postseason(s):
			regular += 1
		elif str(s.get("postseason", "")) == "conference":
			has_conf = true
		elif int(s.get("week", 0)) < week:
			k += 1
	var last := start + (regular - 1) * 7
	if str(e.get("postseason", "")) == "conference":
		return last + 7
	var base := last + 7 * (2 if has_conf else 1)
	var ps := season_day(str(cal.get("postseason_start", "")))
	if ps >= 0:
		base = maxi(base, ps)
	var d := base + k * int(cal.get("spacing_days", 7))
	if bool(e.get("final", false)):
		d += int(cal.get("final_extra_days", 0))
	return d


# --- the roll -------------------------------------------------------------------------

## This week's game weather for a career (schedule entry e, usually
## CareerManager.entry()). The host is the home team (the opponent on the road).
static func for_week(c: CareerData, e: Dictionary, t: CareerTuning) -> Dictionary:
	var opp: Dictionary = e.get("opponent", {}) if e.get("opponent") is Dictionary else {}
	var home := bool(e.get("home", true)) or opp.is_empty()
	var host: Dictionary = c.team if home else opp
	var sday := season_day_for(c.stage, c.schedule, e)
	var night := Stadiums.night_game(c.stage, c.season, int(e.get("week", c.week)),
		str(c.team.get("id", "")) + "|" + str(opp.get("id", "")), t)
	return roll(c.weather_seed, c.season, int(e.get("week", c.week)), location(host), sday, night)


## Where a team plays its home games: {key (its id), zone, roof, temp_floor}.
static func location(team: Dictionary) -> Dictionary:
	return {"key": str(team.get("id", team.get("name", ""))), "zone": zone_for(team), "roof": roof_for(team),
		"temp_floor": temp_floor_for(team)}


## The coldest game-time temperature a team's city can roll (data
## "temp_floors", "ST|City" -> °F), or -INF when it has none.
static func temp_floor_for(team: Dictionary) -> float:
	var t := _located(team)
	var key := "%s|%s" % [str(t.get("state", "")).strip_edges().to_upper(),
		str(t.get("city", t.get("town", ""))).strip_edges()]
	var floors: Dictionary = data().get("temp_floors", {})
	return float(floors[key]) if floors.has(key) else -INF


## The weather for one game. seed: the career's weather_seed; where: the home
## team's location(); sday: days since August 1; night: a night game.
static func roll(seed: int, season: int, week: int, where: Dictionary, sday: int, night: bool) -> Dictionary:
	var date := date_of(sday)
	var out := {"type": CLEAR, "temp_f": 0, "zone": "", "roof": str(where.get("roof", "outdoor")), "month": date.x,
		"day": date.y, "night": night}
	if not forced.is_empty():
		out["type"] = str(forced.get("type", CLEAR))
		out["temp_f"] = int(forced.get("temp_f", 60))
		out["zone"] = str(forced.get("zone", "debug"))
		out["roof"] = "outdoor"
		out["wind"] = float(forced.get("wind", 0.0))
		out["gusty"] = absf(float(out["wind"])) >= 10.0
		out["forced"] = true
		return out
	var d := data()
	var zone := str(where.get("zone", ""))
	var z: Dictionary = d.get("zones", {}).get(zone, {})
	var row: Dictionary = z.get("months", {}).get(str(date.x), {})
	if row.is_empty():
		# No location (or a month the zone doesn't list): mild and clear, no effect.
		out["temp_f"] = int(d.get("roof", {}).get("indoor_temp_f", 70))
		return out
	out["zone"] = zone
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("weather|%d|%d|%d|%s" % [seed, season, week, str(where.get("key", ""))])
	# 1. The sky. Before the zone's first snow date, snow chances go to CLEAR.
	var snow_from := season_day(str(z.get("snow_from", "")))
	var snow_ok := snow_from >= 0 and sday >= snow_from
	var u := rng.randf()
	var type := CLEAR
	var acc := 0.0
	for k in TYPES:
		if k == CLEAR or (k in SNOW and not snow_ok):
			continue
		acc += float(row.get(k, 0.0))
		if u < acc:
			type = k
			break
	# 2. The temperature: the zone's average for the month, its spread, colder
	# at night; snow needs it cold enough, rain warm enough.
	var temp := float(row.get("temp_f", 60.0)) + rng.randfn(0.0, float(row.get("temp_sd", 6.0)))
	if night:
		temp += float(d.get("night_temp_offset_f", -6.0))
	var snow_max := float(d.get("snow_max_temp_f", 33.0))
	var rain_min := float(d.get("rain_min_temp_f", 34.0))
	var slack := rng.randf()  # drawn every roll, so the sequence never shifts
	if type in SNOW and temp > snow_max:
		temp = snow_max - slack * (8.0 + 4.0 * SNOW.find(type))
	elif type == RAIN and temp < rain_min:
		temp = rain_min + slack * 6.0
	out["type"] = type
	# A city that never gets that cold (Miami): its floor. Rain stays rain;
	# snow can't happen in a zone warm enough to need a floor.
	temp = maxf(temp, float(where.get("temp_floor", -INF)))
	out["temp_f"] = roundi(temp)
	# 3. The wind (drawn after the sky and temperature, so those never change).
	var wind := roll_wind(type, rng.randf(), rng.randf())
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var wrow: Dictionary = d.get("wind", {}).get(type, {})
	out["wind"] = wind * side
	out["gusty"] = wind >= 1.0 and rng.randf() < float(wrow.get("gust_chance", 0.3)) + wind * 0.01
	# 3. Roofs. A dome never has weather; a retractable roof closes for rain,
	# snow or cold, and the game is played indoors.
	var roof: Dictionary = d.get("roof", {})
	var indoor := int(roof.get("indoor_temp_f", 70))
	match str(out["roof"]):
		"dome":
			out["outside"] = {"type": type, "temp_f": out["temp_f"]}
			out["type"] = CLEAR
			out["temp_f"] = indoor
		"retractable":
			if type != CLEAR or float(out["temp_f"]) < float(roof.get("close_below_f", 40.0)):
				out["outside"] = {"type": type, "temp_f": out["temp_f"]}
				out["roof"] = "closed"
				out["type"] = CLEAR
				out["temp_f"] = indoor
			else:
				out["roof"] = "open"
	if indoors(out):  # a dome or a closed roof: no wind either
		out["wind"] = 0.0
		out["gusty"] = false
	return out


## The debug override as a game's weather ({} when off).
static func forced_weather() -> Dictionary:
	if forced.is_empty():
		return {}
	return {"type": str(forced.get("type", CLEAR)), "temp_f": int(forced.get("temp_f", 60)),
		"zone": "debug", "roof": "outdoor", "forced": true, "wind": float(forced.get("wind", 0.0)),
		"gusty": absf(float(forced.get("wind", 0.0))) >= 10.0}


## Wind speed (mph, unsigned) for a weather type: u_calm against the type's
## calm chance, then u along its spread (p50 / p90 / p99 / max, straight
## lines between them). Whole mph.
static func roll_wind(type: String, u_calm: float, u: float) -> float:
	var w: Dictionary = data().get("wind", {}).get(type, {})
	if w.is_empty() or u_calm < float(w.get("calm", 0.2)):
		return 0.0
	var pts := [[0.0, 2.0], [0.5, float(w.get("p50", 7))], [0.9, float(w.get("p90", 14))],
		[0.99, float(w.get("p99", 22))], [1.0, float(w.get("max", 30))]]
	for i in range(1, pts.size()):
		if u <= float(pts[i][0]):
			var a: Array = pts[i - 1]
			var b: Array = pts[i]
			return roundf(lerpf(float(a[1]), float(b[1]), (u - float(a[0])) / (float(b[0]) - float(a[0]))))
	return roundf(float(pts[-1][1]))


## True when weather can't touch this game (a dome, a closed roof, no location).
static func indoors(w: Dictionary) -> bool:
	return str(w.get("roof", "")) in ["dome", "closed"]


## Old saves: the old weather ({temp: "cold" / "snow", chill}) as the new kind,
## so a week already rolled keeps roughly what it promised.
static func from_legacy(w: Dictionary) -> Dictionary:
	if w.has("type"):
		return w
	var out := {"type": CLEAR, "temp_f": 60, "zone": "legacy", "roof": "outdoor"}
	match str(w.get("temp", "")):
		"cold":
			out["temp_f"] = 30
		"snow":
			out["type"] = LIGHT_SNOW
			out["temp_f"] = 28
		_:
			return {}
	return out


# --- words ----------------------------------------------------------------------------

static func label(type: String) -> String:
	return str(LABELS.get(type, "Clear"))


## "Heavy Snow, 18°F" / "Clear, 61°F" / "Dome" / "Roof closed (Rain outside)".
static func text(w: Dictionary) -> String:
	if w.is_empty() or not w.has("type"):
		return ""
	match str(w.get("roof", "")):
		"dome":
			return "Dome"
		"closed":
			var o: Dictionary = w.get("outside", {})
			return "Roof closed (%s, %d°F outside)" % [label(str(o.get("type", CLEAR))), int(o.get("temp_f", 0))]
	if str(w.get("zone", "")) == "":
		return label(str(w["type"]))
	return "%s, %d°F" % [label(str(w["type"])), int(w.get("temp_f", 0))]


## This week's game weather: the one rolled on the schedule entry, else the
## same roll worked out now (it's seeded, so the Hub can show it before the
## week starts). The Career Debug override wins.
static func for_entry(c: CareerData, e: Dictionary, t: CareerTuning) -> Dictionary:
	if not forced.is_empty():
		return forced_weather()
	var w: Variant = e.get("weather", {})
	if w is Dictionary and (w as Dictionary).has("type"):
		return w
	return for_week(c, e, t)


## The pre-game line: "@ Green Bay — Heavy Snow, 18°F" on the road,
## "Hoboken — Clear, 61°F" at home ("" for a bye or no game).
static func game_line(c: CareerData, e: Dictionary, t: CareerTuning) -> String:
	if e.is_empty() or str(e.get("type", "")) == "bye":
		return ""
	var opp: Dictionary = e.get("opponent", {}) if e.get("opponent") is Dictionary else {}
	var home := bool(e.get("home", true)) or opp.is_empty()
	var host := _located(c.team if home else opp)
	var city := str(host.get("city", host.get("town", "")))
	var where := ("@ " if not home else "") + (city if city != "" else str(host.get("name", "")))
	var sky := text(for_entry(c, e, t))
	var w := for_entry(c, e, t)
	var mph := roundi(absf(float(w.get("wind", 0.0))))
	if sky != "" and mph >= int(strong_wind_mph()):
		sky += ", %d mph wind" % mph
	return where if sky == "" else "%s  —  %s" % [where, sky]


## Wind this strong or more is worth a mention (KickTuning strong_wind_from_mph).
static func strong_wind_mph() -> float:
	return KickRange.kick_tuning().strong_wind_from_mph


## "Dec 14".
static func date_text(w: Dictionary) -> String:
	var m := int(w.get("month", 0))
	if m < 1 or m > 12:
		return ""
	return "%s %d" % [MONTH_NAMES[m], int(w.get("day", 1))]
