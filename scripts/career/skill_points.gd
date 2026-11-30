class_name SkillPoints
extends RefCounted
## Skill points: how the football attributes (Power, Accuracy, Resilience,
## Toughness) grow. Earned in games (game_lines: makes by distance, extra
## points, overtime and game-winning makes, perfect games, wins, playoff wins,
## championships, records; misses cost points), good seasons, and practice
## (every week, the offseason, warmups, scenario choices' "skill_points");
## spent one attribute point at a time on the Skills screen. Each point costs
## more the higher the attribute is.
##
## THE one place for skill point economy:
##   granting:  earn() (and purchase() for bought points), apply_lines() for a
##              game's lines (which can be negative; the balance floors at 0).
##   costs:     cost_at() / cost() / cost_of_next(). Nothing else computes a price
##              (aging maintenance, perks and the Skills screen call these).
## Amounts and the cost curve: CareerTuning "Skill Points". The per-stage caps
## an upgrade can't pass: LevelingConfig (res://tuning/leveling.tres), Leveling.
##
## Upgrades bypass CareerStats' diminishing returns on purpose: the rising cost
## is the diminishing return. Scenario choices still change football stats
## directly (through CareerStats, scaled by scenario_football_scale).


## Dev hook for the balance simulator: when set to a Dictionary, every earn()
## adds its points under its source text. null (the default) in the game.
static var tally: Variant = null

## CareerData.flags key: scenario choices that paid skill points this season
## (reset at the end of each season, CareerManager.end_season).
const CHOICE_AWARDS := "_sp_choice_awards"


## Adds earned points (also counted for the season and career) and a line for
## this week's Results. n <= 0 does nothing.
static func earn(c: CareerData, n: int, text: String) -> void:
	if n <= 0:
		return
	if tally is Dictionary:
		tally[text] = int(tally.get(text, 0)) + n
	c.skill_points += n
	c.sp_season += n
	c.sp_career += n
	c.sp_sources[text] = int(c.sp_sources.get(text, 0)) + n
	for e in c.sp_week:
		if str(e.get("text", "")) == text:
			e["sp"] = int(e.get("sp", 0)) + n
			return
	c.sp_week.append({"text": text, "sp": n})


## Skill points bought by the player (in-app purchase, later). The store only
## calls this; the points count like any other grant (under `source`).
static func purchase(c: CareerData, n: int, source: String = "Purchased") -> void:
	earn(c, n, source)
## Skill points that come every game or week (kicks, practice, the rival,
## choices), scaled by the season's length (CareerTuning.season_scale). The
## fraction left over carries to the next award (CareerData.flags
## "_sp_carry"), so a long season earns what a 10-game one did. Returns the
## points given.
static func earn_weekly(c: CareerData, n: int, text: String, t: CareerTuning) -> int:
	if n <= 0:
		return 0
	var v := n * t.season_scale(c.stage) + float(c.flags.get("_sp_carry", 0.0))
	var k := floori(v + 0.000001)
	c.flags["_sp_carry"] = maxf(v - k, 0.0)
	if k > 0:
		earn(c, k, text)
	return k


## A scenario choice's skill points (negative = practice skipped). Returns the
## change applied. capped: counts toward sp_scenario_awards_per_season (once
## the season's awards are used up, positive amounts pay nothing). Kick
## challenge results pass false.
static func from_choice(c: CareerData, n: float, t: CareerTuning, capped := true) -> int:
	var v := roundi(n * t.sp_scenario_scale)
	if v > 0:
		if capped and t.sp_scenario_awards_per_season > 0:
			var used := int(c.flags.get(CHOICE_AWARDS, 0))
			if used >= t.sp_scenario_awards_per_season:
				return 0
			c.flags[CHOICE_AWARDS] = used + 1
		v = earn_weekly(c, v, "Choices", t)
	elif v < 0:
		v = -mini(-v, c.skill_points)
		c.skill_points += v
		c.sp_sources["Choices"] = int(c.sp_sources.get("Choices", 0)) + v
	return v


## Cost (SP) to raise an attribute from `level` to level + 1 (CareerTuning:
## ceil(sp_cost_base + sp_cost_scale * (L/100)^sp_cost_exponent + the top's
## steeper part)). t = null:
## the game's tuning.
static func cost_at(level: float, t: CareerTuning = null) -> int:
	var g := t if t != null else CareerTuning.get_default()
	var l := clampf(floorf(level), 0.0, 100.0)
	var top := g.sp_cost_top_step * maxf(l - g.sp_cost_top_from + 1.0, 0.0)
	return maxi(int(ceilf(g.sp_cost_base + g.sp_cost_scale * pow(l / 100.0, g.sp_cost_exponent) + top)), 1)


## Cost of the next point of `stat` for this career (0 = maxed).
static func cost(c: CareerData, stat: String, t: CareerTuning) -> int:
	if not can_raise(c, stat, t):
		return 0
	return cost_at(c.stat(stat), t)


## False at the attribute max or the stage's caps (Leveling.cap_reason says which).
static func can_raise(c: CareerData, stat: String, _t: CareerTuning = null) -> bool:
	return CareerData.group_of(stat) == CareerData.FOOTBALL \
		and c.stat(stat) + 1.0 <= Leveling.max_value(c, stat) + 0.001


## SP for the next n points of `stat` (0 if any of them is past a cap).
static func cost_of_next(c: CareerData, stat: String, n: int, t: CareerTuning = null) -> int:
	var lvl := c.stat(stat)
	if CareerData.group_of(stat) != CareerData.FOOTBALL or lvl + n > Leveling.max_value(c, stat) + 0.001:
		return 0
	var total := 0
	for i in n:
		total += cost_at(lvl + i, t)
	return total


static func affordable(c: CareerData, stat: String, t: CareerTuning) -> bool:
	return can_raise(c, stat, t) and c.skill_points >= cost(c, stat, t)


## Buys one point of `stat`. Returns false if it can't.
static func upgrade(c: CareerData, stat: String, t: CareerTuning) -> bool:
	if not affordable(c, stat, t):
		return false
	c.skill_points -= cost(c, stat, t)
	c.set_stat(stat, minf(c.stat(stat) + 1.0, Leveling.max_value(c, stat)))
	c.sp_upgrades[stat] = float(c.sp_upgrades.get(stat, 0.0)) + 1.0
	Progression.overall_recruiting(c, t)
	return true


## What one more point of `stat` changes, for the Skills screen preview:
## [{label, now, next}] as display strings (only lines that change).
static func preview(c: CareerData, stat: String, t: CareerTuning) -> Array:
	var out: Array = []
	if not can_raise(c, stat, t):
		return out
	var now := c.stat(stat)
	var nxt := minf(now + 1.0, Leveling.max_value(c, stat))
	# Overall first (one decimal: one point moves it ~0.2). OverallRating.
	if stat in OverallRating.weights(t):
		out.append(_line("Overall", "%.1f", OverallRating.value_with(c, t, stat, now),
			OverallRating.value_with(c, t, stat, nxt)))
	match stat:
		"power":
			out.append(_line("FG range", "%.1f yd", KickRange.fg_range(c, t, now), KickRange.fg_range(c, t, nxt)))
			out.append(_line("Kickoff range", "%.1f yd", KickRange.kickoff_range(c, t, now),
				KickRange.kickoff_range(c, t, nxt)))
		"accuracy":
			out.append(_line("Aim error", "%.2f deg", CareerTuning.blend(t.spread_at_0, t.spread_at_100, now, t.accuracy_curve),
				CareerTuning.blend(t.spread_at_0, t.spread_at_100, nxt, t.accuracy_curve)))
			out.append(_line("Pressure wobble", "x%.3f", CareerTuning.blend(t.wobble_at_0, t.wobble_at_100, now),
				CareerTuning.blend(t.wobble_at_0, t.wobble_at_100, nxt)))
		"resilience":
			out.append(_line("Pressure effect", "x%.3f", CareerTuning.blend(t.pressure_sens_at_0, t.pressure_sens_at_100, now),
				CareerTuning.blend(t.pressure_sens_at_0, t.pressure_sens_at_100, nxt)))
			out.append(_line("Miss penalties (coach, team)", "-%.2f%%", t.kick_resilience_soften * now,
				t.kick_resilience_soften * nxt))
		"toughness":
			out.append(_line("Wind effect", "x%.3f", CareerTuning.blend(t.wind_mult_at_0, t.wind_mult_at_100, now),
				CareerTuning.blend(t.wind_mult_at_0, t.wind_mult_at_100, nxt)))
			out.append(_line("Weekly injury chance", "%.2f%%", (t.injury_base_risk - t.toughness_injury_risk_cut * now / 100.0) * 100.0,
				(t.injury_base_risk - t.toughness_injury_risk_cut * nxt / 100.0) * 100.0))
	return out


static func _line(label: String, fmt: String, a: float, b: float) -> Dictionary:
	return {"label": label, "now": fmt % a, "next": fmt % b}


# --- earning on the field ------------------------------------------------------------

## Line sources (CareerData.sp_sources keys; the simulator's SP-by-source table).
const SRC_FG := "Field goals made"
const SRC_PAT := "Extra points"
const SRC_MISS := "Missed kicks"
const SRC_OT := "Overtime kicks"
const SRC_GW := "Game winners"
const SRC_PERFECT := "Perfect game"
const SRC_WIN := "Team wins"
const SRC_POST_WIN := "Postseason wins"
const SRC_TITLE := "Championship"
const SRC_RECORD := "Records"
const SRC_FLOOR := "Floor at 0"


## SP for a made field goal of `yards` (the distance bands).
static func fg_points(yards: int, t: CareerTuning) -> int:
	if yards >= 60:
		return t.sp_fg_60_plus
	if yards >= 50:
		return t.sp_fg_50s
	if yards >= 40:
		return t.sp_fg_40s
	if yards >= 30:
		return t.sp_fg_30s
	return t.sp_fg_under_30


## Was this kick in overtime? (GameSim marks it; older summaries: the clock label.)
static func is_overtime(k: Dictionary) -> bool:
	if k.has("ot"):
		return bool(k["ot"])
	var lbl := str(k.get("label", ""))
	return lbl.begins_with("OT") or (lbl.length() > 2 and lbl[0].is_valid_int() and lbl.substr(1, 2) == "OT")


## One finished game's skill point lines (your kicks; the backup's don't count),
## in kick order: [{text, sp, src}]. ctx:
##   outcome     "W" / "L" / "T"
##   postseason  "" (regular season) / "playoff" / "bowl" / "conference"
##   final       the bracket's final (with postseason "playoff": a championship)
##   records     RecordBook events from this game (kind "record" counts)
static func game_lines(kicks: Array, ctx: Dictionary, t: CareerTuning) -> Array:
	var out: Array = []
	var fga := 0
	var misses := 0
	var pats := 0
	for k in kicks:
		var kind := str(k.get("kind", ""))
		if not (kind in ["fg", "pat"]) or k.get("backup", false):
			continue
		var yd := int(k.get("yards", 0))
		var made: bool = k.get("made", false)
		if kind == "fg":
			fga += 1
		if not made:
			misses += 1
			out.append(_ln("Missed %d-yd field goal" % yd if kind == "fg" else "Missed extra point", t.sp_miss, SRC_MISS))
			continue
		if kind == "fg":
			out.append(_ln("Made %d-yd field goal" % yd, fg_points(yd, t), SRC_FG))
		else:
			pats += 1
		var what := ("%d-yd field goal" % yd) if kind == "fg" else "extra point"
		if is_overtime(k):
			out.append(_ln("Overtime kick (%s)" % what, t.sp_overtime_make, SRC_OT))
		if "GAME WINNER" in str(k.get("label", "")):
			out.append(_ln("Game-winning kick (%s)" % what, t.sp_game_winner, SRC_GW))
	if pats > 0:
		out.append(_ln("Extra point made" if pats == 1 else "Extra points made (%d)" % pats, pats * t.sp_pat_made, SRC_PAT))
	if misses == 0 and fga >= t.sp_perfect_min_fg:
		out.append(_ln("Perfect game", t.sp_perfect_game, SRC_PERFECT))
	if str(ctx.get("outcome", "")) == "W":
		match str(ctx.get("postseason", "")):
			"":
				out.append(_ln("Team win", t.sp_team_win, SRC_WIN))
			"playoff":
				if bool(ctx.get("final", false)):
					out.append(_ln("Championship win", t.sp_championship_win, SRC_TITLE))
				else:
					out.append(_ln("Playoff win", t.sp_playoff_win, SRC_POST_WIN))
			"bowl":
				out.append(_ln("Bowl win", t.sp_playoff_win, SRC_POST_WIN))
			_:
				out.append(_ln("Conference title win", t.sp_playoff_win, SRC_POST_WIN))
	out.append_array(record_lines(ctx.get("records", []), t))
	return out


## Lines for new records (RecordBook events): sp_record each, at most
## sp_record_max_per_game.
static func record_lines(events: Array, t: CareerTuning) -> Array:
	var out: Array = []
	for e in events:
		if out.size() >= t.sp_record_max_per_game:
			break
		if str(e.get("kind", "")) != "record":
			continue
		var what := str(e.get("text", "")).trim_prefix(str(e.get("headline", "")) + ": ")
		out.append(_ln("New record: %s" % what if what != "" else "New record", t.sp_record, SRC_RECORD))
	return out


static func _ln(text: String, sp: int, src: String) -> Dictionary:
	return {"text": text, "sp": sp, "src": src}


## Applies a game's lines (some negative) at once: the balance never goes
## below 0 (a bad game wipes out gains and banked points but never creates
## debt). Each line goes on this week's Results; when the floor stopped part of
## the loss, a "Balance can't go below 0" line shows what wasn't taken.
## Returns {net (the lines' sum), applied (the real change), floored}.
static func apply_lines(c: CareerData, lines: Array) -> Dictionary:
	var net := 0
	for l in lines:
		net += int(l.get("sp", 0))
	var before := c.skill_points
	c.skill_points = maxi(before + net, 0)
	var applied := c.skill_points - before
	var floored := applied - net
	c.sp_season += applied
	c.sp_career += applied
	for l in lines:
		var src := str(l.get("src", l.get("text", "")))
		var sp := int(l.get("sp", 0))
		c.sp_sources[src] = int(c.sp_sources.get(src, 0)) + sp
		if tally is Dictionary:
			tally[src] = int(tally.get(src, 0)) + sp
		c.sp_week.append({"text": str(l.get("text", "")), "sp": sp})
	if floored > 0:
		c.sp_sources[SRC_FLOOR] = int(c.sp_sources.get(SRC_FLOOR, 0)) + floored
		if tally is Dictionary:
			tally[SRC_FLOOR] = int(tally.get(SRC_FLOOR, 0)) + floored
		c.sp_week.append({"text": "Balance can't go below 0 (%d not taken)" % floored, "sp": floored, "floor": true})
	return {"net": net, "applied": applied, "floored": floored > 0}


## End-of-season bonus for the FG% (0 if not good enough).
static func season_bonus(c: CareerData, t: CareerTuning) -> int:
	var s := c.season_stats
	if int(s.get("fg_att", 0)) < t.poor_min_attempts:
		return 0
	var pct := Progression.fg_pct(s)
	if pct >= t.sp_great_season_pct:
		return t.sp_great_season
	if pct >= t.sp_good_season_pct:
		return t.sp_good_season
	return 0
