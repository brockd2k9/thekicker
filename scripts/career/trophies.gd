class_name Trophies
extends RefCounted
## The Trophy Room (Career Mode): trophies earned by playing a career, kept in
## the career save (CareerData.trophies), so a new career starts with an empty
## room. Every number: TrophyConfig (scripts/config/trophy_config.gd).
##
## Storage: CareerData.trophies = {trophy id: [record, ...]}, oldest first;
## the count is the list's length. A record:
##   {season_year, season (career season counter), stage, team_name, label
##    (bowl name, "Week 12 vs ..." ...), stats (a one-line stat summary),
##    week (Game Ball only)}
## CareerData.trophy_checks: the career checks already made once
## ("exit:high_school", "exit:college", "retired"), so a stage is judged once.
##
## Rules
##   repeatable  counts up (x2, x3 ...), no cap; at most once per season
##               (Game Ball: once per game, any number per season)
##   one-time    never more than 1
## Awarded the moment they're earned, by CareerManager:
##   end_week()     region / conference champions (end of the regular season,
##                  after a conference title game), postseason titles and
##                  bowls (after the game), season honors (season over)
##   finish_game()  Game Ball
##   stage exits    Hall of Honor, retired jerseys (high school, college)
##   retire()       pro jersey, Hall of Fame (never while active)
## Each award is saved with the career right away (the caller saves) and
## announced (GameState.report_trophies -> the unlock banner).

const SHELF_HS := "high_school"
const SHELF_COLLEGE := "college"
const SHELF_PRO := "pro"
const SHELF_LEGACY := "legacy"
const SHELVES := [[SHELF_HS, "High School"], [SHELF_COLLEGE, "College"], [SHELF_PRO, "Pro"],
	[SHELF_LEGACY, "Legacy"]]

## The ring shown next to League Champions (same count).
const RING_ID := "pro_league_ring"
const GAME_BALL := "pro_game_ball"
const HALL_OF_FAME := "legacy_hall_of_fame"

## Every trophy, shelf by shelf. desc: what it is (detail panel).
const DEFS := [
	{"id": "hs_region_champs", "short": "Win your region", "shelf": SHELF_HS, "name": "Region Champions", "repeatable": true,
		"desc": "Your team finished first in its region at the end of the regular season."},
	{"id": "hs_state_champs", "short": "Win the state final", "shelf": SHELF_HS, "name": "State Champions", "repeatable": true,
		"desc": "Your team won the state championship game."},
	{"id": "hs_all_region", "short": "", "shelf": SHELF_HS, "name": "All-Region Kicker", "repeatable": true,
		"desc": "Named the all-region kicker for the season."},
	{"id": "hs_all_state", "short": "", "shelf": SHELF_HS, "name": "All-State Kicker", "repeatable": true,
		"desc": "Named the all-state kicker: the best in the state that season."},
	{"id": "hs_hall_of_honor", "short": "Great HS career", "shelf": SHELF_HS, "name": "Hoboken Hall of Honor", "repeatable": false,
		"desc": "Inducted into the Hoboken Hall of Honor when your high school career ended."},
	{"id": "col_conf_champs", "short": "Win your conference", "shelf": SHELF_COLLEGE, "name": "Conference Champions", "repeatable": true,
		"desc": "Your team won its conference."},
	{"id": "col_bowl_champs", "short": "Win a bowl game", "shelf": SHELF_COLLEGE, "name": "Bowl Game Champions", "repeatable": true,
		"desc": "Your team won a bowl game."},
	{"id": "col_national_champs", "short": "Win the national title", "shelf": SHELF_COLLEGE, "name": "National Champions", "repeatable": true,
		"desc": "Your team won the college playoff championship."},
	{"id": "col_all_conference", "short": "", "shelf": SHELF_COLLEGE, "name": "All-Conference", "repeatable": true,
		"desc": "Named the all-conference kicker for the season."},
	{"id": "col_all_american", "short": "", "shelf": SHELF_COLLEGE, "name": "All-American", "repeatable": true,
		"desc": "Named an All-American: one of the very best kickers in the country."},
	{"id": "col_golden_boot", "short": "", "shelf": SHELF_COLLEGE, "name": "Golden Boot Award", "repeatable": true,
		"desc": "The Golden Boot: the best kicker in college football that season."},
	{"id": "pro_conf_champs", "short": "Win the conference title", "shelf": SHELF_PRO, "name": "Conference Champions", "repeatable": true,
		"desc": "Your team won its conference in the playoffs."},
	{"id": "pro_league_champs", "short": "Win the pro title", "shelf": SHELF_PRO, "name": "League Champions", "repeatable": true,
		"desc": "Your team won the pro championship game. Every title comes with a ring."},
	{"id": "pro_all_star", "short": "", "shelf": SHELF_PRO, "name": "All-Star Selection", "repeatable": true,
		"desc": "Selected to the All-Star game."},
	{"id": "pro_all_pro", "short": "", "shelf": SHELF_PRO, "name": "First-Team All-Pro", "repeatable": true,
		"desc": "First-Team All-Pro: the top kicker at the position that season."},
	{"id": "pro_kicker_of_year", "short": "", "shelf": SHELF_PRO, "name": "Kicker of the Year", "repeatable": true,
		"desc": "Kicker of the Year: the best kicker in the league that season."},
	{"id": "pro_game_ball", "short": "Late go-ahead FG in a win", "shelf": SHELF_PRO, "name": "Game Ball", "repeatable": true,
		"desc": "A go-ahead or game-winning field goal in the final two minutes or overtime, in a win."},
	{"id": "pro_community_award", "short": "Own a Charity Foundation", "shelf": SHELF_PRO, "name": "Community Champion", "repeatable": true,
		"desc": "Honored for your charity foundation's work in the community."},
	{"id": "pro_motorsports_title", "short": "Win with your race team", "shelf": SHELF_PRO, "name": "Motorsports Champions", "repeatable": true,
		"desc": "Your motorsports team won its championship."},
	{"id": "legacy_jersey_hs", "short": "Legendary HS career", "shelf": SHELF_LEGACY, "name": "Jersey Retired – High School", "repeatable": false,
		"desc": "Your high school retired your number."},
	{"id": "legacy_jersey_col", "short": "Legendary college career", "shelf": SHELF_LEGACY, "name": "Jersey Retired – College", "repeatable": false,
		"desc": "Your college retired your number."},
	{"id": "legacy_jersey_pro", "short": "Long, great career at one club", "shelf": SHELF_LEGACY, "name": "Jersey Retired – Pro", "repeatable": false,
		"desc": "The club you played the most seasons for retired your number."},
	{"id": "legacy_hall_of_fame", "short": "Elected after retiring", "shelf": SHELF_LEGACY, "name": "Hall of Fame", "repeatable": false,
		"desc": "Elected to the Hall of Fame after your playing days."},
]

## Season honors per stage, lowest first (cumulative: a higher one includes the lower).
const HONORS := {
	CareerData.STAGE_HIGH_SCHOOL: ["hs_all_region", "hs_all_state"],
	CareerData.STAGE_COLLEGE: ["col_all_conference", "col_all_american", "col_golden_boot"],
	CareerData.STAGE_PRO: ["pro_all_star", "pro_all_pro", "pro_kicker_of_year"],
}
## Team titles counted by the career bars ("titles").
const TITLES := {
	CareerData.STAGE_HIGH_SCHOOL: ["hs_state_champs"],
	CareerData.STAGE_COLLEGE: ["col_bowl_champs", "col_national_champs"],
	CareerData.STAGE_PRO: ["pro_league_champs"],
}

const CONFIG_PATH := "res://tuning/trophies.tres"
static var _cfg: TrophyConfig


static func config() -> TrophyConfig:
	if _cfg == null:
		var r: Variant = load(CONFIG_PATH) if ResourceLoader.exists(CONFIG_PATH) else null
		_cfg = r if r is TrophyConfig else TrophyConfig.new()
	return _cfg


## Tests / tools: use these numbers instead (null = back to the file / defaults).
static func use_config(cfg: TrophyConfig) -> void:
	_cfg = cfg


# --- definitions ----------------------------------------------------------------------

static func ids() -> Array:
	return DEFS.map(func(d: Dictionary) -> String: return str(d["id"]))


static func def(id: String) -> Dictionary:
	for d in DEFS:
		if d["id"] == id:
			return d
	return {}


static func shelf(shelf_id: String) -> Array:
	return DEFS.filter(func(d: Dictionary) -> bool: return d["shelf"] == shelf_id)


static func total() -> int:
	return DEFS.size()


static func repeatable(id: String) -> bool:
	return bool(def(id).get("repeatable", false))


## "How to earn" for a locked trophy (honors and career bars read TrophyConfig).
static func hint(id: String) -> String:
	var cfg := config()
	match id:
		"hs_region_champs":
			return "Finish first in your region (division) at the end of a high school regular season."
		"hs_state_champs":
			return "Win the state championship game."
		"col_conf_champs":
			return "Win your college conference: its title game, or first in a conference without one."
		"col_bowl_champs":
			return "Win a bowl game."
		"col_national_champs":
			return "Win the college playoff's national championship game."
		"pro_conf_champs":
			return "Win the conference championship game in the pro playoffs."
		"pro_league_champs":
			return "Win the pro championship game."
		"pro_community_award":
			return "Own a Charity Foundation (Shop, Investments) and keep a clean record: some seasons the community honors you."
		"pro_motorsports_title":
			return "Own a Motorsports Team (Shop, Investments): its best race seasons win the championship."
		"pro_game_ball":
			return "Make a go-ahead or game-winning field goal in the final %d:%02d of the 4th quarter or in overtime, and win the game." \
				% [int(cfg.game_ball_seconds) / 60, int(cfg.game_ball_seconds) % 60]
		"legacy_jersey_pro":
			return "Retire after a great pro career (%d+ Glory Points) with %d+ seasons for one club, and a clean record." \
				% [cfg.pro_jersey_glory, cfg.pro_jersey_club_seasons]
		HALL_OF_FAME:
			var t := CareerTuning.get_default()
			return "After you retire: a Hall of Fame vote of %d+ (your career's Glory Points plus your pro record), and a clean record." \
				% t.hof_inducted
	var h := cfg.honor(id)
	if not h.is_empty():
		return "In one season: " + _req_text(h) + "."
	var b := cfg.bar(id)
	if not b.is_empty():
		var when := "When high school ends" if id != "legacy_jersey_col" else "When college ends"
		return "%s: %s, and a clean record." % [when, _req_text(b)]
	return ""


## A few words for a locked slot ("15+ FG at 85%" for a season honor).
static func short_hint(id: String) -> String:
	var h := config().honor(id)
	if not h.is_empty():
		return "%d+ FG at %d%%+" % [int(h.get("fg_made", 0)), roundi(float(h.get("fg_pct", 0.0)) * 100.0)]
	return str(def(id).get("short", ""))


static func _req_text(r: Dictionary) -> String:
	var parts := PackedStringArray()
	if int(r.get("seasons", 0)) > 0:
		parts.append("%d+ seasons" % int(r["seasons"]))
	if int(r.get("fg_made", 0)) > 0:
		parts.append("%d+ FGs made" % int(r["fg_made"]))
	if float(r.get("fg_pct", 0.0)) > 0.0:
		parts.append("%d%%+ accuracy" % roundi(float(r["fg_pct"]) * 100.0))
	if int(r.get("long", 0)) > 0:
		parts.append("a %d+ yard make" % int(r["long"]))
	if int(r.get("clutch", 0)) > 0:
		parts.append("%d+ clutch kick%s" % [int(r["clutch"]), "" if int(r["clutch"]) == 1 else "s"])
	if float(r.get("games", 0.0)) > 0.0:
		parts.append("%d%% of games played" % roundi(float(r["games"]) * 100.0))
	var hon: Variant = r.get("honors", {})
	if hon is Dictionary:
		for k in hon:
			parts.append("%dx %s" % [int(hon[k]), def(str(k)).get("name", k)])
	if int(r.get("titles", 0)) > 0:
		parts.append("%d+ title%s" % [int(r["titles"]), "" if int(r["titles"]) == 1 else "s"])
	return ", ".join(parts)


# --- the room -------------------------------------------------------------------------

## The trophy's records (oldest first; [] = locked).
static func records(c: CareerData, id: String) -> Array:
	var v: Variant = c.trophies.get(id, [])
	return v if v is Array else []


static func count(c: CareerData, id: String) -> int:
	return records(c, id).size()


static func unlocked(c: CareerData, id: String) -> bool:
	return count(c, id) > 0


## Unique trophies unlocked ("Trophies Earned: X / 21").
static func unique_count(c: CareerData) -> int:
	var n := 0
	for id in ids():
		if unlocked(c, id):
			n += 1
	return n


## Clean a loaded save's trophy data: unknown ids and malformed records are
## dropped; one-time trophies keep only their first record.
static func sanitize(raw: Dictionary) -> Dictionary:
	var out := {}
	for id in raw:
		var d := def(str(id))
		if d.is_empty() or not (raw[id] is Array):
			continue
		var list: Array = []
		for r in raw[id]:
			if r is Dictionary:
				var rec := (r as Dictionary).duplicate(true)
				# JSON reads every number back as a float: whole numbers again.
				for k in ["season", "season_year", "week"]:
					if rec.get(k) is float:
						rec[k] = int(rec[k])
				list.append(rec)
		if not bool(d["repeatable"]) and list.size() > 1:
			list = list.slice(0, 1)
		if not list.is_empty():
			out[str(id)] = list
	return out


# --- awarding -------------------------------------------------------------------------

## Adds a record for trophy `id`. Refused ({}): an unknown id, a one-time
## trophy already won, or (repeatable) one already won this season (Game Ball:
## this game). Returns the event {id, name, count, record, repeat}.
static func award(c: CareerData, id: String, rec: Dictionary) -> Dictionary:
	var d := def(id)
	if d.is_empty():
		return {}
	var list := records(c, id)
	if not bool(d["repeatable"]) and not list.is_empty():
		return {}
	var season := int(rec.get("season", c.season))
	for r in list:
		if int(r.get("season", -1)) != season or bool(r.get("debug", false)) or bool(rec.get("debug", false)):
			continue
		if id != GAME_BALL or int(r.get("week", -1)) == int(rec.get("week", -2)):
			return {}
	var r := {"season_year": int(rec.get("season_year", RecordBook.year_of(c, season))), "season": season,
		"stage": str(rec.get("stage", c.stage)), "team_name": str(rec.get("team_name", c.team.get("name", ""))),
		"label": str(rec.get("label", "")), "stats": str(rec.get("stats", ""))}
	for k in ["week", "debug"]:
		if rec.has(k):
			r[k] = rec[k]
	list.append(r)
	c.trophies[id] = list
	return {"id": id, "name": str(d["name"]), "count": list.size(), "repeat": list.size() > 1, "record": r}


## Debug builds: grant any trophy (repeatables count up every time; one-time
## trophies stop at 1). Returns the event ({} = refused).
static func debug_grant(c: CareerData, id: String) -> Dictionary:
	return award(c, id, {"label": "Debug grant", "stats": _season_line(c.season_stats), "debug": true,
		"stage": c.stage if c.stage in HONORS else str(def(id).get("shelf", c.stage))})


## Team titles and season honors, called at the end of every week once the
## regular season is over (CareerManager.end_week). final: the season is over
## (honors are judged). Safe to call again: nothing is awarded twice.
static func check_season(c: CareerData, final: bool) -> Array:
	var out: Array = []
	var ps := c.postseason
	if ps.is_empty():
		return out  # the regular season isn't over yet
	var rec := _team_line(c)
	match c.stage:
		CareerData.STAGE_HIGH_SCHOOL:
			if bool(c.flags.get("division_champion", false)):
				_add(out, award(c, "hs_region_champs", {"stats": rec}))
			if str(ps.get("status", "")) == "champion":
				_add(out, award(c, "hs_state_champs", {"stats": rec, "label": _final_name(ps)}))
		CareerData.STAGE_COLLEGE:
			if _college_conference_champion(c):
				_add(out, award(c, "col_conf_champs", {"stats": rec, "label": _conference_name(c)}))
			if str(ps.get("status", "")) == "bowl_won":
				_add(out, award(c, "col_bowl_champs", {"stats": rec, "label": str(ps.get("name", "Bowl Game"))}))
			if str(ps.get("status", "")) == "champion":
				_add(out, award(c, "col_national_champs", {"stats": rec, "label": _final_name(ps)}))
		CareerData.STAGE_PRO:
			var conf_round := _pro_conference_round(c)
			for g in ps.get("games", []):
				if g is Dictionary and str(g.get("outcome", "")) == "W" and str(g.get("name", "")) == conf_round:
					_add(out, award(c, "pro_conf_champs", {"stats": rec, "label": conf_round}))
			if str(ps.get("status", "")) == "champion":
				_add(out, award(c, "pro_league_champs", {"stats": rec, "label": _final_name(ps)}))
	if final and c.stage in HONORS:
		var line := _season_line(c.season_stats, clutch_makes(c, c.season))
		for id in HONORS[c.stage]:
			if qualifies(c, config().honor(id)):
				_add(out, award(c, id, {"stats": line}))
	return out


## The season's stats meet an honor's minimums (TrophyConfig).
static func qualifies(c: CareerData, h: Dictionary) -> bool:
	if h.is_empty():
		return false
	var s := c.season_stats
	var att := int(s.get("fg_att", 0))
	var made := int(s.get("fg_made", 0))
	var t := CareerTuning.get_default()
	var games_needed := ceili(float(h.get("games", 0.0)) * t.games_for(c.stage) - 0.0001)
	return int(s.get("games", 0)) >= games_needed \
		and made >= int(h.get("fg_made", 0)) \
		and att >= maxi(int(h.get("min_att", 1)), 1) \
		and float(made) / att >= float(h.get("fg_pct", 0.0)) - 0.00001 \
		and int(s.get("long", 0)) >= int(h.get("long", 0)) \
		and clutch_makes(c, c.season) >= int(h.get("clutch", 0))


## Made field goals that won or tied a game late (the kick log's clutch tag).
static func clutch_makes(c: CareerData, season: int) -> int:
	var n := 0
	for k in c.kick_log:
		if str(k.get("kind", "")) == "fg" and int(k.get("season", 0)) == season and int(k.get("made", 0)) == 1 \
				and int(k.get("clutch", 0)) == 1:
			n += 1
	return n


## Game Ball after a game (CareerManager.finish_game): kicks = the game's
## kick list (GameSim), outcome "W"/"L"/"T", opponent's name.
static func check_game(c: CareerData, kicks: Array, outcome: String, opponent: String) -> Array:
	var out: Array = []
	var cfg := config()
	if outcome != "W" or not (c.stage in cfg.game_ball_stages):
		return out
	for k in kicks:
		if not (k is Dictionary) or str(k.get("kind", "")) != "fg" or not bool(k.get("made", false)) \
				or bool(k.get("backup", false)):
			continue
		var late := bool(k.get("ot", false)) or (int(k.get("q", 0)) == 4 and float(k.get("left", 999.0)) <= cfg.game_ball_seconds)
		var us := int(k.get("us", 0))
		var them := int(k.get("them", 0))
		if late and us <= them and us + 3 > them:
			_add(out, award(c, GAME_BALL, {"week": c.week,
				"label": "Week %d vs %s%s" % [c.week, opponent, " (OT)" if bool(k.get("ot", false)) else ""],
				"stats": "%d-yard field goal, %s" % [int(k.get("yards", 0)),
					"won it in overtime" if bool(k.get("ot", false)) else "go-ahead with %d:%02d left" % [
						int(k.get("left", 0.0)) / 60, int(k.get("left", 0.0)) % 60]]}))
			break  # one Game Ball per game
	return out


## The player is leaving `stage` (to the next stage, free agency or
## retirement): the Hall of Honor and retired jerseys for that stage. Judged
## once per stage (trophy_checks), before the coach changes.
static func on_stage_exit(c: CareerData, stage: String) -> Array:
	var out: Array = []
	var key := "exit:" + stage
	if not (stage in [CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_COLLEGE]) or key in c.trophy_checks:
		return out
	c.trophy_checks.append(key)
	var cfg := config()
	var ok := character_ok(c, true)
	var tot := stage_totals(c, stage)
	var team := str(tot.get("team", c.team.get("name", "")))
	var line := _career_line(tot)
	var ids_here := ["hs_hall_of_honor", "legacy_jersey_hs"] if stage == CareerData.STAGE_HIGH_SCHOOL \
		else ["legacy_jersey_col"]
	for id in ids_here:
		if ok and meets_bar(c, stage, cfg.bar(id), tot):
			_add(out, award(c, id, {"stage": stage, "team_name": team, "stats": line,
				"label": "%d-%d" % [int(tot["first_year"]), int(tot["last_year"])] if int(tot["seasons"]) > 1
					else str(tot["last_year"])}))
	return out


## Retirement (after HallOfFame.evaluate, stage already "retired"): the pro
## jersey and the Hall of Fame. Never while active.
static func on_retire(c: CareerData, hof: Dictionary) -> Array:
	var out: Array = []
	if c.stage != CareerData.STAGE_RETIRED or c.retirement.is_empty() or "retired" in c.trophy_checks:
		return out
	c.trophy_checks.append("retired")
	if not bool(hof.get("eligible", false)) or not character_ok(c, false):
		return out
	var cfg := config()
	var score := int(hof.get("score", 0))
	var club := str(hof.get("club", ""))
	var club_seasons := 0
	for h in c.history:
		if str(h.get("stage", "")) in HallOfFame.PRO_STAGES and str(h.get("team", "")) == club:
			club_seasons += 1
	var line := "%d pro seasons, FG %d/%d (%s%%), %d Glory Points" % [int(hof.get("seasons", 0)),
		int(hof.get("made", 0)), int(hof.get("att", 0)), str(hof.get("pct", 0)), score]
	var retired_rec := {"stage": CareerData.STAGE_PRO, "season": c.season, "stats": line}
	if club != "" and club_seasons >= cfg.pro_jersey_club_seasons and score >= cfg.pro_jersey_glory:
		_add(out, award(c, "legacy_jersey_pro", retired_rec.merged({"team_name": club,
			"label": "%d seasons with the %s" % [club_seasons, club]})))
	if HallOfFame.earned(str(hof.get("tier", "none"))):
		_add(out, award(c, HALL_OF_FAME, retired_rec.merged({"team_name": club,
			"label": HallOfFame.tier_text(hof)})))
	return out


## No character flag blocks career trophies (TrophyConfig "Character").
## coach: also check the current head coach's trust (stage exits).
static func character_ok(c: CareerData, coach: bool) -> bool:
	var cfg := config()
	if coach and c.people.has("coach") and Relationships.value(c, "coach") < cfg.min_coach_trust:
		return false
	if cfg.concerns_block and Reputation.state(c) == "concerns":
		return false
	if c.suspensions_total > cfg.max_suspensions:
		return false
	if cfg.dismissed_block and (bool(c.flags.get("was_dismissed", false)) or bool(c.flags.get("dismissed", false))):
		return false
	return true


## A stage's career totals from history: {seasons, fg_made, fg_att, long,
## team (the last), first_year, last_year}.
static func stage_totals(c: CareerData, stage: String) -> Dictionary:
	var t := {"seasons": 0, "fg_made": 0, "fg_att": 0, "long": 0, "team": "", "first_year": 0, "last_year": 0}
	for h in c.history:
		if str(h.get("stage", "")) != stage:
			continue
		var s: Dictionary = h.get("stats", {})
		t["seasons"] = int(t["seasons"]) + 1
		t["fg_made"] = int(t["fg_made"]) + int(s.get("fg_made", 0))
		t["fg_att"] = int(t["fg_att"]) + int(s.get("fg_att", 0))
		t["long"] = maxi(int(t["long"]), int(s.get("long", 0)))
		t["team"] = str(h.get("team", ""))
		var y := RecordBook.year_of(c, int(h.get("season", 1)))
		if int(t["first_year"]) == 0:
			t["first_year"] = y
		t["last_year"] = y
	return t


static func meets_bar(c: CareerData, stage: String, b: Dictionary, tot: Dictionary) -> bool:
	if b.is_empty():
		return false
	var att := int(tot["fg_att"])
	var made := int(tot["fg_made"])
	if int(tot["seasons"]) < int(b.get("seasons", 0)) or made < int(b.get("fg_made", 0)) \
			or att < maxi(int(b.get("min_att", 1)), 1) or float(made) / att < float(b.get("fg_pct", 0.0)) - 0.00001 \
			or int(tot["long"]) < int(b.get("long", 0)):
		return false
	var hon: Variant = b.get("honors", {})
	if hon is Dictionary:
		for id in hon:
			if _count_at(c, str(id), stage) < int(hon[id]):
				return false
	var titles := 0
	for id in TITLES.get(stage, []):
		titles += _count_at(c, str(id), stage)
	return titles >= int(b.get("titles", 0))


static func _count_at(c: CareerData, id: String, stage: String) -> int:
	return records(c, id).filter(func(r: Dictionary) -> bool:
		return str(r.get("stage", "")) == stage and not bool(r.get("debug", false))).size()


# --- helpers --------------------------------------------------------------------------

static func _add(out: Array, e: Dictionary) -> void:
	if not e.is_empty():
		out.append(e)


## "11-1, State Championship" style team line.
static func _team_line(c: CareerData) -> String:
	var r := c.record
	var s := "%d-%d" % [int(r.get("w", 0)), int(r.get("l", 0))]
	if int(r.get("t", 0)) > 0:
		s += "-%d" % int(r["t"])
	var ps := c.postseason
	if int(ps.get("w", 0)) + int(ps.get("l", 0)) > 0:
		s += ", %d-%d in the postseason" % [int(ps.get("w", 0)), int(ps.get("l", 0))]
	return s


## "FG 18/20 (90%), long 52, 2 clutch"
static func _season_line(s: Dictionary, clutch := 0) -> String:
	var att := int(s.get("fg_att", 0))
	var made := int(s.get("fg_made", 0))
	var t := "FG %d/%d" % [made, att]
	if att > 0:
		t += " (%d%%)" % roundi(100.0 * made / att)
	if int(s.get("long", 0)) > 0:
		t += ", long %d" % int(s["long"])
	if clutch > 0:
		t += ", %d clutch" % clutch
	return t


static func _career_line(tot: Dictionary) -> String:
	return "%d season%s, %s" % [int(tot["seasons"]), "" if int(tot["seasons"]) == 1 else "s",
		_season_line({"fg_made": tot["fg_made"], "fg_att": tot["fg_att"], "long": tot["long"]})]


static func _final_name(ps: Dictionary) -> String:
	var g: Array = ps.get("games", [])
	return str(g.back().get("name", "")) if not g.is_empty() and g.back() is Dictionary else ""


## The pro playoff's conference round: the one before the final.
static func _pro_conference_round(c: CareerData) -> String:
	var names := League.round_names(c)
	return names[names.size() - 2] if names.size() >= 2 else ""


## College conference champion: the title game decides where there was one
## (League sets flags.conference_champion); in a conference without one, the
## best team in the conference standings (League's own rule).
static func _college_conference_champion(c: CareerData) -> bool:
	if bool(c.flags.get("conference_champion", false)):
		return true
	for e in c.schedule:
		if e is Dictionary and str(e.get("postseason", "")) == "conference":
			return false  # played the title game and lost it
	if not League.active(c):
		return false  # no league results this season: no standings to crown anyone
	var lg := c.league
	var p := League.player_index(c)
	if p < 0:
		return false
	var st := League.standings(lg)
	var champs := League._college_champions(lg, st, League.rules(lg), {})
	return champs.get(League.conf_of(lg, p), -1) == p


static func _conference_name(c: CareerData) -> String:
	var lg := c.league
	if not League.valid(lg, c.stage) or League.player_index(c) < 0:
		return ""
	return League.conference_name(lg, League.conf_of(lg, League.player_index(c)))
