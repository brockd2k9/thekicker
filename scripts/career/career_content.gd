class_name CareerContent
extends RefCounted
## Loads the Career Mode content files in res://data/career/ once and checks
## them. Godot loads .json files as JSON resources, so they export with the
## game like any other resource. Bad entries are reported with push_warning
## (see validate()) and skipped where possible, so a typo in a data file
## doesn't crash the game.

const DIR := "res://data/career/"

static var _files: Dictionary = {}
## Every scenario (all SCENARIO_FILES) and id -> scenario, built on first use.
static var _scenario_list: Array = []
static var _scenario_index: Dictionary = {}
## The same without drafts (what the engine picks from).
static var _live_list: Array = []


static func file(name: String) -> Dictionary:
	if not _files.has(name):
		var res: Variant = load(DIR + name) if ResourceLoader.exists(DIR + name) else null
		var data: Variant = (res as JSON).data if res is JSON else null
		if not (data is Dictionary):
			push_warning("CareerContent: can't read %s%s" % [DIR, name])
			data = {}
		_files[name] = data
	return _files[name]


## Forget cached files (debug: after editing data while the game runs).
static func reload() -> void:
	_files.clear()
	_scenario_list.clear()
	_scenario_index.clear()
	_live_list.clear()


## Tests only: replace every scenario with `list` until the next reload().
static func use_scenarios(list: Array) -> void:
	_scenario_list = list
	_scenario_index.clear()
	_live_list = list.filter(func(s: Dictionary) -> bool: return not s.get("draft", false))
	for s in list:
		_scenario_index[str(s.get("id", ""))] = s


# --- game-day modifiers -------------------------------------------------------------

static func modifiers() -> Array:
	return file("modifiers.json").get("modifiers", [])


static func modifier(id: String) -> Dictionary:
	for m in modifiers():
		if m.get("id", "") == id:
			return m
	return {}


## Outlook wording for a profile field: [when it helps, when it hurts].
static func words(field: String) -> Array:
	var w: Dictionary = file("modifiers.json").get("words", {})
	var pair: Variant = w.get(field)
	return pair if pair is Array and pair.size() == 2 else [field, field]


## Outlook label/note for a stat-driven state, e.g. "low_energy".
static func state(id: String) -> Dictionary:
	var s: Dictionary = file("modifiers.json").get("states", {})
	return s.get(id, {"label": id, "note": ""})


# --- traits ---------------------------------------------------------------------------

static func traits() -> Array:
	return file("traits.json").get("traits", [])


static func trait_def(id: String) -> Dictionary:
	for t in traits():
		if t.get("id", "") == id:
			return t
	return {}


# --- world / scenarios / game day ---------------------------------------------------

## Every scenario data file.
## scenarios_hs_graph.json: the high school story graph (HS_001-HS_160), imported
## as drafts by tools/convert_hs_graph.py; drafts are never picked.
const SCENARIO_FILES := ["scenarios_hs.json", "scenarios_college.json", "scenarios_pro.json",
	"scenarios_shared.json", "scenarios_traits.json", "scenarios_hs_graph.json"]


static func world() -> Dictionary:
	return file("world.json")


# Team lists: pass-throughs to the team database (TeamDatabase, data/teams),
# which holds every team. Kept for the systems and tests written against them.

static func high_schools() -> Array:
	return TeamDatabase.high_schools()


static func colleges() -> Array:
	return TeamDatabase.colleges()


static func jucos() -> Array:
	return TeamDatabase.jucos()


static func pro_clubs() -> Array:
	return TeamDatabase.pro_teams()


static func team_by_id(id: String) -> Dictionary:
	return TeamDatabase.team(id)


static func stats_info() -> Dictionary:
	return file("stats_info.json")


static func progression() -> Dictionary:
	return file("progression.json")


static func game_day() -> Dictionary:
	return file("game_day.json")


## Recruiting points are on the x10 scale (0 and up, no cap). A scenario file
## marked "recruiting_units": 1000 is written at that scale; a file without the
## marker is at the old 0-100 scale, so every numeric "recruiting" value in it
## (choice changes, kick-challenge blocks, requires min / max, passives) is
## multiplied by 10 here. The file is marked afterwards, so it's never scaled twice.
const RECRUITING_UNITS := 1000
const OLD_RECRUITING_FACTOR := 10.0


static func to_recruiting_units(doc: Dictionary) -> int:
	if int(doc.get("recruiting_units", 0)) == RECRUITING_UNITS:
		return 0
	var n := _scale_recruiting(doc, OLD_RECRUITING_FACTOR)
	doc["recruiting_units"] = RECRUITING_UNITS
	return n


## Draft points: a file marked "draft_units": 2500 is written at the new
## scale (no cap; tiers in progression.json "draft"); without the marker every
## numeric "draft" value is at the old 0-100 scale and is multiplied by
## CareerData.DRAFT_SCALE here (a scenario's "draft": true flag is a bool and
## isn't touched). Marked afterwards, so never scaled twice.
const DRAFT_UNITS := 2500


static func to_draft_units(doc: Dictionary) -> int:
	if int(doc.get("draft_units", 0)) == DRAFT_UNITS:
		return 0
	var n := _scale_recruiting(doc, CareerData.DRAFT_SCALE, "draft")
	doc["draft_units"] = DRAFT_UNITS
	return n


static func _scale_recruiting(x: Variant, f: float, key := "recruiting") -> int:
	var n := 0
	if x is Dictionary:
		for k in x:
			var v: Variant = x[k]
			if str(k) == key and (v is float or v is int):
				x[k] = float(v) * f
				n += 1
			else:
				n += _scale_recruiting(v, f, key)
	elif x is Array:
		for i in x:
			n += _scale_recruiting(i, f, key)
	return n


static func scenarios() -> Array:
	if _scenario_list.is_empty():
		for f in SCENARIO_FILES:
			var doc := file(f)
			to_recruiting_units(doc)
			to_draft_units(doc)
			_scenario_list.append_array(doc.get("scenarios", []))
		for s in _scenario_list:
			if not _scenario_index.has(str(s.get("id", ""))):
				_scenario_index[str(s.get("id", ""))] = s
		_live_list = _scenario_list.filter(func(s: Dictionary) -> bool: return not s.get("draft", false))
	return _scenario_list


## Every scenario that has content (no drafts).
static func live_scenarios() -> Array:
	scenarios()
	return _live_list


static func scenario(id: String) -> Dictionary:
	scenarios()
	return _scenario_index.get(id, {})


## One random line from game_day.json "plays"/<key>, with {placeholders} filled.
static func play_line(key: String, vars: Dictionary, rng: RandomNumberGenerator) -> String:
	var lines: Array = game_day().get("plays", {}).get(key, [])
	if lines.is_empty():
		return ""
	return fill(str(lines[rng.randi_range(0, lines.size() - 1)]), vars)


## "{us} lead" + {"us": "Ridgeline"} -> "Ridgeline lead".
static func fill(text: String, vars: Dictionary) -> String:
	for k in vars:
		text = text.replace("{%s}" % k, str(vars[k]))
	return text


# --- checks ---------------------------------------------------------------------------

static func _check_requires(problems: PackedStringArray, where: String, req: Dictionary) -> void:
	for bound in ["min", "max"]:
		for k in req.get(bound, {}):
			if CareerData.group_of(k) == "" and not (k in CareerData.METRICS) \
					and not (str(k).begins_with("rel_") and str(k).substr(4) in Relationships.ids()):
				problems.append("%s: unknown stat '%s' in requires" % [where, k])
	for key in ["traits", "any_traits"]:
		for t in req.get(key, []):
			if trait_def(str(t)).is_empty():
				problems.append("%s: unknown trait '%s' in requires" % [where, t])
	for key in ["flags", "any_flags", "not_flags"]:
		var v: Variant = req.get(key, [])
		if not (v is Array) or (v as Array).any(func(f: Variant) -> bool: return not (f is String)):
			problems.append("%s: requires %s must be a list of flag names" % [where, key])
	for key in ["followers_tier", "max_followers_tier"]:
		if req.has(key) and Followers.tier_index(str(req[key])) < 0:
			problems.append("%s: unknown %s '%s' (one of %s)" % [where, key, req[key], ", ".join(Followers.TIER_IDS)])
	if req.has("followers_tier") and req.has("max_followers_tier") \
			and Followers.tier_index(str(req["followers_tier"])) > Followers.tier_index(str(req["max_followers_tier"])):
		problems.append("%s: followers_tier is above max_followers_tier" % where)
	for r in req.get("any_of", []):
		_check_requires(problems, where, r)


## A kick challenge's on_pass / on_fail: the same effect fields as a choice.
static func _check_block(problems: PackedStringArray, where: String, blk: Dictionary) -> void:
	for g in blk.get("stats", {}):
		if not (g in CareerData.GROUP_KEYS):
			problems.append("%s: unknown stat group '%s'" % [where, g])
			continue
		for k in blk["stats"][g]:
			if CareerData.group_of(k) != g:
				problems.append("%s: '%s' is not a %s stat" % [where, k, g])
	for m in blk.get("modifiers", []):
		if modifier(str(m)).is_empty():
			problems.append("%s: unknown modifier '%s'" % [where, m])
	for pid in (blk.get("rel", {}) as Dictionary):
		if not (str(pid) in Relationships.ids()):
			problems.append("%s: unknown person '%s' in rel" % [where, pid])
	var fu: Variant = blk.get("follow_up")
	if fu != null:
		var fid := str(fu.get("id", "")) if fu is Dictionary else str(fu)
		if scenario(fid).is_empty():
			problems.append("%s: follow_up '%s' doesn't exist" % [where, fid])
	if blk.has("skill_points") and absf(float(blk["skill_points"])) > 6.0:
		problems.append("%s: skill_points must be -2..6" % where)
	_check_followers(problems, where, blk)


## A choice's follower fields: followers (buzz, -20..20), followers_exact (a
## count), conduct (good / bad / scandal) and deal.
static func _check_followers(problems: PackedStringArray, where: String, ch: Dictionary) -> void:
	if ch.has("followers") and not ((ch["followers"] is float or ch["followers"] is int)
			and absf(float(ch["followers"])) <= 20.0):
		problems.append("%s: followers must be a number -20..20" % where)
	if ch.has("followers_exact") and not (ch["followers_exact"] is float or ch["followers_exact"] is int):
		problems.append("%s: followers_exact must be a number" % where)
	if ch.has("suspend_weeks") and not ((ch["suspend_weeks"] is float or ch["suspend_weeks"] is int)
			and float(ch["suspend_weeks"]) == floorf(float(ch["suspend_weeks"]))
			and int(ch["suspend_weeks"]) >= 1 and int(ch["suspend_weeks"]) <= 11):
		problems.append("%s: suspend_weeks must be a whole number 1-11 (over 3 only in the pros)" % where)
	if ch.has("recast"):
		var rc: Variant = ch["recast"]
		if not (rc is Array) or (rc as Array).any(func(x: Variant) -> bool: return not (str(x) in Relationships.ids())):
			problems.append("%s: recast must be a list of cast ids" % where)
	problems.append_array(Savings.problems(where, ch))
	if ch.has("conduct") and not (str(ch["conduct"]) in ["good", "bad", "scandal"]):
		problems.append("%s: conduct must be good, bad or scandal" % where)
	if ch.has("deal"):
		var d: Variant = ch["deal"]
		if not (d is Dictionary) or str(d.get("id", "")) == "" or not (str(d.get("kind", "")) in Followers.DEAL_KINDS):
			problems.append("%s: deal needs an id and a kind (%s)" % [where, ", ".join(Followers.DEAL_KINDS)])


## Teen-audience word check (data/career/content_rules.json).
static func _check_words(problems: PackedStringArray, id: String, texts: Array) -> void:
	var blocked: Array = file("content_rules.json").get("blocked_words", [])
	for t in texts:
		var low := " %s " % str(t).to_lower()
		for w in blocked:
			if low.contains(str(w)):
				problems.append("scenario %s: content rule - contains '%s'" % [id, w])

## Returns a list of problems (empty = all good) and warns about each.
static func validate() -> PackedStringArray:
	var problems := PackedStringArray()
	var ids := {}
	for m in modifiers():
		var id := str(m.get("id", ""))
		if id == "" or ids.has(id):
			problems.append("modifier: missing or duplicate id '%s'" % id)
		ids[id] = true
		for k in m.get("effects", {}):
			if not (k in KickProfile.FIELDS):
				problems.append("modifier %s: unknown effect '%s'" % [id, k])
	ids.clear()
	for t in traits():
		var id := str(t.get("id", ""))
		if id == "" or ids.has(id):
			problems.append("trait: missing or duplicate id '%s'" % id)
		ids[id] = true
		var unlock: Variant = t.get("unlock")
		if not (unlock is Array) or (unlock as Array).is_empty():
			problems.append("trait %s: needs an 'unlock' list" % id)
		else:
			for cond in unlock:
				if CareerData.group_of(str(cond.get("stat", ""))) == "":
					problems.append("trait %s: unknown unlock stat '%s'" % [id, cond.get("stat")])
		var passive: Dictionary = t.get("passive", {})
		for k in passive.get("profile", {}):
			if not (k in KickProfile.FIELDS):
				problems.append("trait %s: unknown profile effect '%s'" % [id, k])
		for k in passive.get("gains", {}):
			if not (k in CareerData.GROUP_KEYS) and CareerData.group_of(k) == "":
				problems.append("trait %s: unknown gains key '%s'" % [id, k])
	ids.clear()
	for sc in scenarios():
		var id := str(sc.get("id", ""))
		if id == "" or ids.has(id):
			problems.append("scenario: missing or duplicate id '%s'" % id)
		ids[id] = true
		for st in sc.get("stages", []):
			if not (st in CareerData.STAGES):
				problems.append("scenario %s: unknown stage '%s'" % [id, st])
		if not sc.get("draft", false) and not (str(sc.get("category", "")) in ScenarioEngine.CATEGORIES):
			problems.append("scenario %s: unknown category '%s'" % [id, sc.get("category", "")])
		for w in sc.get("when", []):
			if not (w in ["season", "bye", "offseason", "epilogue"]):
				problems.append("scenario %s: unknown when '%s'" % [id, w])
		if sc.has("beat") and not (sc["beat"] is Dictionary and sc["beat"].has("season_in_stage")):
			problems.append("scenario %s: beat needs season_in_stage" % id)
		# Closing scenes (R10): after retirement only.
		if "epilogue" in sc.get("when", []) and (sc.get("when", []) != ["epilogue"]
				or sc.get("stages", []) != [CareerData.STAGE_RETIRED]):
			problems.append("scenario %s: an epilogue scene needs when [\"epilogue\"] and stages [\"retired\"]" % id)
		if sc.get("story", false):
			if sc.has("beat"):
				problems.append("scenario %s: story and beat can't both be set" % id)
			var se: Variant = sc.get("seasons")
			if not (se is Array and se.size() == 2):
				problems.append("scenario %s: story needs seasons [first, last]" % id)
			var wk: Variant = sc.get("weeks")
			if sc.get("when", []) != ["offseason"] and not (wk is Array and wk.size() == 2):
				problems.append("scenario %s: story needs weeks [first, last] (or when [offseason])" % id)
		_check_requires(problems, "scenario %s" % id, sc.get("requires", {}))
		if sc.has("once_per_club") and not (sc["once_per_club"] is bool):
			problems.append("scenario %s: once_per_club must be true or false" % id)
		if sc.has("impact") and not (str(sc["impact"]) in ScenarioEngine.IMPACTS):
			problems.append("scenario %s: impact must be minor, normal or major" % id)
		if sc.has("speaker") and str(sc["speaker"]) != "" and not (str(sc["speaker"]) in Relationships.ids()):
			problems.append("scenario %s: speaker '%s' isn't a cast id" % [id, sc["speaker"]])
		if sc.has("key") and not str(sc.get("text", "")).contains(str(sc["key"])):
			problems.append("scenario %s: key must be a phrase copied from the text" % id)
		if sc.get("draft", false):
			# No text or choices yet: only the graph data is checked.
			if str(sc.get("title", "")) == "":
				problems.append("scenario %s: draft needs a title" % id)
			continue
		_check_words(problems, id, [sc.get("title", ""), sc.get("text", "")])
		var choices: Array = sc.get("choices", [])
		if choices.size() < 2 or choices.size() > 4:
			problems.append("scenario %s: needs 2-4 choices" % id)
		for ch in choices:
			_check_words(problems, id, [ch.get("label", ""), ch.get("result", "")])
			var kc := KickChallenge.of(ch)
			var block_mods := not kc.is_empty() and not (kc.get("on_pass", {}).get("modifiers", []) as Array).is_empty() \
				and not (kc.get("on_fail", {}).get("modifiers", []) as Array).is_empty()
			if (ch.get("modifiers", []) as Array).is_empty() and not block_mods:
				problems.append("scenario %s: choice '%s' has no game-day modifier" % [id, ch.get("label", "")])
			if ch.has("kick_challenge"):
				problems.append_array(KickChallenge.problems("scenario %s choice '%s'" % [id, ch.get("label", "")], ch))
				for b in ["on_pass", "on_fail"]:
					if kc.get(b) is Dictionary:
						_check_block(problems, "scenario %s choice '%s' %s" % [id, ch.get("label", ""), b], kc[b])
			var n_stats := ScenarioEngine.progress_changes(ch).size()
			if ch.has("skill_points"):
				var sp: Variant = ch["skill_points"]
				if not (sp is float or sp is int) or float(sp) < -2.0 or float(sp) > 6.0 or float(sp) != floorf(float(sp)):
					problems.append("scenario %s: choice '%s' skill_points must be a whole number -2..6" % [id, ch.get("label", "")])
				n_stats += 1
			for g in ch.get("stats", {}):
				n_stats += (ch["stats"][g] as Dictionary).size() if ch["stats"][g] is Dictionary else 0
			n_stats += (ch.get("rel", {}) as Dictionary).size() if ch.get("rel") is Dictionary else 0
			for k in ["followers", "followers_exact", "conduct", "deal", "suspend_weeks", "recast", "money"]:
				n_stats += 1 if ch.has(k) else 0
			n_stats += 1 if ch.has("kick_challenge") else 0
			_check_followers(problems, "scenario %s choice '%s'" % [id, ch.get("label", "")], ch)
			if ch.has("callback") and (not (ch["callback"] is String) or str(ch["callback"]).length() > 90
					or str(ch["callback"]).to_lower().begins_with("because")):
				problems.append("scenario %s: choice '%s' callback must be a short line that follows \"Because you\" (90 characters at most)" % [id, ch.get("label", "")])
			if ch.has("risky") and not (ch["risky"] is bool):
				problems.append("scenario %s: choice '%s' risky must be true or false" % [id, ch.get("label", "")])
			if n_stats == 0:
				problems.append("scenario %s: choice '%s' changes no stats" % [id, ch.get("label", "")])
			_check_requires(problems, "scenario %s choice" % id, ch.get("requires", {}))
			var rel: Variant = ch.get("rel", {})
			if not (rel is Dictionary):
				problems.append("scenario %s: choice rel must be {person: change}" % id)
			else:
				for pid in rel:
					if not (str(pid) in Relationships.ids()):
						problems.append("scenario %s: unknown person '%s' in rel" % [id, pid])
			var fu: Variant = ch.get("follow_up")
			if fu != null:
				var fid := str(fu.get("id", "")) if fu is Dictionary else str(fu)
				var target := scenario(fid)
				if target.is_empty():
					problems.append("scenario %s: follow_up '%s' doesn't exist" % [id, fid])
				elif not target.get("follow_up_only", false):
					problems.append("scenario %s: follow_up '%s' should be follow_up_only" % [id, fid])
			for g in ch.get("stats", {}):
				if not (g in CareerData.GROUP_KEYS):
					problems.append("scenario %s: unknown stat group '%s'" % [id, g])
					continue
				for k in ch["stats"][g]:
					if CareerData.group_of(k) != g:
						problems.append("scenario %s: '%s' is not a %s stat" % [id, k, g])
			for m in ch.get("modifiers", []):
				if modifier(str(m)).is_empty():
					problems.append("scenario %s: unknown modifier '%s'" % [id, m])
	problems.append_array(graph_problems(scenarios()))
	problems.append_array(Relationships.problems())
	problems.append_array(Perks.problems())
	for r in game_day().get("warmup", {}).get("results", {}).values():
		if modifier(str(r.get("modifier", ""))).is_empty():
			problems.append("game_day warmup: unknown modifier '%s'" % r.get("modifier"))
	for p in problems:
		push_warning("CareerContent: " + p)
	return problems


# --- story graph checks -------------------------------------------------------------

## Flags the game itself sets (CareerManager), not scenario choices.
const ENGINE_FLAGS := ["walk_on", "juco", "failed_tryouts", "fa_attempts", "recruiting_update",
	"overall_recruit", "overall_recruit_note", "overall_draft", "overall_milestones", "glory_sources", "awards",
	"traits_reported", "kicking_slump", "kick_slumps", "coach_lost_faith", "coach_stopped_asking", "benched", "benched_for_tyler",
	"won_job_back", "lost_audition", "contract_year", "re_signed", "released", "signed_new_club", "pro_clubs",
	"was_dismissed", "reputation_week", "reputation_text",
	# Postseason (Postseason): reset each season.
	"made_playoffs", "bowl_game", "in_postseason", "championship_game", "eliminated", "missed_postseason",
	"won_championship",
	# League (League.qualification): reset each season.
	"division_champion", "conference_champion", "conference_title_game",
	# Set at retirement for the closing scenes (CareerManager._retirement_flags, HallOfFame.set_flags).
	"retired_by_choice", "retired_out_of_football", "retired_released", "retired_unsigned",
	"hall_of_fame_earned", "hall_of_fame_tier", "hof_ring_of_honor", "hof_finalist", "hof_inducted",
	"hof_first_ballot"]
const _STAGE_ORDER := {"high_school": 0, "juco": 1, "college": 2, "pro": 3, "free_agent": 3, "retired": 4}


## Flag problems across scenarios (static so tests can pass made-up lists):
##   * a flag is required (requires flags / any_flags / not_flags, also on
##     choices) but no choice sets it (drafts count their expected_flags)
##   * a scenario requires a flag only it sets (it can never become eligible that way)
##   * a required flag is only set later than the scenario can happen (season /
##     week windows, offseason after the season, stage order)
##   * a finished (non-draft) scenario doesn't set one of its expected_flags
static func graph_problems(list: Array) -> PackedStringArray:
	var problems := PackedStringArray()
	var setters := {}  # flag -> [scenario]
	for sc in list:
		for f in _flags_set(sc):
			if not setters.has(f):
				setters[f] = []
			setters[f].append(sc)
	for sc in list:
		var id := str(sc.get("id", ""))
		var req: Dictionary = sc.get("requires", {})
		var reads := _flags_read(req)
		for ch in sc.get("choices", []):
			reads.append_array(_flags_read(ch.get("requires", {})))
		for f in reads:
			if not setters.has(f) and not (f in ENGINE_FLAGS):
				problems.append("scenario %s: flag '%s' is required but nothing sets it" % [id, f])
		var own: Array = req.get("flags", []) + req.get("any_flags", [])
		for f in own:
			var src: Array = setters.get(f, [])
			if not src.is_empty() and src.all(func(x: Dictionary) -> bool: return str(x.get("id", "")) == id):
				problems.append("scenario %s: requires flag '%s' that only it sets" % [id, f])
			elif not src.is_empty() and not (f in ENGINE_FLAGS) \
					and not src.any(func(x: Dictionary) -> bool: return _can_precede(x, sc)):
				problems.append("scenario %s: flag '%s' is only set after this scenario's window" % [id, f])
		if not sc.get("draft", false):
			var set_now := _flags_set(sc)
			for f in sc.get("expected_flags", []):
				if not (f in set_now):
					problems.append("scenario %s: no choice sets expected flag '%s'" % [id, f])
	return problems


## Flags a scenario's choices set to true, kick challenge blocks included (a
## draft: its expected_flags).
static func _flags_set(sc: Dictionary) -> Array:
	var out: Array = []
	if sc.get("draft", false):
		out.append_array(sc.get("expected_flags", []))
	for ch in sc.get("choices", []):
		# A kick challenge's flags count too (on_pass / on_fail may set them).
		var kc := KickChallenge.of(ch)
		for blk in [ch, kc.get("on_pass", {}), kc.get("on_fail", {})]:
			var sf: Variant = blk.get("set_flags", {}) if blk is Dictionary else {}
			if sf is Dictionary:
				for f in sf:
					if sf[f] and not (f in out):
						out.append(str(f))
	return out


static func _flags_read(req: Dictionary) -> Array:
	var out: Array = []
	for key in ["flags", "any_flags", "not_flags"]:
		for f in req.get(key, []):
			out.append(str(f))
	for r in req.get("any_of", []):
		out.append_array(_flags_read(r))
	return out


## [stage, season, week] bounds of when a scenario can happen; the offseason
## after season s is week 99 of season s. Follow-up-only scenarios happen
## whenever they're queued, so they're open-ended.
static func _time_span(sc: Dictionary) -> Array:
	var ranks: Array = (sc.get("stages", []) as Array).map(func(st: Variant) -> int:
		return int(_STAGE_ORDER.get(str(st), 0)))
	if ranks.is_empty():
		ranks = [0]
	var se: Variant = sc.get("seasons")
	var wk: Variant = sc.get("weeks")
	var when: Array = sc.get("when", ["season", "bye"])
	var s0 := int(se[0]) if se is Array and se.size() == 2 else 0
	var s1 := int(se[1]) if se is Array and se.size() == 2 else 99
	var w0 := int(wk[0]) if wk is Array and wk.size() == 2 else 1
	var w1 := int(wk[1]) if wk is Array and wk.size() == 2 else 98
	if when == ["offseason"]:
		w0 = 99
	if "offseason" in when:
		w1 = 99
	var beat: Variant = sc.get("beat")
	if beat is Dictionary:
		s0 = int(beat.get("season_in_stage", 1))
		s1 = s0
		w0 = 99 if when == ["offseason"] else int(beat.get("week", 1))
	if sc.get("follow_up_only", false):
		return [[ranks.min(), 0, 0], [99, 99, 99]]
	return [[ranks.min(), s0, w0], [ranks.max(), s1, w1]]


## Can `setter` happen strictly before `target` in some career? (Requirements
## are checked when the week is picked, so the same week is too late.)
static func _can_precede(setter: Dictionary, target: Dictionary) -> bool:
	var a: Array = _time_span(setter)[0]
	var b: Array = _time_span(target)[1]
	for i in 3:
		if a[i] != b[i]:
			return a[i] < b[i]
	return false
