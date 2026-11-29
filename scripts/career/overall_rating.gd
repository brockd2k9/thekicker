class_name OverallRating
extends RefCounted
## The player's Overall rating: one number, like a sports game's player rating.
## Computed from the attributes and perks you own (never stored, so old saves
## need nothing). Numbers: CareerTuning "Overall" (tuning/career_tuning.tres).
##
##   x  = sum(w_i * a_i)  (attributes overall_attributes, weights overall_weights
##        normalized to sum 1)  +  P * n / (n + h)   (n perks owned)
##   L  = (x - x0) / (X - x0)          X: the stage scale (scale())
##   L >= 0:  Overall = O0 + (C - O0) * L / (1 + L^N)^(1/N)
##   L <  0:  Overall = O0 + slope_hs * (x - x0)   (below a freshman: same in every stage)
##
## Why the ceiling C can't be reached, whatever the input: for L >= 0,
## (1 + L^N)^(1/N) > (L^N)^(1/N) = L, so the fraction is < 1 and Overall < C.
## For L < 0, Overall < O0 < C. This holds for any attribute list, weights,
## attribute values, perk count, and any bonus that ever raises an attribute:
## it needs no cap and no clamp. The attribute caps (tuning/leveling.tres) only
## set how close you can really get (the stage scale X). Game-day effects
## (energy, injuries, weather, brand deals, modifiers) aren't inputs at all.
##
## Stage changes: X and C change together, and the new stage never rates lower
## (F(L)/L falls as L grows, so the new value >= the old one whenever
## (C - O0) / (X - x0) doesn't fall from one stage to the next; problems()
## checks it). The rise is shown once on the Hub (flags "overall_rerate").

const SCALES := ["high_school", "college", "pro"]


## The scale (high_school / college / pro) a career is rated on.
static func scale_of(c: CareerData) -> String:
	var st := c.stage
	if st == CareerData.STAGE_RETIRED:
		st = str(c.retirement.get("stage", CareerData.STAGE_PRO))
	return scale_for(st)


static func scale_for(stage: String) -> String:
	match stage:
		CareerData.STAGE_HIGH_SCHOOL:
			return "high_school"
		CareerData.STAGE_JUCO, CareerData.STAGE_COLLEGE:
			return "college"
	return "pro"


static func ceiling(scale: String, t: CareerTuning) -> float:
	match scale:
		"high_school":
			return t.overall_ceiling_high_school
		"college":
			return t.overall_ceiling_college
	return t.overall_ceiling_pro


## A stage name for each scale ("high_school" -> what Leveling uses).
static func _stage_of(scale: String) -> String:
	match scale:
		"high_school":
			return CareerData.STAGE_HIGH_SCHOOL
		"college":
			return CareerData.STAGE_COLLEGE
	return CareerData.STAGE_PRO


## {attribute: weight}, weights >= 0 normalized to sum 1 ({} if none are > 0).
static func weights(t: CareerTuning) -> Dictionary:
	var out := {}
	var sum := 0.0
	for i in t.overall_attributes.size():
		var w := maxf(float(t.overall_weights[i]) if i < t.overall_weights.size() else 0.0, 0.0)
		var k := str(t.overall_attributes[i])
		out[k] = float(out.get(k, 0.0)) + w
		sum += w
	if sum <= 0.0:
		return {}
	for k in out:
		out[k] = float(out[k]) / sum
	return out


## Weighted score from perks: P * n / (n + h), always below P.
static func perk_score(n: int, t: CareerTuning) -> float:
	if n <= 0 or t.overall_perk_points <= 0.0:
		return 0.0
	return t.overall_perk_points * n / (n + maxf(t.overall_perk_half, 0.001))


## The weighted score x of these attribute values and n perks.
static func score(values: Dictionary, n_perks: int, t: CareerTuning) -> float:
	var x := 0.0
	var w := weights(t)
	for k in w:
		x += float(w[k]) * float(values.get(k, 0.0))
	return x + perk_score(n_perks, t)


## The stage scale X: the best weighted score the stage's attribute caps allow
## (Leveling: each attribute <= the stage's attribute cap, Leveling's
## attributes sharing the average cap; others only the attribute cap), + the
## most perks can add. Only sets where the realistic best lands; the ceiling
## guarantee doesn't depend on it.
static func stage_scale(scale: String, t: CareerTuning) -> float:
	var stage := _stage_of(scale)
	var acap := Leveling.attribute_cap(stage)
	var budget := Leveling.overall_cap(stage) * Leveling.STATS.size()
	var w := weights(t)
	var keys := w.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(w[a]) > float(w[b]))
	var x := 0.0
	for k in keys:
		var v := acap
		if k in Leveling.STATS:
			v = clampf(minf(acap, budget), 0.0, acap)
			budget -= v
		x += float(w[k]) * v
	return maxf(x + maxf(t.overall_perk_points, 0.0), t.overall_start_score + 1.0)


## Overall at weighted score x on a scale. Strictly below ceiling(scale, t).
static func rate(x: float, scale: String, t: CareerTuning) -> float:
	var o0 := t.overall_start
	var x0 := t.overall_start_score
	if x < x0:
		var slope := (t.overall_ceiling_high_school - o0) / (stage_scale("high_school", t) - x0)
		return o0 + slope * (x - x0)
	var l := (x - x0) / (stage_scale(scale, t) - x0)
	var n := maxf(t.overall_sharpness, 1.0)
	return o0 + (ceiling(scale, t) - o0) * l / pow(1.0 + pow(l, n), 1.0 / n)


## Overall of these values on a scale (tests, tools; extra attributes welcome).
static func value_of(values: Dictionary, n_perks: int, scale: String, t: CareerTuning) -> float:
	return rate(score(values, n_perks, t), scale, t)


static func _values(c: CareerData, t: CareerTuning) -> Dictionary:
	var v := {}
	for k in weights(t):
		v[k] = c.stat(str(k))
	return v


## The career's Overall (unrounded). With overall_rerate_weeks > 0, a new
## scale blends in over the stage's first weeks.
static func value(c: CareerData, t: CareerTuning, values: Dictionary = {}) -> float:
	var v := values if not values.is_empty() else _values(c, t)
	var x := score(v, c.perks.size(), t)
	var now := rate(x, scale_of(c), t)
	var prev := str(c.flags.get("overall_prev_scale", ""))
	if t.overall_rerate_weeks <= 0 or prev == "" or prev == scale_of(c) \
			or str(c.flags.get("overall_rerate_stage", "")) != c.stage:
		return now
	var weeks := maxi(c.season_in_stage - 1, 0) * t.games_for(c.stage) + c.week
	var k := clampf(float(weeks) / float(t.overall_rerate_weeks), 0.0, 1.0)
	return lerpf(rate(x, prev, t), now, k)


## Whole-number Overall for every screen (rounded down, so it never shows the ceiling).
static func display(c: CareerData, t: CareerTuning) -> int:
	return floori(value(c, t) + 0.000001)


static func shown(v: float) -> int:
	return floori(v + 0.000001)


## Overall if `stat` were `v` (Skills preview).
static func value_with(c: CareerData, t: CareerTuning, stat: String, v: float) -> float:
	var vals := _values(c, t)
	vals[stat] = v
	return value(c, t, vals)


## Highest Overall over the career (seasons that recorded one, and now).
static func peak(c: CareerData, t: CareerTuning) -> float:
	var best := value(c, t)
	for h in c.history:
		if h.has("rating"):
			best = maxf(best, float(h["rating"]))
	return best


## Stage change (CareerManager): if the scale changed and the shown Overall
## rises, remember it for one Hub notice ("College scale: Overall 47 -> 51").
static func on_stage_change(c: CareerData, t: CareerTuning, old_stage: String) -> void:
	var before := scale_for(old_stage)
	var after := scale_of(c)
	if before == after:
		return
	var x := score(_values(c, t), c.perks.size(), t)
	var a := shown(rate(x, before, t))
	var b := shown(rate(x, after, t))
	c.flags["overall_prev_scale"] = before
	c.flags["overall_rerate_stage"] = c.stage
	c.flags.erase("overall_rerate")
	if b <= a:
		return  # the shown number doesn't move: nothing to tell
	c.flags["overall_rerate"] = "%s scale: Overall %d -> %d (ceiling %d)." % [
		{"college": "College", "pro": "Pro"}.get(after, after.capitalize()), a, b, roundi(ceiling(after, t))]


## "Overall 47 / 55" style ceiling text for a scale.
static func ceiling_text(c: CareerData, t: CareerTuning) -> String:
	return "%s ceiling %d" % [Leveling.stage_word(_stage_of(scale_of(c))), roundi(ceiling(scale_of(c), t))]


## Problems in the Overall tuning (CareerContent-style list; tests check it's empty).
static func problems(t: CareerTuning) -> PackedStringArray:
	var out := PackedStringArray()
	if weights(t).is_empty():
		out.append("overall: no attribute has a weight above 0")
	if t.overall_attributes.size() != t.overall_weights.size():
		out.append("overall: %d attributes but %d weights" % [t.overall_attributes.size(), t.overall_weights.size()])
	var last_c := t.overall_start
	var last_slope := 0.0
	for s in SCALES:
		var c := ceiling(s, t)
		if c <= last_c:
			out.append("overall: %s ceiling %.1f must be above %.1f" % [s, c, last_c])
		var span := stage_scale(s, t) - t.overall_start_score
		if span < 5.0:
			out.append("overall: %s scale only %.1f above the start score" % [s, span])
		var slope := (c - t.overall_start) / maxf(span, 0.001)
		if slope < last_slope - 0.000001:
			out.append("overall: %s rates lower than the stage before it (slope %.3f < %.3f)" % [s, slope, last_slope])
		last_c = c
		last_slope = slope
	return out
