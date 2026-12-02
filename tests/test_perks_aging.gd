extends "res://tests/test_case.gd"
## Step 3: perks (data, prerequisites, buying, every effect), aging and
## maintenance, and cold / snow games.

var t := CareerTuning.get_default()


func _career() -> CareerData:
	var c := CareerData.create("Perk Test", t)
	c.created = 1794983149
	c.team = Progression.team_from(TeamDatabase.high_schools()[0], CareerData.STAGE_HIGH_SCHOOL)
	c.set_stat("energy", 60.0)
	c.set_stat("health", 60.0)
	return c


func _give(c: CareerData, id: String) -> void:
	if not (id in c.perks):
		c.perks.append(id)


# --- perks ----------------------------------------------------------------------------

func test_perk_data_is_valid() -> void:
	eq(Perks.problems(), PackedStringArray(), "perks.json has no problems")
	eq(Perks.defs().size(), 15, "15 perks")
	for d in Perks.defs():
		check(Perks.effect_text(d) != "", "%s: effect text" % d["id"])


func test_prerequisites_and_buying() -> void:
	var c := _career()
	c.glory_cash = 200
	check(not Perks.can_buy(c, "big_leg"), "Big Leg locked at Power 30")
	var reqs := Perks.requirements(c, Perks.def("big_leg"))
	check(reqs.size() == 1 and not reqs[0]["met"] and str(reqs[0]["text"]).contains("70"), "shows Power 70 unmet")
	c.set_stat("power", 70.0)
	var before := KickRange.fg_range(c, t)
	check(Perks.buy(c, "big_leg"), "buys Big Leg")
	eq(c.glory_cash, 200 - Perks.cost(Perks.def("big_leg")), "paid (the data cost x perk_cost_mult)")
	eq(KickRange.fg_range(c, t) - before, 2.0, "+2 yd range")
	check(not Perks.buy(c, "big_leg"), "can't buy twice")
	c.set_stat("power", 94.0)
	c.stage = CareerData.STAGE_COLLEGE
	check(not Perks.can_buy(c, "cannon"), "Cannon needs Power 95")
	c.stage = CareerData.STAGE_HIGH_SCHOOL
	c.set_stat("power", 95.0)
	check(not Perks.can_buy(c, "cannon"), "Cannon: not in high school")
	c.stage = CareerData.STAGE_COLLEGE
	check(Perks.can_buy(c, "cannon"), "Cannon in college with Big Leg and Power 95")
	eq(int(Perks.def("cannon")["cost"]), 60, "Cannon costs 60 in the data")
	eq(Perks.cost(Perks.def("cannon"), t), int(ceilf(60.0 * t.perk_cost_mult - 0.0001)), "times perk_cost_mult")
	c.perks.erase("big_leg")
	check(not Perks.can_buy(c, "cannon"), "Cannon needs Big Leg")
	c.glory_cash = 5
	c.set_stat("resilience", 70.0)
	check(not Perks.can_buy(c, "ice_in_the_veins"), "not enough Glory Cash")
	check(not Perks.can_buy(c, "film_junkie"), "Film Junkie needs the Film Student trait")
	c.traits.append("film_student")
	check(Perks.requirements_met(c, Perks.def("film_junkie")), "trait prerequisite met")


func test_range_never_past_the_cap() -> void:
	var c := _career()
	c.set_stat("power", 100.0)
	_give(c, "big_leg")
	_give(c, "cannon")
	eq(KickRange.fg_range(c, t), 74.0, "Power 100 + Big Leg + Cannon = 74 (the cap)")
	c.set_stat("energy", 95.0)
	c.set_stat("health", 95.0)
	eq(KickProfile.build(c, t).fg_range, 74.0, "rested: still capped at 74")


func test_profile_perks() -> void:
	var c := _career()
	var base := KickProfile.build(c, t)
	for id in ["ice_in_the_veins", "laser", "smooth_swing", "wind_reader"]:
		_give(c, id)
	var p := KickProfile.build(c, t)
	check(p.pressure_sensitivity < base.pressure_sensitivity, "Ice in the Veins: less pressure")
	check(p.accuracy_spread_deg < base.accuracy_spread_deg, "Laser: tighter aim")
	check(p.wobble_mult < base.wobble_mult, "Smooth Swing: less wobble")
	check(p.wind_mult < base.wind_mult, "Wind Reader: less wind")
	check(p.outlook.any(func(l: Dictionary) -> bool: return l["label"] == "Laser" and l["source"] == "perk"),
		"perks show on the Outlook")


func test_short_memory_and_captain() -> void:
	var c := _career()
	var miss := {"kind": "fg", "made": false, "yards": 35, "q": 2, "us": 0, "them": 0, "pressure": 0.2, "label": ""}
	var base := KickTrust.step(KickTrust.view(c), miss, 50.0, t)
	_give(c, "short_memory")
	var sm := KickTrust.step(KickTrust.view(c), miss, 50.0, t)
	check(absf(float(sm["coach"])) < absf(float(base["coach"])), "Short Memory: coach")
	check(absf(float(sm["team"])) < absf(float(base["team"])), "Short Memory: team")
	_give(c, "captains_calm")
	var cc := KickTrust.step(KickTrust.view(c), miss, 50.0, t)
	check(absf(float(cc["team"])) < absf(float(sm["team"])), "Captain's Calm: team")
	eq(float(cc["coach"]), float(sm["coach"]), "Captain's Calm: coach unchanged")
	var p0 := KickProfile.build(c, t)
	_give(c, "short_memory")
	var p1 := KickProfile.build(c, t, {"miss_streak": 2})
	var c2 := _career()
	var p2 := KickProfile.build(c2, t, {"miss_streak": 2})
	check(p1.pressure_add < p2.pressure_add, "Short Memory: miss streak hurts less")
	check(p0.fg_range > 0.0, "builds")


func test_clutch_onside_hang_time_film_junkie() -> void:
	var c := _career()
	_give(c, "clutch")
	var p := KickProfile.build(c, t)
	var gw := {"kind": "fg", "pressure": 1.0, "label": "0:40 - DOWN 2 - GAME WINNER"}
	eq(float(CareerGameMode.adjust_call(gw, p)["pressure"]), 0.75, "Clutch: game winner pressure x0.75")
	var normal := {"kind": "fg", "pressure": 0.5, "label": "Q2 - UP 3"}
	eq(float(CareerGameMode.adjust_call(normal, p)["pressure"]), 0.5, "Clutch: routine kicks unchanged")
	var params := Progression.game_params(c, t)
	var r0 := CareerGameMode.kickoff_rules_for(t, params, KickProfile.build(_career(), t))
	_give(c, "onside_specialist")
	_give(c, "hang_time")
	c.set_stat("power", 60.0)
	var p2 := KickProfile.build(c, t)
	var r1 := CareerGameMode.kickoff_rules_for(t, params, p2)
	check(r1.onside_max_yards > r0.onside_max_yards and r1.onside_aim_deg > r0.onside_aim_deg, "Onside Specialist: bigger window")
	check(r1.onside_good_chance > r0.onside_good_chance, "Onside Specialist: better recovery")
	check(r1.return_max_yards < r0.return_max_yards, "Hang Time: shorter returns")
	eq(KickRange.kickoff_range(c, t) - KickRange.kickoff_from_power(60.0, t), 3.0, "Hang Time: +3 yd kickoff range")
	var lim := KickTrust.coach_limit(c, p2, t)
	_give(c, "film_junkie")
	check(KickTrust.coach_limit(c, KickProfile.build(c, t), t) >= lim, "Film Junkie: coach calls longer (up to your range)")


func test_quick_recovery() -> void:
	var c := _career()
	var base := KickProfile.build(c, t).injury_risk
	_give(c, "quick_recovery")
	check(KickProfile.build(c, t).injury_risk < base, "lower injury chance")
	eq(Perks.total(c, "injury_weeks"), -1.0, "injuries a week shorter")


# --- aging ----------------------------------------------------------------------------

## Expected decline from the tuning formula.
func _dec(age: int, stat: String) -> float:
	var late := t.aging_late_per_year * pow(float(age - t.aging_late_start_age), t.aging_late_exponent) \
		if age > t.aging_late_start_age else 0.0
	return snappedf((t.aging_base + t.aging_per_year * float(age - t.aging_start_age) + late) * Aging.rate(stat, t), 0.1)


func test_aging_decline_rates() -> void:
	var c := _career()
	c.stage = CareerData.STAGE_PRO
	for st in Aging.STATS:
		c.set_stat(st, 85.0)
	c.age = t.aging_start_age - 1
	eq(Aging.decline(c, "power", t), 0.0, "no decline before %d" % t.aging_start_age)
	c.age = t.aging_start_age
	for st in Aging.STATS:
		eq(Aging.decline(c, st, t), _dec(c.age, st), "%s at %d" % [st, c.age])
	check(Aging.decline(c, "power", t) > Aging.decline(c, "accuracy", t)
		and Aging.decline(c, "accuracy", t) > Aging.decline(c, "resilience", t), "Power fades fastest, Resilience slowest")
	c.age = 35
	eq(Aging.decline(c, "power", t), _dec(35, "power"), "Power at 35")
	c.age = 38
	eq(Aging.decline(c, "power", t), _dec(38, "power"), "Power at 38")
	check(_dec(38, "power") > _dec(35, "power") and _dec(35, "power") > _dec(30, "power"), "worse every year")
	_give(c, "iron_leg")
	check(absf(Aging.decline(c, "power", t) - _dec(38, "power") * 0.5) <= 0.1 + 0.001, "Iron Leg halves Power decline")
	eq(Aging.decline(c, "toughness", t), _dec(38, "toughness"), "Iron Leg: Toughness unchanged")


func test_maintenance_costs_and_season_end() -> void:
	var c := _career()
	c.stage = CareerData.STAGE_PRO
	c.age = t.aging_start_age
	for st in Aging.STATS:
		c.set_stat(st, 85.0)
	var cost30 := Aging.maintain_cost(c, "power", t)
	eq(cost30, int(ceilf(_dec(c.age, "power") * GloryCash.cost_at(85.0, t) * t.maintain_cost_mult)),
		"decline x next point x mult")
	check(cost30 < ceilf(_dec(c.age, "power") * GloryCash.cost_at(85.0, t)), "preserving is cheaper than buying back")
	c.age = 35
	var cost35 := Aging.maintain_cost(c, "power", t)
	check(cost35 > cost30 * 2, "much more at 35 (got %d)" % cost35)
	c.glory_cash = cost35
	check(Aging.maintain(c, "power", t), "preserve Power")
	eq(c.glory_cash, 0, "paid")
	check(not Aging.maintain(c, "power", t), "once per season")
	var out := Aging.apply_season_end(c, t)
	eq(c.stat("power"), 85.0, "preserved Power held")
	eq(c.stat("toughness"), 85.0 - _dec(35, "toughness"), "Toughness declined")
	check(not out.has("power") and out.has("toughness"), "decline report")
	check(c.maintained.is_empty(), "maintenance resets")
	c.age = 25
	eq(Aging.apply_season_end(c, t), {}, "no aging before 30")


func test_season_end_applies_aging() -> void:
	var c := _career()
	c.stage = CareerData.STAGE_PRO
	c.age = 32
	c.team = Progression.team_from(TeamDatabase.pro_teams()[0], CareerData.STAGE_PRO)
	c.contract = Progression.contract(str(TeamDatabase.pro_teams()[0]["id"]), "drafted", 3)
	c.set_stat("power", 80.0)
	var m := CareerManager.new(c, t)
	m._start_season(true)
	c.phase = CareerManager.PHASE_SEASON_END
	m.end_season()
	eq(c.stat("power"), 80.0 - _dec(32, "power"), "Power declines after the season at 32")
	check(c.history[-1].get("aged", {}).has("power"), "history records it")


# --- weather --------------------------------------------------------------------------

func _with_weather(c: CareerData, w: Dictionary) -> void:
	c.week = 9
	c.schedule = [{"week": 9, "type": "regular", "opponent": {"strength": 50}, "weather": w}]


func test_cold_and_snow_games() -> void:
	var c := _career()
	c.range_physics = true
	_with_weather(c, {"wind": 0.0, "type": "CLEAR", "temp_f": 65, "zone": "COLD_NORTH", "roof": "outdoor"})
	var base := KickProfile.build(c, t)
	_with_weather(c, {"wind": 0.0, "type": "CLEAR", "temp_f": 10, "zone": "COLD_NORTH", "roof": "outdoor"})
	var cold := KickProfile.build(c, t)
	eq(snappedf(cold.fg_range / base.fg_range, 0.001), 0.9, "10°F: -10% range")
	check(cold.outlook.any(func(l: Dictionary) -> bool: return l["label"] == "Clear, 10°F" and str(l["detail"]).contains("-10% range")),
		"Outlook: Clear, 10°F -10%% range: %s" % [cold.outlook])
	_with_weather(c, {"wind": 0.0, "type": "HEAVY_SNOW", "temp_f": 18, "zone": "COLD_NORTH", "roof": "outdoor"})
	var snow := KickProfile.build(c, t)
	check(snow.fg_range < cold.fg_range, "heavy snow: shorter still")
	check(snow.accuracy_spread_deg > base.accuracy_spread_deg, "snow: aim penalty")
	check(snow.slip_chance > 0.0, "heavy snow: the plant foot can slip")
	_give(c, "cold_weather_kicker")
	var perk := KickProfile.build(c, t)
	check(perk.fg_range > snow.fg_range + 0.6 * (base.fg_range - snow.fg_range),
		"Cold Weather Kicker removes most of it (%.1f / %.1f / %.1f)" % [base.fg_range, snow.fg_range, perk.fg_range])
	check(perk.wind_mult < base.wind_mult, "Cold Weather Kicker: steadier in the wind in bad weather")


func test_late_aging_ramps_up_after_35() -> void:
	var c := CareerData.create("Late Aging", t)
	c.stage = CareerData.STAGE_PRO
	for k in CareerData.GROUP_KEYS[CareerData.FOOTBALL]:
		c.football[k] = 100.0
	c.age = t.aging_late_start_age
	var at35 := Aging.decline(c, "power", t)
	eq(Aging.late(t.aging_late_start_age, t), 0.0, "nothing extra at 35")
	var prev_step := 0.0
	var prev := at35
	for age in range(t.aging_late_start_age + 1, 51):
		c.age = age
		var d := Aging.decline(c, "power", t)
		eq(d, _dec(age, "power"), "Power at %d" % age)
		check(d - prev >= prev_step - 0.1 - 0.001, "the decline speeds up every year (%d)" % age)
		check(Aging.late(age, t) - Aging.late(age - 1, t) > Aging.late(age - 1, t) - Aging.late(maxi(age - 2, 0), t) - 0.000001,
			"late aging grows faster every year (%d)" % age)
		prev_step = d - prev
		prev = d
	c.age = 40
	check(Aging.decline(c, "power", t) > 15.0, "Power drops 15+ a season at 40")
	c.age = 45
	check(Aging.maintain_cost(c, "power", t) > 200, "preserving Power at 45 costs a lot (%d GC)" % Aging.maintain_cost(c, "power", t))


func test_veteran_body_injuries_after_40() -> void:
	var c := CareerData.create("Veteran", t)
	c.stage = CareerData.STAGE_PRO
	c.football["toughness"] = 80.0
	c.life["energy"] = 55.0
	c.age = t.aging_injury_start_age - 1
	eq(Aging.injury_risk(c, t), 0.0, "nothing extra before 40")
	c.age = t.aging_injury_start_age
	var at40 := Aging.injury_risk(c, t)
	check(at40 > 0.0, "from 40")
	c.age = 45
	var at45 := Aging.injury_risk(c, t)
	c.age = 50
	check(Aging.injury_risk(c, t) - at45 > at45 - at40, "and it ramps up")
	c.age = 45
	check(at45 > 0.08, "45, Toughness 80, average Energy: ~10%% a week (%.3f)" % at45)
	c.football["toughness"] = 90.0
	c.life["energy"] = 75.0
	var kept := Aging.injury_risk(c, t)
	eq(kept, at45 * t.aging_injury_tough_mult * t.aging_injury_rested_mult, "Toughness 90+ and Energy up keep it small")
	c.life["energy"] = 30.0
	c.football["toughness"] = 80.0
	eq(Aging.injury_risk(c, t), at45 * t.aging_injury_tired_mult, "tired makes it worse")
	var p := KickProfile.build(c, t)
	check(p.outlook.any(func(o: Dictionary) -> bool: return str(o.get("label", "")) == "Veteran Body"), "shown on the Outlook")
	c.age = 30
	check(not KickProfile.build(c, t).outlook.any(func(o: Dictionary) -> bool: return str(o.get("label", "")) == "Veteran Body"),
		"not before 40")
	eq(Aging.injury_extra_weeks(39, t), 0, "no extra weeks before 40")
	eq(Aging.injury_extra_weeks(43, t), 1, "a week longer at 43")
	eq(Aging.injury_extra_weeks(49, t), 3, "three at 49")
