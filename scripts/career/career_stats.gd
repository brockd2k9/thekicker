class_name CareerStats
extends RefCounted
## The rules for changing the stat groups. Every stat change in Career
## Mode (scenario choices, game results, weekly drift) goes through apply(),
## so the gain rules below hold everywhere and the scenario screen can show the
## exact projected change with preview().
##
## Gain rules (numbers in CareerTuning "Stat Gains" / "Low Life Stats"):
##   Life:        raw change; trait "gains" boost increases; Mood increases
##                are scaled by mood_gain_mult.
##   Football:    increases stop at the stage caps (Leveling / LevelingConfig),
##                shrink as the stat climbs (football_diminishing),
##                are boosted by traits (e.g. Driven), and Resilience increases
##                are cut while Mood is low. Decreases are raw.
##   Personality: every change is scaled by personality_change_scale (they move
##                slowly); trait "gains" boost increases.
## Traits unlock when their personality thresholds are crossed and stay unlocked.
##
## Retired stats (CareerData.LEGACY_KEYS) in a change: Ambition is dropped;
## Fun and Social become one Mood change (merge_mood: the larger when they
## move the same way, their sum when they pull opposite ways, so one choice
## that touches both doesn't count twice).

## changes: {"life": {"energy": -10}, "football": {"accuracy": 3}, ...}.
## A flat {"energy": -10} also works. Returns the change actually applied,
## in the same grouped shape (rounded to 0.1), plus "new_traits": [ids].
static func apply(c: CareerData, changes: Dictionary, tuning: CareerTuning) -> Dictionary:
	var applied := _resolve(c, changes, tuning)
	for g in CareerData.GROUP_KEYS:
		for k in applied[g]:
			c.set_stat(k, c.stat(k) + float(applied[g][k]))
	applied["new_traits"] = check_traits(c, tuning)
	return applied


## Same as apply() but changes nothing: the projected change for the UI.
static func preview(c: CareerData, changes: Dictionary, tuning: CareerTuning) -> Dictionary:
	return _resolve(c, changes, tuning)


static func _resolve(c: CareerData, changes: Dictionary, tuning: CareerTuning) -> Dictionary:
	var out := {}
	for g in CareerData.GROUP_KEYS:
		out[g] = {}
	var flat := _canonical(_flatten(changes))
	# Football values as they'll be after the changes so far (stage caps:
	# Leveling, the overall cap depends on all four).
	var fb := {}
	for k in Leveling.STATS:
		fb[k] = c.stat(k)
	for key in flat:
		var raw: float = flat[key]
		var g := CareerData.group_of(key)
		if g == "":
			push_warning("CareerStats: unknown stat '%s'" % key)
			continue
		var delta := raw * _gain_mult(c, g, key, raw, tuning)
		var now := c.stat(key)
		# Never past the 0..100 range, so the preview matches what happens.
		delta = clampf(now + delta, 0.0, 100.0) - now
		# Football gains stop at the stage's caps (never lowers a stat that's over),
		# rounded DOWN so rounding can't step past a cap.
		if g == CareerData.FOOTBALL and delta > 0.0:
			delta = maxf(minf(delta, Leveling.max_value(c, key, fb) - now), 0.0)
			delta = floorf(delta * 10.0) / 10.0
		else:
			delta = snappedf(delta, 0.1)
		if g == CareerData.FOOTBALL and absf(delta) >= 0.05:
			fb[key] = now + delta
		if absf(delta) >= 0.05:
			out[g][key] = delta
	return out


static func _flatten(changes: Dictionary) -> Dictionary:
	var flat := {}
	for k in changes:
		var v: Variant = changes[k]
		if v is Dictionary:
			for sk in v:
				flat[str(sk)] = float(flat.get(str(sk), 0.0)) + float(v[sk])
		elif k in ["new_traits"]:
			continue
		else:
			flat[str(k)] = float(flat.get(str(k), 0.0)) + float(v)
	return flat


## Retired keys to current ones: Ambition dropped, Fun / Social merged into
## Mood (merge_mood), added to any Mood change given directly.
static func _canonical(flat: Dictionary) -> Dictionary:
	var out := {}
	var mood_parts: Array = []
	for k in flat:
		var to := CareerData.canonical(str(k))
		if to == "":
			continue
		if to != str(k) and to == "mood":
			mood_parts.append(float(flat[k]))
		else:
			out[to] = float(out.get(to, 0.0)) + float(flat[k])
	if not mood_parts.is_empty():
		out["mood"] = float(out.get("mood", 0.0)) + merge_mood(mood_parts)
	return out


## One Mood change from the old Fun and Social changes: the largest when they
## all move the same way, the net sum when they pull opposite ways.
static func merge_mood(parts: Array) -> float:
	var pos := parts.any(func(v: float) -> bool: return v > 0.0)
	var neg := parts.any(func(v: float) -> bool: return v < 0.0)
	if pos and neg:
		var sum := 0.0
		for v in parts:
			sum += float(v)
		return sum
	var best := 0.0
	for v in parts:
		if absf(float(v)) > absf(best):
			best = float(v)
	return best


static func _gain_mult(c: CareerData, g: String, key: String, raw: float,
		tuning: CareerTuning) -> float:
	var mult := 1.0
	if g == CareerData.PERSONALITY:
		mult *= tuning.personality_change_scale
	if raw <= 0.0:
		return mult
	mult *= 1.0 + trait_gain_bonus(c, g, key)
	if key == "mood":
		mult *= tuning.mood_gain_mult
	if g == CareerData.FOOTBALL:
		mult *= 1.0 - tuning.football_diminishing * c.stat(key) / 100.0
		if key == "resilience" and c.stat("mood") < tuning.low_mood_threshold:
			mult *= tuning.low_mood_resilience_gain_mult
	return maxf(mult, 0.0)


## Sum of the unlocked traits' "gains" bonuses for this group or stat (a
## retired key counts for what it became: "social" / "fun" -> Mood).
static func trait_gain_bonus(c: CareerData, g: String, key: String) -> float:
	var bonus := 0.0
	for id in c.traits:
		var gains: Dictionary = CareerContent.trait_def(id).get("passive", {}).get("gains", {})
		for gk in gains:
			if str(gk) == g or CareerData.canonical(str(gk)) == key:
				bonus += float(gains[gk])
	return bonus


# --- traits ------------------------------------------------------------------------

## Unlocks every trait whose conditions now hold. Returns the new ids.
static func check_traits(c: CareerData, tuning: CareerTuning = null) -> Array[String]:
	var tn := tuning if tuning != null else CareerTuning.get_default()
	var fresh: Array[String] = []
	for t in CareerContent.traits():
		var id := str(t.get("id", ""))
		if id == "" or c.has_trait(id):
			continue
		if trait_conditions_met(c, t, tn):
			c.traits.append(id)
			fresh.append(id)
	return fresh


## A trait's unlock conditions, [{stat, min}]: the data's, with conditions on
## removed stats (Ambition) dropped and the trait's
## CareerTuning.trait_unlock_replacements added. "stat" can be any
## CareerData.metric key (e.g. "hard_weeks", "followers").
static func unlock_conditions(t: Dictionary, tuning: CareerTuning = null) -> Array:
	var tn := tuning if tuning != null else CareerTuning.get_default()
	var out: Array = []
	var unlock: Variant = t.get("unlock", [])
	if not (unlock is Array):
		return out
	for cond in unlock:
		if cond is Dictionary and CareerData.canonical(str(cond.get("stat", ""))) != "":
			out.append({"stat": CareerData.canonical(str(cond["stat"])), "min": float(cond.get("min", 0))})
	var extra: Variant = tn.trait_unlock_replacements.get(str(t.get("id", "")), {})
	if extra is Dictionary:
		for k in extra:
			out.append({"stat": str(k), "min": float(extra[k])})
	return out


static func trait_conditions_met(c: CareerData, t: Dictionary, tuning: CareerTuning = null) -> bool:
	var conds := unlock_conditions(t, tuning)
	if conds.is_empty():
		return false
	for cond in conds:
		if c.metric(str(cond["stat"])) < float(cond["min"]):
			return false
	return true


## Names for the non-stat unlock conditions (unlock_conditions).
const CONDITION_NAMES := {"hard_weeks": "Hard practice weeks", "pure_warmups": "Pure warmups",
	"followers": "Followers"}


static func condition_name(key: String) -> String:
	return str(CONDITION_NAMES.get(key, CareerData.STAT_NAMES.get(key, key)))


## "Charisma 60" or "Charisma 55 + Intelligence 55", for the traits screen.
static func trait_requirement_text(t: Dictionary, tuning: CareerTuning = null) -> String:
	var parts := PackedStringArray()
	for cond in unlock_conditions(t, tuning):
		parts.append("%s %d" % [condition_name(str(cond["stat"])), int(cond["min"])])
	return " + ".join(parts)
