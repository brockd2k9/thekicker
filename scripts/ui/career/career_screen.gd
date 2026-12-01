class_name CareerScreen
extends MenuScreen
## Base for the career screens: needs an open career (GameState.career), and
## sends you to the right screen if the career is on a different step
## (e.g. after a quit). Back goes to the Career Hub.

## Screens you can open at any step (the rest follow the career's phase).
const FREE_SCREENS := [Screens.CAREER_HUB, Screens.CAREER_STATS, Screens.CAREER_PEOPLE,
	Screens.CAREER_SKILLS, Screens.CAREER_KICKING, Screens.CAREER_RECRUITING_BOARD, Screens.CAREER_RECORDS,
	Screens.CAREER_STANDINGS, Screens.CAREER_SCHEDULE, Screens.CAREER_DIVISIONS, Screens.CAREER_TROPHIES,
	Screens.CAREER_SHOP]

var career: CareerManager


func _ready() -> void:
	career = GameState.career
	if career == null:
		Screens.go(Screens.CAREER)
		return
	var path := scene_file_path
	if not (path in FREE_SCREENS) and career.screen_path() != path:
		Screens.go(career.screen_path())
		return
	super._ready()


func go_back() -> void:
	Screens.go(Screens.CAREER_HUB)


## The hub and the week's screens (scenarios, outlook, skills, stats ...)
## share the training music.
func music_cue() -> StringName:
	return &"training"


## Career look: the stage's palette (Friday night / Saturday / Sunday) and
## the player's team colors.
func _apply_look() -> void:
	apply_career_look(career)


static func apply_career_look(m: CareerManager) -> void:
	if m == null:
		UiKit.reset_palette()
		return
	UiKit.set_stage(look_stage(m.data), m.data.team.get("colors", []))


## The stage whose look to use. Retired careers keep the last stage played.
static func look_stage(c: CareerData) -> String:
	if c.stage == CareerData.STAGE_RETIRED or c.stage == CareerData.STAGE_FREE_AGENT:
		for i in range(c.history.size() - 1, -1, -1):
			var st := str(c.history[i].get("stage", ""))
			if st != "":
				return st
		return CareerData.STAGE_PRO if c.stage == CareerData.STAGE_FREE_AGENT else CareerData.STAGE_HIGH_SCHOOL
	return c.stage


## Opens the screen for the career's current step.
func go_to_current() -> void:
	Screens.go(career.screen_path())


## "Ridgeline Falcons"
static func team_name(t: Dictionary) -> String:
	return "%s %s" % [t.get("town", t.get("name", "")), t.get("mascot", "")]


## A past opponent as a team dictionary (for its logo and colors), found in
## this season's schedule by id (results saved since team logos), else by
## name; else the team database by id; else just {"name": name} (the logo
## falls back to initials).
static func schedule_opponent(c: CareerData, name: String, id := "") -> Dictionary:
	for e in c.schedule:
		var t: Dictionary = e.get("opponent", {})
		if id != "" and str(t.get("id", "")) == id:
			return t
	for e in c.schedule:
		var t: Dictionary = e.get("opponent", {})
		if not t.is_empty() and name != "" and (team_name(t) == name or str(t.get("name", "")) == name
				or str(t.get("town", "")) == name):
			return t
	if id != "" and TeamDatabase.has_team(id):
		return TeamDatabase.team(id)
	return {"name": name}


## The opponent's record and conference from this season's league:
## {"record": "4-1", "conference": "Great Lakes Conference"}; "" when the
## league doesn't know them (no league, or a team from outside it). (Hub,
## Game Day.)
static func opponent_info(c: CareerData, opp: Dictionary) -> Dictionary:
	var out := {"record": "", "conference": ""}
	var lg := c.league
	if not League.valid(lg, c.stage) or int(lg.get("season", 0)) != c.season:
		return out
	var i := League.index_of(lg, str(opp.get("id", "")))
	if i < 0 or i == League.player_index(c):
		return out
	out["record"] = League.record_text(League.standings(lg)[i])
	out["conference"] = League.conference_name(lg, League.conf_of(lg, i))
	return out


## "Top-program interest" etc. from Glory Points and the tier minimums.
static func recruit_word(c: CareerData) -> String:
	for tier_id in Progression.TIERS:
		if Progression.offer_type(c.glory_points, tier_id) in [Progression.OFFER_FULL, Progression.OFFER_PARTIAL]:
			return "%s level" % Progression.tier(tier_id).get("name", "")
	if Progression.offer_type(c.glory_points, "small") == Progression.OFFER_WALK_ON:
		return "Walk-on interest"
	return "Not on radars yet"


## The draft tier your Glory Points are on pace for now.
static func draft_word(c: CareerData) -> String:
	return Progression.draft_tier_name(c.glory_points)


## Where your Glory Points stand against the Hall of Fame bars (pros).
static func hall_word(c: CareerData, t: CareerTuning) -> String:
	return HallOfFame.pace_text(c, t)


static func standing_word(score: float, t: CareerTuning) -> String:
	if score < t.release_below:
		return "On thin ice"
	if score < t.resign_min:
		return "Shaky"
	if score < 70.0:
		return "Solid"
	return "Franchise kicker"


static func strength_word(s: float) -> String:
	if s >= 70.0:
		return "Powerhouse"
	if s >= 57.0:
		return "Contender"
	if s >= 45.0:
		return "Average"
	return "Rebuilding"
