class_name Progression
extends RefCounted
## Career progression rules: recruiting, academics, college offers, the draft,
## pro contracts, poor seasons, and what each stage's games look like.
## Pure logic over CareerData; CareerManager decides when to call it.
## Tables live in data/career/progression.json, weights in CareerTuning
## ("Academics", "Recruiting", "Draft", "Pro Contracts", "Career End",
## "Stage Difficulty").

const OFFER_FULL := "full"
const OFFER_PARTIAL := "partial"
const OFFER_WALK_ON := "walk_on"
const OFFER_NAMES := {"full": "Full scholarship", "partial": "Partial scholarship",
	"walk_on": "Preferred walk-on"}
const TIERS := ["top", "mid", "small"]


static func rules() -> Dictionary:
	return CareerContent.progression()


static func tier(id: String) -> Dictionary:
	if id == "juco":
		return rules().get("juco", {})
	return rules().get("college_tiers", {}).get(id, {})


# --- season numbers -----------------------------------------------------------------

static func fg_pct(stats: Dictionary) -> float:
	var att := int(stats.get("fg_att", 0))
	return float(stats.get("fg_made", 0)) / att if att > 0 else 0.0


## Sum of a "recruiting" / "draft" / "retention" bonus over the unlocked traits.
static func trait_bonus(c: CareerData, key: String) -> float:
	var b := 0.0
	for id in c.traits:
		b += float(CareerContent.trait_def(str(id)).get("passive", {}).get(key, 0.0))
	return b


## A season with a bad field goal percentage (enough attempts to count).
static func is_poor_season(c: CareerData, t: CareerTuning) -> bool:
	var s := c.season_stats
	return int(s.get("fg_att", 0)) >= t.poor_min_attempts and fg_pct(s) < t.poor_fg_pct


static func _leg(c: CareerData) -> float:
	return (c.stat("power") + c.stat("accuracy")) * 0.5


## Recruiting points earned by this high school / junior college season.
static func recruiting_gain(c: CareerData, t: CareerTuning) -> float:
	var s := c.season_stats
	var w := t.juco_recruiting_weight if c.stage == CareerData.STAGE_JUCO else \
		float(t.recruiting_season_weights[clampi(c.season_in_stage - 1, 0, t.recruiting_season_weights.size() - 1)])
	var pct := (fg_pct(s) - 0.65) * 100.0 if int(s.get("fg_att", 0)) > 0 else -5.0
	var g := t.recruiting_base + t.recruiting_fg_pct * pct \
		+ t.recruiting_long * maxf(float(s.get("long", 0)) - 35.0, 0.0) \
		+ t.recruiting_record * (int(c.record["w"]) - int(c.record["l"])) * t.season_scale(c.stage) \
		+ t.recruiting_leg * (_leg(c) - t.recruiting_leg_from) \
		+ t.recruiting_range * maxf(KickRange.fg_range(c, t) - t.recruiting_range_from, 0.0)
	return w * g + trait_bonus(c, "recruiting") + coach_rec(c, t)


## Points from one game you kicked in: {"total": points, "parts": [[label,
## points], ...]} (CareerTuning "Recruiting per game"). Every stage pays the
## same values: recruiting points (high school, junior college), Draft Points
## (college) or Glory Points (pros, free agents with games). Your kicks only
## (not the backup's); kickoffs don't count. postseason / final: a playoff game
## / the championship game (pros: round_name "Conference Championship" is a
## playoff win, the league final the championship).
static func game_recruiting(c: CareerData, t: CareerTuning, kicks: Array, outcome: String,
		postseason: bool, final: bool, round_name := "", warmups: Array = [], rivalry := false) -> Dictionary:
	var out := {"total": 0.0, "parts": []}
	if game_currency(c.stage) == "":
		return out
	var xp := 0
	var fg := 0.0
	var fg_n := 0
	var miss := 0
	var clutch := 0
	for k in kicks:
		var kind := str(k.get("kind", ""))
		if k.get("backup", false) or not (kind in ["fg", "pat"]):
			continue
		if not k.get("made", false):
			miss += 1
		elif kind == "pat":
			xp += 1
		else:
			fg_n += 1
			fg += float(t.rec_hs_fg_by_band[clampi(int(k.get("yards", 0)) / 10 - 2, 0,
				t.rec_hs_fg_by_band.size() - 1)])
			if "GAME WINNER" in str(k.get("label", "")) or k.get("ot", false):
				clutch += 1
	var parts: Array = []
	if xp > 0:
		parts.append(["Extra points (%d)" % xp, xp * rec_pay(t, t.rec_xp)])
	if fg_n > 0:
		parts.append(["Field goals (%d)" % fg_n, fg])
	if clutch > 0:
		parts.append(["Game-winning / overtime field goals (%d)" % clutch, clutch * rec_pay(t, t.rec_clutch_fg)])
	if miss > 0:
		parts.append(["Misses (%d)" % miss, miss * rec_pay(t, t.rec_miss)])
	if miss == 0 and xp + fg_n > 0:
		parts.append(["Perfect game", rec_pay(t, t.rec_perfect_game)])
	var warm := warmups.filter(func(w: Variant) -> bool: return str(w) in ["pure", "loose"]).size()
	if warm > 0:
		parts.append(["Warmups (%d)" % warm, warm * t.rec_warmup])
	if outcome == "W":
		if final:
			parts.append(["Championship", rec_pay(t, t.rec_title_win)])
		elif postseason:
			parts.append(["Playoff win", rec_pay(t, t.rec_playoff_win)])
		else:
			parts.append(["Win", rec_pay(t, t.rec_win)])
	var total := 0.0
	for p in parts:
		total += float(p[1])
	# The game's multiplier (the biggest one): its extra points as one more line.
	var mult := game_multiplier(t, postseason, final, rivalry)
	if not parts.is_empty() and mult[1] > 1.0:
		var extra := total * (float(mult[1]) - 1.0)
		parts.append(["%s x%d" % [mult[0], roundi(float(mult[1]))], extra])
		total += extra
	out["total"] = total
	out["parts"] = parts
	return out


## [label, multiplier] for a game: the championship game, a playoff game or a
## rivalry game (CareerTuning mult_*; only the biggest), else ["", 1.0].
static func game_multiplier(t: CareerTuning, postseason: bool, final: bool, rivalry: bool) -> Array:
	if final:
		return ["Championship game", t.mult_championship]
	if postseason:
		return ["Playoff game", t.mult_playoff]
	if rivalry:
		return ["Rivalry game", t.mult_rivalry]
	return ["", 1.0]


## A rivalry game: either team names the other as its rival in the team data.
static func is_rivalry(us: Dictionary, them: Dictionary) -> bool:
	var a := str(us.get("id", ""))
	var b := str(them.get("id", ""))
	if a == "" or b == "":
		return false
	return _rival_id(a) == b or _rival_id(b) == a


static func _rival_id(id: String) -> String:
	var rv: Variant = TeamDatabase.team(id).get("rival", {})
	return str((rv as Dictionary).get("id", "")) if rv is Dictionary else ""


## Individual awards (Trophy Room ids) that pay glory_award points.
static func is_individual_award(id: String) -> bool:
	if id == Trophies.GAME_BALL:
		return true
	for stage in Trophies.HONORS:
		if id in Trophies.HONORS[stage]:
			return true
	return false


## Which points a game pays at this stage: "glory" (every playing stage) or ""
## (retired). One currency since recruiting and Draft Points merged into it.
static func game_currency(stage: String) -> String:
	return milestone_currency(stage)


## One achievement's recruiting points (high school, junior college): the
## Glory value times rec_hs_scale, rounded to a whole number per achievement so
## every line on the Results screen is exactly what was added and the lines
## add up to the total. Every stage uses it (Draft and Glory Points too).
static func rec_pay(t: CareerTuning, v: float) -> float:
	return roundf(v * t.rec_hs_scale)


## Overall milestones (CareerTuning overall_milestone_*): the first time the
## shown Overall reaches each one (once per career; flags "overall_milestones"),
## it pays Glory Points: rec_overall_milestones in high school / junior college
## (40-55), else the milestone's number. Several at once if a jump passes
## more than one. Returns the total paid; the Hub shows flags
## "overall_recruit_note" once. (Named for its first use; it covers all stages.)
static func overall_recruiting(c: CareerData, t: CareerTuning) -> float:
	var kind := milestone_currency(c.stage)
	if kind == "":
		return 0.0
	var done := milestones_paid(c)
	var shown := OverallRating.display(c, t)
	var total := 0.0
	var notes := PackedStringArray()
	var m := t.overall_milestone_first
	while m <= t.overall_milestone_last:
		if shown >= m and not (m in done):
			done.append(m)
			var pts := float(t.rec_overall_milestones.get(m, float(m))) \
				if c.stage in [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO] else float(m)
			total += pts
			notes.append("Overall %d: +%d %s" % [m, roundi(pts), CURRENCY_NAMES[kind]])
		m += maxi(t.overall_milestone_step, 1)
	if notes.is_empty():
		return 0.0
	c.flags["overall_milestones"] = done
	add_glory(c, total, "Overall milestones")
	var old := str(c.flags.get("overall_recruit_note", ""))
	c.flags["overall_recruit_note"] = (old + "  " if old != "" else "") + ".  ".join(notes) + "."
	return total


const CURRENCY_NAMES := {"glory": "Glory Points"}


## "glory" for every playing stage, "" (retired) otherwise.
static func milestone_currency(stage: String) -> String:
	if stage in [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO, CareerData.STAGE_COLLEGE,
			CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT]:
		return "glory"
	return ""


## Milestones already paid (also reads the older per-stage flags).
static func milestones_paid(c: CareerData) -> Array:
	var done: Array = (c.flags.get("overall_milestones", []) as Array).duplicate()
	for f in ["overall_recruit", "overall_draft"]:
		for m in c.flags.get(f, []):
			if not (int(m) in done):
				done.append(int(m))
	return done


## Kicker of the Week for this pro game? (CareerTuning kotw_*)
static func kicker_of_the_week(c: CareerData, t: CareerTuning, kicks: Array) -> bool:
	if not (c.stage in [CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT]):
		return false
	var made := 0
	var long := 0
	var winner := false
	for k in kicks:
		var kind := str(k.get("kind", ""))
		if k.get("backup", false) or not (kind in ["fg", "pat"]):
			continue
		if not k.get("made", false):
			return false
		if kind == "fg":
			made += 1
			long = maxi(long, int(k.get("yards", 0)))
			winner = winner or "GAME WINNER" in str(k.get("label", ""))
	return made >= t.kotw_min_fg or (made > 0 and long >= t.kotw_long) or winner


## This pro season's awards from its kicking line: [] / ["Pro Bowl"] /
## ["Pro Bowl", "All-Pro"] (CareerTuning pro_bowl_* / all_pro_*).
static func season_awards(c: CareerData, t: CareerTuning) -> Array:
	if not (c.stage in [CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT]):
		return []
	var s := c.season_stats
	var att := int(s.get("fg_att", 0))
	var pct := fg_pct(s)
	var out: Array = []
	if att >= t.pro_bowl_min_att and pct >= t.pro_bowl_pct:
		out.append("Pro Bowl")
	if att >= t.all_pro_min_att and pct >= t.all_pro_pct and int(s.get("long", 0)) >= t.all_pro_long:
		if not ("Pro Bowl" in out):
			out.append("Pro Bowl")
		out.append("All-Pro")
	return out


## Adds Glory Points (the career's one total; never below 0, no upper limit)
## under a source label, kept in flags "glory_sources" for the Hall of Fame
## screen. Always whole points (rounded), so every line shown adds up to the
## total. Also kept in flags "gp_pending" (by source) until a Results or
## season screen has shown them (CareerManager). Returns the change made.
static func add_glory(c: CareerData, v: float, source: String) -> float:
	var before := c.glory_points
	c.glory_points = maxf(roundf(before) + roundf(v), 0.0)
	var d := c.glory_points - before
	if not is_zero_approx(d):
		var src: Dictionary = c.flags.get("glory_sources", {})
		src[source] = float(src.get(source, 0.0)) + d
		c.flags["glory_sources"] = src
		var pend: Dictionary = c.flags.get("gp_pending", {})
		pend[source] = float(pend.get(source, 0.0)) + d
		c.flags["gp_pending"] = pend
	return d


## A pro season's Glory Points from the contract: glory_contract_min at the
## minimum salary up to glory_contract_max at glory_contract_max_salary.
static func contract_glory(c: CareerData, t: CareerTuning) -> float:
	if c.contract.is_empty():
		return 0.0
	var lo := float(rules().get("contracts", {}).get("min_salary", 45))
	var hi := maxf(float(t.glory_contract_max_salary), lo + 1.0)
	var k := clampf((float(c.contract.get("salary", 0)) - lo) / (hi - lo), 0.0, 1.0)
	return roundf(lerpf(t.glory_contract_min, t.glory_contract_max, k))


## Adds Glory Points from games (the old recruiting name). Returns the change.
static func add_recruiting(c: CareerData, v: float) -> float:
	return add_glory(c, v, "Games")


## The coach's recommendation (relationship), final HS / junior college season only.
static func coach_rec(c: CareerData, t: CareerTuning) -> float:
	var final := (c.stage == CareerData.STAGE_HIGH_SCHOOL and c.season_in_stage >= t.high_school_seasons) \
		or (c.stage == CareerData.STAGE_JUCO and c.season_in_stage >= t.juco_seasons)
	return Relationships.coach_recommendation(c, t) if final else 0.0


## Draft points earned by this college season (times the school's exposure).
static func draft_gain(c: CareerData, t: CareerTuning) -> float:
	var s := c.season_stats
	var w := float(t.draft_season_weights[clampi(c.season_in_stage - 1, 0, t.draft_season_weights.size() - 1)])
	var pct := (fg_pct(s) - 0.7) * 100.0 if int(s.get("fg_att", 0)) > 0 else -5.0
	var g := t.draft_base + t.draft_fg_pct * pct \
		+ t.draft_long * maxf(float(s.get("long", 0)) - 40.0, 0.0) \
		+ t.draft_record * (int(c.record["w"]) - int(c.record["l"])) * t.season_scale(c.stage) \
		+ t.draft_leg * (_leg(c) - t.draft_leg_from) \
		+ t.draft_range * maxf(KickRange.fg_range(c, t) - t.draft_range_from, 0.0)
	var exposure := float(tier(str(c.team.get("tier", "mid"))).get("exposure", 1.0))
	return w * g * exposure + trait_bonus(c, "draft") + Relationships.draft_recommendation(c, t)


## Pro retention (0-100) for the season just played.
static func retention(c: CareerData, t: CareerTuning) -> float:
	var s := c.season_stats
	var pct := (fg_pct(s) - t.retention_fg_ref) * 100.0 * t.season_pct_weight(c.stage) \
		if int(s.get("fg_att", 0)) > 0 else 0.0
	var r := 50.0 + t.retention_fg_pct * pct \
		+ t.retention_long * maxf(float(s.get("long", 0)) - 45.0, 0.0) \
		+ t.retention_clutch * int(s.get("game_winners", 0)) * t.season_scale(c.stage) \
		- t.retention_age * maxf(float(c.age) - 32.0, 0.0) \
		+ t.retention_range * maxf(KickRange.fg_range(c, t) - t.retention_range_from, 0.0) \
		+ c.retention_bonus + trait_bonus(c, "retention") + Reputation.retention_adjust(c, t)
	return clampf(r, 0.0, 100.0)


## End-of-season GPA drift from Intelligence.
static func gpa_drift(c: CareerData, t: CareerTuning) -> float:
	return t.gpa_intelligence_drift * (c.stat("intelligence") - 50.0) / 50.0 \
		+ Relationships.teacher_gpa(c, t)


# --- offers -------------------------------------------------------------------------

## Array.shuffle() uses the global RNG; this one uses the career's seeded rng,
## so the balance simulator gives the same results for the same seed.
static func shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


const SCHOOL_BARS := "res://data/recruiting/school_bars.json"
static var _bars: Dictionary = {}
static var _tier_floor: Dictionary = {}


## Recruiting points a college needs before it can offer (data/recruiting/
## school_bars.json; a school not listed uses its tier's min_recruiting).
static func school_bar(school_id: String, tier_id := "") -> float:
	if _bars.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SCHOOL_BARS)) \
			if FileAccess.file_exists(SCHOOL_BARS) else null
		_bars = (d.get("bars", {}) as Dictionary) if d is Dictionary else {"_none": 0}
	if _bars.has(school_id):
		return float(_bars[school_id])
	if tier_id == "":
		tier_id = str(TeamDatabase.team(school_id).get("tier", "small"))
	return float(tier(tier_id).get("min_recruiting", 1000))


## The lowest bar in a tier: where that tier's first school could offer.
static func tier_floor(tier_id: String) -> float:
	if not _tier_floor.has(tier_id):
		var lo := INF
		for s in TeamDatabase.colleges():
			if str(s.get("tier", "")) == tier_id:
				lo = minf(lo, school_bar(str(s["id"]), tier_id))
		_tier_floor[tier_id] = lo if lo < INF else float(tier(tier_id).get("min_recruiting", 1000))
	return float(_tier_floor[tier_id])


## Offer type a school with this bar could make at this score ("" = none):
## full scholarship at bar + full_margin, partial at the bar, preferred walk-on
## down to bar + walk_on_margin.
static func offer_type_at(score: float, bar: float) -> String:
	var o: Dictionary = rules().get("offers", {})
	var margin := score - bar
	if margin >= float(o.get("full_margin", 120)):
		return OFFER_FULL
	if margin >= 0.0:
		return OFFER_PARTIAL
	if margin >= float(o.get("walk_on_margin", -120)):
		return OFFER_WALK_ON
	return ""


## Best offer type the tier's easiest school could make at this score ("" = none).
static func offer_type(score: float, tier_id: String) -> String:
	return offer_type_at(score, tier_floor(tier_id))


## Most offers a player with this many recruiting points can hold: 0 up to
## offers.max_offers_from, rising evenly to offers.max_offers at
## offers.max_offers_at (30 offers at 1,225 points).
static func offer_limit(score: float) -> int:
	var o: Dictionary = rules().get("offers", {})
	var lo := float(o.get("max_offers_from", 245))
	var hi := float(o.get("max_offers_at", 1225))
	var k := clampf((score - lo) / maxf(hi - lo, 1.0), 0.0, 1.0)
	return roundi(k * float(o.get("max_offers", 30)))


## Does this school need a kicker this season? Fixed per school, season and
## career (offers.need_kicker_pct of schools a year), so a school's answer
## doesn't change when the screen is reopened.
static func needs_kicker(c: CareerData, school_id: String) -> bool:
	var pct := int(rules().get("offers", {}).get("need_kicker_pct", 100))
	return absi(hash("need|%s|%d|%d" % [school_id, c.season, c.created])) % 100 < pct


## A teacher who vouches for you (relationship) adds a little grace.
static func gpa_ok(c: CareerData, tier_id: String) -> bool:
	return c.gpa + Relationships.teacher_grace(c, CareerTuning.get_default()) \
		>= float(tier(tier_id).get("min_gpa", 0.0))


## Adds this season's new offers (and withdraws ones you've fallen far below).
## Returns {"new": [offers], "rescinded": [offers], "blocked_by_gpa": [tier ids]}.
static func update_offers(c: CareerData, rng: RandomNumberGenerator) -> Dictionary:
	var o: Dictionary = rules().get("offers", {})
	var out := {"new": [], "rescinded": [], "blocked_by_gpa": []}
	for off in c.offers.duplicate():
		var margin := c.glory_points - school_bar(str(off["school"]), str(off["tier"]))
		if margin < float(o.get("rescind_margin", -150)) or not gpa_ok(c, str(off["tier"])):
			c.offers.erase(off)
			out["rescinded"].append(off)
	var limits: Array = o.get("max_new_by_season", [0, 1, 2, 4, 4])
	var max_new := int(o.get("juco_max_new", 4)) if c.stage == CareerData.STAGE_JUCO else \
		int(limits[clampi(c.season_in_stage, 0, limits.size() - 1)])
	# How many offers your recruiting points can hold (offer_limit): new ones
	# only fill up to that.
	max_new = mini(max_new, maxi(offer_limit(c.glory_points) - c.offers.size(), 0))
	var have := {}
	for off in c.offers:
		have[str(off["school"])] = true
	for tier_id in TIERS:
		if out["new"].size() >= max_new:
			break
		if offer_type(c.glory_points, tier_id) == "":
			continue  # not even the tier's easiest school could offer
		if not gpa_ok(c, tier_id):
			out["blocked_by_gpa"].append(tier_id)
			continue
		var schools := TeamDatabase.colleges().filter(func(s: Dictionary) -> bool:
			return s.get("tier", "") == tier_id and not have.has(str(s["id"])))
		# The most interested schools offer first (school_interest), so the
		# Recruiting screen's order and the offers agree. The shuffle only
		# breaks ties.
		shuffle(schools, rng)
		var interest := {}
		for s in schools:
			interest[str(s["id"])] = school_interest(c, s)
		schools.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(interest[str(a["id"])]) > float(interest[str(b["id"])]))
		# Each school judges you against its own bar (school_bar). Clearing it
		# makes an offer possible, not certain: the school has to need a kicker
		# this year (needs_kicker), then offers with offers.offer_chance for that
		# offer type. At most per_tier new offers from a tier a season.
		var chance: Dictionary = o.get("offer_chance", {})
		var made := 0
		for s in schools:
			if made >= int(o.get("per_tier", 2)) or out["new"].size() >= max_new:
				break
			var sk := offer_type_at(c.glory_points, school_bar(str(s["id"]), tier_id))
			if sk == "" or not needs_kicker(c, str(s["id"])):
				continue
			if rng.randf() >= float(chance.get(sk, 1.0)):
				continue
			var off := {"school": str(s["id"]), "name": str(s["name"]), "tier": tier_id, "type": sk,
				"season": c.season}
			c.offers.append(off)
			out["new"].append(off)
			have[str(s["id"])] = true
			made += 1
	# Best offers first.
	c.offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return offer_rank(a) > offer_rank(b))
	return out


## How interested a college is in you, 0-100 (Recruiting screen; also which
## school in a tier makes that tier's offer). 50 is where its tier starts
## offering (offer_type: recruiting points == the tier's minimum), about +/- 0.25
## per recruiting point (2.5 per 10) near there (leveling off toward 6..94), plus a fixed
## per-school lean (-6..+6, from the school and the career) so schools in a
## tier differ. An offer keeps a school at least at
## the matching interest; a GPA below the tier's minimum caps it (they can't
## offer). Computed, never saved.
static func school_interest(c: CareerData, school: Dictionary) -> float:
	var tier_id := str(school.get("tier", "small"))
	var margin := c.glory_points - school_bar(str(school.get("id", "")), tier_id)
	# About 0.25 per point near the bar, leveling off toward 94 far above or 6
	# far below it, so the per-school lean always separates schools in a tier
	# (no ties at a cap).
	var v := 50.0 + 44.0 * tanh(margin / (18.0 * CareerData.RECRUITING_SCALE)) + school_lean(c, str(school.get("id", "")))
	var off := {}
	for o in c.offers:
		if str(o.get("school", "")) == str(school.get("id", "")):
			off = o
	if not off.is_empty():
		v = maxf(v, {"full": 85.0, "partial": 65.0, "walk_on": 45.0}.get(str(off.get("type", "")), 45.0))
	elif not gpa_ok(c, tier_id):
		v = minf(v, 35.0)
	return clampf(v, 0.0, 100.0)


## A school's fixed lean toward this career, -6..+6.
static func school_lean(c: CareerData, school_id: String) -> float:
	return float(absi(hash("%s|%d" % [school_id, c.created])) % 13) - 6.0


static func offer_rank(off: Dictionary) -> int:
	var t := 3 - TIERS.find(str(off.get("tier", "small")))
	var k: int = {"full": 3, "partial": 2, "walk_on": 1}.get(str(off.get("type", "")), 0)
	return t * 10 + k


## A college's projected season against its own conference: the chance to
## beat each conference mate (League's score model: strength difference x
## sim_points_per_strength for each side, sim_points_sd of noise each, no home
## edge), summed and scaled to a college season. {"wins", "games", "pct"}.
## Shown on the college choice cards; the simulator's pick weighs it. A
## rough guide: team strengths drift a little every season.
static func projected_record(school_id: String) -> Dictionary:
	var s := TeamDatabase.team(school_id)
	var games := CareerTuning.get_default().games_for(CareerData.STAGE_COLLEGE)
	var mates := TeamDatabase.conference_mates(s)
	if s.is_empty() or mates.is_empty():
		return {"wins": games * 0.5, "games": games, "pct": 0.5}
	var g := League.config()
	var sd := maxf(g.sim_points_sd * sqrt(2.0), 0.1)
	var p := 0.0
	for m in mates:
		var diff := float(s.get("strength", 50.0)) - float(m.get("strength", 50.0))
		p += _norm_cdf(2.0 * diff * g.sim_points_per_strength / sd)
	p /= mates.size()
	return {"wins": p * games, "games": games, "pct": p}


static func _norm_cdf(z: float) -> float:
	# Abramowitz-Stegun approximation (good to about 1e-4).
	var t := 1.0 / (1.0 + 0.2316419 * absf(z))
	var d := 0.3989423 * exp(-z * z / 2.0)
	var q := d * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))))
	return 1.0 - q if z >= 0.0 else q


## Fallbacks when choosing a college: walk-on tryouts at schools that didn't
## offer (GPA permitting), and junior college. Empty when the career is over.
static func fallback_options(c: CareerData, t: CareerTuning) -> Array:
	var out: Array = []
	if c.poor_streak >= t.career_end_poor_streak and c.offers.is_empty():
		return out
	var offered := {}
	for off in c.offers:
		offered[str(off["school"])] = true
	for tier_id in ["mid", "small"]:
		if not gpa_ok(c, tier_id):
			continue
		var schools := TeamDatabase.colleges().filter(func(s: Dictionary) -> bool:
			return s.get("tier", "") == tier_id and not offered.has(str(s["id"])) \
				and not (str(s["id"]) in c.flags.get("failed_tryouts", [])))
		if not schools.is_empty():
			var s: Dictionary = schools[0]
			out.append({"kind": "walk_on_tryout", "school": str(s["id"]), "name": str(s["name"]), "tier": tier_id})
	if c.stage == CareerData.STAGE_HIGH_SCHOOL:
		out.append({"kind": "juco"})
	return out


# --- draft and contracts ----------------------------------------------------------

## {round (0 = undrafted), kind: drafted / camp / open, team, team_name}.
static func draft(c: CareerData, rng: RandomNumberGenerator) -> Dictionary:
	var d: Dictionary = rules().get("draft", {})
	var clubs := TeamDatabase.pro_teams()
	var club: Dictionary = clubs[rng.randi_range(0, clubs.size() - 1)]
	# Character on draft day (Reputation): concerns cost stock; rebuilt clears it.
	var adj := Reputation.draft_adjust(c, CareerTuning.get_default())
	var score := c.glory_points + adj
	var out := {"round": 0, "kind": "open", "team": str(club["id"]), "team_name": str(club["name"]),
		"character": adj, "character_state": Reputation.state(c)}
	for r in d.get("rounds", []):
		if score >= float(r["min"]):
			out["round"] = int(r["round"])
			out["kind"] = "drafted"
			return out
	if score >= float(d.get("udfa_min", 1000)):
		out["kind"] = "camp"
	else:
		out["kind"] = "unwanted"  # no pro team is interested: the career ends after college
	return out


## The draft tier for these draft points: "1st Round" ... "7th Round",
## "Undrafted Free Agent" or "Unwanted" (progression.json "draft").
static func draft_tier_name(score: float) -> String:
	var d: Dictionary = rules().get("draft", {})
	for r in d.get("rounds", []):
		if score >= float(r["min"]):
			return str(r.get("name", "Round %d" % int(r["round"])))
	if score >= float(d.get("udfa_min", 1000)):
		return str(d.get("udfa_name", "Undrafted Free Agent"))
	return str(d.get("unwanted_name", "Unwanted"))


## A contract dict: {team, team_name, years_left, salary, how}.
static func contract(team_id: String, how: String, round_n: int = 0, years := 0, salary := 0) -> Dictionary:
	var k: Dictionary = rules().get("contracts", {})
	var club := TeamDatabase.team(team_id)
	match how:
		"drafted":
			years = int(k.get("rookie_years", {}).get(str(round_n), 3))
			salary = int(k.get("rookie_salary", {}).get(str(round_n), 800000))
		"camp":
			years = int(k.get("camp_years", 2))
			salary = int(k.get("min_salary", 750000))
		"free_agent":
			years = int(k.get("free_agent_years", 1))
			salary = int(k.get("min_salary", 750000))
	return {"team": team_id, "team_name": str(club.get("name", team_id)), "years_left": years,
		"salary": salary, "how": how}


## Re-sign offer at the end of a contract: {years, salary}.
static func resign_offer(score: float, rng: RandomNumberGenerator) -> Dictionary:
	var k: Dictionary = rules().get("contracts", {})
	var yrs: Array = k.get("resign_years", [1, 3])
	return {"years": rng.randi_range(int(yrs[0]), int(yrs[1])),
		"salary": roundi(float(k.get("resign_salary_base", 48)) + float(k.get("resign_salary_per_point", 2.4)) * maxf(score - 50.0, 0.0))}


## A contract's pay: "45 GC" (Glory Cash a season; contracts pay in Glory Cash).
static func money(n: int) -> String:
	return "%d GC" % n


# --- teams and games ------------------------------------------------------------------

## A team dict for CareerData.team / opponents from a TeamDatabase team
## record (saved with the career, so it stays readable if the data changes).
static func team_from(s: Dictionary, level: String) -> Dictionary:
	var out := {"id": s.get("id", ""), "name": s.get("name", "Team"), "mascot": s.get("mascot", ""),
		"short": s.get("short", "???"), "town": s.get("town", ""),
		"colors": s.get("colors", ["#1f3a8a", "#f2b632"]), "strength": float(s.get("strength", 50)),
		"tier": s.get("tier", ""), "division": s.get("division", ""), "conference": s.get("conference", ""),
		"level": level}
	# Optional (story data): stadium capacity and name (Stadiums).
	for k in ["capacity", "stadium"]:
		if s.has(k):
			out[k] = s[k]
	return out


## Who you can play this stage.
static func opponents(c: CareerData) -> Array:
	var pool: Array
	match c.stage:
		CareerData.STAGE_COLLEGE:
			# Mostly your own tier, a few from the others.
			pool = TeamDatabase.colleges()
		CareerData.STAGE_JUCO:
			pool = TeamDatabase.jucos()
		CareerData.STAGE_PRO:
			pool = TeamDatabase.pro_teams()
		_:
			pool = TeamDatabase.high_schools()
	return pool.filter(func(s: Dictionary) -> bool: return s.get("id", "") != c.team.get("id", ""))


## Game parameters for this stage (and college tier):
## {fg_min, fg_max, pat, pressure_bonus, wind_max, posts, width,
##  kickoff_spot, touchback_spot, kickoff_oob_spot}.
static func game_params(c: CareerData, t: CareerTuning) -> Dictionary:
	var p := {"fg_min": t.hs_fg_min_yards, "fg_max": t.hs_fg_max_yards, "pat": t.hs_pat_yards,
		"pressure_bonus": 0.0, "wind_max": t.game_wind_max_mph, "posts": "high_school",
		"width": t.goal_width_high_school}
	match c.stage:
		CareerData.STAGE_COLLEGE, CareerData.STAGE_JUCO:
			var tr := tier(str(c.team.get("tier", "juco")) if c.stage == CareerData.STAGE_COLLEGE else "juco")
			p = {"fg_min": t.college_fg_min_yards,
				"fg_max": mini(t.college_fg_max_yards, int(tr.get("fg_max_yards", t.college_fg_max_yards))),
				"pat": t.college_pat_yards, "pressure_bonus": t.college_pressure_bonus + float(tr.get("pressure_bonus", 0.0)),
				"wind_max": t.college_wind_max_mph, "posts": "college", "width": t.goal_width_college}
		CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT:
			p = {"fg_min": t.pro_fg_min_yards, "fg_max": t.pro_fg_max_yards, "pat": t.pro_pat_yards,
				"pressure_bonus": t.pro_pressure_bonus, "wind_max": t.pro_wind_max_mph, "posts": "pro",
				"width": t.goal_width_pro}
	# Overtime rules (GameSim): high school (Kansas plan), college, pro.
	p["ot"] = "pro" if c.stage in [CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT] else \
		("college" if c.stage in [CareerData.STAGE_COLLEGE, CareerData.STAGE_JUCO] else "hs")
	# Kickoff rules for this stage (KickoffRules, built by CareerGameMode).
	match c.stage:
		CareerData.STAGE_COLLEGE, CareerData.STAGE_JUCO:
			p.merge({"kickoff_spot": t.kickoff_spot_yards_college, "touchback_spot": t.touchback_spot_college,
				"kickoff_oob_spot": t.kickoff_oob_spot_college})
		CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT:
			p.merge({"kickoff_spot": t.kickoff_spot_yards_pro, "touchback_spot": t.touchback_spot_pro,
				"kickoff_oob_spot": t.kickoff_oob_spot_pro})
		_:
			p.merge({"kickoff_spot": t.kickoff_spot_yards, "touchback_spot": t.touchback_spot_hs,
				"kickoff_oob_spot": t.kickoff_oob_spot_hs})
	return p


## The kick scene's look for a game: posts style/width/colors and uniforms
## (see field_goal_game.gd set_look()).
static func look(stage_posts: String, width: float, team: Dictionary, opponent: Dictionary) -> Dictionary:
	var home: Array = team.get("colors", ["#1f3a8a", "#f2b632"])
	var away: Array = opponent.get("colors", ["#a4161a", "#111111"])
	return {"posts": stage_posts, "width": width,
		"accent": Color.from_string(str(home[0]), Color.NAVY_BLUE),
		"accent2": Color.from_string(str(home[1]), Color.GOLD),
		"home": [Color.from_string(str(home[0]), Color.NAVY_BLUE), Color.from_string(str(home[1]), Color.GOLD)],
		"away": [Color.from_string(str(away[0]), Color.DARK_RED), Color.from_string(str(away[1]), Color.BLACK)]}
