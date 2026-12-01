extends "res://tests/test_case.gd"
## Skill points -> Glory Cash (career save version 15, main save version 6): a
## rename only. Frozen saves from before it (tests/fixtures, never edited) load
## with every balance, total and source unchanged under the new names, and are
## written back with the new keys only.

const CAREERS_WITH_POINTS := ["career_v4_college.json", "career_v5_benched.json",
	"career_v7_followers.json", "career_v8_midseason.json", "career_v8_pre_daily.json"]
const OLD_CAREER_KEYS := ["skill_points", "sp_season", "sp_career", "sp_week", "sp_upgrades", "sp_sources"]


## {key: whole number} (JSON reads numbers as floats; the career keeps ints).
static func _ints(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[str(k)] = int(d[k])
	return out


func test_old_career_balances_arrive_as_glory_cash() -> void:
	for name in CAREERS_WITH_POINTS:
		var raw := fixture(name)
		check(raw.has("skill_points"), name + " is a skill point save")
		var d := CareerSave._migrate(fixture(name))
		eq(int(d["career_version"]), CareerData.VERSION, name + " upgraded")
		eq(int(d["glory_cash"]), int(raw["skill_points"]), name + ": balance unchanged")
		eq(int(d.get("gc_season", 0)), int(raw.get("sp_season", 0)), name + ": season total unchanged")
		eq(int(d.get("gc_career", 0)), int(raw.get("sp_career", 0)), name + ": career total unchanged")
		eq(d.get("gc_upgrades", {}), raw.get("sp_upgrades", {}), name + ": upgrades unchanged")
		eq(_ints(d.get("gc_sources", {})), _ints(raw.get("sp_sources", {})), name + ": sources unchanged")
		for k in OLD_CAREER_KEYS:
			check(not d.has(k), "%s: old key %s gone" % [name, k])


## Saves that load without any other adjustment (no attribute-cap refund):
## the loaded career's balance is exactly the old skill points.
func test_old_career_loads_and_saves_glory_cash() -> void:
	for name in ["career_v7_followers.json", "career_v8_midseason.json", "career_v8_pre_daily.json"]:
		var raw := fixture(name)
		var c := CareerData.from_dict(CareerSave._migrate(fixture(name)))
		eq(c.glory_cash, int(raw["skill_points"]), name + ": Glory Cash = the old skill points")
		eq(c.gc_career, int(raw["sp_career"]), name + ": career total")
		eq(_ints(c.gc_sources), _ints(raw["sp_sources"]), name + ": sources")
		var out := c.to_dict()
		eq(int(out["glory_cash"]), int(raw["skill_points"]), name + ": written as glory_cash")
		for k in OLD_CAREER_KEYS:
			check(not out.has(k), "%s: %s not written" % [name, k])
		# Loading the written save again changes nothing.
		var again := CareerData.from_dict(CareerSave._migrate(out))
		eq(again.glory_cash, c.glory_cash, name + ": reload keeps the balance")


func test_v7_followers_social_and_deal_renamed() -> void:
	var raw := fixture("career_v7_followers.json")
	var d := CareerSave._migrate(fixture("career_v7_followers.json"))
	eq(int(d["social"]["gc_season"]), int(raw["social"]["sp_season"]), "followers' season Glory Cash")
	check(not d["social"].has("sp_season"), "old social key gone")
	eq(str(d["social"]["deals"][0]["kind"]), "gc", "brand deal kind sp -> gc")
	var c := CareerData.from_dict(d)
	c.social["gc_season"] = 0  # the save's season cap is used up; open it to see the deal pay
	var before := c.glory_cash
	Followers.end_week(c, CareerTuning.get_default())
	check(c.glory_cash > before, "the migrated deal still pays Glory Cash")


## Every other place a v14 career kept skill points.
func test_v14_career_every_key_renamed() -> void:
	var d := {"career_version": 14, "stage": CareerData.STAGE_COLLEGE, "skill_points": 41,
		"sp_season": 12, "sp_career": 230, "sp_upgrades": {"power": 3.0},
		"sp_sources": {"Practice": 5, "Choices": 7},
		"sp_week": [{"text": "Practice", "sp": 2}, {"text": "Missed 44-yd field goal", "sp": -5}],
		"flags": {"_sp_carry": 0.5, "_sp_choice_awards": 2, "met_coach": true},
		"social": {"sp_season": 3, "deals": [{"id": "d", "name": "D", "kind": "sp", "value": 1.0, "seasons_left": 1}]},
		"history": [{"stage": CareerData.STAGE_COLLEGE, "season": 1, "sp": 60, "sp_bonus": 6,
			"sp_sources": {"Season bonus": 6}}],
		"choice_log": [{"id": "x", "skill_points": 2, "followers": 0}],
		"last_challenge": {"passed": true, "out": {"skill_points": 3, "followers": 4}}}
	var m := CareerSave._migrate(d)
	eq(int(m["glory_cash"]), 41, "balance")
	eq(int(m["gc_season"]), 12, "season")
	eq(int(m["gc_career"]), 230, "career")
	eq(m["gc_upgrades"], {"power": 3.0}, "upgrades")
	eq(m["gc_sources"], {"Practice": 5, "Choices": 7}, "sources")
	eq(m["gc_week"], [{"text": "Practice", "gc": 2}, {"text": "Missed 44-yd field goal", "gc": -5}], "week lines")
	eq(float(m["flags"]["_gc_carry"]), 0.5, "carry flag")
	eq(int(m["flags"]["_gc_choice_awards"]), 2, "choice awards flag")
	check(not m["flags"].has("_sp_carry") and not m["flags"].has("_sp_choice_awards"), "old flags gone")
	check(bool(m["flags"]["met_coach"]), "other flags kept")
	eq(int(m["social"]["gc_season"]), 3, "followers' season cap")
	eq(str(m["social"]["deals"][0]["kind"]), "gc", "deal kind")
	var h: Dictionary = m["history"][0]
	eq([int(h["gc"]), int(h["gc_bonus"]), h["gc_sources"]], [60, 6, {"Season bonus": 6}], "history season")
	check(not h.has("sp") and not h.has("sp_bonus") and not h.has("sp_sources"), "old history keys gone")
	eq(int(m["choice_log"][0]["glory_cash"]), 2, "choice log")
	eq(int(m["last_challenge"]["out"]["glory_cash"]), 3, "last kick challenge")
	var c := CareerData.from_dict(m)
	eq(c.glory_cash, 41, "loaded balance")
	eq(c.gc_week.size(), 2, "loaded week lines")
	eq(GloryCash.CHOICE_AWARDS, "_gc_choice_awards", "the engine reads the new flag")


func test_main_save_v3_daily_rewards_arrive_as_glory_cash() -> void:
	var raw := fixture("main_save_v3_daily.json")
	var d: Dictionary = SaveStore.new()._migrate(fixture("main_save_v3_daily.json"))
	eq(int(d["version"]), SaveStore.VERSION, "upgraded")
	var dd: Dictionary = d["daily"]
	eq(int(dd["pending"][0]["gc"]), int(raw["daily"]["pending"][0]["sp"]), "waiting reward unchanged")
	check(not dd["pending"][0].has("sp"), "old pending key gone")
	eq(int(dd["stats"]["gc"]), int(raw["daily"]["stats"]["sp"]), "lifetime total unchanged")
	check(dd["today"].has("gc_to") and not dd["today"].has("sp_to"), "today's target renamed")
	var daily := DailyChallenge.new()
	daily.from_dict(dd)
	eq(daily.pending_gc(), int(raw["daily"]["pending"][0]["sp"]), "pending Glory Cash")
	eq(int(daily.to_dict()["stats"]["gc"]), int(raw["daily"]["stats"]["sp"]), "written back as gc")


func test_main_save_v5_store_banked_and_log() -> void:
	var d := {"version": 5, "daily": {}, "monetization": {"store": {"owned": {}, "sp_banked": 150,
		"granted_tx": ["t1"], "log": [{"id": "skill_points_50", "tx": "t1", "time": 1, "sp": 50, "to": ""},
			{"id": "remove_ads", "tx": "t2", "time": 2, "sp": 0, "to": ""}]}}}
	var m: Dictionary = SaveStore.new()._migrate(d)
	var store: Dictionary = m["monetization"]["store"]
	eq(int(store["gc_banked"]), 150, "banked Glory Cash unchanged")
	check(not store.has("sp_banked"), "old key gone")
	eq(store["log"][0], {"id": "glory_cash_50", "tx": "t1", "time": 1, "gc": 50, "to": ""}, "pack log entry")
	eq(str(store["log"][1]["id"]), "remove_ads", "other products keep their ids")
