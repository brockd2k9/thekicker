class_name CoachAsk
extends RefCounted
## "Coach asks: are you good to kick?" Career games only (GameSim; Challenge
## Mode and Practice never use it). Every number: CareerTuning "Coach Asks".
##
## When a field goal chance comes up near or past your range, the coach may
## ask instead of just calling it:
##   max_range  today's field goal range (KickProfile.fg_range: Power after
##              aging and perks, plus game-day life stats)
##   near       dist in [max_range - ask_near_band_yd, max_range]
##   outside    dist in (max_range, max_range + ask_outside_band_yd]
##   clock rule the final ask_clock_window_sec of Q2 and Q4: outside reaches
##              max_range + ask_clock_band_yd
## Shorter than the near band he never asks. The chance rises through the
## near band and is highest past max range; low coach trust shrinks it; never
## twice in one drive (GameSim).
##
## Saying yes kicks it (the answer is stored on the kick, GameSim.kicks
## entry "ask"); saying no gives the drive back to the offense (punt / go for
## it, GameSim.decline_call) and is stored in GameSim.asks. KickTrust applies
## the extra Coach change for both, on the same path as every other kick, so
## the save gets exactly what the game screen showed.

const NEAR := "near"
const OUTSIDE := "outside"


## Is the clock rule on? (final ask_clock_window_sec of the 2nd or 4th quarter)
static func clock_rule(q: int, left_in_quarter: float, t: CareerTuning) -> bool:
	return (q == 2 or q == 4) and left_in_quarter <= t.ask_clock_window_sec


## Longest kick he may ask about.
static func outside_limit(max_range: float, clock: bool, t: CareerTuning) -> float:
	return max_range + (maxf(t.ask_clock_band_yd, t.ask_outside_band_yd) if clock else t.ask_outside_band_yd)


## NEAR / OUTSIDE / "" (no ask: a normal kick, or too far).
static func band(dist: float, max_range: float, clock: bool, t: CareerTuning) -> String:
	if dist < max_range - t.ask_near_band_yd:
		return ""
	if dist <= max_range:
		return NEAR
	if dist <= outside_limit(max_range, clock, t):
		return OUTSIDE
	return ""


## 1 at ask_trust_low and above, down to ask_trust_min_mult at trust 0.
static func trust_mult(trust: float, t: CareerTuning) -> float:
	if trust >= t.ask_trust_low:
		return 1.0
	return lerpf(t.ask_trust_min_mult, 1.0, clampf(trust / maxf(t.ask_trust_low, 0.001), 0.0, 1.0))


## Chance he asks (0..1) for a kick in band `b`.
static func chance(dist: float, max_range: float, b: String, trust: float, t: CareerTuning) -> float:
	var c := 0.0
	if b == NEAR:
		var x := clampf((dist - (max_range - t.ask_near_band_yd)) / maxf(t.ask_near_band_yd, 0.001), 0.0, 1.0)
		c = lerpf(t.ask_chance_near_low, t.ask_chance_at_max, x)
	elif b == OUTSIDE:
		c = t.ask_chance_outside
	return clampf(c * trust_mult(trust, t), 0.0, 1.0)


## The ask's record (stored on the call event, then the kick or GameSim.asks).
static func make(dist: int, max_range: float, b: String, clock: bool, p: float, trust: float) -> Dictionary:
	return {"yards": dist, "max_range": snappedf(max_range, 0.1), "band": b, "clock": clock,
		"chance": snappedf(p, 0.01), "trust": snappedf(trust, 0.1), "said": ""}


## Extra Coach change after saying yes.
static func yes_delta(ask: Dictionary, made: bool, slump: bool, t: CareerTuning) -> float:
	var outside := str(ask.get("band", "")) == OUTSIDE
	var clock := bool(ask.get("clock", false))
	if made:
		if outside:
			return t.ask_make_outside_clock if clock else t.ask_make_outside
		return t.ask_make_near
	var d := t.ask_miss_base
	if outside:
		d *= t.ask_miss_outside_mult
	if clock:
		d *= t.ask_miss_clock_mult
	if slump:
		d *= t.ask_miss_slump_mult
	return d


## Coach change after saying no.
static func no_delta(ask: Dictionary, t: CareerTuning) -> float:
	if str(ask.get("band", "")) == OUTSIDE:
		return t.ask_decline_outside
	return t.ask_decline_inside_clock if bool(ask.get("clock", false)) else t.ask_decline_inside


## The trust line's reason, e.g. "Said you were good from 54. Missed it."
static func reason(ask: Dictionary, made: bool) -> String:
	var yd := int(ask.get("yards", 0))
	var outside := str(ask.get("band", "")) == OUTSIDE
	if str(ask.get("said", "")) == "no":
		if outside:
			return "Passed on a %d-yarder past your range. Coach understands." % yd
		return "Passed on a %d-yarder you can make%s." % [yd, " with the game on the line" if ask.get("clock", false) else ""]
	if made:
		return "Said you were good from %d, and you were%s." % [yd, " (past your range!)" if outside else ""]
	return "Said you were good from %d. Missed it." % yd


## Punt or go for it after a no (STUB: GameSim had no 4th-down logic).
static func decline_play(q: int, left_in_quarter: float, us: int, them: int, t: CareerTuning) -> String:
	if q == 4 and left_in_quarter <= t.ask_clock_window_sec and us < them:
		return "go"
	return "punt"


## The debug line: max_range, dist, band, clock rule, and the trust change
## (ask_delta: this feature's part; total: the Coach change actually applied,
## with the normal make / miss change and the 0..100 clamp).
static func debug_text(ask: Dictionary, ask_delta: float, total: float, t: CareerTuning) -> String:
	var mr := float(ask.get("max_range", 0.0))
	var clock := bool(ask.get("clock", false))
	var b := str(ask.get("band", ""))
	var span := "%d-%d" % [floori(mr - t.ask_near_band_yd), floori(mr)] if b == NEAR \
		else "%d-%d" % [floori(mr), floori(outside_limit(mr, clock, t))]
	return "[coach ask] max_range %.1f  dist %d  band %s (%s)  clock rule %s  chance %d%%  said %s  trust %+.1f (ask %+.1f)" % [
		mr, int(ask.get("yards", 0)), b, span, "ON" if clock else "off", roundi(float(ask.get("chance", 0.0)) * 100.0),
		str(ask.get("said", "?")), total, ask_delta]


## Things the player should weigh before answering (shown, never used to
## decide the ask): nerves (slump / shaky), coach doubt, low energy.
static func status_lines(c: CareerData, prof: KickProfile, t: CareerTuning) -> Array:
	var out: Array = []
	var st := str(prof.nerves.get("status", "")) if prof != null else ""
	if st != "":
		out.append(st)
	if not c.coach_doubt.is_empty():
		out.append("Coach has doubts")
	if c.stat("energy") < t.nerves_energy_threshold:
		out.append("Low energy (%d)" % roundi(c.stat("energy")))
	return out


## After a game: very low coach trust feeds the story flags: coach_lost_faith
## (engine flag, as a bad stretch sets it), coach_trust_damaged (the flag
## college scenes call back to, e.g. "The Coach From Home") and this
## feature's own coach_stopped_asking (cleared once trust is back above
## ask_trust_low).
static func after_game(c: CareerData, t: CareerTuning) -> void:
	if not c.people.has("coach"):
		return
	if Relationships.value(c, "coach") <= t.ask_trust_story:
		c.flags["coach_stopped_asking"] = true
		c.flags["coach_lost_faith"] = true
		c.flags["coach_trust_damaged"] = true
	elif bool(c.flags.get("coach_stopped_asking", false)) and Relationships.value(c, "coach") > t.ask_trust_low:
		c.flags["coach_stopped_asking"] = false
