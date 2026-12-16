class_name CareerSave
extends RefCounted
## Career save slots: one JSON file per slot in the user data folder,
##   user://career_slot_1.json .. user://career_slot_3.json
## Same safety as the main save (SaveStore.write_json: temp file, then swap;
## a corrupt file is copied to .bad). Each file carries "career_version";
## when CareerData's layout changes, bump CareerData.VERSION and add a step
## to _migrate().
## The main save remembers the last slot played (GameState.career_data).

const SLOT_COUNT := 3
const PATH_FORMAT := "user://career_slot_%d.json"


static func path(slot: int) -> String:
	return PATH_FORMAT % slot


static func exists(slot: int) -> bool:
	return FileAccess.file_exists(path(slot))


## The career in a slot, or null if the slot is empty or unreadable.
static func load_slot(slot: int) -> CareerData:
	var raw: Variant = SaveStore.read_json(path(slot))
	if not (raw is Dictionary):
		return null
	var c := CareerData.from_dict(_migrate(raw))
	c.slot = slot
	return c


## Writes the career to its slot (c.slot) and remembers it as the last played.
static func save(c: CareerData) -> bool:
	if c.slot == 0:
		return false  # slot 0 = an in-memory career (balance simulator); never saved
	if c.slot < 1 or c.slot > SLOT_COUNT:
		push_warning("CareerSave: bad slot %d" % c.slot)
		return false
	c.updated = int(Time.get_unix_time_from_system())
	var ok := SaveStore.write_json(path(c.slot), c.to_dict())
	if ok and int(GameState.career_data.get("last_slot", 0)) != c.slot:
		GameState.career_data["last_slot"] = c.slot
		GameState.save_game()
	return ok


static func delete_slot(slot: int) -> void:
	if exists(slot):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path(slot)))
	if int(GameState.career_data.get("last_slot", 0)) == slot:
		GameState.career_data["last_slot"] = 0
		GameState.save_game()


## The slot "Continue Career" should open (0 = none).
static func last_slot() -> int:
	var s := int(GameState.career_data.get("last_slot", 0))
	return s if exists(s) else 0


## Short description for the slot list, e.g. {"empty": false, "name": "...",
## "line": "High School  -  Season 2, Week 5", "record": "4-0"}.
static func summary(slot: int) -> Dictionary:
	var c := load_slot(slot)
	if c == null:
		return {"empty": true}
	return {
		"empty": false,
		"name": c.display_name(),
		"stage": c.stage,
		"season": c.season,
		"week": c.week,
		"record": "%d-%d" % [int(c.record["w"]), int(c.record["l"])],
		"updated": c.updated,
		# For the slot's avatar (KickerAvatar).
		"look": (c.player.get("appearance", {}) as Dictionary).duplicate(),
		"number": int(c.player.get("number", 0)),
		"team": c.team,
	}


const LEGACY_IDS := "res://data/teams/legacy_ids.json"


static func _migrate(d: Dictionary) -> Dictionary:
	var v := int(d.get("career_version", 0))
	# Version 0 -> 1: nothing to convert.
	# Version 1 -> 2 (Stage 5): "Senior year complete" (phase stage_end) was a
	# placeholder; those careers continue at the senior-year recruiting screen.
	# New fields (gpa, tryout, route...) get their defaults in from_dict.
	if v < 2:
		if str(d.get("phase", "")) == "stage_end":
			d["phase"] = "recruiting"
		v = 2
	# Version 2 -> 3: relationships (people, former_people). Nothing to convert:
	# CareerData.from_dict creates the current stage's cast at 50 (neutral, no
	# effect) and puts Tyler Brooks on the team he'd have moved on to.
	if v < 3:
		v = 3
	# Version 3 -> 4: skill points (Glory Cash since version 15), field goal
	# range, kick trust. Range comes from Power, so it needs nothing. Skill
	# points: a starting grant for the
	# seasons already played. Team standing (new cast member): 50, nudged by
	# career field goal % (from_dict reads _team_start once).
	if v < 4:
		var t := CareerTuning.get_default()
		var stage := str(d.get("stage", CareerData.STAGE_HIGH_SCHOOL))
		var gc := t.gc_migrate_hs_per_season * maxi(int(d.get("season_in_stage", 1)), 1)
		if stage in [CareerData.STAGE_JUCO, CareerData.STAGE_COLLEGE]:
			gc = t.gc_migrate_college
		elif stage in [CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT, CareerData.STAGE_RETIRED]:
			gc = t.gc_migrate_pro
		d["skill_points"] = int(d.get("skill_points", gc))  # renamed in step 15
		var tot: Variant = d.get("career_totals", {})
		var att := int(tot.get("fg_att", 0)) if tot is Dictionary else 0
		var made := int(tot.get("fg_made", 0)) if tot is Dictionary else 0
		var team := 50.0
		if att > 0:
			team = clampf(50.0 + (float(made) / att - 0.75) * 40.0, 35.0, 65.0)
		d["_team_start"] = team
		v = 4
	# Version 4 -> 5: benching (CareerData.bench). Nothing to convert: an old
	# save starts never benched, and the backup kicker joins the cast hidden.
	if v < 5:
		v = 5
	# Version 5 -> 6: the per-kick log (CareerData.kick_log). Past kicks were
	# never logged, so it starts empty; Stats shows "-" where it would need them.
	if v < 6:
		d["kick_log"] = []
		v = 6
	# Version 6 -> 7: followers. Old saves start with a small following for
	# their stage and seasons played (CareerTuning followers_migrate_*).
	if v < 7:
		var t := CareerTuning.get_default()
		var stage := str(d.get("stage", CareerData.STAGE_HIGH_SCHOOL))
		var pro := 0
		var hist: Variant = d.get("history", [])
		if hist is Array:
			for h in hist:
				if h is Dictionary and str(h.get("stage", "")) == CareerData.STAGE_PRO:
					pro += 1
		if stage == CareerData.STAGE_PRO:
			pro += 1
		var n := Followers.migrate_start(stage, int(d.get("season_in_stage", 1)), pro, t)
		d["followers"] = int(d.get("followers", n))
		d["social"] = {"peak": n, "best_tier": Followers.tier_of(n, t)}
		v = 7
	# Version 7 -> 8: savings (dollars). Removed in version 19: nothing to do.
	if v < 8:
		v = 8
	# Version 8 -> 9: Daily Challenge claim ids (CareerData.daily_claims). No
	# daily reward was ever added to an older career, so it starts empty.
	if v < 9:
		d["daily_claims"] = []
		v = 9
	# Version 9 -> 10: the team database (data/teams, TeamDatabase). The old
	# built-in teams are gone: the player's high school becomes Hoboken High
	# School (every career starts there now), and other old team ids map to
	# database teams by data/teams/legacy_ids.json (_migrate_teams).
	# (The team database was developed as save version 8 on its own branch;
	# savings and the Daily Challenge took 8 and 9 first, so its steps are 10-12.)
	if v < 10:
		_migrate_teams(d)
		v = 10
	# Version 10 -> 11: the pro league (32 clubs) replaced the 12 placeholder
	# clubs; their ids map by legacy_ids.json "pro" (_migrate_pro_teams).
	if v < 11:
		_migrate_pro_teams(d)
		v = 11
	# Version 11 -> 12: all-time records (CareerData.records starts empty) and
	# each season's team id in history, for the record books: found by the
	# saved team name (seasons played before the team database keep "").
	if v < 12:
		var hist: Variant = d.get("history", [])
		if hist is Array:
			for h in hist:
				if h is Dictionary and str(h.get("team_id", "")) == "":
					h["team_id"] = RecordBook.team_id_by_name(str(h.get("team", "")))
		v = 12
	# Version 12 -> 13: recruiting points 0-100 -> x10 (CareerData.RECRUITING_SCALE).
	if v < 13:
		_migrate_recruiting_units(d)
		v = 13
	# Version 13 -> 14: draft points 0-100 -> x15 (CareerData.DRAFT_SCALE), no cap.
	if v < 14:
		_migrate_draft_units(d)
		v = 14
	# Version 14 -> 15: skill points became Glory Cash (a rename: same amounts).
	# Every saved key moves to its new name (_migrate_glory_cash).
	if v < 15:
		_migrate_glory_cash(d)
		v = 15
	# Version 15 -> 16: the Glory Cash lifestyle shop (CareerData.lifestyle).
	# Old saves own nothing.
	if v < 16:
		d["lifestyle"] = {}
		v = 16
	# Two branches each used version 17 for a different change; they're one
	# chain now (save version 19). Version 16 -> 17: recruiting points, Draft
	# Points and Glory Points became one Glory Points total
	# (_migrate_glory_points). Saves made on that branch are at 17 already.
	if v < 17:
		_migrate_glory_points(d)
		v = 17
	# Version 17 -> 18: contracts pay Glory Cash, not league dollars. A saved
	# contract (and a re-sign offer) is divided by CareerTuning.dollars_per_gc
	# ($750K, the old league minimum, = 45 GC). Only dollar amounts (1,000 and
	# up) convert, so a contract already in Glory Cash is left alone.
	if v < 18:
		_migrate_contract_pay(d)
		v = 18
	# Version 18 -> 19: no more dollars. Savings (a net-worth score that could
	# never be spent) and its log are dropped; Glory Cash is the only currency.
	if v < 19:
		d.erase("savings")
		d.erase("money_log")
		v = 19
	# Version 19 -> 20: the full look (AvatarData). Older saves hold only
	# {skin, hair}: they keep those colors and get the default face, hair
	# style and build (filled in by CareerData.from_dict).
	if v < 20:
		var pl: Variant = d.get("player", {})
		if pl is Dictionary and not ((pl as Dictionary).get("appearance") is Dictionary):
			(pl as Dictionary)["appearance"] = {}
		v = 20
	# A save from the other branch (its 17 / 18 were contract pay and dollars)
	# skipped the Glory Points step: recruiting / draft scores are never
	# written since, so any still here are converted now.
	if d.has("recruiting_score") or d.has("draft_score"):
		_migrate_glory_points(d)
	if v > CareerData.VERSION:
		push_warning("CareerSave: career is from a newer version (%d)" % v)
	d["career_version"] = CareerData.VERSION
	return d


## Skill points -> Glory Cash: the balance (skill_points -> glory_cash), the
## sp_* fields (gc_*), each week line's and history season's "sp" ("gc"),
## "sp_bonus" / "sp_sources" in history, the flags _sp_carry and
## _sp_choice_awards, the followers' season cap (social sp_season) and brand
## deals of kind "sp", and "skill_points" in remembered choice results (the
## choice log, the last kick challenge). Values are copied unchanged; a key
## already under its new name wins.
const _GC_KEYS := {"skill_points": "glory_cash", "sp_season": "gc_season", "sp_career": "gc_career",
	"sp_week": "gc_week", "sp_upgrades": "gc_upgrades", "sp_sources": "gc_sources"}


static func _migrate_glory_cash(d: Dictionary) -> void:
	_rename_keys(d, _GC_KEYS)
	var week: Variant = d.get("gc_week", [])
	if week is Array:
		for e in week:
			if e is Dictionary:
				_rename_keys(e, {"sp": "gc"})
	var flags: Variant = d.get("flags", {})
	if flags is Dictionary:
		_rename_keys(flags, {"_sp_carry": "_gc_carry", "_sp_choice_awards": "_gc_choice_awards"})
	var social: Variant = d.get("social", {})
	if social is Dictionary:
		_rename_keys(social, {"sp_season": "gc_season"})
		var deals: Variant = social.get("deals", [])
		if deals is Array:
			for deal in deals:
				if deal is Dictionary and str(deal.get("kind", "")) == "sp":
					deal["kind"] = "gc"
	var hist: Variant = d.get("history", [])
	if hist is Array:
		for h in hist:
			if h is Dictionary:
				_rename_keys(h, {"sp": "gc", "sp_bonus": "gc_bonus", "sp_sources": "gc_sources"})
	var log: Variant = d.get("choice_log", [])
	if log is Array:
		for e in log:
			if e is Dictionary:
				_rename_keys(e, {"skill_points": "glory_cash"})
	var lc: Variant = d.get("last_challenge", {})
	if lc is Dictionary and lc.get("out") is Dictionary:
		_rename_keys(lc["out"], {"skill_points": "glory_cash"})


## Dollar contracts -> Glory Cash a season (save version 18).
static func _migrate_contract_pay(d: Dictionary) -> void:
	var per := float(maxi(CareerTuning.get_default().dollars_per_gc, 1))
	var k: Variant = d.get("contract", {})
	if not (k is Dictionary):
		return
	if (k as Dictionary).has("salary") and float(k["salary"]) >= 1000.0:
		k["salary"] = maxi(roundi(float(k["salary"]) / per), 1)
	var off: Variant = k.get("offer", {})
	if off is Dictionary and (off as Dictionary).has("salary") and float(off["salary"]) >= 1000.0:
		off["salary"] = maxi(roundi(float(off["salary"]) / per), 1)


## Moves each old key's value to its new key (kept if the new key is already there).
static func _rename_keys(d: Dictionary, names: Dictionary) -> void:
	for old in names:
		if d.has(old):
			if not d.has(names[old]):
				d[names[old]] = d[old]
			d.erase(old)


## Recruiting points and Draft Points added into Glory Points (one total).
## The last week's numbers move to "glory" / "glory_parts"; the draft
## scenario metric counts from the college's start.
static func _migrate_glory_points(d: Dictionary) -> void:
	var rec := float(d.get("recruiting_score", 0.0))
	var dr := float(d.get("draft_score", 0.0))
	d["glory_points"] = maxf(float(d.get("glory_points", 0.0)) + rec + dr, 0.0)
	d.erase("recruiting_score")
	d.erase("draft_score")
	var flags: Variant = d.get("flags", {})
	if flags is Dictionary:
		var src: Dictionary = flags.get("glory_sources", {}) if flags.get("glory_sources") is Dictionary else {}
		if rec > 0.0:
			src["Before this update (recruiting)"] = float(src.get("Before this update (recruiting)", 0.0)) + rec
		if dr > 0.0:
			src["Before this update (draft)"] = float(src.get("Before this update (draft)", 0.0)) + dr
		flags["glory_sources"] = src
		if str(d.get("stage", "")) == CareerData.STAGE_COLLEGE:
			flags["gp_stage_start"] = rec
	var lw: Variant = d.get("last_week", {})
	if lw is Dictionary:
		for key in ["recruiting", "draft"]:
			if lw.has(key):
				lw["glory"] = float(lw.get("glory", 0.0)) + float(lw[key])
				var parts: Array = lw.get("glory_parts", []) if lw.get("glory_parts") is Array else []
				parts.append_array(lw.get(key + "_parts", []) if lw.get(key + "_parts") is Array else [])
				lw["glory_parts"] = parts
				lw.erase(key)
				lw.erase(key + "_parts")


## Recruiting points x10: the score, what this season has credited so far,
## the last week's change, the season-end report, a high school / junior
## college bench's lost points and those seasons' history entries.
static func _migrate_recruiting_units(d: Dictionary) -> void:
	var k := CareerData.RECRUITING_SCALE
	d["recruiting_score"] = float(d.get("recruiting_score", 0.0)) * k
	var hs := [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO]
	var flags: Variant = d.get("flags", {})
	if flags is Dictionary:
		if flags.has("_recruit_credit"):
			flags["_recruit_credit"] = float(flags["_recruit_credit"]) * k
		var upd: Variant = flags.get("recruiting_update", null)
		if upd is Dictionary:
			for key in ["gain", "coach_rec"]:
				if upd.has(key):
					upd[key] = float(upd[key]) * k
	var lw: Variant = d.get("last_week", {})
	if lw is Dictionary and lw.has("recruiting"):
		lw["recruiting"] = float(lw["recruiting"]) * k
	var bench: Variant = d.get("bench", {})
	if bench is Dictionary and str(d.get("stage", "")) in hs and bench.has("progress_lost"):
		bench["progress_lost"] = float(bench["progress_lost"]) * k
	var hist: Variant = d.get("history", [])
	if hist is Array:
		for h in hist:
			if h is Dictionary and str(h.get("stage", "")) in hs:
				for key in ["recruiting", "follower_bonus"]:
					if h.has(key):
						h[key] = float(h[key]) * k


## Draft points x15: the score, a college bench's lost points, college seasons'
## history ("draft", "draft_gain", "follower_bonus") and a draft day already
## decided (its character adjustment).
static func _migrate_draft_units(d: Dictionary) -> void:
	var k := CareerData.DRAFT_SCALE
	d["draft_score"] = float(d.get("draft_score", 0.0)) * k
	var bench: Variant = d.get("bench", {})
	if bench is Dictionary and str(d.get("stage", "")) == CareerData.STAGE_COLLEGE and bench.has("progress_lost"):
		bench["progress_lost"] = float(bench["progress_lost"]) * k
	var dr: Variant = d.get("draft_result", {})
	if dr is Dictionary and dr.has("character"):
		dr["character"] = float(dr["character"]) * k
	var hist: Variant = d.get("history", [])
	if hist is Array:
		for h in hist:
			if h is Dictionary and str(h.get("stage", "")) == CareerData.STAGE_COLLEGE:
				for key in ["draft", "draft_gain", "follower_bonus"]:
					if h.has(key):
						h[key] = float(h[key]) * k


static func _legacy(section: String) -> Dictionary:
	var legacy: Variant = JSON.parse_string(FileAccess.get_file_as_string(LEGACY_IDS)) \
		if FileAccess.file_exists(LEGACY_IDS) else {}
	var m: Variant = legacy.get(section, {}) if legacy is Dictionary else {}
	return m if m is Dictionary else {}


## Version 8: the team database replaced the old built-in teams. The
## player's own high school is always Hoboken; other old high school and
## college ids map by legacy_ids.json (_remap_team_ids).
static func _migrate_teams(d: Dictionary) -> void:
	var hs := _legacy("high_school")
	var team: Variant = d.get("team", {})
	if team is Dictionary and not (team as Dictionary).is_empty():
		var id := str(team.get("id", ""))
		var stage := str(d.get("stage", CareerData.STAGE_HIGH_SCHOOL))
		if hs.has(id) or (stage == CareerData.STAGE_HIGH_SCHOOL and not TeamDatabase.has_team(id)):
			d["team"] = _rebuild_team(team, TeamDatabase.start_team_id())
	var player: Variant = d.get("player", {})
	if player is Dictionary:
		player["hometown"] = str(TeamDatabase.start_team().get("city", player.get("hometown", "")))
	var ids := hs.duplicate()
	ids.merge(_legacy("college"))
	_remap_team_ids(d, ids)


## Version 9: the 12 placeholder pro clubs became the league's 32 clubs.
static func _migrate_pro_teams(d: Dictionary) -> void:
	_remap_team_ids(d, _legacy("pro"))


## A saved team dict rebuilt from the database (its extra keys, such as
## offer_type, are kept). Unknown ids are left as they are.
static func _rebuild_team(t: Dictionary, new_id: String) -> Dictionary:
	var rec := TeamDatabase.team(new_id)
	if rec.is_empty():
		return t
	var out := t.duplicate(true)
	out.merge(Progression.team_from(rec, str(t.get("level", rec.get("level", "")))), true)
	return out


## Replaces old team ids (ids: old -> new) wherever a save names a team: the
## player's team, the schedule, offers, a tryout, the draft result, the
## contract, failed tryouts and Tyler's team. Names saved with them follow;
## past results and history lines keep the names they were played under.
static func _remap_team_ids(d: Dictionary, ids: Dictionary) -> void:
	if ids.is_empty():
		return
	var new_name := func(id: String, fallback: Variant) -> String:
		return str(TeamDatabase.team(id).get("name", fallback))
	var team: Variant = d.get("team", {})
	if team is Dictionary and ids.has(str(team.get("id", ""))):
		d["team"] = _rebuild_team(team, str(ids[str(team["id"])]))
	var sched: Variant = d.get("schedule", [])
	if sched is Array:
		for e in sched:
			if e is Dictionary and e.get("opponent") is Dictionary and ids.has(str(e["opponent"].get("id", ""))):
				e["opponent"] = _rebuild_team(e["opponent"], str(ids[str(e["opponent"]["id"])]))
	var offers: Variant = d.get("offers", [])
	if offers is Array:
		for off in offers:
			if off is Dictionary and ids.has(str(off.get("school", ""))):
				off["school"] = str(ids[str(off["school"])])
				off["name"] = new_name.call(str(off["school"]), off.get("name", ""))
	# {team, team_name} records. A kick challenge's team_name is its title.
	for key in ["tryout", "draft_result", "contract"]:
		var r: Variant = d.get(key, {})
		if r is Dictionary and ids.has(str(r.get("team", ""))):
			r["team"] = str(ids[str(r["team"])])
			if r.has("team_name") and str(r.get("purpose", "")) != "challenge":
				r["team_name"] = new_name.call(str(r["team"]), r["team_name"])
	var flags: Variant = d.get("flags", {})
	if flags is Dictionary and flags.get("failed_tryouts") is Array:
		flags["failed_tryouts"] = (flags["failed_tryouts"] as Array).map(func(x: Variant) -> String:
			return str(ids.get(str(x), str(x))))
	var people: Variant = d.get("people", {})
	if people is Dictionary:
		for k in people:
			var pt: Variant = people[k].get("team") if people[k] is Dictionary else null
			if pt is Dictionary and ids.has(str(pt.get("id", ""))):
				var rec := TeamDatabase.team(str(ids[str(pt["id"])]))
				if not rec.is_empty():
					pt["id"] = str(rec["id"])
					pt["name"] = str(rec["name"])
					pt["short"] = str(rec["short"])
