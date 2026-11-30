class_name WeatherEffects
extends RefCounted
## What a game's weather (WeatherRoll) does to a kick. Pure math from
## WeatherTuning; KickProfile applies it, the Outlook and the coach see the
## same numbers. Stacks with wind and every other game-day effect.
##
##   cold      50°F and up: nothing. Below: distance lost, growing steadily to
##             cold_max_distance_loss (-10%) at 10°F and below. Below 32°F
##             crooked swipes miss wider (straightness_add).
##   rain / snow   distance lost, aim noise, a chance the plant foot slips.
##   total     cold + weather distance loss capped at max_total_distance_loss.
## keep (Cold Weather Kicker perk: Perks.weather_keep): the share of every
## penalty still taken (1 = all of it).
## Indoors (a dome, a closed roof) and no-location games have no effect.


## {cold_loss, weather_loss, distance_loss (capped), aim_noise_deg,
## slip_chance, straightness_add, type, temp_f, any (bool)}.
static func compute(w: Dictionary, tune: WeatherTuning = null, keep: float = 1.0) -> Dictionary:
	var t := tune if tune != null else WeatherTuning.get_default()
	var out := {"cold_loss": 0.0, "weather_loss": 0.0, "distance_loss": 0.0, "aim_noise_deg": 0.0,
		"slip_chance": 0.0, "straightness_add": 0.0, "type": str(w.get("type", WeatherRoll.CLEAR)),
		"temp_f": int(w.get("temp_f", 60)), "any": false, "wet_wind_extra": 0.0,
		"wet_wind_from_mph": t.wet_wind_from_mph}
	if w.is_empty() or not w.has("type") or WeatherRoll.indoors(w) or str(w.get("zone", "")) == "":
		return out
	var temp := float(w.get("temp_f", 60))
	out["cold_loss"] = cold_loss(temp, t) * keep
	var fx := t.for_type(str(w["type"]))
	out["weather_loss"] = float(fx["distance_loss"]) * keep
	out["distance_loss"] = minf(float(out["cold_loss"]) + float(out["weather_loss"]), t.max_total_distance_loss)
	out["aim_noise_deg"] = float(fx["aim_noise_deg"]) * keep
	out["slip_chance"] = float(fx["slip_chance"]) * keep
	out["straightness_add"] = straightness_add(temp, t) * keep
	# Rain / snow: strong wind pushes the wet ball harder still (not softened by
	# the perk: it's the wind).
	if str(w["type"]) != WeatherRoll.CLEAR:
		out["wet_wind_extra"] = t.wet_wind_extra
	out["any"] = float(out["distance_loss"]) > 0.0 or float(out["aim_noise_deg"]) > 0.0 \
		or float(out["slip_chance"]) > 0.0 or float(out["straightness_add"]) > 0.0
	return out


## Share of max distance the cold costs at `temp` °F (0 at cold_from_f and up).
static func cold_loss(temp: float, t: WeatherTuning) -> float:
	if temp >= t.cold_from_f:
		return 0.0
	var x := clampf((t.cold_from_f - temp) / maxf(t.cold_from_f - t.cold_full_at_f, 0.001), 0.0, 1.0)
	return t.cold_max_distance_loss * pow(x, t.cold_curve)


## Extra sideways miss for a crooked swipe below freezing (0 above it).
static func straightness_add(temp: float, t: WeatherTuning) -> float:
	if temp >= t.freezing_f:
		return 0.0
	var x := clampf((t.freezing_f - temp) / maxf(t.freezing_f - t.cold_full_at_f, 0.001), 0.0, 1.0)
	return lerpf(t.freezing_straightness, t.freezing_straightness_max, x)


## The Outlook line's detail: "-19% range, shakier aim, footing may slip,
## crooked swipes punished".
static func describe(fx: Dictionary) -> String:
	var parts := PackedStringArray()
	var loss := float(fx.get("distance_loss", 0.0))
	if loss >= 0.005:
		parts.append("-%d%% range" % roundi(loss * 100.0))
	var noise := float(fx.get("aim_noise_deg", 0.0))
	if noise >= 0.7:
		parts.append("much shakier aim")
	elif noise > 0.0:
		parts.append("shakier aim")
	if float(fx.get("slip_chance", 0.0)) > 0.0:
		parts.append("footing may slip")
	if float(fx.get("straightness_add", 0.0)) > 0.0:
		parts.append("crooked swipes punished (hard ball)")
	return ", ".join(parts)


## The player-facing reason for the cold part ("Cold air: the ball doesn't
## carry" / "Frozen ball"), "" when it's warm enough.
static func cold_note(temp: float, t: WeatherTuning = null) -> String:
	var tt := t if t != null else WeatherTuning.get_default()
	if temp < tt.freezing_f:
		return "Below freezing: a hard ball that doesn't carry"
	if temp < tt.cold_from_f:
		return "Cold air: the ball doesn't carry as far"
	return ""
