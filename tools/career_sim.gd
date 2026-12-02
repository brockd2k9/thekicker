extends Node
## Career balance simulator (not part of the game). Plays many careers with
## different choice strategies through the real CareerManager / ScenarioEngine
## / Progression / GameSim / stat rules, and writes a Markdown report.
##
## Run (from the project folder):
##   godot --headless res://tools/career_sim.tscn -- careers=40 seed=1
## Report: printed, and saved to user://career_sim_report.md
##
## Careers run from freshman year to retirement through the real progression
## (offers, college choice, tryouts, draft, contracts, release, age cap).
## Sim player policy: take the best offer, weighing the team's projected
## record (_pick_offer; no offers: walk-on tryout or junior
## college, 50/50), sign when drafted, take every tryout, re-sign when offered, never
## retire voluntarily. Kicks use a simple make-chance model (stats, distance
## against the field goal range, pressure, narrower posts at higher stages)
## standing in for real swipes. Glory Cash is spent every week by a simple
## balanced policy (_spend: preserve attributes from age 30, then upgrade;
## Step 4 adds spending strategies and perks).
##
## Spending: spend=<style> (balanced, power-first, accuracy-first, perk-hunter,
## lifestyle) makes every career spend that way; default: each style in turn.
##
## Recruiting pacing: barely=N (default 20, 0 = off) also plays N "random"
## careers that sit out sit=0.8 (80%) of their high school games (the backup
## kicks); they appear only in the recruiting pacing section.

## Strategy -> how a choice is scored from its projected stat changes.
## Focused players always take the best-scoring choice; random/mixed don't.
const STRATEGIES := {
	"random": {},
	"mixed": {},
	"always-social": {"social": 1.0, "fun": 1.0, "charisma": 2.0},
	"always-train": {"power": 1.5, "accuracy": 1.5, "resilience": 1.5, "toughness": 1.5, "ambition": 1.0},
	"ambitious": {"ambition": 2.0, "leadership": 1.0, "intelligence": 1.0},
	# A reasonable player leaning one way: strongly prefers one personality
	# stat, mildly likes any other personality gain.
	"lean-charisma": {"charisma": 3.0, "ambition": 0.5, "leadership": 0.5, "intelligence": 0.5},
	"lean-ambition": {"ambition": 3.0, "charisma": 0.5, "leadership": 0.5, "intelligence": 0.5},
	"lean-leadership": {"leadership": 3.0, "charisma": 0.5, "ambition": 0.5, "intelligence": 0.5},
	"lean-intelligence": {"intelligence": 3.0, "charisma": 0.5, "ambition": 0.5, "leadership": 0.5},
}
const FOCUSED := ["always-social", "always-train", "ambitious", "lean-charisma", "lean-ambition",
	"lean-leadership", "lean-intelligence"]
## Progression values scenario choices carry count a little for every strategy.
## Glory Cash spending styles (each career gets one, in turn; maintenance
## from 30 is on for half of each style). w: attribute weights (buy the lowest
## level for its weight); perks: perks this style saves up for as soon as
## their requirements are met (any = every perk, cheapest first); spare:
## other perks are bought only with this many times their cost in hand.
const SPEND := {
	"balanced": {"w": {"power": 1.0, "accuracy": 1.0, "resilience": 1.0, "toughness": 1.0},
		"perks": [], "spare": 2.0},
	"power-first": {"w": {"power": 3.0, "accuracy": 1.2, "resilience": 0.8, "toughness": 0.8},
		"perks": ["big_leg", "cannon", "hang_time"], "spare": 3.0},
	"accuracy-first": {"w": {"power": 1.2, "accuracy": 3.0, "resilience": 1.0, "toughness": 0.8},
		"perks": ["laser", "smooth_swing", "ice_in_the_veins"], "spare": 3.0},
	"perk-hunter": {"w": {"power": 1.0, "accuracy": 1.0, "resilience": 1.0, "toughness": 1.0},
		"perks": ["any"], "spare": 1.0},
	# Lifestyle (the Glory Cash shop, Lifestyle): balanced attributes, but saves
	# for the next sensible item on LIFESTYLE_WISHLIST and buys it when it can
	# keep a season's bills in hand (_shop).
	"lifestyle": {"w": {"power": 1.0, "accuracy": 1.0, "resilience": 1.0, "toughness": 1.0},
		"perks": [], "spare": 2.0, "shop": true},
}
## The lifestyle style's shopping list, in order: the next item that is open
## (not owned, not locked by stage / Overall / requirements) is the one it
## saves for. Practical first (a coach, a car, a home, a better truck, income), flex last.
const LIFESTYLE_WISHLIST := ["kicking_coach", "used_car", "tiny_home", "nutritionist", "truck", "car_wash",
	"luxury_suv", "starter_home", "gym", "sports_psychologist", "upper_class_home", "recovery_room",
	"home_gym", "restaurant", "movie_theater", "car_dealership", "sports_bar", "pro_podcast_studio",
	"kicking_camp", "charity_foundation", "lake_house", "mansion", "clothing_line", "motorsports_team",
	"lambo", "yacht"]
## Share of (the next item's price + a season's bills) the lifestyle style
## keeps back from attribute upgrades while it saves.
const LIFESTYLE_SAVE := 0.6
const PROGRESS_WEIGHT := {"recruiting": 0.03, "draft": 0.02, "retention": 0.3, "grades": 3.0}

var _kt: KickTuning
var _rng := RandomNumberGenerator.new()
## make=0.85: every field goal and tryout kick is made with this chance (to test
## systems by kicker quality, e.g. benching); 0 = the normal make-chance model.
## bench=0 turns benching off (before/after comparisons).
var _fixed_make := 0.0
## Kick challenges: proposed conversions (conv=path, default the test
## fixture) and their pass chances, summed per conversion / FG% bucket /
## fitness variant: {key: [sum of pass chance, count]}.
var _conv: Array = []
var _chal := {}
var _scen_count := {}  # id -> appearances
var _ret_by_scen := {}
var _practice := "normal"  # scenario id -> [standing applied by choices, times]
var _scen_careers := {}  # id -> careers that saw it
## impact -> [choices, full results shown] (ScenarioEngine.result_reasons).
var _impact_count := {}
## Share of high school games the current career sits out (the barely-plays
## careers; 0 for every strategy run).
var _sit_out := 0.0
var _barely: Array = []
## Field goals the sim player kicked (not extra points), by level and spot
## bucket: {"hs": {"all": [made, att], "left": [..], "middle": [..], "right": [..]}}.
var _fg_tally := {}
var _sit_out_report := 0.8
## spend=<style>: every career spends one way (a SPEND key), for comparisons
## such as spend=lifestyle vs spend=balanced; "" = each style in turn.
var _force_spend := ""


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	var careers := int(args.get("careers", 40))
	_rng.seed = int(args.get("seed", 1))
	_fixed_make = float(args.get("make", 0.0))
	_force_spend = str(args.get("spend", "")) if SPEND.has(str(args.get("spend", ""))) else ""
	# bench=0: benching off (for before/after comparisons).
	if str(args.get("bench", "1")) == "0":
		CareerTuning.get_default().bench_max_per_season = 0
	# fans=0: followers give nothing (effects on vs off); tag=X: every choice
	# gets X followers buzz, an estimate of the story session's tags.
	# set=key:value,key:value overrides tuning values for this run (what-ifs).
	for kv in str(args.get("set", "")).split(",", false):
		var pair := kv.split(":")
		if pair.size() == 2:
			CareerTuning.get_default().set(pair[0], float(pair[1]))
	# impact=guess: untagged scenes get ScenarioEngine.guess_impact() (an
	# estimate of the story session's minor / major tags); default: their tag.
	ScenarioEngine.impact_guess = str(args.get("impact", "")) == "guess"
	Followers.effects_off = str(args.get("fans", "1")) == "0"
	Followers.sim_choice_buzz = float(args.get("tag", 0.0))
	# weather=clear: every game clear and mild (WeatherRoll's debug override),
	# to see what the weather costs (before / after comparisons).
	if str(args.get("weather", "")) == "clear":
		WeatherRoll.forced = {"type": WeatherRoll.CLEAR, "temp_f": 65}
	# colrange=lo:hi: college team strengths spread over lo..hi within each
	# division (leagues.json college "strength_range"), for comparisons.
	var cr := str(args.get("colrange", "")).split(":")
	if cr.size() == 2:
		var lg: Dictionary = TeamDatabase._leagues.duplicate(true)
		lg["levels"]["college"]["strength_range"] = [float(cr[0]), float(cr[1])]
		TeamDatabase.load_data(TeamDatabase._raw, lg, TeamDatabase._palette)
	# recx=formula:game:choices:milestones multiplies the high school / junior
	# college recruiting sources (season formula with the coach's word and the
	# postseason; per-game points; scenario choices; Overall milestones).
	var rx := str(args.get("recx", "")).split(":")
	if rx.size() == 4:
		_scale_recruiting(float(rx[0]), float(rx[1]), float(rx[2]), float(rx[3]))
	# barx=f: every college offer bar x f (school_bars.json, the tiers'
	# min_recruiting) with the offer rules on the same scale (progression.json
	# offers: max_offers_from / max_offers_at, full / walk-on / rescind margins).
	if args.has("barx"):
		_scale_bars(float(args["barx"]))
	# rep=0: character reputation and suspensions have no effect.
	Reputation.off = str(args.get("rep", "1")) == "0"
	# practice=normal (default) / light / hard / sensible (hard when rested,
	# light when tired): every career's weekly practice intensity.
	_practice = str(args.get("practice", "normal"))
	var conv_path := str(args.get("conv", "res://tests/fixtures/kick_challenge_conversions.json"))
	var cj: Variant = JSON.parse_string(FileAccess.get_file_as_string(conv_path))
	_conv = cj.get("conversions", []) if cj is Dictionary else []
	_kt = load("res://tuning/kick_tuning.tres")
	var problems := CareerContent.validate()
	var t0 := Time.get_ticks_msec()
	var results := {}
	# probe=1: only the aging probe (fast, for tuning Aging); income=N sets its
	# Glory Cash per season (default: the run's measured pro average, or 50).
	if str(args.get("probe", "0")) == "1":
		print(_aging_probe(float(args.get("income", 50))))
		get_tree().quit()
		return
	for strat in STRATEGIES:
		results[strat] = []
		for i in careers:
			results[strat].append(_play_career(strat, i))
	# Barely plays: random choices, most high school games sat out. Kept out of
	# every other table (only the recruiting pacing section reads them).
	_sit_out = clampf(float(args.get("sit", 0.8)), 0.0, 1.0)
	_sit_out_report = _sit_out
	var keep := [_scen_count.duplicate(true), _ret_by_scen.duplicate(true), _scen_careers.duplicate(true),
		_impact_count.duplicate(true), _chal.duplicate(true)]
	for i in int(args.get("barely", 20)):
		_barely.append(_play_career("random", i))
	_sit_out = 0.0
	_scen_count = keep[0]
	_ret_by_scen = keep[1]
	_scen_careers = keep[2]
	_impact_count = keep[3]
	_chal = keep[4]
	# dump=<path>: every career's key results as JSON (bar calibration).
	if args.has("dump"):
		var rows: Array = []
		for st in results:
			for r in results[st]:
				var row := {"strategy": st}
				for k in ["hs_recruiting", "draft_score", "draft", "hof_score", "hof_tier", "glory_final", "pro_seasons"]:
					if r.has(k):
						row[k] = r[k]
				rows.append(row)
		var df := FileAccess.open(str(args["dump"]), FileAccess.WRITE)
		if df:
			df.store_string(JSON.stringify(rows))
			df.close()
	var report := _report(results, careers, problems, Time.get_ticks_msec() - t0)
	report += "\n".join(_fg_spot_section()) + "\n"
	print("\n".join(_fg_spot_section()))
	var pro_gc: Array = []
	for st in results:
		for r in results[st]:
			pro_gc.append_array(r.get("gc_seasons", {}).get("pro", []))
	report += _aging_probe(_avgf(pro_gc) if not pro_gc.is_empty() else 50.0)
	print(report)
	var f := FileAccess.open("user://career_sim_report.md", FileAccess.WRITE)
	if f:
		f.store_string(report)
		f.close()
		print("Saved: ", ProjectSettings.globalize_path("user://career_sim_report.md"))
	get_tree().quit()


## The offer a sim player signs: the best offer level (Progression.offer_rank:
## tier, then scholarship) traded against the team's projected record
## (Progression.projected_record): each 20 points of projected win % is worth
## one step of offer_rank's tier (10). A weak Top program loses to a decent
## Mid-major offer; a close call keeps the higher tier. Non-offers stay last.
static func _pick_offer(opts: Array) -> Dictionary:
	var best: Dictionary = opts[0]
	var best_v := -INF
	for o in opts:
		if str(o["kind"]) != "offer":
			continue
		var off: Dictionary = o["offer"]
		var v := float(Progression.offer_rank(off)) \
			+ 50.0 * (float(Progression.projected_record(str(off["school"]))["pct"]) - 0.5)
		if v > best_v:
			best_v = v
			best = o
	return best


## barx=: scales the offer bars and the offer rules in memory (not the files).
func _scale_bars(f: float) -> void:
	Progression.school_bar("")  # loads the bar list
	for k in Progression._bars:
		Progression._bars[k] = roundf(float(Progression._bars[k]) * f)
	Progression._tier_floor.clear()
	var rules := Progression.rules()
	for t in rules.get("college_tiers", {}).values():
		t["min_recruiting"] = roundf(float(t.get("min_recruiting", 0)) * f)
	var o: Dictionary = rules.get("offers", {})
	for k in ["max_offers_from", "max_offers_at", "full_margin", "walk_on_margin", "rescind_margin"]:
		if o.has(k):
			o[k] = roundf(float(o[k]) * f)


## recx=: scales the default CareerTuning / PostseasonConfig recruiting values.
func _scale_recruiting(formula: float, game: float, choices: float, milestones: float) -> void:
	var t := CareerTuning.get_default()
	for k in ["recruiting_base", "recruiting_fg_pct", "recruiting_long", "recruiting_record", "recruiting_leg",
			"recruiting_range", "rel_rec_bonus", "rel_rec_penalty"]:
		t.set(k, float(t.get(k)) * formula)
	var pc := Postseason.config()
	if pc != null:
		pc.set("recruiting_per_win", float(pc.get("recruiting_per_win")) * formula)
		pc.set("recruiting_title", float(pc.get("recruiting_title")) * formula)
	t.rec_hs_scale *= game  # per-game points (not the pros' Glory Points)
	t.scenario_recruiting_scale *= choices
	var ms := {}
	for k in t.rec_overall_milestones:
		ms[k] = float(t.rec_overall_milestones[k]) * milestones
	t.rec_overall_milestones = ms


# --- one career -----------------------------------------------------------------------

## A new sim career, everything random in it taken from the run's seed (_rng),
## so the same seed gives the same careers and the same report.
func _new_career(n: int) -> CareerData:
	# Every career starts at Hoboken High School, as in the game.
	var c := CareerData.create("Sim %d" % n, CareerTuning.get_default())
	c.team = Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	# The creation time seeds the league, relationships and recruiting interest.
	c.created = 1_700_000_000 + (_rng.randi() % 100_000_000)
	# Game-day weather (WeatherRoll): CareerData.create draws it from the global,
	# unseeded RNG, so without this every run had different weather.
	c.weather_seed = _rng.randi()
	return c


func _play_career(strat: String, n: int) -> Dictionary:
	var c := _new_career(n)
	var m := CareerManager.new(c)
	m.rng.seed = _rng.randi()
	m._start_season(false)
	ScenarioEngine.progress_tally = {}
	var out := {"hs_traits": [], "col_traits": [], "weeks": 0, "low_weeks": 0, "life_sum": {},
		"life_hist": {}, "seen": {}, "reached": {"high_school": true}, "events": [],
		"college_tier": "", "college_type": "", "draft": {},
		"strat": strat, "spend": _force_spend if _force_spend != "" else SPEND.keys()[n % SPEND.size()],
		"maint": (n % 2 == 0) if _force_spend != "" else (n / SPEND.size()) % 2 == 0,
		"spent": {"attributes": 0, "perks": 0, "maintenance": 0, "lifestyle": 0, "upkeep": 0}, "max_range": 0.0}
	var guard := 0
	while c.phase != CareerManager.PHASE_RETIRED and guard < 30000:
		guard += 1
		if c.stage == CareerData.STAGE_COLLEGE and out["college_tier"] == "":
			out["college_tier"] = str(c.team.get("tier", ""))
			out["college_type"] = str(c.team.get("offer_type", ""))
		if not (c.stage in out["reached"]):
			out["reached"][c.stage] = true
		match c.phase:
			CareerManager.PHASE_WEEK_START:
				_pick_practice(c, m.tuning)
				var e0 := c.stat("energy")
				var hurt0 := c.is_injured()
				if c.week == 1:
					out["_chal_start"] = _challenge_probs(m)
				m.begin_week()
				_count_fatigue(c, m.tuning, out, e0, hurt0)
				for id in c.pending_scenarios:
					_count_scen(id, out)
				_track_life(c, m.tuning, out)
			CareerManager.PHASE_EPILOGUE:
				_count_scen(str(c.pending_scenarios[0]), out)
				_count_impact(m.choose(_choose(c, m.current_scenario(), strat, m.tuning)))
			CareerManager.PHASE_HALL:
				m.finish_hall_of_fame()
			CareerManager.PHASE_SCENARIO, CareerManager.PHASE_OFFSEASON:
				var key := "%d_%s" % [c.season, c.stage]
				if c.phase == CareerManager.PHASE_OFFSEASON and out.get("_off", "") != key:
					out["_off"] = key
					for id in c.pending_scenarios:
						_count_scen(id, out)
				var sid := str(m.current_scenario().get("id", ""))
				# The choice's own standing change (not retention_bonus before /
				# after: the last offseason choice starts a season, which resets it).
				var co := m.choose(_choose(c, m.current_scenario(), strat, m.tuning))
				_count_impact(co)
				var dr := float((co.get("progress", {}) as Dictionary).get("retention", 0.0))
				if dr != 0.0:
					var a: Array = _ret_by_scen.get(sid, [0.0, 0])
					a[0] += dr
					a[1] += 1
					_ret_by_scen[sid] = a
			CareerManager.PHASE_OUTLOOK:
				if _sit_out > 0.0 and c.stage == CareerData.STAGE_HIGH_SCHOOL and _rng.randf() < _sit_out:
					m._bench_game()  # sits out: the backup kicks (as a grades / suspension week)
				else:
					m.start_game()
			CareerManager.PHASE_GAME:
				m.finish_game(_play_game(m))
				_count_ot(c, out)
			CareerManager.PHASE_RESULTS:
				_spend(c, m.tuning, out)
				m.end_week()
			CareerManager.PHASE_SEASON_END:
				_snapshot(m, out)
				_record_challenges(m, out)
				m.end_season()
				if c.phase == CareerManager.PHASE_RECRUITING and m._stage_done() \
						and c.stage == CareerData.STAGE_HIGH_SCHOOL:
					out["hs_recruiting"] = c.recruiting_score
					out["hs_gpa"] = c.gpa
					out["hs_offers"] = c.offers.duplicate(true)
				if c.phase == CareerManager.PHASE_DRAFT and c.stage == CareerData.STAGE_COLLEGE:
					out["rep_draft"] = Reputation.state(c)
					# The same kicker's draft day with each reputation (a counterfactual).
					var keep_flags := c.flags.duplicate()
					var cf := {}
					for st in ["", "concerns", "rebuilt"]:
						c.flags.erase(Reputation.CONCERNS)
						c.flags.erase(Reputation.REBUILT)
						if st == "concerns":
							c.flags[Reputation.CONCERNS] = true
						elif st == "rebuilt":
							c.flags[Reputation.CONCERNS] = true
							c.flags[Reputation.REBUILT] = true
						var rr := RandomNumberGenerator.new()
						cf[st] = str(Progression.draft(c, rr)["kind"])
					c.flags = keep_flags
					out["rep_cf"] = cf
					out["draft_score"] = c.draft_score
					out["draft"] = c.draft_result.duplicate()
			CareerManager.PHASE_RECRUITING:
				m.continue_recruiting()
			CareerManager.PHASE_COLLEGE_CHOICE:
				var opts := m.college_options()
				if opts.is_empty():
					out["events"].append("no_options")
					m.retire("no_options")
				else:
					var o: Dictionary = _pick_offer(opts)
					if o["kind"] != "offer":
						# No offers: half go the walk-on route, half junior college.
						var fall: Array = opts.filter(func(x): return x["kind"] == ("juco" if _rng.randf() < 0.5 else "walk_on_tryout"))
						if not fall.is_empty():
							o = fall[0]
					out["events"].append(("offer_" + str(o["offer"]["tier"])) if o["kind"] == "offer" else str(o["kind"]))
					m.choose_college(o)
			CareerManager.PHASE_TRYOUT:
				# Skills is open at every step: banked points (the season bonus,
				# a free-agent year) are spent before the kicks.
				_spend(c, m.tuning, out)
				var made := _tryout(c)
				var ok := made >= int(c.tryout.get("need", 3))
				out["events"].append("tryout_%s_%s" % [c.tryout.get("purpose", ""), "pass" if ok else "fail"])
				m.finish_tryout(made)
			CareerManager.PHASE_DRAFT:
				if str(c.draft_result.get("kind", "")) == "drafted":
					m.sign_drafted()
				else:
					m.take_tryout()
			CareerManager.PHASE_CONTRACT:
				var st := str(c.contract.get("status", ""))
				if st in ["released", "not_resigned"]:
					out["events"].append(st)
				m.contract_continue()
	out["end_traits"] = c.traits.duplicate()
	out["perks"] = c.perks.duplicate()
	out["slumps"] = int(c.flags.get("kick_slumps", 0))
	# Benching: how often, how long, auditions, and whether the career ended soon after.
	out["benches"] = int(c.bench.get("benches", 0))
	out["bench_weeks"] = int(c.bench.get("weeks_total", 0))
	out["bench_last_season"] = int(c.bench.get("season", -1))
	out["end_season"] = c.season
	out["auditions_passed"] = (out["events"] as Array).count("tryout_job_pass")
	out["auditions_failed"] = (out["events"] as Array).count("tryout_job_fail")
	out["choice_progress"] = (ScenarioEngine.progress_tally as Dictionary).duplicate()
	var dg := 0.0
	var rg := 0.0
	for h in c.history:
		dg += float(h.get("draft_gain", 0.0))
		if str(h.get("stage", "")) == CareerData.STAGE_HIGH_SCHOOL:
			rg += float(h.get("recruiting", 0.0)) - rg if false else 0.0
	out["draft_season_gain"] = dg
	# Recruiting points at the end of each high school year (freshman..senior)
	# and high school field goal attempts (playing time).
	var by_year := []
	var hs_att := 0
	var hs_made := 0
	for h in c.history:
		if str(h.get("stage", "")) == CareerData.STAGE_HIGH_SCHOOL:
			by_year.append(float(h.get("recruiting", 0.0)))
			hs_att += int(h.get("stats", {}).get("fg_att", 0))
			hs_made += int(h.get("stats", {}).get("fg_made", 0))
	out["rec_by_year"] = by_year
	# College team record (regular season + postseason as recorded) and the
	# school's base strength (the first college signed with).
	var cw := 0
	var cl := 0
	var cs := 0
	for h in c.history:
		if str(h.get("stage", "")) == CareerData.STAGE_COLLEGE:
			cw += int(h.get("record", {}).get("w", 0))
			cl += int(h.get("record", {}).get("l", 0))
			cs += 1
			if not out.has("col_team"):
				var tr := TeamDatabase.team(str(h.get("team_id", "")))
				out["col_team"] = str(h.get("team_id", ""))
				out["col_strength"] = float(tr.get("strength", 50.0))
	if cs > 0:
		out["col_record"] = [cw, cl, cs]
	out["hs_fg_att"] = hs_att
	out["hs_fg_made"] = hs_made
	ScenarioEngine.progress_tally = null
	out["seasons"] = c.history.size()
	# Postseason per season: [stage, status, wins].
	out["post"] = c.history.map(func(h: Dictionary) -> Array:
		var ps: Dictionary = h.get("postseason", {})
		return [str(h.get("stage", "")), str(ps.get("status", "")), int(ps.get("w", 0))])
	# Followers at the end of every season: [stage, season_in_stage, followers].
	out["fans"] = c.history.map(func(h: Dictionary) -> Array:
		return [str(h.get("stage", "")), int(h.get("season_in_stage", 1)), int(h.get("followers", 0))])
	out["fans_peak"] = maxi(int(c.social.get("peak", 0)), c.followers)
	out["virals"] = int(c.social.get("virals", 0))
	var pm := 0
	var pa := 0
	for h in c.history:
		if str(h.get("stage", "")) == CareerData.STAGE_PRO:
			pm += int(h.get("stats", {}).get("fg_made", 0))
			pa += int(h.get("stats", {}).get("fg_att", 0))
	out["pro_fg"] = float(pm) / pa if pa > 0 else -1.0
	out["rep_end"] = Reputation.state(c)
	out["fatigue_lost"] = float(c.fatigue.get("lost_total", 0.0))
	var hof: Dictionary = c.retirement.get("hof", {})
	out["hof_tier"] = str(hof.get("tier", "none"))
	out["hof_score"] = int(hof.get("score", 0))
	out["glory_final"] = c.glory_points
	out["money_salary"] = int(c.money_log.get("salary", 0))
	out["money_choices"] = int(c.money_log.get("choices_in", 0)) - int(c.money_log.get("choices_out", 0))
	out["suspensions"] = c.suspensions_total
	out["fg_pct"] = float(c.career_totals.get("fg_made", 0)) / maxf(float(c.career_totals.get("fg_att", 0)), 1.0)
	var src := {}
	var aged := {}
	var aging_seasons := 0
	for h in c.history:
		for k in h.get("gc_sources", {}):
			src[k] = int(src.get(k, 0)) + int(h["gc_sources"][k])
		if int(h.get("age", 0)) >= m.tuning.aging_start_age:
			aging_seasons += 1
		for k in h.get("aged", {}):
			aged[k] = float(aged.get(k, 0.0)) + float(h["aged"][k])
	out["gc_src"] = src
	out["aged"] = aged
	out["aging_seasons"] = aging_seasons
	out["retire_reason"] = str(c.retirement.get("reason", "unfinished"))
	out["retire_age"] = c.age
	out["pro_seasons"] = c.history.filter(func(h: Dictionary) -> bool:
		return h.get("stage", "") == CareerData.STAGE_PRO).size()
	out["trophies"] = {}
	for id in Trophies.ids():
		out["trophies"][id] = Trophies.count(c, id)
	for id in out["seen"]:
		_scen_careers[id] = int(_scen_careers.get(id, 0)) + 1
	return out


## Stats at the end of high school and of college.
func _snapshot(m: CareerManager, out: Dictionary) -> void:
	var c := m.data
	# Glory Cash earned this season (before the season bonus), by stage.
	var sps: Dictionary = out.get("gc_seasons", {})
	var st := "college" if c.stage == CareerData.STAGE_JUCO else c.stage
	(sps.get_or_add(st, []) as Array).append(c.gc_season + GloryCash.season_bonus(c, m.tuning))
	out["gc_seasons"] = sps
	# Every season: [stage, FG%, net GC (bonus included), FG attempts, GC from
	# games (game lines incl. misses and the floor), floor].
	var game_gc := 0
	for k in [GloryCash.SRC_FG, GloryCash.SRC_PAT, GloryCash.SRC_MISS, GloryCash.SRC_OT, GloryCash.SRC_GW,
			GloryCash.SRC_PERFECT, GloryCash.SRC_WIN, GloryCash.SRC_POST_WIN, GloryCash.SRC_TITLE,
			GloryCash.SRC_RECORD, GloryCash.SRC_FLOOR]:
		game_gc += int(c.gc_sources.get(k, 0))
	var fa := int(c.season_stats.get("fg_att", 0))
	(out.get_or_add("season_rows", []) as Array).append([st if st != "free_agent" else "pro",
		float(c.season_stats.get("fg_made", 0)) / maxf(fa, 1.0), c.gc_season + GloryCash.season_bonus(c, m.tuning),
		fa, game_gc, int(c.gc_sources.get(GloryCash.SRC_FLOOR, 0))])
	# Lifestyle: this season's Income & Expenses (settled entering the season
	# summary) and what's owned.
	var rep: Dictionary = Lifestyle.state(c)["report"]
	if int(rep.get("season", -1)) == c.season:
		for l in rep.get("lines", []):
			var g := int(l.get("gc", 0))
			if g < 0:
				out["spent"]["upkeep"] += -g
			elif str(l.get("text", "")).begins_with("Pro salary"):
				out["ls_salary"] = int(out.get("ls_salary", 0)) + g
			if str(l.get("text", "")).begins_with("Repossessed") or str(l.get("text", "")).begins_with("Let go"):
				out["ls_repo"] = int(out.get("ls_repo", 0)) + 1
	(out.get_or_add("ls_owned", []) as Array).append([st if st != "free_agent" else "pro", Lifestyle.owned_items(c).size()])
	# Overall (OverallRating): best pro season (before that season's aging).
	if c.stage in [CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT]:
		out["pro_peak_ovr"] = maxf(float(out.get("pro_peak_ovr", 0.0)), OverallRating.value(c, m.tuning))
	var tag := ""
	if c.stage == CareerData.STAGE_HIGH_SCHOOL and c.season_in_stage >= m.tuning.high_school_seasons:
		tag = "hs"
	elif c.stage == CareerData.STAGE_COLLEGE and c.season_in_stage >= m.tuning.college_seasons:
		tag = "col"
	if tag == "":
		return
	out[tag + "_traits"] = c.traits.duplicate()
	out[tag + "_personality"] = c.personality.duplicate()
	out[tag + "_football"] = c.football.duplicate()
	# Attribute points bought with Glory Cash vs everything else (scenario
	# choices' direct football changes), since the start.
	var bought := 0.0
	var total := 0.0
	for k in CareerData.GROUP_KEYS[CareerData.FOOTBALL]:
		bought += float(c.gc_upgrades.get(k, 0.0))
		total += c.stat(k) - m.tuning.start_football
	out[tag + "_bought"] = bought
	out[tag + "_direct"] = total - bought
	out[tag + "_range"] = KickRange.fg_range(c, m.tuning)
	out[tag + "_ovr"] = OverallRating.value(c, m.tuning)


func _count_impact(co: Dictionary) -> void:
	if co.is_empty():
		return
	var imp := str(co.get("impact", "normal"))
	var a: Array = _impact_count.get(imp, [0, 0])
	a[0] += 1
	a[1] += 0 if (co.get("reasons", []) as Array).is_empty() else 1
	_impact_count[imp] = a


func _count_scen(id: String, out: Dictionary) -> void:
	_scen_count[id] = int(_scen_count.get(id, 0)) + 1
	out["seen"][id] = true


func _track_life(c: CareerData, t: CareerTuning, out: Dictionary) -> void:
	out["weeks"] += 1
	var low := c.stat("energy") < t.low_energy_threshold or c.stat("health") < t.low_health_threshold \
		or c.stat("fun") < t.low_fun_threshold or c.stat("social") < t.low_social_threshold
	if low:
		out["low_weeks"] += 1
	for k in CareerData.GROUP_KEYS[CareerData.LIFE]:
		out["life_sum"][k] = float(out["life_sum"].get(k, 0.0)) + c.stat(k)
		var hist: Dictionary = out["life_hist"].get(k, {})
		var b := clampi(int(c.stat(k) / 20.0), 0, 4)
		hist[b] = int(hist.get(b, 0)) + 1
		out["life_hist"][k] = hist


func _choose(c: CareerData, s: Dictionary, strat: String, t: CareerTuning) -> int:
	var choices: Array = s.get("choices", [])
	var open: Array = []
	for i in choices.size():
		if ScenarioEngine.choice_lock(c, choices[i]) == "":
			open.append(i)
	if open.is_empty():
		return 0
	var use := strat
	if strat == "mixed":
		use = FOCUSED[_rng.randi_range(0, FOCUSED.size() - 1)]
	if use == "random":
		return open[_rng.randi_range(0, open.size() - 1)]
	var weights: Dictionary = STRATEGIES[use]
	var best: int = open[0]
	var best_score := -INF
	for i in open:
		var p := CareerStats.preview(c, choices[i].get("stats", {}), t)
		var score := _rng.randf() * 0.01  # tie-break
		for g in p:
			for k in p[g]:
				score += float(p[g][k]) * float(weights.get(k, 0.0))
		var prog := ScenarioEngine.progress_changes(choices[i])
		for k in prog:
			score += float(prog[k]) * float(PROGRESS_WEIGHT.get(k, 0.0))
		if score > best_score:
			best_score = score
			best = i
	return best


## Make chance stand-in for a real kick: stats, distance (past your range),
## pressure, and narrower posts at higher stages.
## Balanced spending: Power and Accuracy count 1.5x, Resilience and Toughness
## 1x; the next point goes to the lowest weighted attribute it can afford.
func _spend(c: CareerData, t: CareerTuning, out: Dictionary) -> void:
	var style: Dictionary = SPEND[out["spend"]]
	# From age 30 (half the careers): preserve Power, Accuracy, Toughness, Resilience.
	if out["maint"]:
		for st in ["power", "accuracy", "toughness", "resilience"]:
			var before := c.glory_cash
			if Aging.maintain(c, st, t):
				out["spent"]["maintenance"] += before - c.glory_cash
	# Perks: the style's own (save up for them once their requirements are met),
	# then any other with `spare` x its cost in hand.
	var saving := false
	var wanted: Array = style["perks"]
	var ids: Array = Perks.defs().map(func(d: Dictionary) -> String: return str(d["id"]))
	ids.sort_custom(func(a: String, b: String) -> bool: return Perks.cost(Perks.def(a)) < Perks.cost(Perks.def(b)))
	for id in ids:
		var mine: bool = "any" in wanted or id in wanted
		var d := Perks.def(id)
		if Perks.owned(c, id) or not Perks.requirements_met(c, d):
			continue
		var cost := Perks.cost(d)
		if mine or c.glory_cash >= cost * float(style["spare"]):
			if Perks.buy(c, id):
				out["spent"]["perks"] += cost
			elif mine:
				saving = true
	var keep := _shop(c, t, out) if bool(style.get("shop", false)) else 0
	if not saving:
		var w: Dictionary = style["w"]
		for guard in 200:
			var best := ""
			for s in w:
				if GloryCash.affordable(c, s, t) and (best == "" or c.stat(s) / w[s] < c.stat(best) / w[best]):
					best = s
			if best == "":
				break
			var cost := GloryCash.cost(c, best, t)
			if c.glory_cash - cost < keep or not GloryCash.upgrade(c, best, t):
				break
			out["spent"]["attributes"] += cost
	out["max_range"] = maxf(float(out["max_range"]), KickRange.fg_range(c, t))


## The lifestyle style's shopping (LIFESTYLE_WISHLIST): buys the next open
## item when it can still cover a season's bills afterwards, records when the
## first car / home / investment came, and returns the Glory Cash to keep back
## from attributes (saving for the next item).
func _shop(c: CareerData, t: CareerTuning, out: Dictionary) -> int:
	# Always keep the next season-end's bills (upkeep + staff) in hand.
	var tot0 := Lifestyle.season_totals(c, t)
	var reserve := int(tot0["upkeep"]) + int(tot0["staff"])
	for guard in 10:
		var next := ""
		for id in LIFESTYLE_WISHLIST:
			if not Lifestyle.owns(c, id) and not Lifestyle.locked(c, id, t):
				# The daily driver doesn't stack: skip a car no better than the one owned.
				var tier := int(Lifestyle.effects(Lifestyle.item(id)).get("commute", 0))
				if tier > 0 and str(Lifestyle.item(id).get("category", "")) == Lifestyle.VEHICLES \
						and tier <= Lifestyle.commute_tier(c):
					continue
				next = id
				break
		if next == "":
			break
		var tot := Lifestyle.season_totals(c, t)
		var bills := int(tot["upkeep"]) + int(tot["staff"])
		var d := Lifestyle.item(next)
		var price := Lifestyle.net_price(c, next, t)
		var after := int(d.get("upkeep_per_season", 0)) + int(d.get("cost_per_season", 0))
		if c.glory_cash < price + bills + after:
			return maxi(roundi(LIFESTYLE_SAVE * (price + bills + after)), bills)
		if not Lifestyle.buy(c, next, t):
			break
		out["spent"]["lifestyle"] += price
		(out.get_or_add("bought", []) as Array).append(next)
		var cat := str(d.get("category", ""))
		var key := str({Lifestyle.VEHICLES: "first_car", Lifestyle.HOMES: "first_home",
			Lifestyle.INVESTMENTS: "first_investment"}.get(cat, ""))
		if key == "first_car" and int(Lifestyle.effects(d).get("commute", 0)) == 0:
			key = ""
		if key != "" and not out.has(key):
			out[key] = {"stage": "college" if c.stage == CareerData.STAGE_JUCO else c.stage, "age": c.age,
				"season": c.season, "pro_season": c.pro_seasons() + (1 if c.stage == CareerData.STAGE_PRO else 0)}
	var tot1 := Lifestyle.season_totals(c, t)
	return maxi(reserve, int(tot1["upkeep"]) + int(tot1["staff"]))


## Stand-in make chance. prof (optional): this game's KickProfile, so the
## game-day range (life stats, weather, perks) and the wind effect (Toughness,
## Wind Reader...) count; wind_mph: the kick's crosswind. spot_x: the ball's
## spot (BallSpot, m from the middle): the range is measured to the posts
## (true_yards) and the accuracy term uses the center kick with the same
## opening between the uprights (equivalent_yards).
const WIND_MAKE_COST := 0.003  # make chance lost per mph of crosswind at wind_mult 1.0


func _make_chance(c: CareerData, yards: int, pressure: float, stage: String, prof: KickProfile = null,
		wind_mph := 0.0, spot_x := 0.0) -> float:
	if _fixed_make > 0.0:
		return _fixed_make
	var acc := c.stat("accuracy") / 100.0
	var res := c.stat("resilience") / 100.0
	var range := prof.fg_range if prof != null else KickRange.fg_range(c, CareerTuning.get_default())
	var reach := BallSpot.true_yards(yards, spot_x)
	if reach > range:
		return 0.02  # past your range: a full flick falls short
	var narrow: float = {"college": 0.03, "juco": 0.03, "pro": 0.06, "free_agent": 0.06}.get(stage, 0.0)
	var long_pen := maxf(reach - (range - 6.0), 0.0) * 0.03
	var aim_yards := BallSpot.equivalent_yards(yards, spot_x,
		CareerTuning.get_default().goal_width_for(stage) * 0.5)
	# The wind's real push (Wind.push_mph: harder above 15 mph, harder still for
	# a wet ball, capped), in mph-equivalent, at the old cost per mph.
	var mods := prof.to_kick_modifiers() if prof != null else null
	var wind := absf(Wind.push_mph(wind_mph, _kt if _kt != null else KickRange.kick_tuning(), mods)) \
		* WIND_MAKE_COST / maxf((_kt if _kt != null else KickRange.kick_tuning()).wind_push_scale, 0.001)
	var p := 0.97 - (aim_yards - 20) * 0.011 * (1.6 - acc) - pressure * 0.12 * (1.3 - res) - narrow - long_pen - wind
	return clampf(p, 0.15, 0.98)


func _tryout(c: CareerData) -> int:
	var made := 0
	var i := 0
	for d in c.tryout.get("distances", []):
		var p := _make_chance(c, int(d), float(c.tryout.get("pressure", 0.3)) + 0.08 * i, str(c.tryout.get("stage", "pro")))
		if _rng.randf() < p:
			made += 1
		i += 1
	return made


## A whole game with the make-chance model.
func _play_game(m: CareerManager) -> Dictionary:
	var c := m.data
	var sim := m.new_game_sim(_kt)
	var prof := m.profile()
	var guard := 0
	while guard < 1000:
		guard += 1
		var e := sim.next()
		match str(e.get("type", "")):
			"end":
				break
			"warmup":
				var r := _rng.randf()
				sim.set_warmup("pure" if r < 0.5 else ("loose" if r < 0.8 else "skipped"))
			"call":
				match str(e["kind"]):
					"fg", "pat":
						var made := _rng.randf() < _make_chance(c, int(e["yards"]),
							float(e.get("pressure", 0.0)), c.stage, prof, float(e.get("wind", 0.0)),
							float(e.get("spot_x", 0.0)))
						if str(e["kind"]) == "fg" and _sit_out <= 0.0:
							_tally_fg(c.stage, float(e.get("spot_x", 0.0)), made)
						sim.resolve_call({"made": made})
					"kickoff":
						var q := clampf(_rng.randf() * 0.6 + c.stat("power") / 100.0 * 0.4, 0.0, 1.0)
						sim.resolve_call({"quality": q, "carry": 40.0 + q * 25.0, "text": "Kickoff."})
					"onside":
						sim.resolve_call({"recovered": _rng.randf() < 0.2, "text": "Onside."})
	return sim.summary()


## Count one field goal the sim player kicked (level, spot bucket).
func _tally_fg(stage: String, spot_x: float, made: bool) -> void:
	var lvl := _level_of(stage)
	if not _fg_tally.has(lvl):
		_fg_tally[lvl] = {"all": [0, 0], "left": [0, 0], "middle": [0, 0], "right": [0, 0]}
	var bucket := _spot_bucket(lvl, spot_x)
	for k in ["all", bucket]:
		_fg_tally[lvl][k][1] += 1
		if made:
			_fg_tally[lvl][k][0] += 1


static func _level_of(stage: String) -> String:
	match stage:
		CareerData.STAGE_HIGH_SCHOOL:
			return "hs"
		CareerData.STAGE_COLLEGE, CareerData.STAGE_JUCO:
			return "college"
	return "pro"


func _spot_bucket(lvl: String, spot_x: float) -> String:
	return BallSpot.bucket(spot_x, BallSpotConfig.get_default().hash_offset(lvl if lvl != "hs" else
		BallSpotConfig.LEVEL_HIGH_SCHOOL))


## FG% by level and spot (the sim player's field goals, extra points not included).
func _fg_spot_section() -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## Field goals by level and spot (sim player, extra points not included)")
	L.append("")
	L.append("| Level | FG% (made / att) | Left Hash | Middle | Right Hash |")
	L.append("|---|---|---|---|---|")
	for lvl in ["hs", "college", "pro"]:
		if not _fg_tally.has(lvl):
			continue
		var row: Dictionary = _fg_tally[lvl]
		var cells := PackedStringArray()
		for k in ["all", "left", "middle", "right"]:
			var v: Array = row[k]
			cells.append("%.1f%% (%d / %d)" % [100.0 * v[0] / maxi(v[1], 1), v[0], v[1]])
		L.append("| %s | %s |" % [{"hs": "High school", "college": "College", "pro": "Pro"}[lvl], " | ".join(cells)])
	L.append("")
	return L


# --- report ---------------------------------------------------------------------------

## Trophy Room (Trophies / TrophyConfig): how many careers win each trophy,
## and how many times on average for those that do.
func _trophy_report(L: PackedStringArray, all: Array) -> void:
	L.append("## Trophies (share of careers that won it, and times won per winner)")
	L.append("")
	L.append("| Trophy | Careers | Times (avg / max) |")
	L.append("|---|---|---|")
	for id in Trophies.ids():
		var won := all.filter(func(r): return int(r.get("trophies", {}).get(id, 0)) > 0)
		var n: Array = won.map(func(r): return int(r["trophies"][id]))
		L.append("| %s | %s | %s |" % [Trophies.def(id)["name"] + " (" + id + ")", _pct(won.size(), all.size()),
			"%.1f / %d" % [_avgf(n), n.max()] if not n.is_empty() else "-"])
	L.append("")


func _report(results: Dictionary, n: int, problems: PackedStringArray, ms: int) -> String:
	var t := CareerTuning.get_default()
	var all: Array = []
	for s in results:
		all.append_array(results[s])
	var L := PackedStringArray()
	L.append("# Career balance report")
	L.append("")
	L.append("%d careers per strategy (%d total), freshman year to retirement. %.1f s. Content problems: %d." % [
		n, all.size(), ms / 1000.0, problems.size()])
	L.append("Personality change scale %.2f. Trait thresholds: %s." % [t.personality_change_scale, _thresholds()])
	L.append("")
	# --- progression
	L.append("## How far careers get (share of careers)")
	L.append("")
	L.append("| Strategy | College | via JUCO | via walk-on | Pro | Drafted | Pro seasons (avg / max) | Retire age (avg) |")
	L.append("|---|---|---|---|---|---|---|---|")
	var rows := results.duplicate()
	rows["ALL"] = all
	for s in rows:
		var rs: Array = rows[s]
		var drafted := rs.filter(func(r): return str(r["draft"].get("kind", "")) == "drafted").size()
		var ps: Array = rs.map(func(r): return int(r["pro_seasons"]))
		L.append("| %s | %s | %s | %s | %s | %s | %.1f / %d | %.1f |" % [s,
			_pct(rs.filter(func(r): return r["reached"].has("college")).size(), rs.size()),
			_pct(rs.filter(func(r): return r["reached"].has("juco")).size(), rs.size()),
			_pct(rs.filter(func(r): return "tryout_walk_on_pass" in r["events"]).size(), rs.size()),
			_pct(rs.filter(func(r): return r["reached"].has("pro")).size(), rs.size()),
			_pct(drafted, rs.size()), _avgf(ps), ps.max() if not ps.is_empty() else 0,
			_avgf(rs.map(func(r): return int(r["retire_age"])))])
	L.append("")
	_trophy_report(L, all)
	L.append("## Routes and fallbacks (all strategies)")
	L.append("")
	var ev := {}
	for r in all:
		var seen := {}
		for e in r["events"]:
			if not seen.has(e):
				ev[e] = int(ev.get(e, 0)) + 1
				seen[e] = true
	L.append("| Event (at least once in a career) | Careers |")
	L.append("|---|---|")
	var keys := ev.keys()
	keys.sort()
	for k in keys:
		L.append("| %s | %s |" % [k, _pct(ev[k], all.size())])
	L.append("")
	L.append("| College entered as | Top | Mid-major | Small |")
	L.append("|---|---|---|---|")
	for typ in ["full", "partial", "walk_on"]:
		var cells := PackedStringArray()
		for tier_id in ["top", "mid", "small"]:
			cells.append(_pct(all.filter(func(r): return r["college_tier"] == tier_id and r["college_type"] == typ).size(), all.size()))
		L.append("| %s | %s |" % [Progression.OFFER_NAMES.get(typ, typ), " | ".join(cells)])
	L.append("")
	L.append("| Draft result | Careers |")
	L.append("|---|---|")
	var dk := {}
	for r in all:
		var d: Dictionary = r["draft"]
		var key: String = "never reached the draft" if d.is_empty() else \
			("round %d" % int(d["round"]) if d.get("kind") == "drafted" else \
			str({"camp": "undrafted, camp invite", "unwanted": "unwanted (career over)"}.get(str(d.get("kind")), "undrafted, open tryout")))
		dk[key] = int(dk.get(key, 0)) + 1
	var dkeys := dk.keys()
	dkeys.sort()
	for k in dkeys:
		L.append("| %s | %s |" % [k, _pct(dk[k], all.size())])
	L.append("")
	L.append("| Retirement reason | Careers |")
	L.append("|---|---|")
	var rr := {}
	for r in all:
		rr[r["retire_reason"]] = int(rr.get(r["retire_reason"], 0)) + 1
	for k in rr:
		L.append("| %s | %s |" % [k, _pct(rr[k], all.size())])
	L.append("")
	L.append("## Recruiting and academics at the end of high school (mean, p10-p90)")
	L.append("")
	L.append("| Strategy | Recruiting score | GPA | Offers (avg) | Best offer: top / mid / small / none |")
	L.append("|---|---|---|---|---|")
	for s in results:
		var rs: Array = results[s]
		var best := {"top": 0, "mid": 0, "small": 0, "none": 0}
		for r in rs:
			var offs: Array = r.get("hs_offers", [])
			best[str(offs[0]["tier"]) if not offs.is_empty() else "none"] += 1
		L.append("| %s | %s | %s | %.1f | %s / %s / %s / %s |" % [s, _dist_key(rs, "hs_recruiting"),
			_dist_key(rs, "hs_gpa", true), _avgf(rs.map(func(r): return (r.get("hs_offers", []) as Array).size())),
			_pct(best["top"], rs.size()), _pct(best["mid"], rs.size()), _pct(best["small"], rs.size()), _pct(best["none"], rs.size())])
	L.append("")
	L.append("Draft score at the end of college (careers that got there): %s" % _dist_key(all.filter(func(r): return r.has("draft_score")), "draft_score"))
	L.append("")
	# --- traits
	L.append("## Traits unlocked")
	L.append("")
	L.append("| Strategy | End of HS: avg | 0 / 1-2 / 3+ | End of college: avg | 0 / 1-2 / 3-4 / 5+ | End of career: avg |")
	L.append("|---|---|---|---|---|---|")
	for s in results:
		var rc: Array = results[s].filter(func(r): return r.has("col_personality"))
		var hs := _counts(results[s], "hs_traits")
		var col := _counts(rc, "col_traits")
		L.append("| %s | %.1f | %s | %.1f | %s | %.1f |" % [s, _avg(hs), _bucket(hs, [[0, 0], [1, 2], [3, 99]]),
			_avg(col), _bucket(col, [[0, 0], [1, 2], [3, 4], [5, 99]]), _avg(_counts(results[s], "end_traits"))])
	L.append("")
	L.append("(End-of-college numbers only count careers that finished 4 college seasons.)")
	L.append("")
	L.append("## Personality, end of high school (mean, p10-p90)")
	L.append("")
	L.append("| Strategy | Charisma | Ambition | Leadership | Intelligence |")
	L.append("|---|---|---|---|---|")
	for s in results:
		var cells := PackedStringArray()
		for k in CareerData.GROUP_KEYS[CareerData.PERSONALITY]:
			cells.append(_dist(results[s], "hs_personality", k))
		L.append("| %s | %s |" % [s, " | ".join(cells)])
	L.append("")
	L.append("## Football stats, end of HS -> end of college (mean)")
	L.append("")
	L.append("| Strategy | Power | Accuracy | Resilience | Toughness |")
	L.append("|---|---|---|---|---|")
	for s in results:
		var rc: Array = results[s].filter(func(r): return r.has("col_football"))
		var cells := PackedStringArray()
		for k in CareerData.GROUP_KEYS[CareerData.FOOTBALL]:
			cells.append("%d -> %d" % [roundi(_mean(results[s], "hs_football", k)), roundi(_mean(rc, "col_football", k))])
		L.append("| %s | %s |" % [s, " | ".join(cells)])
	L.append("")
	L.append("## Glory Cash and range")
	L.append("")
	L.append("Glory Cash earned per season (mean, season bonus included), attribute points bought with")
	L.append("Glory Cash vs gained directly from scenario choices (4 attributes, summed, since the")
	L.append("start), and field goal range, at the end of high school / college.")
	L.append("")
	L.append("| Strategy | GC / season HS | GC / season college | GC / season pro | Bought HS / col | Direct HS / col | FG range HS / col |")
	L.append("|---|---|---|---|---|---|---|")
	for s in results:
		var per := {}
		for st in ["high_school", "college", "pro"]:
			var xs: Array = []
			for r in results[s]:
				xs.append_array(r.get("gc_seasons", {}).get(st, []))
			per[st] = ("%.0f" % _avgf(xs)) if not xs.is_empty() else "-"
		var rc: Array = results[s].filter(func(r): return r.has("col_bought"))
		var rh: Array = results[s].filter(func(r): return r.has("hs_bought"))
		var f := func(rs: Array, key: String) -> String:
			return ("%.0f" % _avgf(rs.map(func(r): return float(r[key])))) if not rs.is_empty() else "-"
		L.append("| %s | %s | %s | %s | %s / %s | %s / %s | %s / %s |" % [s, per["high_school"], per["college"], per["pro"],
			f.call(rh, "hs_bought"), f.call(rc, "col_bought"), f.call(rh, "hs_direct"), f.call(rc, "col_direct"),
			f.call(rh, "hs_range"), f.call(rc, "col_range")])
	L.append("")
	L.append_array(_income_sections(results, all))
	L.append_array(_skill_sections(all, t))
	L.append_array(_overall_section(all, t))
	L.append_array(_lifestyle_section(all, t))
	L.append_array(_followers_sections(results, all, t))
	L.append_array(_challenge_sections())
	L.append_array(_reputation_section(all))
	L.append_array(_age_section(all))
	L.append_array(_retention_section(all))
	L.append_array(_ot_section(all))
	L.append_array(_post_section(all))
	L.append_array(_fatigue_section(all))
	L.append_array(_savings_section(all))
	L.append_array(_hof_section(all))
	L.append_array(_progress_sources(all))
	# --- life
	L.append("## Life stats (average over every week played; share of weeks with any life stat low)")
	L.append("")
	L.append("| Strategy | Health | Energy | Fun | Social | Weeks with a low stat |")
	L.append("|---|---|---|---|---|---|")
	for s in results:
		var weeks := 0.0
		var low := 0.0
		var sums := {}
		for r in results[s]:
			weeks += r["weeks"]
			low += r["low_weeks"]
			for k in r["life_sum"]:
				sums[k] = float(sums.get(k, 0.0)) + r["life_sum"][k]
		var cells := PackedStringArray()
		for k in CareerData.GROUP_KEYS[CareerData.LIFE]:
			cells.append(str(roundi(float(sums.get(k, 0.0)) / maxf(weeks, 1.0))))
		L.append("| %s | %s | %s |" % [s, " | ".join(cells), _pct(roundi(low), roundi(weeks))])
	L.append("")
	L.append("Distribution of weekly values (all strategies):")
	L.append("")
	L.append("| Stat | 0-19 | 20-39 | 40-59 | 60-79 | 80-100 |")
	L.append("|---|---|---|---|---|---|")
	for k in CareerData.GROUP_KEYS[CareerData.LIFE]:
		var hist := [0, 0, 0, 0, 0]
		for r in all:
			var h: Dictionary = r["life_hist"].get(k, {})
			for b in h:
				hist[int(b)] += int(h[b])
		var tot: int = hist.reduce(func(a, x): return a + x, 0)
		L.append("| %s | %s |" % [CareerData.STAT_NAMES[k], " | ".join(PackedStringArray(hist.map(func(x): return _pct(x, tot))))])
	L.append("")
	# --- scenario impact
	L.append("## Scenario impact (choices made; full result shown vs a quick toast)")
	L.append("")
	L.append("Tags: %s. Stat scale minor / normal / major: %.2f / %.2f / %.2f." % [
		"estimated (impact=guess)" if ScenarioEngine.impact_guess else "from the data",
		CareerTuning.get_default().impact_scale_minor, CareerTuning.get_default().impact_scale_normal,
		CareerTuning.get_default().impact_scale_major])
	L.append("")
	L.append("| Impact | Choices | Share | Full result | Toast only |")
	L.append("|---|---|---|---|---|")
	var all_ch := 0
	for imp in ScenarioEngine.IMPACTS:
		all_ch += int(_impact_count.get(imp, [0, 0])[0])
	for imp in ScenarioEngine.IMPACTS:
		var a: Array = _impact_count.get(imp, [0, 0])
		L.append("| %s | %d | %s | %s | %s |" % [imp, a[0], _pct(a[0], all_ch), _pct(a[1], a[0]), _pct(a[0] - a[1], a[0])])
	L.append("")
	# --- scenarios
	L.append("## Scenario appearances (all strategies; per career, and share of careers that saw it)")
	L.append("")
	L.append("| Scenario | Stage | Gate | Per career | Careers |")
	L.append("|---|---|---|---|---|")
	for sc in CareerContent.scenarios():
		if sc.get("draft", false):
			continue  # no content yet; never picked
		var id := str(sc["id"])
		var gate := ScenarioEngine.requirement_text(sc.get("requires", {}))
		if sc.has("beat"):
			gate = "story beat"
		elif sc.get("follow_up_only", false):
			gate = "follow-up"
		elif gate == "" and not (sc.get("requires", {}) as Dictionary).is_empty():
			gate = "stat/score requirement"
		L.append("| %s | %s | %s | %.2f | %s |" % [id, ", ".join(PackedStringArray(sc.get("stages", []))).replace("high_school", "HS"),
			gate, float(_scen_count.get(id, 0)) / all.size(), _pct(int(_scen_careers.get(id, 0)), all.size())])
	return "\n".join(L) + "\n"


func _thresholds() -> String:
	var parts := PackedStringArray()
	for tr in CareerContent.traits():
		parts.append("%s (%s)" % [tr["name"], CareerStats.trait_requirement_text(tr)])
	return ", ".join(parts)


static func _pct(k: int, total: int) -> String:
	return "%d%%" % roundi(100.0 * k / maxi(total, 1))


static func _counts(rs: Array, key: String) -> Array:
	return rs.map(func(r: Dictionary) -> int: return (r.get(key, []) as Array).size())


static func _avg(xs: Array) -> float:
	return float(xs.reduce(func(a: float, x: int) -> float: return a + x, 0.0)) / maxi(xs.size(), 1)


static func _avgf(xs: Array) -> float:
	var s := 0.0
	for x in xs:
		s += float(x)
	return s / maxi(xs.size(), 1)


static func _bucket(xs: Array, ranges: Array) -> String:
	var parts := PackedStringArray()
	for r in ranges:
		var k := xs.filter(func(x: int) -> bool: return x >= r[0] and x <= r[1]).size()
		parts.append(_pct(k, xs.size()))
	return " / ".join(parts)


static func _mean(rs: Array, key: String, stat: String) -> float:
	var s := 0.0
	var n := 0
	for r in rs:
		if r.has(key):
			s += float(r[key][stat])
			n += 1
	return s / maxi(n, 1)


static func _dist(rs: Array, key: String, stat: String) -> String:
	var v: Array = rs.filter(func(r): return r.has(key)).map(func(r: Dictionary) -> float: return float(r[key][stat]))
	return _fmt_dist(v, false)


static func _dist_key(rs: Array, key: String, decimals := false) -> String:
	var v: Array = rs.filter(func(r): return r.has(key)).map(func(r: Dictionary) -> float: return float(r[key]))
	return _fmt_dist(v, decimals)


static func _fmt_dist(v: Array, decimals: bool) -> String:
	if v.is_empty():
		return "-"
	v.sort()
	var mean := 0.0
	for x in v:
		mean += float(x)
	mean /= v.size()
	var p10: float = v[clampi(int(0.1 * (v.size() - 1)), 0, v.size() - 1)]
	var p90: float = v[clampi(int(0.9 * (v.size() - 1)), 0, v.size() - 1)]
	if decimals:
		return "%.2f (%.2f-%.2f)" % [mean, p10, p90]
	return "%d (%d-%d)" % [roundi(mean), roundi(p10), roundi(p90)]


# --- followers -------------------------------------------------------------------------

const FAN_STAGES := [["high_school", 4, "End of high school"], ["college", 4, "End of college"],
	["pro", 1, "Pro season 1"], ["pro", 3, "Pro season 3"], ["pro", 6, "Pro season 6"], ["pro", 10, "Pro season 10"]]


static func _fans_at(r: Dictionary, stage: String, sis: int) -> int:
	for e in r.get("fans", []):
		if e[0] == stage and int(e[1]) == sis:
			return int(e[2])
	return -1


static func _fan_dist(v: Array) -> String:
	if v.is_empty():
		return "-"
	v.sort()
	var med: int = v[v.size() / 2]
	var p10: int = v[clampi(int(0.1 * (v.size() - 1)), 0, v.size() - 1)]
	var p90: int = v[clampi(int(0.9 * (v.size() - 1)), 0, v.size() - 1)]
	return "%s (%s-%s)" % [Followers.short(med), Followers.short(p10), Followers.short(p90)]


func _followers_sections(results: Dictionary, all: Array, t: CareerTuning) -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## Followers (median, p10-p90)")
	L.append("")
	L.append("Extra choice tags: %s. Effects: %s." % ["none (kicks, seasons, viral moments, benching, the audition, "
		+ "and the followers / conduct tags already in the scenario data)"
		if Followers.sim_choice_buzz == 0.0 else "+%.1f buzz on every choice (an estimate of tags still to come)"
		% Followers.sim_choice_buzz,
		"off" if Followers.effects_off else "on"])
	L.append("")
	var head := "| Group | Careers |"
	var sep := "|---|---|"
	for fs in FAN_STAGES:
		head += " %s |" % fs[2]
		sep += "---|"
	L.append(head + " Peak | Viral moments / career |")
	L.append(sep + "---|---|")
	var groups := {"ALL": all}
	for st in SPEND:
		groups["spend: " + st] = all.filter(func(r): return r["spend"] == st)
	for q in [[0.0, 0.65, "FG% under 65"], [0.65, 0.75, "FG% 65-75"], [0.75, 0.85, "FG% 75-85"], [0.85, 1.01, "FG% 85+"]]:
		groups[q[2]] = all.filter(func(r): return float(r["fg_pct"]) >= q[0] and float(r["fg_pct"]) < q[1])
	for g in groups:
		var rs: Array = groups[g]
		var row := "| %s | %d |" % [g, rs.size()]
		for fs in FAN_STAGES:
			var v: Array = rs.map(func(r): return _fans_at(r, fs[0], fs[1])).filter(func(x): return x >= 0)
			row += " %s |" % _fan_dist(v)
		row += " %s | %.1f |" % [_fan_dist(rs.map(func(r): return int(r["fans_peak"]))),
			_avgf(rs.map(func(r): return int(r["virals"])))]
		L.append(row)
	L.append("")
	# Tiers: share of careers at each tier at the end of each season (by stage).
	L.append("## Follower tiers: share of careers at or above each tier at the end of a season")
	L.append("")
	L.append("(How often a scenario gated at that tier could appear that season. Careers still playing that season.)")
	L.append("")
	var thead := "| Season | Careers |"
	var tsep := "|---|---|"
	for i in range(1, Followers.TIER_NAMES.size()):
		thead += " %s |" % Followers.tier_label(i, t)
		tsep += "---|"
	L.append(thead)
	L.append(tsep)
	for st in [["high_school", 4, "HS"], ["college", 4, "College"], ["pro", 12, "Pro"]]:
		for sis in range(1, int(st[1]) + 1):
			var v: Array = all.map(func(r): return _fans_at(r, st[0], sis)).filter(func(x): return x >= 0)
			if v.is_empty():
				continue
			var row := "| %s %d | %d |" % [st[2], sis, v.size()]
			for i in range(1, Followers.TIER_NAMES.size()):
				row += " %s |" % _pct(v.filter(func(x): return x >= Followers.threshold(i, t)).size(), v.size())
			L.append(row)
	L.append("")
	return L


# --- kick challenges ----------------------------------------------------------------

## When each conversion can happen: stage, seasons in stage, and when in the
## season ("start": week 1, "end": the offseason after it, "mid": average).
const CHAL_WHEN := {
	"hs_showcase": ["high_school", 1, 3, "end"], "hs_scholarship_camp": ["high_school", 3, 3, "end"],
	"HS_040": ["high_school", 2, 2, "mid"], "HS_121": ["high_school", 3, 3, "end"],
	"HS_016": ["high_school", 1, 1, "mid"], "hs_kicker_battle": ["high_school", 1, 3, "mid"],
	"col_walkon_battle": ["college", 1, 1, "start"], "col_combine_invite": ["college", 4, 4, "end"],
}
const FITNESS := ["normal", "tired", "heavy_legs", "injured"]


const QUALITIES := [0.6, 0.7, 0.8, 0.9]
const FIT_WOBBLE := 0.15
const FIT_SPREAD := 0.04


## Pass chance of every conversion that can happen now, for copies of this
## kicker at each quality (expected game FG%, by setting Accuracy and
## Resilience; same age, Power and range) and fitness:
## {conv index: {quality: {fitness: chance}}}.
func _challenge_probs(m: CareerManager) -> Dictionary:
	var out := {}
	if _fixed_make > 0.0:
		return out
	var c := m.data
	var t := m.tuning
	var idx: Array = []
	for i in _conv.size():
		var w: Array = CHAL_WHEN.get(str(_conv[i]["scenario"]), [])
		var stage := "college" if c.stage == CareerData.STAGE_JUCO else c.stage
		if not w.is_empty() and w[0] == stage and c.season_in_stage >= int(w[1]) and c.season_in_stage <= int(w[2]):
			idx.append(i)
	if idx.is_empty():
		return out
	var copies := {}
	for q in QUALITIES:
		copies[q] = _quality_copy(c, t, q)
	for i in idx:
		var byq := {}
		for q in QUALITIES:
			if copies[q] == null:
				continue
			var res := {}
			for f in FITNESS:
				res[f] = _pass_chance(copies[q], t, _conv[i]["replace"]["kick_challenge"], f)
			byq[q] = res
		out[i] = byq
	return out


## A copy of the kicker at normal fitness (life stats at the start values, no
## modifiers or injury) whose expected FG% is about q; null if unreachable.
func _quality_copy(c: CareerData, t: CareerTuning, q: float) -> Variant:
	var k := CareerData.from_dict(c.to_dict())
	for s in CareerData.GROUP_KEYS[CareerData.LIFE]:
		k.set_stat(s, t.start_life)
	k.week_modifiers = []
	k.injury = {"weeks_left": 0, "severity": 0.0}
	var lo := 0.0
	var hi := 100.0
	for it in 14:
		var mid := (lo + hi) * 0.5
		k.set_stat("accuracy", mid)
		k.set_stat("resilience", mid)
		if _expected_fg(k, t) < q:
			lo = mid
		else:
			hi = mid
	k.set_stat("accuracy", hi)
	k.set_stat("resilience", hi)
	# Out of reach on Accuracy alone (a 90% freshman, a 60% senior): move
	# Power too (a strong kicker has range well past the distances).
	var fg := _expected_fg(k, t)
	if absf(fg - q) > 0.025:
		var up := fg < q
		lo = k.stat("power") if up else 0.0
		hi = 100.0 if up else k.stat("power")
		for it in 14:
			var mid := (lo + hi) * 0.5
			k.set_stat("power", mid)
			if _expected_fg(k, t) < q:
				lo = mid
			else:
				hi = mid
		k.set_stat("power", hi)
	if absf(_expected_fg(k, t) - q) > 0.025:
		return null
	return k


## A kicker's expected field goal % in games: the make model averaged over
## the stage's field goal distances (fg_min up to range - 1), pressure 0.4.
func _expected_fg(k: CareerData, t: CareerTuning) -> float:
	var prof := KickProfile.build(k, t)
	var gp := Progression.game_params(k, t)
	var hi := mini(int(gp["fg_max"]), floori(prof.fg_range) - 1)
	var stage := "college" if k.stage == CareerData.STAGE_JUCO else k.stage
	var s := 0.0
	var n := 0
	for d in range(int(gp["fg_min"]), hi + 1):
		s += _make_chance(k, d, 0.4, stage, prof)
		n += 1
	return s / maxi(n, 1)


## This kicker (already a quality copy) at a fitness: the chance to make
## `need` of the challenge's kicks.
func _pass_chance(base: CareerData, t: CareerTuning, kc: Dictionary, fitness: String) -> float:
	var k := base
	if fitness != "normal":
		k = CareerData.from_dict(base.to_dict())
	match fitness:
		"tired":
			k.set_stat("energy", 25.0)
		"heavy_legs":
			k.week_modifiers = ["heavy_legs"]
		"injured":
			k.injury = {"weeks_left": 2, "severity": 0.5}
	var prof := KickProfile.build(k, t)
	var stage := "pro" if k.stage in [CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT] else \
		("high_school" if k.stage == CareerData.STAGE_HIGH_SCHOOL else "college")
	# The make model only sees fitness through range; in the kick scene being
	# tired or hurt also adds aim wobble and spread (estimate: FIT_WOBBLE per
	# unit of wobble_mult, FIT_SPREAD per degree of spread, against normal).
	var fit_pen := 0.0
	if fitness != "normal":
		var base_prof := KickProfile.build(base, t)
		fit_pen = FIT_WOBBLE * maxf(prof.wobble_mult - base_prof.wobble_mult, 0.0) \
			+ FIT_SPREAD * maxf(prof.accuracy_spread_deg - base_prof.accuracy_spread_deg, 0.0)
	var ps: Array = []
	var dist := KickChallenge.distances(kc, prof.fg_range, t)
	var wind := KickChallenge.wind_max(kc, t) * 0.5
	for j in dist.size():
		var pr := KickChallenge.pressure(kc, t) + 0.08 * j + prof.pressure_add
		ps.append(clampf(_make_chance(k, int(dist[j]), pr, stage, prof, wind) - fit_pen, 0.02, 0.98))
	var ko := KickChallenge.kickoffs(kc)
	for j in int(ko.get("count", 0)):
		ps.append(_kickoff_chance(prof.kickoff_range, float(ko["min_yards"])))
	return _at_least(ps, KickChallenge.need(kc))


## Stand-in kickoff model: a kickoff carries 80-100% of the kickoff range.
static func _kickoff_chance(kick_range: float, min_yards: float) -> float:
	return clampf((kick_range - min_yards) / (kick_range * 0.2), 0.0, 1.0)


## Chance of at least `need` successes from independent chances ps.
static func _at_least(ps: Array, need: int) -> float:
	var dp := [1.0]
	for p in ps:
		var nx := []
		nx.resize(dp.size() + 1)
		nx.fill(0.0)
		for i in dp.size():
			nx[i] += float(dp[i]) * (1.0 - float(p))
			nx[i + 1] += float(dp[i]) * float(p)
		dp = nx
	var s := 0.0
	for i in range(need, dp.size()):
		s += float(dp[i])
	return s


## Season end: the chances for the challenges this season could hold (start,
## end, or their mean), by quality and fitness.
func _record_challenges(m: CareerManager, out: Dictionary) -> void:
	if _fixed_make > 0.0:
		return
	var end_p := _challenge_probs(m)
	var start_p: Dictionary = out.get("_chal_start", {})
	for i in end_p:
		var w: Array = CHAL_WHEN[str(_conv[i]["scenario"])]
		for q in end_p[i]:
			for f in FITNESS:
				var e := float(end_p[i][q][f])
				var sp: Dictionary = start_p.get(i, {})
				var st := float((sp.get(q, end_p[i][q]) as Dictionary)[f])
				var p := e if w[3] == "end" else (st if w[3] == "start" else (st + e) * 0.5)
				var key := "%d|%s|%s" % [i, q, f]
				var a: Array = _chal.get(key, [0.0, 0])
				a[0] += p
				a[1] += 1
				_chal[key] = a


func _challenge_sections() -> PackedStringArray:
	var L := PackedStringArray()
	if _chal.is_empty():
		return L
	L.append("## Kick challenges: pass chance by kicker quality")
	L.append("")
	L.append("Each kicker the simulator meets at that point in a career, copied at an expected game FG% of "
		+ "60/70/80/90 (Accuracy and Resilience set; same age, Power, range and stage), normal fitness (life "
		+ "stats at the start values). Wind: half the max. Kickoffs: a stand-in model (80-100% of the "
		+ "kickoff range). Last column: the 75% kicker (mean of 70% and 80%) at normal fitness / tired "
		+ "(Energy 25) / heavy legs / injured.")
	L.append("")
	L.append("| Challenge | 60% | 70% | 80% | 90% | 75%: normal / tired / heavy legs / injured |")
	L.append("|---|---|---|---|---|---|")
	for i in _conv.size():
		var kc: Dictionary = _conv[i]["replace"]["kick_challenge"]
		var row := "| %s (%s) |" % [_conv[i]["scenario"], kc.get("title", "")]
		for q in QUALITIES:
			row += " %s |" % _chal_cell(i, q, "normal")
		var fit := PackedStringArray()
		for f in FITNESS:
			fit.append(_chal_mid(i, f))
		row += " %s |" % " / ".join(fit)
		L.append(row)
	L.append("")
	return L


## The 75% kicker: the mean of the 70% and 80% copies.
func _chal_mid(i: int, f: String) -> String:
	var a: Array = _chal.get("%d|%s|%s" % [i, 0.7, f], [0.0, 0])
	var b: Array = _chal.get("%d|%s|%s" % [i, 0.8, f], [0.0, 0])
	if int(a[1]) == 0 or int(b[1]) == 0:
		return "-"
	return "%d%%" % roundi(50.0 * (float(a[0]) / int(a[1]) + float(b[0]) / int(b[1])))


func _chal_cell(i: int, q: float, f: String) -> String:
	var a: Array = _chal.get("%d|%s|%s" % [i, q, f], [0.0, 0])
	if int(a[1]) == 0:
		return "-"
	return "%d%% (n=%d)" % [roundi(100.0 * float(a[0]) / int(a[1])), int(a[1])]


## Where draft stock comes from (careers that reached draft day): the
## season-end formula vs scenario choices, and recruiting / grades from choices.
func _progress_sources(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	var rs := all.filter(func(r): return r.has("draft_score"))
	L.append("## Progress from scenario choices vs the season formula (per career)")
	L.append("")
	L.append("| | Careers | Draft stock at draft day | from season formula | from choices | Recruiting from choices | GPA from choices |")
	L.append("|---|---|---|---|---|---|---|")
	L.append("| Reached draft day | %d | %.1f | %.1f | %.1f | %.1f | %.2f |" % [rs.size(),
		_avgf(rs.map(func(r): return float(r["draft_score"]))),
		_avgf(rs.map(func(r): return float(r.get("draft_season_gain", 0.0)))),
		_avgf(rs.map(func(r): return float(r.get("choice_progress", {}).get("draft", 0.0)))),
		_avgf(all.map(func(r): return float(r.get("choice_progress", {}).get("recruiting", 0.0)))),
		_avgf(all.map(func(r): return float(r.get("choice_progress", {}).get("grades", 0.0))))])
	L.append("")
	return L


func _pick_practice(c: CareerData, t: CareerTuning) -> void:
	var p := _practice
	if p == "sensible":
		p = "hard" if c.stat("energy") >= t.good_habits_energy else ("light" if c.stat("energy") < t.low_energy_threshold else "normal")
	Fatigue.set_practice(c, p)


## Weekly Energy, exhaustion and injuries (the week's injury roll happens in
## begin_week): {weeks, tired, exhausted, by bucket: [weeks, new injuries]}.
func _count_fatigue(c: CareerData, t: CareerTuning, out: Dictionary, energy: float, hurt_before: bool) -> void:
	var f: Dictionary = out.get_or_add("fat", {"weeks": 0, "tired": 0, "exhausted": 0, "buckets": {}})
	f["weeks"] += 1
	if energy < t.low_energy_threshold:
		f["tired"] += 1
	if energy < t.exhausted_energy:
		f["exhausted"] += 1
	var b := "under 20" if energy < 20.0 else ("20-39" if energy < 40.0 else ("40-59" if energy < 60.0 else "60+"))
	var a: Array = f["buckets"].get(b, [0, 0])
	a[0] += 1
	if not hurt_before and c.is_injured():
		a[1] += 1
	f["buckets"][b] = a


## Glory Cash from scenario money (ChoiceCash; net, the "Money" source) and pro
## pay, by pro seasons played.
func _savings_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## Choice money and pro pay over a career (Glory Cash, median, p10-p90)")
	L.append("")
	L.append("| Pro seasons | Careers | From choices' money (net) | Pro salary |")
	L.append("|---|---|---|---|")
	for band in [[0, 0, "none"], [1, 2, "1-2"], [3, 5, "3-5"], [6, 9, "6-9"], [10, 99, "10+"]]:
		var rows := all.filter(func(r): return int(r.get("pro_seasons", 0)) >= int(band[0]) and int(r.get("pro_seasons", 0)) <= int(band[1]))
		if rows.is_empty():
			continue
		L.append("| %s | %d | %s | %s |" % [band[2], rows.size(),
			_money_spread(rows.map(func(r): return int(r["gc_src"].get(ChoiceCash.SOURCE, 0)))),
			_money_spread(rows.map(func(r): return int(r["gc_src"].get(Lifestyle.SRC_SALARY, 0))))])
	L.append("")
	return L


## The Hall of Fame vote at retirement, among pro careers, by pro seasons.
func _hof_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	var pro := all.filter(func(r): return int(r.get("pro_seasons", 0)) > 0)
	L.append("## Hall of Fame vote (pro careers; thresholds provisional until the kick retune)")
	L.append("")
	L.append("| Pro seasons | Careers | Score (median, p10-p90) | Ring of Honor+ | Finalist+ | Inducted+ | First ballot |")
	L.append("|---|---|---|---|---|---|---|")
	var rank := {"none": 0, "ring_of_honor": 1, "finalist": 2, "inducted": 3, "first_ballot": 4}
	for band in [[1, 99, "all"], [1, 2, "1-2"], [3, 5, "3-5"], [6, 9, "6-9"], [10, 99, "10+"]]:
		var rows := pro.filter(func(r): return int(r["pro_seasons"]) >= int(band[0]) and int(r["pro_seasons"]) <= int(band[1]))
		if rows.is_empty():
			continue
		var v: Array = rows.map(func(r): return int(r.get("hof_score", 0)))
		v.sort()
		var at := func(q: float) -> int: return int(v[clampi(int(q * (v.size() - 1)), 0, v.size() - 1)])
		var share := func(k: int) -> String:
			return _pct(rows.filter(func(r): return int(rank.get(str(r.get("hof_tier", "none")), 0)) >= k).size(), rows.size())
		L.append("| %s | %d | %d (%d-%d) | %s | %s | %s | %s |" % [band[2], rows.size(), at.call(0.5), at.call(0.1),
			at.call(0.9), share.call(1), share.call(2), share.call(3), share.call(4)])
	L.append("")
	return L


static func _money_spread(xs: Array) -> String:
	if xs.is_empty():
		return "-"
	var v := xs.duplicate()
	v.sort()
	var at := func(q: float) -> int: return int(v[clampi(int(q * (v.size() - 1)), 0, v.size() - 1)])
	return "%d (%d to %d)" % [at.call(0.5), at.call(0.1), at.call(0.9)]


func _fatigue_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	var w := 0
	var tired := 0
	var ex := 0
	var buckets := {}
	for r in all:
		var f: Dictionary = r.get("fat", {})
		w += int(f.get("weeks", 0))
		tired += int(f.get("tired", 0))
		ex += int(f.get("exhausted", 0))
		for b in f.get("buckets", {}):
			var a: Array = buckets.get(b, [0, 0])
			a[0] += int(f["buckets"][b][0])
			a[1] += int(f["buckets"][b][1])
			buckets[b] = a
	L.append("## Fatigue (practice: %s)" % _practice)
	L.append("")
	L.append("Weeks starting tired (Energy under 40): %s; exhausted (under 20): %s. Careers that lost attribute "
		% [_pct(tired, w), _pct(ex, w)] + "points to exhaustion: %s (%.1f points per such career). Good habits Glory Cash per season: %.2f." % [
		_pct(all.filter(func(r): return float(r.get("fatigue_lost", 0.0)) > 0.0).size(), all.size()),
		_avgf(all.filter(func(r): return float(r.get("fatigue_lost", 0.0)) > 0.0).map(func(r): return float(r["fatigue_lost"]))),
		_avgf(all.map(func(r): return float(r.get("gc_src", {}).get(Fatigue.GC_HABITS, 0)) / maxf(float(r["seasons"]), 1.0)))])
	L.append("")
	L.append("| Energy at the week's start | Share of weeks | New injuries per 11-week season |")
	L.append("|---|---|---|")
	for b in ["60+", "40-59", "20-39", "under 20"]:
		var a: Array = buckets.get(b, [0, 0])
		L.append("| %s | %s | %.2f |" % [b, _pct(int(a[0]), w), 11.0 * int(a[1]) / maxi(int(a[0]), 1)])
	L.append("")
	return L


## Overtime tallies per career: {stage: {games, ot, ties, two_point, won, lost}}
## and overtime game winners made.
func _count_ot(c: CareerData, out: Dictionary) -> void:
	var st := "college" if c.stage == CareerData.STAGE_JUCO else c.stage
	var d: Dictionary = out.get_or_add("ot", {})
	var t: Dictionary = d.get_or_add(st, {"games": 0, "ot": 0, "ties": 0, "two_point": 0, "won": 0, "lost": 0})
	t["games"] += 1
	var w := c.last_week
	var ot: Dictionary = w.get("ot", {}) if w.get("ot") is Dictionary else {}
	if ot.is_empty():
		return
	t["ot"] += 1
	match str(w.get("outcome", "")):
		"T":
			t["ties"] += 1
		"W":
			t["won"] += 1
		"L":
			t["lost"] += 1
	if bool(ot.get("two_point", false)):
		t["two_point"] += 1
	for k in w.get("kicks", []):
		if k.get("made", false) and not k.get("backup", false) and str(k.get("label", "")).contains("OT") \
				and str(k.get("label", "")).contains("GAME WINNER"):
			out["ot_winners"] = int(out.get("ot_winners", 0)) + 1


## Postseason by stage (Postseason): how often a season reaches it and how it ends.
func _post_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## Postseason by stage (all seasons played)")
	L.append("")
	L.append("| Stage | Seasons | Playoffs | Bowl | Missed | Titles (of seasons) | Titles (of playoff seasons) | Wins / postseason |")
	L.append("|---|---|---|---|---|---|---|---|")
	for st in ["high_school", "juco", "college", "pro"]:
		var n := 0
		var g := {"playoff": 0, "bowl": 0, "missed": 0, "champion": 0, "wins": 0}
		for r in all:
			for p in r.get("post", []):
				if str(p[0]) != st or str(p[1]) == "":
					continue
				n += 1
				var status := str(p[1])
				if status in ["bowl_won", "bowl_lost"]:
					g["bowl"] += 1
				elif status == "missed":
					g["missed"] += 1
				else:
					g["playoff"] += 1
				if status == "champion":
					g["champion"] += 1
				g["wins"] += int(p[2])
		if n == 0:
			continue
		L.append("| %s | %d | %s | %s | %s | %s | %s | %.2f |" % [st, n, _pct(g["playoff"], n), _pct(g["bowl"], n),
			_pct(g["missed"], n), _pct(g["champion"], n), _pct(g["champion"], g["playoff"]),
			float(g["wins"]) / maxi(g["playoff"] + g["bowl"], 1)])
	L.append("")
	return L


func _ot_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## Overtime by stage (all careers)")
	L.append("")
	L.append("| Stage | Games | To overtime | Won / lost / tied (of OT games) | Ties left (of all games) | Two-point rounds |")
	L.append("|---|---|---|---|---|---|")
	for st in ["high_school", "college", "pro"]:
		var g := {"games": 0, "ot": 0, "ties": 0, "two_point": 0, "won": 0, "lost": 0}
		for r in all:
			var d: Dictionary = r.get("ot", {}).get(st, {})
			for k in g:
				g[k] += int(d.get(k, 0))
		L.append("| %s | %d | %s | %s / %s / %s | %s | %s |" % [st, g["games"], _pct(g["ot"], g["games"]),
			_pct(g["won"], g["ot"]), _pct(g["lost"], g["ot"]), _pct(g["ties"], g["ot"]),
			"%.1f%%" % (100.0 * g["ties"] / maxi(g["games"], 1)), _pct(g["two_point"], g["ot"])])
	L.append("")
	L.append("Overtime game winners made per career: %.2f (careers with at least one: %s)." % [
		_avgf(all.map(func(r): return int(r.get("ot_winners", 0)))),
		_pct(all.filter(func(r): return int(r.get("ot_winners", 0)) > 0).size(), all.size())])
	L.append("")
	return L


## Pro standing (retention) from scenario choices, by scene: the total over
## all careers, worst first (what shortens pro careers).
func _retention_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	var ids := _ret_by_scen.keys()
	ids.sort_custom(func(a, b) -> bool: return float(_ret_by_scen[a][0]) < float(_ret_by_scen[b][0]))
	var total := 0.0
	for id in ids:
		total += float(_ret_by_scen[id][0])
	var pros := all.filter(func(r): return r["reached"].has("pro")).size()
	L.append("## Pro standing from scenario choices (all careers; most negative first)")
	L.append("")
	L.append("Net standing from choices per pro career: %.1f (release below %d, re-sign from %d)." % [
		total / maxi(pros, 1), roundi(CareerTuning.get_default().release_below), roundi(CareerTuning.get_default().resign_min)])
	L.append("")
	L.append("| Scene | Title | Times a choice moved standing | Standing total | Per time |")
	L.append("|---|---|---|---|---|")
	for id in ids.slice(0, 40):
		var a: Array = _ret_by_scen[id]
		L.append("| %s | %s | %d | %.1f | %.1f |" % [id, str(CareerContent.scenario(id).get("title", "")),
			int(a[1]), float(a[0]), float(a[0]) / maxi(int(a[1]), 1)])
	L.append("")
	return L


## How old careers end (no age cap): share of all careers and of pro careers
## still playing at 38 / 40 / 42 / 45, and how they end.
func _age_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	var pros := all.filter(func(r): return r["reached"].has("pro"))
	L.append("## Career end age (no age cap)")
	L.append("")
	L.append("| Played to at least | 36 | 38 | 40 | 42 | 45 | Oldest | Pro seasons (avg) |")
	L.append("|---|---|---|---|---|---|---|---|")
	var careful := pros.filter(func(r): return r["maint"] and float(r["fg_pct"]) >= 0.75)
	for g in [["All careers", all], ["Pro careers", pros], ["Pro, preserving + 75%+ FG", careful],
			["Pro, preserving", pros.filter(func(r): return r["maint"])], ["Pro, not preserving", pros.filter(func(r): return not r["maint"])]]:
		var rs: Array = g[1]
		var row := "| %s (%d) |" % [g[0], rs.size()]
		for a in [36, 38, 40, 42, 45]:
			row += " %s |" % _pct(rs.filter(func(r): return int(r["retire_age"]) >= a).size(), rs.size())
		row += " %d | %.1f |" % [rs.map(func(r): return int(r["retire_age"])).max() if not rs.is_empty() else 0,
			_avgf(rs.map(func(r): return int(r["pro_seasons"])))]
		L.append(row)
	L.append("")
	L.append("Pro FG%% (mean): all pro careers %.1f%%, preserving %.1f%%. How pro careers end: %s." % [
		100.0 * _avgf(pros.filter(func(r): return float(r.get("pro_fg", -1)) >= 0.0).map(func(r): return float(r["pro_fg"]))),
		100.0 * _avgf(pros.filter(func(r): return r["maint"] and float(r.get("pro_fg", -1)) >= 0.0).map(func(r): return float(r["pro_fg"]))),
		_end_reasons(pros)])
	L.append("")
	var why := {}
	for r in pros.filter(func(r): return int(r["retire_age"]) >= 36):
		why[r["retire_reason"]] = int(why.get(r["retire_reason"], 0)) + 1
	L.append("Pro careers ending at 36+: %s." % ", ".join(PackedStringArray(why.keys().map(
		func(k): return "%s %d" % [k, why[k]]))))
	L.append("")
	return L


static func _end_reasons(rs: Array) -> String:
	var n := {}
	for r in rs:
		var e: Array = r["events"]
		var k := "released" if "released" in e else ("not re-signed" if "not_resigned" in e else str(r["retire_reason"]))
		n[k] = int(n.get(k, 0)) + 1
	return ", ".join(PackedStringArray(n.keys().map(func(k): return "%s %s" % [k, _pct(n[k], rs.size())])))


## Character reputation on draft day (Reputation): pro and draft rates for
## careers with and without the flags (compare a rep=0 run).
func _reputation_section(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## Character reputation on draft day (reputation effects %s)" % ("off" if Reputation.off else "on"))
	L.append("")
	L.append("| On draft day | Careers | Drafted | Pro | Pro seasons (avg) |")
	L.append("|---|---|---|---|---|")
	var reached := all.filter(func(r): return r.has("rep_draft"))
	for st in [["", "Clean record"], ["concerns", "Character concerns"], ["rebuilt", "Rebuilt reputation"]]:
		var rs := reached.filter(func(r): return str(r["rep_draft"]) == st[0])
		L.append("| %s | %d | %s | %s | %.1f |" % [st[1], rs.size(),
			_pct(rs.filter(func(r): return str(r["draft"].get("kind", "")) == "drafted").size(), rs.size()),
			_pct(rs.filter(func(r): return r["reached"].has("pro")).size(), rs.size()),
			_avgf(rs.map(func(r): return int(r["pro_seasons"])))])
	L.append("")
	L.append("Same kickers on draft day, by reputation (every career that reached the draft, its draft stock "
		+ "unchanged): drafted with a clean record %s, with character concerns %s, with a rebuilt reputation %s." % [
		_pct(reached.filter(func(r): return str(r.get("rep_cf", {}).get("", "")) == "drafted").size(), reached.size()),
		_pct(reached.filter(func(r): return str(r.get("rep_cf", {}).get("concerns", "")) == "drafted").size(), reached.size()),
		_pct(reached.filter(func(r): return str(r.get("rep_cf", {}).get("rebuilt", "")) == "drafted").size(), reached.size())])
	L.append("")
	L.append("Suspensions per career: %.2f." % _avgf(all.map(func(r): return int(r.get("suspensions", 0)))))
	L.append("")
	return L


## Step 4 sections: spending styles, the 70-yard leg, slumps by kicker quality,
## the Glory Cash economy, aging after 30 and perk usage.
## Overall (OverallRating) at the end of high school, the end of college and
## the best pro season: by choice strategy and by spending style. Mean (p10-p90).
func _overall_section(all: Array, t: CareerTuning) -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## Overall rating")
	L.append("")
	L.append("Ceilings: high school %d, college %d, pro %d (never reached). Mean (p10-p90); pro peak: careers that played pro." % [
		roundi(t.overall_ceiling_high_school), roundi(t.overall_ceiling_college), roundi(t.overall_ceiling_pro)])
	L.append("")
	L.append("| Group | Careers | End of HS | End of college | Pro peak | Highest seen (HS / col / pro) |")
	L.append("|---|---|---|---|---|---|")
	var groups := {}
	for r in all:
		(groups.get_or_add("strategy: " + str(r["strat"]), []) as Array).append(r)
	for r in all:
		(groups.get_or_add("spend: " + str(r["spend"]), []) as Array).append(r)
	groups["ALL"] = all
	var top := func(rs: Array, key: String) -> String:
		var v := rs.filter(func(r): return r.has(key)).map(func(r): return float(r[key]))
		return "%.2f" % v.max() if not v.is_empty() else "-"
	for g in groups:
		var rs: Array = groups[g]
		L.append("| %s | %d | %s | %s | %s | %s / %s / %s |" % [g, rs.size(), _dist_key(rs, "hs_ovr", true),
			_dist_key(rs, "col_ovr", true), _dist_key(rs, "pro_peak_ovr", true),
			top.call(rs, "hs_ovr"), top.call(rs, "col_ovr"), top.call(rs, "pro_peak_ovr")])
	L.append("")
	return L


func _skill_sections(all: Array, t: CareerTuning) -> PackedStringArray:
	var L := PackedStringArray()
	var by := {}
	for r in all:
		(by.get_or_add(str(r["spend"]), []) as Array).append(r)
	var reached70 := func(rs: Array) -> int:
		return rs.filter(func(r): return float(r["max_range"]) >= 70.0 - 0.01).size()
	L.append("## Spending styles (each career spends its Glory Cash one way)")
	L.append("")
	L.append("| Style | Careers | Pro | Drafted | FG range HS / col | Best range (mean) | Perks owned | Reached 70 yd |")
	L.append("|---|---|---|---|---|---|---|---|")
	var rows := by.duplicate()
	rows["ALL"] = all
	for s in rows:
		var rs: Array = rows[s]
		var rh := rs.filter(func(r): return r.has("hs_range"))
		var rc := rs.filter(func(r): return r.has("col_range"))
		L.append("| %s | %d | %s | %s | %.1f / %.1f | %.1f | %.1f | %s |" % [s, rs.size(),
			_pct(rs.filter(func(r): return r["reached"].has("pro")).size(), rs.size()),
			_pct(rs.filter(func(r): return str(r["draft"].get("kind", "")) == "drafted").size(), rs.size()),
			_avgf(rh.map(func(r): return r["hs_range"])), _avgf(rc.map(func(r): return r["col_range"])),
			_avgf(rs.map(func(r): return r["max_range"])), _avgf(rs.map(func(r): return (r["perks"] as Array).size())),
			"%.1f%%" % (100.0 * reached70.call(rs) / maxi(rs.size(), 1))])
	L.append("")
	L.append("Reaching 70 yd needs Power 100 (or Power 95+ with Big Leg and Cannon; cap %d). Share of all careers: **%.1f%%** (target under ~2%%)." % [
		int(t.range_cap), 100.0 * reached70.call(all) / maxi(all.size(), 1)])
	L.append("")
	L.append("## Slumps by kicker quality (career FG%)")
	L.append("")
	L.append("| Career FG% | Careers | Slumps per 10 seasons | Careers with a slump |")
	L.append("|---|---|---|---|")
	for tier in [[0.0, 0.65, "under 65%"], [0.65, 0.7, "65-70%"], [0.7, 0.8, "70-80%"], [0.8, 0.85, "80-85%"],
			[0.85, 1.01, "85%+"]]:
		var rs := all.filter(func(r): return float(r["fg_pct"]) >= tier[0] and float(r["fg_pct"]) < tier[1])
		var seasons := 0.0
		var slumps := 0.0
		for r in rs:
			seasons += float(r["seasons"])
			slumps += float(r["slumps"])
		L.append("| %s | %d | %.1f | %s |" % [tier[2], rs.size(), 10.0 * slumps / maxf(seasons, 1.0),
			_pct(rs.filter(func(r): return int(r["slumps"]) > 0).size(), rs.size())])
	L.append("")
	L.append("## Benching by kicker quality (career FG%)")
	L.append("")
	L.append("Targets, per 10 seasons played (careers are longer since the pro standing retune, so \"at least "
		+ "once\" grows with career length): 80%+ under 0.1 benches, 70-80% 0.1-0.4, under 65% 0.8 or more.")
	L.append("")
	L.append("| Career FG% | Careers | Benched at least once | Benches per 10 seasons | Bench weeks per bench | Career over within 1 season of a bench |")
	L.append("|---|---|---|---|---|---|")
	for tier in [[0.0, 0.65, "under 65%"], [0.65, 0.7, "65-70%"], [0.7, 0.8, "70-80%"], [0.8, 1.01, "80%+"]]:
		var rs := all.filter(func(r): return float(r["fg_pct"]) >= tier[0] and float(r["fg_pct"]) < tier[1])
		var seasons := 0.0
		var benches := 0.0
		var weeks := 0.0
		for r in rs:
			seasons += float(r["seasons"])
			benches += float(r["benches"])
			weeks += float(r["bench_weeks"])
		var benched := rs.filter(func(r): return int(r["benches"]) > 0)
		var soon := benched.filter(func(r): return _ended_soon(r))
		L.append("| %s | %d | %s | %.1f | %.1f | %s |" % [tier[2], rs.size(), _pct(benched.size(), rs.size()),
			10.0 * benches / maxf(seasons, 1.0), weeks / maxf(benches, 1.0), _pct(soon.size(), benched.size())])
	var ap := 0
	var af := 0
	for r in all:
		ap += int(r["auditions_passed"])
		af += int(r["auditions_failed"])
	L.append("")
	L.append("Auditions: %d passed, %d failed (%s passed)." % [ap, af, _pct(ap, ap + af)])
	L.append("")
	var seasons_all := 0.0
	var src := {}
	var spent := {"attributes": 0.0, "perks": 0.0, "maintenance": 0.0, "lifestyle": 0.0, "upkeep": 0.0}
	for r in all:
		seasons_all += float(r["seasons"])
		for k in r["gc_src"]:
			src[k] = float(src.get(k, 0.0)) + float(r["gc_src"][k])
		for k in spent:
			spent[k] += float(r["spent"][k])
	var earned := 0.0
	for k in src:
		earned += float(src[k])
	L.append("## Glory Cash economy (all careers, per season played)")
	L.append("")
	L.append("| Earned from | GC / season | Share |")
	L.append("|---|---|---|")
	var keys := src.keys()
	keys.sort_custom(func(a, b) -> bool: return float(src[a]) > float(src[b]))
	for k in keys:
		L.append("| %s | %.1f | %s |" % [k, float(src[k]) / maxf(seasons_all, 1.0), _pct(roundi(float(src[k])), roundi(earned))])
	L.append("| **Total earned** | **%.1f** | |" % (earned / maxf(seasons_all, 1.0)))
	var spent_total := 0.0
	for k in spent:
		spent_total += spent[k]
	L.append("")
	L.append("| Spent on | GC / season | Share |")
	L.append("|---|---|---|")
	for k in spent:
		L.append("| %s | %.1f | %s |" % [k, spent[k] / maxf(seasons_all, 1.0), _pct(roundi(spent[k]), roundi(spent_total))])
	L.append("| **Total spent** | **%.1f** | |" % (spent_total / maxf(seasons_all, 1.0)))
	L.append("")
	L.append("## Aging after 30 (careers that played a season at 30+)")
	L.append("")
	L.append("| Maintenance | Careers | Seasons at 30+ | Points lost per season: Power / Accuracy / Resilience / Toughness | Maintenance GC per season |")
	L.append("|---|---|---|---|---|")
	for maint in [true, false]:
		var rs := all.filter(func(r): return r["maint"] == maint and int(r["aging_seasons"]) > 0)
		var ns := 0.0
		var lost := {}
		var msp := 0.0
		for r in rs:
			ns += float(r["aging_seasons"])
			msp += float(r["spent"]["maintenance"])
			for k in r["aged"]:
				lost[k] = float(lost.get(k, 0.0)) - float(r["aged"][k])
		var cells := PackedStringArray()
		for k in ["power", "accuracy", "resilience", "toughness"]:
			cells.append("%.1f" % (float(lost.get(k, 0.0)) / maxf(ns, 1.0)))
		L.append("| %s | %d | %.1f avg | %s | %.1f |" % ["yes" if maint else "no", rs.size(), ns / maxf(rs.size(), 1),
			" / ".join(cells), msp / maxf(ns, 1.0)])
	L.append("")
	L.append("## Perk usage (share of careers owning it at the end)")
	L.append("")
	var styles := by.keys()
	L.append("| Perk | Cost | All | %s |" % " | ".join(styles))
	L.append("|---|---|---|%s" % "---|".repeat(styles.size()))
	for d in Perks.defs():
		var id := str(d["id"])
		var cells := PackedStringArray()
		for s in styles:
			var rs: Array = by[s]
			cells.append(_pct(rs.filter(func(r): return id in r["perks"]).size(), rs.size()))
		L.append("| %s | %d | %s | %s |" % [str(d.get("name", id)), Perks.cost(d),
			_pct(all.filter(func(r): return id in r["perks"]).size(), all.size()), " | ".join(cells)])
	L.append("")
	return L


# --- Glory Cash income ------------------------------------------------------------------

const STAGE_ROWS := ["high_school", "college", "pro"]
const QUALITY := [[0.0, 0.65, "under 65%"], [0.65, 0.75, "65-75%"], [0.75, 0.85, "75-85%"], [0.85, 1.01, "85%+"]]


## Mean net GC per season (bonus included) of the season rows matching f.
static func _gc_mean(rows: Array, f: Callable, col := 2) -> String:
	var xs := rows.filter(f)
	if xs.is_empty():
		return "-"
	return "%.0f (n=%d)" % [_avgf(xs.map(func(r): return float(r[col]))), xs.size()]


func _income_sections(results: Dictionary, all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	var rows: Array = []
	for r in all:
		rows.append_array(r.get("season_rows", []))
	L.append("## Glory Cash income per season (net: misses taken off, the floor at 0 applied)")
	L.append("")
	L.append("Run with make=0.6 / 0.7 / 0.8 / 0.9 for fixed-quality kickers (every field goal and extra point at that rate).")
	L.append("")
	L.append("| By season FG% | High school | College | Pro |")
	L.append("|---|---|---|---|")
	for q in QUALITY:
		var cells := PackedStringArray()
		for st in STAGE_ROWS:
			cells.append(_gc_mean(rows, func(r): return r[0] == st and int(r[3]) >= 4 and float(r[1]) >= q[0] and float(r[1]) < q[1]))
		L.append("| %s | %s |" % [q[2], " | ".join(cells)])
	var cells_all := PackedStringArray()
	for st in STAGE_ROWS:
		cells_all.append(_gc_mean(rows, func(r): return r[0] == st))
	L.append("| **all seasons** | %s |" % " | ".join(cells_all))
	L.append("")
	L.append("| Spending style | High school | College | Pro |")
	L.append("|---|---|---|---|")
	for sp in SPEND:
		var cells := PackedStringArray()
		for st in STAGE_ROWS:
			var xs: Array = []
			for r in all:
				if r["spend"] == sp:
					xs.append_array((r.get("season_rows", []) as Array).filter(func(x): return x[0] == st))
			cells.append(_gc_mean(xs, func(_x): return true))
		L.append("| %s | %s |" % [sp, " | ".join(cells)])
	L.append("")
	L.append("Of which from games (game lines, misses, the floor): high school %s, college %s, pro %s. Floor gave back per season: %s / %s / %s." % [
		_gc_mean(rows, func(r): return r[0] == "high_school", 4), _gc_mean(rows, func(r): return r[0] == "college", 4),
		_gc_mean(rows, func(r): return r[0] == "pro", 4), _gc_mean(rows, func(r): return r[0] == "high_school", 5),
		_gc_mean(rows, func(r): return r[0] == "college", 5), _gc_mean(rows, func(r): return r[0] == "pro", 5)])
	L.append("")
	# Slumps aren't a death spiral: the season after a poor one.
	L.append("## After a poor season (FG% under 60%, 4+ attempts): the next season")
	L.append("")
	L.append("| Stage of the poor season | Poor seasons | GC that season | Next season: GC | Next season FG% change (mean) | Next season better |")
	L.append("|---|---|---|---|---|---|")
	for st in STAGE_ROWS:
		var n := 0
		var gc0 := 0.0
		var gc1 := 0.0
		var d := 0.0
		var up := 0
		for r in all:
			var sr: Array = r.get("season_rows", [])
			for i in sr.size() - 1:
				if sr[i][0] != st or int(sr[i][3]) < 4 or float(sr[i][1]) >= 0.6 or int(sr[i + 1][3]) < 4:
					continue
				n += 1
				gc0 += float(sr[i][2])
				gc1 += float(sr[i + 1][2])
				d += float(sr[i + 1][1]) - float(sr[i][1])
				if float(sr[i + 1][1]) > float(sr[i][1]):
					up += 1
		if n == 0:
			continue
		L.append("| %s | %d | %.0f | %.0f | %+.1f pts | %s |" % [st, n, gc0 / n, gc1 / n, 100.0 * d / n, _pct(up, n)])
	L.append("")
	L.append_array(_recruiting_pacing(results, all))
	L.append_array(_college_records(all))
	return L


# --- recruiting pacing -----------------------------------------------------------------

const STAR_POINTS := 150.0
const YEAR_NAMES := ["Freshman", "Sophomore", "Junior", "Senior"]


static func _stars(points: float) -> int:
	return clampi(int(points / STAR_POINTS), 0, 5)


## Value at quantile q of a sorted array.
static func _q(v: Array, q: float) -> float:
	return float(v[clampi(roundi(q * (v.size() - 1)), 0, v.size() - 1)]) if not v.is_empty() else 0.0


## "0★ a% | 1★ b% | ..." cells for a list of point totals.
static func _star_cells(pts: Array) -> String:
	var n := [0, 0, 0, 0, 0, 0]
	for x in pts:
		n[_stars(float(x))] += 1
	return " | ".join(n.map(func(k): return _pct(k, pts.size())))


## Recruiting points at the end of each high school year (typical = median,
## best case = p90 and the highest), and recruiting stars (150 points a star)
## at the end of high school: per strategy, all careers, and the barely-plays
## careers, against the targets.
func _recruiting_pacing(results: Dictionary, all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	var hs := all.filter(func(r): return (r.get("rec_by_year", []) as Array).size() >= 4)
	L.append("## Recruiting pacing (150 points = 1 star)")
	L.append("")
	L.append("Recruiting points at the end of each high school year, careers that played all four (%d). "
		% hs.size() + "Typical = median; best case = p90 and the highest.")
	L.append("")
	L.append("| End of | p10 | Typical | Mean | Best case (p90) | Highest | Stars, typical / best case |")
	L.append("|---|---|---|---|---|---|---|")
	for y in 4:
		var v: Array = hs.map(func(r): return float(r["rec_by_year"][y]))
		v.sort()
		var mean := 0.0
		for x in v:
			mean += x
		mean /= maxf(v.size(), 1.0)
		L.append("| %s | %d | %d | %d | %d | %d | %d / %d |" % [YEAR_NAMES[y], roundi(_q(v, 0.1)), roundi(_q(v, 0.5)),
			roundi(mean), roundi(_q(v, 0.9)), roundi(_q(v, 1.0)), _stars(_q(v, 0.5)), _stars(_q(v, 0.9))])
	L.append("")
	L.append("### Recruiting stars at the end of high school")
	L.append("")
	L.append("| Careers | n | 0★ | 1★ | 2★ | 3★ | 4★ | 5★ |")
	L.append("|---|---|---|---|---|---|---|---|")
	for s in results:
		var p: Array = (results[s] as Array).filter(func(r): return r.has("hs_recruiting")).map(
			func(r): return float(r["hs_recruiting"]))
		L.append("| %s | %d | %s |" % [s, p.size(), _star_cells(p)])
	var ap: Array = all.filter(func(r): return r.has("hs_recruiting")).map(func(r): return float(r["hs_recruiting"]))
	L.append("| **ALL** | %d | %s |" % [ap.size(), _star_cells(ap)])
	var bp: Array = _barely.filter(func(r): return r.has("hs_recruiting")).map(func(r): return float(r["hs_recruiting"]))
	if not bp.is_empty():
		L.append("| barely plays (sits out %d%% of HS games) | %d | %s |" % [roundi(_sit_out_report * 100.0),
			bp.size(), _star_cells(bp)])
	L.append("")
	# Targets.
	var n := [0, 0, 0, 0, 0, 0]
	for x in ap:
		n[_stars(float(x))] += 1
	var tot := maxi(ap.size(), 1)
	var two_three := float(n[2] + n[3]) / tot
	var five := float(n[5]) / tot
	var b0 := bp.filter(func(x): return _stars(float(x)) == 0).size()
	L.append("Targets (all strategies): most careers at 2-3★: %s (%s); 5★ under 5%%: %s (%s); "
		% [_pct(n[2] + n[3], tot), "ok" if two_three >= 0.5 else "MISS", _pct(n[5], tot), "ok" if five < 0.05 else "MISS"]
		+ "4★ is the strong-career band: %s (FG%% of 4-5★ careers vs the rest: %s vs %s)." % [_pct(n[4], tot),
		_fg_of(all, func(x): return _stars(x) >= 4), _fg_of(all, func(x): return _stars(x) < 4)])
	if not bp.is_empty():
		L.append("Barely plays at 0★: %s (%s); their points at the end of high school: %s; high school field goal "
			% [_pct(b0, bp.size()), "ok" if b0 * 2 >= bp.size() else "MISS", _fmt_dist(bp.duplicate(), false)]
			+ "attempts %s (regular careers: %s)." % [_dist_key(_barely, "hs_fg_att"), _dist_key(hs, "hs_fg_att")])
	L.append("")
	return L


## High school field goal % (career totals over HS seasons) of careers whose
## end-of-high-school points pass the filter.
static func _fg_of(all: Array, keep: Callable) -> String:
	var m := 0
	var a := 0
	for r in all:
		if r.has("hs_recruiting") and keep.call(float(r["hs_recruiting"])):
			m += int(r.get("hs_fg_made", 0))
			a += int(r.get("hs_fg_att", 0))
	return "%.0f%%" % (100.0 * m / a) if a > 0 else "-"


# --- college team records ---------------------------------------------------------------

## How the college teams careers played for did: wins per season and win %,
## by the tier the career entered college at, and by the school's base strength.
func _college_records(all: Array) -> PackedStringArray:
	var L := PackedStringArray()
	L.append("## College team records (careers' own teams, all college seasons)")
	L.append("")
	L.append("| Group | Careers | Wins / season | Win % | Careers averaging 2 wins or fewer |")
	L.append("|---|---|---|---|---|")
	var groups := [["entered Top", func(r): return r["college_tier"] == "top"],
		["entered Mid-major", func(r): return r["college_tier"] == "mid"],
		["entered Small", func(r): return r["college_tier"] == "small"],
		["team strength under 45", func(r): return float(r.get("col_strength", 50.0)) < 45.0],
		["team strength 45-54", func(r): return float(r.get("col_strength", 50.0)) >= 45.0 and float(r.get("col_strength", 50.0)) < 55.0],
		["team strength 55+", func(r): return float(r.get("col_strength", 50.0)) >= 55.0],
		["ALL", func(r): return true]]
	for g in groups:
		var rs: Array = all.filter(func(r): return r.has("col_record") and g[1].call(r))
		var w := 0
		var l := 0
		var seasons := 0
		for r in rs:
			w += int(r["col_record"][0])
			l += int(r["col_record"][1])
			seasons += int(r["col_record"][2])
		var low := 0
		# Per-career average approximation: careers whose average was 2 wins or fewer a season.
		for r in rs:
			if float(r["col_record"][0]) / maxf(float(r["col_record"][2]), 1.0) <= 2.0:
				low += 1
		L.append("| %s | %d | %.1f | %s | %s |" % [g[0], rs.size(), float(w) / maxf(seasons, 1.0),
			_pct(w, w + l), _pct(low, rs.size())])
	L.append("")
	return L


# --- aging probe ------------------------------------------------------------------------

## Two identical pros from age 30 to 37 on the same Glory Cash per season:
## one preserves (Power, Accuracy, Toughness, Resilience, while it can afford
## it, then upgrades with the rest), one never preserves and spends everything
## on upgrades (buying lost points back). Real Aging / GloryCash code; no games.
func _aging_probe(income: float) -> String:
	var t := CareerTuning.get_default()
	var start := {"power": 85.0, "accuracy": 85.0, "resilience": 70.0, "toughness": 75.0}
	var runs := {}
	for keep in [true, false]:
		var c := CareerData.create("Probe", t)
		c.stage = CareerData.STAGE_PRO
		for k in start:
			c.set_stat(k, start[k])
		c.age = t.aging_start_age
		var rows: Array = []
		var carry := 0.0
		for season in range(t.aging_start_age, 38):
			carry += income
			c.glory_cash += int(carry)
			carry -= int(carry)
			c.season = season
			if keep:
				for st in ["power", "accuracy", "toughness", "resilience"]:
					Aging.maintain(c, st, t)
			for guard in 400:
				var best := ""
				for st in start:
					if GloryCash.affordable(c, st, t) and (best == "" or c.stat(st) / (1.5 if st in ["power", "accuracy"] else 1.0)
							< c.stat(best) / (1.5 if best in ["power", "accuracy"] else 1.0)):
						best = st
				if best == "" or not GloryCash.upgrade(c, best, t):
					break
			Aging.apply_season_end(c, t)
			rows.append([c.age, c.stat("power"), KickRange.fg_range(c, t), c.stat("accuracy")])
			c.age += 1
		runs[keep] = rows
	var L := PackedStringArray()
	L.append("")
	L.append("## Aging probe: preserving vs not (same pro, %.0f Glory Cash a season)" % income)
	L.append("")
	L.append("Start at 30: Power 85, Accuracy 85, Resilience 70, Toughness 75. Values after each season's decline.")
	L.append("")
	L.append("| Age | Preserves: Power / Accuracy / FG range | Never preserves: Power / Accuracy / FG range | Range gap |")
	L.append("|---|---|---|---|")
	for i in runs[true].size():
		var a: Array = runs[true][i]
		var b: Array = runs[false][i]
		L.append("| %d | %.0f / %.0f / %.1f | %.0f / %.0f / %.1f | %+.1f yd |" % [a[0], a[1], a[3], a[2], b[1], b[3], b[2], a[2] - b[2]])
	L.append("")
	return "\n".join(L) + "\n"


## A benched career that ended within a season of its last bench (not at the age cap).
static func _ended_soon(r: Dictionary) -> bool:
	return int(r["end_season"]) - int(r["bench_last_season"]) <= 1


# --- the lifestyle shop ---------------------------------------------------------------

static func _median(xs: Array) -> float:
	if xs.is_empty():
		return 0.0
	var v := xs.duplicate()
	v.sort()
	return float(v[v.size() / 2])


## The lifestyle spending style (Lifestyle shop): when the first car / home /
## investment came, investment income by the end of a career, whether it
## costs attributes against the upgrade-only styles, and whether a star could
## buy the whole shop by mid-career.
func _lifestyle_section(all: Array, t: CareerTuning) -> PackedStringArray:
	var L := PackedStringArray()
	var ls := all.filter(func(r): return r["spend"] == "lifestyle")
	L.append("## Lifestyle shop (the \"lifestyle\" spending style: %d careers)" % ls.size())
	L.append("")
	L.append("Buys the next open item on its list (coach, car, home, income first; flex last) when it can still pay a season's bills, and keeps %d%% of (price + bills) back from upgrades while saving." % roundi(LIFESTYLE_SAVE * 100.0))
	L.append("")
	L.append("| First ... | Careers | High school | College | Pro | Age (median) | Pro season (median, if pro) |")
	L.append("|---|---|---|---|---|---|---|")
	for key in ["first_car", "first_home", "first_investment"]:
		var rs := ls.filter(func(r): return r.has(key))
		var by := {"high_school": 0, "college": 0, "pro": 0}
		for r in rs:
			var st := str(r[key]["stage"])
			by[st if by.has(st) else "pro"] += 1
		var pro_rs := rs.filter(func(r): return str(r[key]["stage"]) in ["pro", "free_agent"])
		L.append("| %s | %d of %d | %s | %s | %s | %.0f | %s |" % [key.replace("first_", ""), rs.size(), ls.size(),
			_pct(by["high_school"], rs.size()), _pct(by["college"], rs.size()), _pct(by["pro"], rs.size()),
			_median(rs.map(func(r): return int(r[key]["age"]))),
			("%.0f" % _median(pro_rs.map(func(r): return int(r[key]["pro_season"])))) if not pro_rs.is_empty() else "-"])
	L.append("")
	var inv := func(r: Dictionary) -> int: return int(r["gc_src"].get(Lifestyle.SRC_INVEST, 0))
	var pros := ls.filter(func(r): return int(r["pro_seasons"]) > 0)
	var stars := ls.filter(func(r): return int(r["pro_seasons"]) >= 6)
	L.append("| Lifestyle careers | Careers | Investment GC by career end (mean / max) | Pro salary GC (mean) | Upkeep + staff GC (mean) | Bills unpaid (careers) |")
	L.append("|---|---|---|---|---|---|")
	for g in [["all", ls], ["pros", pros], ["stars (6+ pro seasons)", stars]]:
		var rs: Array = g[1]
		L.append("| %s | %d | %.0f / %d | %.0f | %.0f | %d |" % [g[0], rs.size(), _avgf(rs.map(inv)),
			rs.map(inv).max() if not rs.is_empty() else 0, _avgf(rs.map(func(r): return int(r.get("ls_salary", 0)))),
			_avgf(rs.map(func(r): return int(r["spent"]["upkeep"]))), rs.filter(func(r): return int(r.get("ls_repo", 0)) > 0).size()])
	L.append("")
	# Attributes: lifestyle vs the upgrade-only styles.
	L.append("| Spending style | Careers | Attribute GC / season | Lifestyle GC / season | Points bought HS / col | Overall end HS / col / pro peak | Pro | Pro seasons (mean) |")
	L.append("|---|---|---|---|---|---|---|---|")
	var by_style := {}
	for r in all:
		(by_style.get_or_add(str(r["spend"]), []) as Array).append(r)
	for s in by_style:
		var rs: Array = by_style[s]
		var seasons := 0.0
		var a := 0.0
		var l := 0.0
		for r in rs:
			seasons += float(r["seasons"])
			a += float(r["spent"]["attributes"])
			l += float(r["spent"]["lifestyle"]) + float(r["spent"]["upkeep"])
		L.append("| %s | %d | %.1f | %.1f | %.0f / %.0f | %.1f / %.1f / %.1f | %s | %.1f |" % [s, rs.size(), a / maxf(seasons, 1.0),
			l / maxf(seasons, 1.0), _avgf(rs.filter(func(r): return r.has("hs_bought")).map(func(r): return r["hs_bought"])),
			_avgf(rs.filter(func(r): return r.has("col_bought")).map(func(r): return r["col_bought"])),
			_avgf(rs.filter(func(r): return r.has("hs_ovr")).map(func(r): return r["hs_ovr"])),
			_avgf(rs.filter(func(r): return r.has("col_ovr")).map(func(r): return r["col_ovr"])),
			_avgf(rs.filter(func(r): return r.has("pro_peak_ovr")).map(func(r): return r["pro_peak_ovr"])),
			_pct(rs.filter(func(r): return r["reached"].has("pro")).size(), rs.size()),
			_avgf(rs.map(func(r): return int(r["pro_seasons"])))])
	L.append("")
	# Could a star buy the whole shop by mid-career? Everything's price (staff
	# excluded) against all Glory Cash earned up to the middle pro season.
	var total := 0
	for d in Lifestyle.items():
		total += int(d.get("price", 0))
	var longs := all.filter(func(r): return int(r["pro_seasons"]) >= 6)
	var can := 0
	var earned_mid: Array = []
	for r in longs:
		var mid := int(r["pro_seasons"]) / 2
		var sum := 0
		var pro_n := 0
		for row in r.get("season_rows", []):
			sum += int(row[2])
			if str(row[0]) == "pro":
				pro_n += 1
				if pro_n >= mid:
					break
		earned_mid.append(sum)
		if sum >= total:
			can += 1
	L.append("Everything in the shop costs %d GC (staff excluded). Careers with 6+ pro seasons: %d; Glory Cash earned in all by the middle pro season: median %.0f, max %d. **%s**" % [
		total, longs.size(), _median(earned_mid), earned_mid.max() if not earned_mid.is_empty() else 0,
		("FLAG: %d of them could have bought everything by mid-career." % can) if can > 0
		else "No star could afford everything by mid-career (even spending nothing on attributes)."])
	var owned_mid: Array = []
	for r in stars:
		var rows: Array = (r.get("ls_owned", []) as Array).filter(func(x): return str(x[0]) == "pro")
		if not rows.is_empty():
			owned_mid.append(int(rows[mini(int(r["pro_seasons"]) / 2, rows.size() - 1)][1]))
	if not owned_mid.is_empty():
		L.append("Lifestyle stars owned %.0f items (median, max %d) of %d at mid-career." % [_median(owned_mid),
			owned_mid.max(), Lifestyle.items().size()])
	var bought := {}
	for r in ls:
		for id in _unique(r.get("bought", []) as Array):
			bought[id] = int(bought.get(id, 0)) + 1
	var ids := bought.keys()
	ids.sort_custom(func(x, y): return int(bought[x]) > int(bought[y]))
	L.append("Bought (careers, of %d): %s." % [ls.size(), ", ".join(PackedStringArray(ids.map(
		func(id): return "%s %d" % [str(Lifestyle.item(id).get("name", id)), int(bought[id])]))) if not ids.is_empty() else "nothing"])
	L.append("")
	return L


static func _unique(a: Array) -> Array:
	var out: Array = []
	for x in a:
		if not out.has(x):
			out.append(x)
	return out
