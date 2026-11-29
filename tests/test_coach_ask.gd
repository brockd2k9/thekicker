extends "res://tests/test_case.gd"
## "Coach asks: are you good to kick?" (CoachAsk): bands and the clock rule,
## the ask chance (rises toward / past your range, falls with low trust), the
## Coach change for yes / no (a miss after yes hurts much more than a make
## helps), the order-safe save path (KickTrust.apply_game with turned-down
## asks), the story flags at very low trust, and GameSim asking / declining.

var t := CareerTuning.get_default()


func _career() -> CareerData:
	var c := CareerData.create("Ask Test", t)
	c.team = Progression.team_from(TeamDatabase.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	c.set_stat("energy", 60.0)
	c.set_stat("health", 60.0)
	return c


func _ask(band: String, clock := false, yards := 50, said := "yes") -> Dictionary:
	var a := CoachAsk.make(yards, 50.0, band, clock, 1.0, 50.0)
	a["said"] = said
	return a


func _fg(made: bool, yards := 50, ask: Dictionary = {}) -> Dictionary:
	var k := {"kind": "fg", "made": made, "yards": yards, "q": 2, "us": 7, "them": 7, "label": "", "pressure": 0.2}
	if not ask.is_empty():
		k["ask"] = ask
	return k


# --- bands, clock, chance ----------------------------------------------------------------

func test_bands() -> void:
	var mr := 50.0
	eq(CoachAsk.band(44, mr, false, t), "", "below the near band: never asks")
	eq(CoachAsk.band(45, mr, false, t), CoachAsk.NEAR, "bottom of the near band")
	eq(CoachAsk.band(50, mr, false, t), CoachAsk.NEAR, "at max range: near")
	eq(CoachAsk.band(51, mr, false, t), CoachAsk.OUTSIDE, "past max range")
	eq(CoachAsk.band(55, mr, false, t), CoachAsk.OUTSIDE, "max + outside band")
	eq(CoachAsk.band(56, mr, false, t), "", "too far without the clock rule")
	eq(CoachAsk.band(60, mr, true, t), CoachAsk.OUTSIDE, "clock rule: max + clock band")
	eq(CoachAsk.band(61, mr, true, t), "", "too far even late")


func test_clock_rule() -> void:
	check(CoachAsk.clock_rule(2, 100.0, t), "final 2:00 of the 2nd quarter")
	check(CoachAsk.clock_rule(4, 120.0, t), "final 2:00 of the 4th quarter")
	check(not CoachAsk.clock_rule(4, 121.0, t), "before the final 2:00")
	check(not CoachAsk.clock_rule(1, 30.0, t), "not the 1st quarter")
	check(not CoachAsk.clock_rule(3, 30.0, t), "not the 3rd quarter")


func test_chance_rises_with_distance_and_falls_with_trust() -> void:
	var lo := CoachAsk.chance(45, 50.0, CoachAsk.NEAR, 60.0, t)
	var mid := CoachAsk.chance(48, 50.0, CoachAsk.NEAR, 60.0, t)
	var at := CoachAsk.chance(50, 50.0, CoachAsk.NEAR, 60.0, t)
	var out := CoachAsk.chance(53, 50.0, CoachAsk.OUTSIDE, 60.0, t)
	check(lo < mid and mid < at and at < out, "more likely deeper in the band and past range")
	eq(lo, t.ask_chance_near_low, "short edge")
	eq(at, t.ask_chance_at_max, "at max range")
	eq(CoachAsk.chance(53, 50.0, "", 60.0, t), 0.0, "no band, no ask")
	check(CoachAsk.chance(53, 50.0, CoachAsk.OUTSIDE, 20.0, t) < out, "low trust: asks less")
	eq(CoachAsk.chance(53, 50.0, CoachAsk.OUTSIDE, 0.0, t), out * t.ask_trust_min_mult, "trust 0: the floor")


# --- trust ------------------------------------------------------------------------------

func test_yes_deltas_miss_hurts_much_more() -> void:
	var near := _ask(CoachAsk.NEAR)
	var outside := _ask(CoachAsk.OUTSIDE, false, 53)
	var late := _ask(CoachAsk.OUTSIDE, true, 53)
	var mk_near := CoachAsk.yes_delta(near, true, false, t)
	var mk_out := CoachAsk.yes_delta(outside, true, false, t)
	var mk_late := CoachAsk.yes_delta(late, true, false, t)
	check(mk_near > 0.0 and mk_near < mk_out and mk_out < mk_late, "makes: near < outside < outside late")
	var ms_near := CoachAsk.yes_delta(near, false, false, t)
	for a in [near, outside, late]:
		check(absf(CoachAsk.yes_delta(a, false, false, t)) >= 2.5 * CoachAsk.yes_delta(a, true, false, t),
			"same situation: a miss hurts much more than a make helps (%s)" % a["band"])
	check(absf(t.ask_miss_base) > t.ask_make_outside_clock, "the miss constant beats every make bonus")
	check(CoachAsk.yes_delta(outside, false, false, t) < ms_near, "outside: bigger miss penalty")
	check(CoachAsk.yes_delta(late, false, false, t) < CoachAsk.yes_delta(outside, false, false, t), "late: bigger")
	check(CoachAsk.yes_delta(near, false, true, t) < ms_near, "already in a slump: bigger")


func test_no_deltas() -> void:
	eq(CoachAsk.no_delta(_ask(CoachAsk.OUTSIDE, false, 53, "no"), t), t.ask_decline_outside, "outside: no penalty")
	eq(t.ask_decline_outside, 0.0, "default outside decline is free")
	var inside := CoachAsk.no_delta(_ask(CoachAsk.NEAR, false, 48, "no"), t)
	var inside_late := CoachAsk.no_delta(_ask(CoachAsk.NEAR, true, 48, "no"), t)
	check(inside < 0.0, "turning down a makeable kick costs a little")
	check(inside_late < inside, "more late in the game")


func test_kick_trust_adds_the_ask_part() -> void:
	var c := _career()
	var plain := KickTrust.step(KickTrust.view(c), _fg(false, 53), 50.0, t)
	var asked := KickTrust.step(KickTrust.view(c), _fg(false, 53, _ask(CoachAsk.OUTSIDE, false, 53)), 50.0, t)
	var want := CoachAsk.yes_delta(_ask(CoachAsk.OUTSIDE, false, 53), false, false, t)
	eq(float(asked["coach"]) - float(plain["coach"]), want, "the ask's miss penalty on top")
	eq(float(asked["ask_delta"]), want, "reported for the debug line")
	eq(float(asked["team"]), float(plain["team"]), "team unchanged by the ask")
	check("Said you were good" in str(asked["reason"]), "the reason says what happened")
	# Coach doubt (a slump) before the kick: the bigger penalty.
	c.coach_doubt = {"weeks_left": 2, "reason": "x"}
	var slumped := KickTrust.step(KickTrust.view(c), _fg(false, 53, _ask(CoachAsk.OUTSIDE, false, 53)), 50.0, t)
	eq(float(slumped["ask_delta"]), CoachAsk.yes_delta(_ask(CoachAsk.OUTSIDE), false, true, t), "slump multiplier")
	# A "no" never reaches step() as a kick.
	var no_kick := KickTrust.step(KickTrust.view(c), _ask(CoachAsk.NEAR, false, 48, "no"), 50.0, t)
	eq(float(no_kick["coach"]), 0.0, "an ask record is not a kick")


func test_apply_game_matches_the_screen_and_saves() -> void:
	var c := _career()
	var no := _ask(CoachAsk.NEAR, true, 48, "no")
	no["at"] = 1
	var kicks := [_fg(true, 30), _fg(false, 52, _ask(CoachAsk.OUTSIDE, false, 52))]
	# The screen's order: kick 0, the decline, kick 1.
	var v := KickTrust.view(c)
	var shown := float(KickTrust.step(v, kicks[0], 50.0, t)["coach"])
	shown += float(KickTrust.step_decline(v, no, t)["coach"])
	shown += float(KickTrust.step(v, kicks[1], 50.0, t)["coach"])
	var before := Relationships.value(c, "coach")
	var res := KickTrust.apply_game(c, kicks, 50.0, t, [no])
	eq(float(res["coach"]), shown, "the save gets what the screen showed")
	eq(Relationships.value(c, "coach") - before, shown, "Coach value moved (CareerData.people, saved)")
	var order := KickTrust.in_order(kicks, [no])
	check(order.size() == 3 and KickTrust.is_decline(order[1]), "the decline sits between its kicks")
	var d := CareerData.from_dict(c.to_dict())
	eq(Relationships.value(d, "coach"), Relationships.value(c, "coach"), "survives the save file")


func test_very_low_trust_story_flags() -> void:
	var c := _career()
	check(c.people.has("coach"), "a coach in the cast")
	c.people["coach"]["value"] = t.ask_trust_story - 10.0
	KickTrust.apply_game(c, [_fg(true, 30)], 50.0, t)
	check(c.flags.get("coach_stopped_asking", false), "coach_stopped_asking")
	check(c.flags.get("coach_lost_faith", false), "coach_lost_faith (engine flag)")
	check(c.flags.get("coach_trust_damaged", false), "coach_trust_damaged (college callbacks)")
	c.people["coach"]["value"] = t.ask_trust_low + 10.0
	CoachAsk.after_game(c, t)
	check(not c.flags.get("coach_stopped_asking", true), "cleared once trust is back")


func test_debug_text() -> void:
	var s := CoachAsk.debug_text(_ask(CoachAsk.OUTSIDE, true, 57), -18.0, -21.5, t)
	for part in ["max_range 50.0", "dist 57", "band outside (50-60)", "clock rule ON", "trust -21.5", "ask -18.0"]:
		check(part in s, "debug line has '%s' (%s)" % [part, s])


# --- the game ---------------------------------------------------------------------------

## Every field goal chance at `yards`, coach limit 40, asks always on.
func _sim(max_range: float, yards: int, tt: CareerTuning, seed_n := 7, with_ask := true) -> GameSim:
	var c := _career()
	var sim := GameSim.new()
	var e := {"opponent": Progression.team_from(TeamDatabase.high_schools()[1], CareerData.STAGE_HIGH_SCHOOL),
		"home": true, "weather": {}}
	var params := {"fg_min": yards, "fg_max": yards, "pat": 20, "pressure_bonus": 0.0, "ot": "hs"}
	if with_ask:
		params["ask_max_range"] = max_range
		params["ask_trust"] = 60.0
	sim.setup(c, e, tt, seed_n, 40, params)
	return sim


func _always() -> CareerTuning:
	var tt := t.duplicate() as CareerTuning
	tt.ask_chance_near_low = 1.0
	tt.ask_chance_at_max = 1.0
	tt.ask_chance_outside = 1.0
	return tt


## Plays it out; asks answered yes/no in turn (starting with yes).
func _play(sim: GameSim) -> Dictionary:
	var asks := 0
	var plain_fg := 0
	var yes := true
	for i in 2000:
		var ev := sim.next()
		match str(ev.get("type", "")):
			"end":
				break
			"warmup":
				sim.set_warmup("loose")
			"call":
				var kind := str(ev["kind"])
				if ev.get("ask") is Dictionary:
					asks += 1
					if yes:
						sim.resolve_call({"made": false})
					else:
						sim.decline_call()
					yes = not yes
				elif kind in ["fg", "pat"]:
					plain_fg += 1 if kind == "fg" else 0
					sim.resolve_call({"made": true})
				elif kind == "kickoff":
					sim.resolve_call({"quality": 0.5, "carry": 50.0, "text": "K"})
				else:
					sim.resolve_call({"recovered": false, "text": "O"})
	return {"asks": asks, "plain_fg": plain_fg}


func test_sim_asks_and_records_answers() -> void:
	var tt := _always()
	var total := 0
	for seed_n in range(1, 12):
		var sim := _sim(50.0, 53, tt, seed_n)
		var r := _play(sim)
		total += int(r["asks"])
		eq(int(r["plain_fg"]), 0, "53 is past the coach's 40 limit: only asked, never just called")
		var yes_kicks := sim.kicks.filter(func(k: Dictionary) -> bool: return k.get("ask") is Dictionary)
		eq(yes_kicks.size() + sim.asks.size(), int(r["asks"]), "every answer recorded")
		for k in yes_kicks:
			eq(str(k["ask"]["said"]), "yes", "yes on the kick")
			eq(str(k["ask"]["band"]), CoachAsk.OUTSIDE, "outside band")
		for a in sim.asks:
			eq(str(a["said"]), "no", "no in asks")
			check(str(a.get("play", "")) in ["punt", "go_td", "go_stall", "go_failed"], "a punt or going for it")
		eq((sim.summary()["asks"] as Array).size(), sim.asks.size(), "asks in the summary")
	check(total > 0, "the coach asked at some point")


func test_sim_never_asks_below_the_near_band_or_without_params() -> void:
	var tt := _always()
	for seed_n in range(1, 6):
		eq(int(_play(_sim(60.0, 35, tt, seed_n))["asks"]), 0, "35 vs range 60: a normal kick")
		eq(int(_play(_sim(50.0, 53, tt, seed_n, false))["asks"]), 0, "no ask_max_range (not a career game): off")
		eq(int(_play(_sim(50.0, 62, tt, seed_n))["asks"]), 0, "beyond every band: never asked")
	tt.ask_enabled = false
	eq(int(_play(_sim(50.0, 53, tt, 3))["asks"]), 0, "ask_enabled off")


func test_decline_play_stub() -> void:
	eq(CoachAsk.decline_play(4, 90.0, 10, 14, t), "go", "late, behind: go for it")
	eq(CoachAsk.decline_play(4, 90.0, 14, 14, t), "punt", "late, tied: punt")
	eq(CoachAsk.decline_play(2, 30.0, 0, 7, t), "punt", "end of the half: punt")


func test_game_screen_script_loads() -> void:
	var s: GDScript = load("res://scripts/ui/screens/career_game.gd")
	check(s != null and s.can_instantiate(), "career_game.gd compiles")
