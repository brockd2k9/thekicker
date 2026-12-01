extends "res://tests/test_case.gd"
## The Glory Cash lifestyle shop (Lifestyle, data/shop/items.json): stage and
## Overall locks, requires (boats dock at the Lake House, add-on slots), one of
## each, trade-ins, sell-back rates, the season-end order, repossession,
## stacking (daily driver, primary home, diminishing flex), the pro GC salary
## and signing bonus, the Clothing Line / Motorsports Team income ranges, and
## old saves (tests/fixtures, never edited) loading with nothing owned.

var t := CareerTuning.get_default()


func _career(stage := CareerData.STAGE_HIGH_SCHOOL, football := 50.0) -> CareerData:
	var c := CareerData.create("Shop Test", t)
	c.slot = 0
	c.stage = stage
	for k in CareerData.GROUP_KEYS[CareerData.FOOTBALL]:
		c.football[k] = football
	return c


func _manager(stage := CareerData.STAGE_PRO, football := 60.0) -> CareerManager:
	var c := _career(stage, football)
	match stage:
		CareerData.STAGE_COLLEGE:
			c.team = Progression.team_from(CareerContent.colleges()[0], stage)
		CareerData.STAGE_PRO:
			c.team = Progression.team_from(CareerContent.pro_clubs()[0], stage)
		_:
			c.team = Progression.team_from(CareerContent.high_schools()[0], stage)
	var m := CareerManager.new(c)
	m.rng.seed = 5
	m._start_season(false)
	return m


func _pro(salary := 45, football := 60.0) -> CareerData:
	var c := _career(CareerData.STAGE_PRO, football)
	c.contract = {"team": "x", "team_name": "Test", "years_left": 2, "salary": salary}
	c.social["best_tier"] = 99  # no follower-milestone Glory Cash in the sums below
	return c


func _rng(seed := 3) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func _texts(lines: Array) -> Array:
	return lines.map(func(l: Dictionary) -> String: return str(l.get("text", "")))


# --- data -------------------------------------------------------------------------------

func test_item_data_is_complete() -> void:
	eq(Lifestyle.problems().size(), 0, "no data problems: %s" % ", ".join(Lifestyle.problems()))
	eq(Lifestyle.items().size(), 41, "every item from the design, plus the Truck")
	var counts := {}
	for d in Lifestyle.items():
		counts[d["category"]] = int(counts.get(d["category"], 0)) + 1
		eq(str(d["image"]), "res://assets/shop/items/%s.png" % d["id"], "%s: image path" % d["id"])
		for k in ["price", "upkeep_per_season", "income_per_season", "cost_per_season", "min_ovr"]:
			check(d.has(k), "%s has %s" % [d["id"], k])
	eq(counts, {"transportation": 18, "homes": 6, "addons": 3, "investments": 11, "staff": 3}, "per category")
	eq(Lifestyle.item("speedboat")["requires"], "lake_house", "the speedboat docks at the Lake House")
	eq(Lifestyle.item("yacht")["requires"], "lake_house", "so does the yacht")
	eq(Lifestyle.item("home_gym")["requires"], "addon_home", "add-ons need a home with a slot")
	# Prices keep the design's ratios at the game's scale (x 0.45, then x 5 = x 2.25 for pro
	# items; high school and college items and their staff stay at x 0.45), rounded clean.
	eq(int(Lifestyle.item("used_truck")["price"]), 25, "Used Truck 60 x 0.45 = 27 -> 25")
	eq(int(Lifestyle.item("truck")["price"]), 50, "Truck 110 x 0.45 = 49.5 -> 50")
	eq(int(Lifestyle.item("lambo")["price"]), 2250, "Lambo 1000 x 2.25")
	eq(int(Lifestyle.item("yacht")["upkeep_per_season"]), 340, "Yacht upkeep 150 x 2.25 = 337.5 -> 340")
	eq(int(Lifestyle.item("car_dealership")["income_per_season"]), 1700, "dealership income 750 x 2.25 = 1687.5 -> 1700")
	eq(int(Lifestyle.item("kicking_coach")["cost_per_season"]), 15, "kicking coach 30 x 0.45 = 13.5 -> 15")
	eq(float(Lifestyle.data().get("scale", 0.0)), 2.25, "the scale")
	eq(float(Lifestyle.data().get("scale_early", 0.0)), 0.45, "the high school / college scale")


func test_pictures_fall_back_to_a_placeholder() -> void:
	var shop := preload("res://scripts/ui/screens/career_shop.gd")
	var pic: Control = shop.picture({"id": "nope", "name": "Nope", "category": "homes",
		"image": "res://assets/shop/items/nope.png"}, Vector2(80, 80))
	eq(str(pic.name), "Placeholder", "a missing picture shows the placeholder")
	pic.free()


# --- locks -------------------------------------------------------------------------------

func test_stage_locks_are_cumulative() -> void:
	var hs := _career(CareerData.STAGE_HIGH_SCHOOL)
	check(not Lifestyle.locked(hs, "used_car", t), "high school: used car open")
	check(not Lifestyle.locked(hs, "kicking_coach", t), "high school: kicking coach open")
	eq(Lifestyle.lock_reason(hs, "lifted_truck", t), "College", "high school: college items locked")
	eq(Lifestyle.lock_reason(hs, "sports_car", t), "Pro", "high school: pro items locked")
	var col := _career(CareerData.STAGE_COLLEGE)
	check(not Lifestyle.locked(col, "used_car", t), "college sees high school items")
	check(not Lifestyle.locked(col, "tiny_home", t), "college: tiny home open")
	check(Lifestyle.locked(col, "car_wash", t), "college: investments locked")
	var juco := _career(CareerData.STAGE_JUCO)
	check(not Lifestyle.locked(juco, "nutritionist", t), "junior college counts as college")
	var pro := _pro()
	for id in ["used_golf_cart", "atv", "sports_car", "starter_home", "car_wash", "sports_psychologist"]:
		check(not Lifestyle.locked(pro, id, t), "pros see everything: " + id)


func test_overall_locks_only_when_buying() -> void:
	var low := _pro(45, 0.0)
	check(OverallRating.display(low, t) < 85, "a weak kicker")
	eq(Lifestyle.lock_reason(low, "lambo", t), "Pro · 85+ OVR", "the lock names stage and Overall")
	check(Lifestyle.locked(low, "hummer", t), "75+ OVR item locked")
	var star := _pro(45, 100.0)
	check(OverallRating.display(star, t) >= 90, "a star (%d)" % OverallRating.display(star, t))
	check(not Lifestyle.locked(star, "lambo", t), "a star can buy a Lambo")
	star.glory_cash = 5000
	check(Lifestyle.buy(star, "lambo", t), "bought")
	for k in CareerData.GROUP_KEYS[CareerData.FOOTBALL]:
		star.football[k] = 0.0
	check(Lifestyle.owns(star, "lambo"), "kept after the Overall drops")
	check(Lifestyle._flex(star, "followers", t.ls_followers, t) > 0.0, "and its effects still count")


func test_lake_house_docks_boats() -> void:
	var c := _pro(45, 100.0)
	c.glory_cash = 5000
	eq(Lifestyle.lock_reason(c, "speedboat", t), "Needs Lake House", "no dock, no boat")
	check(not Lifestyle.buy(c, "speedboat", t), "can't buy it")
	check(Lifestyle.buy(c, "lake_house", t), "lake house bought")
	check(Lifestyle.buy(c, "speedboat", t), "now the speedboat docks")
	var cs := Lifestyle.can_sell(c, "lake_house")
	check(not cs["ok"] and "Speedboat" in str(cs["reason"]), "can't sell the dock with a boat in it")
	eq(Lifestyle.sell(c, "lake_house", t), -1, "refused")
	check(Lifestyle.sell(c, "speedboat", t) > 0 and Lifestyle.sell(c, "lake_house", t) > 0, "boat first, then the house")


func test_addons_need_a_home_with_a_free_slot() -> void:
	var c := _pro(45, 100.0)
	c.glory_cash = 5000
	eq(Lifestyle.lock_reason(c, "home_gym", t), "Needs Upper Class Home or better", "no home")
	Lifestyle.grant(c, "starter_home")
	eq(Lifestyle.lock_reason(c, "home_gym", t), "Needs Upper Class Home or better", "a starter home has no slots")
	Lifestyle.grant(c, "upper_class_home")
	check(Lifestyle.buy(c, "home_gym", t), "home gym in the upper class home")
	eq(str(Lifestyle.state(c)["addons"]["home_gym"]), "upper_class_home", "placed in the primary home")
	Lifestyle.state(c)["addons"]["x1"] = "upper_class_home"
	Lifestyle.state(c)["addons"]["x2"] = "upper_class_home"
	eq(Lifestyle.lock_reason(c, "recovery_room", t), "No free add-on slot", "3 slots, all used")
	Lifestyle.grant(c, "lake_house")
	check(Lifestyle.buy(c, "recovery_room", t), "the lake house has room")
	eq(str(Lifestyle.state(c)["addons"]["recovery_room"]), "lake_house", "placed at the lake")


func test_one_of_each() -> void:
	var c := _career()
	c.glory_cash = 500
	check(Lifestyle.buy(c, "used_car", t), "first one")
	eq(Lifestyle.lock_reason(c, "used_car", t), "Owned", "owned")
	check(not Lifestyle.buy(c, "used_car", t), "no second one")
	check(bool(c.flags.get("owns_used_car", false)), "owns_used_car flag set")
	check(Lifestyle.buy(c, "kicking_coach", t), "hired")
	check(not Lifestyle.buy(c, "kicking_coach", t), "can't hire twice")
	check(bool(c.flags.get("owns_kicking_coach", false)), "owns_ flag for staff too")


func test_affordability() -> void:
	var c := _career()
	c.glory_cash = 15
	var chk := Lifestyle.can_buy(c, "used_car", t)
	check(not chk["ok"], "can't afford")
	eq(str(chk["reason"]), "Need %d more GC" % (int(Lifestyle.item("used_car")["price"]) - 15), "how much more")


func test_trade_in() -> void:
	var c := _career(CareerData.STAGE_COLLEGE)
	c.glory_cash = 500
	check(Lifestyle.buy(c, "used_golf_cart", t), "used cart")
	var used := int(Lifestyle.item("used_golf_cart")["price"])
	var price := int(Lifestyle.item("golf_cart")["price"])
	eq(Lifestyle.trade_in_value(c, "golf_cart", t), roundi(used * 0.5), "50% of the used price")
	eq(Lifestyle.net_price(c, "golf_cart", t), price - roundi(used * 0.5), "net price")
	var before := c.glory_cash
	check(Lifestyle.buy(c, "golf_cart", t), "upgraded")
	eq(c.glory_cash, before - (price - roundi(used * 0.5)), "paid the net price")
	check(not Lifestyle.owns(c, "used_golf_cart"), "the used one is gone")
	check(not c.flags.has("owns_used_golf_cart"), "its flag too")
	eq(Lifestyle.trade_in_value(c, "atv", t), 0, "no used ATV, no trade-in")


func test_truck_trades_in_the_used_truck() -> void:
	var c := _career(CareerData.STAGE_COLLEGE)
	c.glory_cash = 1000
	check(Lifestyle.buy(c, "used_truck", t), "used truck")
	var used := int(Lifestyle.item("used_truck")["price"])
	eq(Lifestyle.net_price(c, "truck", t), int(Lifestyle.item("truck")["price"]) - roundi(used * 0.5), "net of the trade-in")
	check(Lifestyle.buy(c, "truck", t), "new truck")
	check(not Lifestyle.owns(c, "used_truck"), "the used truck is traded in")
	eq(Lifestyle.commute_tier(c), 2, "a better commute")
	eq(Lifestyle.lock_reason(_career(), "truck", t), "College", "not in high school")


func test_sell_back_rates() -> void:
	var c := _pro(45, 100.0)
	for id in ["sports_car", "starter_home", "upper_class_home", "home_gym", "car_wash", "restaurant", "kicking_coach"]:
		Lifestyle.grant(c, id)
	eq(Lifestyle.sell_value(c, "sports_car", t), roundi(int(Lifestyle.item("sports_car")["price"]) * 0.5), "vehicles 50%")
	eq(Lifestyle.sell_value(c, "starter_home", t), roundi(int(Lifestyle.item("starter_home")["price"]) * 0.8), "homes 80%")
	eq(Lifestyle.sell_value(c, "home_gym", t), roundi(int(Lifestyle.item("home_gym")["price"]) * 0.5), "add-ons 50%")
	eq(Lifestyle.sell_value(c, "car_wash", t), roundi(int(Lifestyle.item("car_wash")["price"]) * 0.6), "investments 60%")
	Lifestyle.state(c)["failures"]["restaurant"] = 1
	eq(Lifestyle.sell_value(c, "restaurant", t), roundi(int(Lifestyle.item("restaurant")["price"]) * 0.3), "failing 30%")
	eq(Lifestyle.sell(c, "kicking_coach", t), 0, "staff: let go for free")
	check(not Lifestyle.owns(c, "kicking_coach"), "let go")
	c.glory_cash = 0
	var got := Lifestyle.sell(c, "sports_car", t)
	eq(c.glory_cash, got, "the sale pays")


func test_selling_a_home_moves_or_sells_its_addons() -> void:
	var c := _pro(45, 100.0)
	Lifestyle.grant(c, "upper_class_home")
	Lifestyle.grant(c, "home_gym")
	Lifestyle.grant(c, "lake_house")
	eq(Lifestyle.stranded_addons(c, "upper_class_home"), [], "the lake house has room")
	Lifestyle.sell(c, "upper_class_home", t)
	eq(str(Lifestyle.state(c)["addons"]["home_gym"]), "lake_house", "moved to the lake")
	Lifestyle.grant(c, "mansion")
	c.glory_cash = 0
	Lifestyle.state(c)["addons"]["home_gym"] = "mansion"
	eq(Lifestyle.stranded_addons(c, "mansion"), [], "lake house has room again")
	Lifestyle.state(c)["addons"]["home_gym"] = "lake_house"
	var got := Lifestyle.sell(c, "lake_house", t)
	eq(str(Lifestyle.state(c)["addons"]["home_gym"]), "mansion", "moved to the mansion")
	eq(got, roundi(int(Lifestyle.item("lake_house")["price"]) * 0.8), "just the house's price")
	got = Lifestyle.sell(c, "mansion", t)
	check(not Lifestyle.owns(c, "home_gym"), "no home left: the gym is sold with it")
	eq(got, roundi(int(Lifestyle.item("mansion")["price"]) * 0.8) + roundi(int(Lifestyle.item("home_gym")["price"]) * 0.5),
		"house + gym")


# --- the season end -------------------------------------------------------------------------

func test_season_end_order_salary_income_then_costs() -> void:
	var c := _pro(45, 100.0)
	c.glory_cash = 0
	Lifestyle.grant(c, "car_wash")
	Lifestyle.grant(c, "lambo")
	Lifestyle.grant(c, "sports_psychologist")
	var due := int(Lifestyle.item("lambo")["upkeep_per_season"]) + int(Lifestyle.item("sports_psychologist")["cost_per_season"])
	var pay := 45 + int(Lifestyle.item("car_wash")["income_per_season"])
	check(pay >= due, "salary + income cover the costs")
	Lifestyle.season_end(c, t, _rng())
	var lines: Array = Lifestyle.state(c)["report"]["lines"]
	var kinds: Array = lines.filter(func(l: Dictionary) -> bool: return l["kind"] != "note").map(
		func(l: Dictionary) -> String: return str(l["kind"]))
	eq(kinds, ["income", "income", "upkeep", "staff"], "salary, investments, then upkeep and staff")
	check(str(lines[0]["text"]).begins_with("Pro salary"), "salary first")
	eq(str(lines[1]["text"]), "Car Wash", "each investment its own line")
	eq(c.glory_cash, pay - due, "paid from the season's income (nothing repossessed)")
	check(Lifestyle.owns(c, "lambo") and Lifestyle.owns(c, "sports_psychologist"), "everything kept")
	eq((Lifestyle.state(c)["ledger"] as Array).size(), 0, "the ledger starts over")
	eq(int(Lifestyle.state(c)["report"]["season"]), c.season, "the report is this season's")


func test_repossession_staff_first() -> void:
	var c := _career(CareerData.STAGE_HIGH_SCHOOL)
	Relationships.seed_cast(c, t)
	for id in Lifestyle.FAMILY:
		if c.people.has(id):
			c.people[id]["known"] = true
	var dad := Relationships.value(c, "parent")
	var rec := c.recruiting_score
	Lifestyle.grant(c, "used_car")
	Lifestyle.grant(c, "kicking_coach")
	c.glory_cash = 10  # used car upkeep 2 + coach 70: short
	Lifestyle.season_end(c, t, _rng())
	check(not Lifestyle.owns(c, "kicking_coach"), "the coach is let go first")
	check(Lifestyle.owns(c, "used_car"), "then it's covered: the car stays")
	eq(c.glory_cash, 10 - int(Lifestyle.item("used_car")["upkeep_per_season"]), "the car's upkeep paid")
	var texts := _texts(Lifestyle.state(c)["report"]["lines"])
	check(texts.any(func(x: String) -> bool: return x.begins_with("Let go: Kicking Coach")), "a Results line says so")
	check(Relationships.value(c, "parent") < dad, "family worries")
	check(c.recruiting_score <= rec, "a reputation hit (recruiting)")
	check(not c.flags.has("owns_kicking_coach"), "flag cleared")


func test_repossession_takes_the_most_expensive() -> void:
	var c := _pro(45, 100.0)
	c.contract = {}  # no salary this season
	for id in ["used_car", "sports_car", "starter_home"]:
		Lifestyle.grant(c, id)
	c.glory_cash = int(Lifestyle.item("used_car")["upkeep_per_season"]) + int(Lifestyle.item("sports_car")["upkeep_per_season"])
	var standing := c.retention_bonus
	Lifestyle.season_end(c, t, _rng())
	check(not Lifestyle.owns(c, "starter_home"), "the most expensive (the home) goes")
	check(Lifestyle.owns(c, "sports_car") and Lifestyle.owns(c, "used_car"), "the rest is covered")
	eq(c.glory_cash, 0, "the rest paid")
	check(_texts(Lifestyle.state(c)["report"]["lines"]).has("Repossessed: Starter Home"), "a Results line")
	check(c.retention_bonus < standing, "a reputation hit (standing)")


func test_pro_salary_and_signing_bonus() -> void:
	# Contracts pay Glory Cash: the contract's own pay each season, a bonus by tier.
	for row in [[45, "min", 45, 0], [65, "mid", 65, t.ls_bonus_mid_deal], [155, "top", 155, t.ls_bonus_top_deal]]:
		var c := _pro(int(row[0]))
		eq(Lifestyle.contract_tier(int(row[0]), t), row[1], "tier for %d" % row[0])
		c.glory_cash = 0
		eq(Lifestyle.on_signed(c, t), int(row[3]), "%s: signing bonus" % row[1])
		eq(c.glory_cash, int(row[3]), "%s: paid at signing" % row[1])
		Lifestyle.season_end(c, t, _rng())
		eq(c.glory_cash, int(row[3]) + int(row[2]), "%s: salary at season end" % row[1])
		var texts := _texts(Lifestyle.state(c)["report"]["lines"])
		check(texts.any(func(x: String) -> bool: return x.begins_with("Pro salary")), "%s: salary line" % row[1])
		check(texts.any(func(x: String) -> bool: return x.begins_with("Signing bonus")) == (int(row[3]) > 0),
			"%s: bonus line" % row[1])
	var hs := _career()
	hs.glory_cash = 0
	Lifestyle.season_end(hs, t, _rng())
	eq(hs.glory_cash, 0, "no salary before the pros")


func test_signing_pays_through_the_manager() -> void:
	var m := _manager(CareerData.STAGE_COLLEGE)
	var c := m.data
	c.phase = CareerManager.PHASE_DRAFT
	c.draft_result = {"kind": "drafted", "round": 1, "team": str(CareerContent.pro_clubs()[0]["id"])}
	var before := c.glory_cash
	m.sign_drafted()
	eq(Lifestyle.contract_tier(int(c.contract["salary"]), t), "top", "a first-rounder signs a top deal")
	check(c.glory_cash >= before + t.ls_bonus_top_deal, "the signing bonus is paid")


func test_income_ranges() -> void:
	var c := _pro(45, 100.0)
	var cl := Lifestyle.item("clothing_line")
	var rr: Array = cl["income_range"]
	c.followers = 0
	eq(int(Lifestyle.investment_income(c, cl, t, _rng())[0]), int(rr[0]), "no followers: the low end")
	c.followers = 5000000
	eq(int(Lifestyle.investment_income(c, cl, t, _rng())[0]), int(rr[1]), "huge following: the high end")
	c.followers = 300000
	var mid := int(Lifestyle.investment_income(c, cl, t, _rng())[0])
	check(mid > int(rr[0]) and mid < int(rr[1]), "in between (%d)" % mid)
	c.flags[Reputation.CONCERNS] = true
	check(int(Lifestyle.investment_income(c, cl, t, _rng())[0]) < int(rr[0]), "low reputation: it flops")
	var ms := Lifestyle.item("motorsports_team")
	var mr: Array = ms["income_range"]
	var r := _rng(9)
	var total := 0
	var losses := 0
	var titles := 0
	for i in 400:
		var res := Lifestyle.investment_income(c, ms, t, r)
		var gc := int(res[0])
		check(gc >= int(mr[0]) and gc <= int(mr[1]), "race result in range (%d)" % gc)
		total += gc
		losses += 1 if gc < 0 else 0
		titles += 1 if bool(res[2].get("title", false)) else 0
	check(total > 0, "positive on average")
	check(losses > 0, "losing seasons happen")
	check(titles > 0, "championship seasons happen")
	eq(t.ls_motorsports_results[0], int(mr[0]), "tuning's worst result = the item's range")
	eq(t.ls_motorsports_results[t.ls_motorsports_results.size() - 1], int(mr[1]), "best result = the range top")


func test_restaurant_closes_after_two_failed_seasons() -> void:
	var c := _pro(45, 100.0)
	c.contract = {}
	Lifestyle.grant(c, "restaurant")
	var keep := t.ls_restaurant_fail
	t.ls_restaurant_fail = 1.0
	c.glory_cash = 0
	Lifestyle.season_end(c, t, _rng())
	check(Lifestyle.owns(c, "restaurant") and Lifestyle.failing(c, "restaurant"), "one failed season: failing")
	eq(c.glory_cash, 0, "a failed season pays 0")
	Lifestyle.season_end(c, t, _rng())
	t.ls_restaurant_fail = keep
	check(not Lifestyle.owns(c, "restaurant"), "two in a row: closed")
	eq(c.glory_cash, roundi(int(Lifestyle.item("restaurant")["price"]) * t.ls_sell_failing), "sold at 30%")


# --- stacking -----------------------------------------------------------------------------

func test_daily_driver_does_not_stack() -> void:
	var c := _pro(45, 100.0)
	Lifestyle.grant(c, "used_car")
	eq(Lifestyle.commute_tier(c), 1, "tier 1")
	Lifestyle.grant(c, "lifted_truck")
	Lifestyle.grant(c, "luxury_suv")
	eq(Lifestyle.commute_tier(c), 3, "the best vehicle only")
	var g := Lifestyle.weekly_growth(c, t, false, false)
	eq(float(g.get("energy", 0.0)), t.ls_commute_energy[2], "one commute's Energy, not three")
	var away := Lifestyle.weekly_growth(c, t, true, true)
	eq(float(away["energy"]), t.ls_commute_energy[2] + t.ls_road_energy[1], "the SUV after a road game")
	var c2 := _pro(45, 100.0)
	Lifestyle.grant(c2, "condo")
	eq(Lifestyle.commute_tier(c2), 3, "a condo as the primary home commutes like tier 3")
	Lifestyle.grant(c2, "mansion")
	eq(Lifestyle.commute_tier(c2), 0, "not once the mansion is the primary home")


func test_primary_home_and_the_lake_house() -> void:
	var c := _pro(45, 100.0)
	Lifestyle.grant(c, "tiny_home")
	Lifestyle.grant(c, "upper_class_home")
	eq(Lifestyle.primary_home(c), "upper_class_home", "the best home is primary")
	eq(float(Lifestyle.weekly_growth(c, t, false, false)["energy"]), t.ls_home_energy[2], "only its Energy counts")
	Lifestyle.grant(c, "lake_house")
	eq(Lifestyle.primary_home(c), "upper_class_home", "the lake house is never primary")
	var ids := Lifestyle.active_items(c).map(func(d: Dictionary) -> String: return str(d["id"]))
	check("lake_house" in ids and "upper_class_home" in ids and not ("tiny_home" in ids), "lake house stacks; tiny doesn't")
	check(Lifestyle.aging_change(c, "power", t) < 0.0, "lake house slows aging")


func test_flex_diminishing_returns() -> void:
	var c := _pro(45, 100.0)
	Lifestyle.grant(c, "lifted_truck")
	eq(Lifestyle._flex(c, "followers", t.ls_followers, t), t.ls_followers[0], "one item counts fully")
	Lifestyle.grant(c, "muscle_car")
	eq(Lifestyle._flex(c, "followers", t.ls_followers, t), t.ls_followers[0] * (1.0 + t.ls_flex_falloff), "the second counts less")
	Lifestyle.grant(c, "viper")
	eq(Lifestyle._flex(c, "followers", t.ls_followers, t),
		t.ls_followers[2] + t.ls_followers[0] * t.ls_flex_falloff + t.ls_followers[0] * t.ls_flex_falloff * t.ls_flex_falloff,
		"the biggest first, then less and less")


func test_hooks_into_existing_systems() -> void:
	var c := _pro(45, 70.0)
	var cost := GloryCash.cost(c, "power", t)
	Lifestyle.grant(c, "kicking_coach")
	check(GloryCash.cost(c, "power", t) < cost, "a kicking coach makes upgrades cheaper")
	eq(GloryCash.cost(c, "power", t), int(ceilf(cost * (1.0 - t.ls_coach_discount) - 0.000001)), "by 10%")
	c.age = 33
	var d := Aging.decline(c, "power", t)
	Lifestyle.grant(c, "nutritionist")
	check(Aging.decline(c, "power", t) < d, "a nutritionist slows aging")
	eq(Lifestyle.slump_exit_clean(c, t), t.nerves_slump_exit_clean, "no psychologist: the usual slump exit")
	Lifestyle.grant(c, "sports_psychologist")
	eq(Lifestyle.slump_exit_clean(c, t), t.nerves_slump_exit_clean - t.ls_psych_slump_clean, "slumps end faster")
	check(Lifestyle.ask_miss_mult(c, t) < 1.0, "a missed 'I'm good' costs less")
	c.flags[Reputation.CONCERNS] = true
	var pen := Reputation.retention_adjust(c, t)
	Lifestyle.grant(c, "charity_foundation")
	check(Reputation.retention_adjust(c, t) > pen, "a charity foundation softens character concerns")


func test_week_and_offseason_effects() -> void:
	var m := _manager(CareerData.STAGE_PRO)
	var c := m.data
	Lifestyle.grant(c, "lake_house")
	Lifestyle.grant(c, "yacht")
	c.set_stat("energy", 40.0)
	c.set_stat("health", 40.0)
	var rng := _rng()
	Lifestyle.offseason(c, t, rng)
	eq(c.stat("energy"), 40.0 + t.ls_offseason_recovery[2] * 2.0, "lake house + yacht offseason recovery")
	var home := _manager(CareerData.STAGE_PRO)
	Lifestyle.grant(home.data, "kicking_coach")
	home.data.glory_cash = 0
	for i in 20:
		Lifestyle.week(home.data, t, rng, 17)
	check(home.data.glory_cash > 0, "practice gains pay over a season")


func test_risk_events_fire_and_set_flags() -> void:
	var c := _pro(45, 100.0)
	Relationships.seed_cast(c, t)
	Lifestyle.grant(c, "street_racing_car")
	var keep := t.ls_risk_chances.duplicate()
	t.ls_risk_chances["arrest"] = 100.0  # every week: fires once a season
	var rng := _rng()
	for i in 5:
		Lifestyle.week(c, t, rng, 17)
	t.ls_risk_chances = keep
	check(Reputation.suspended(c), "an arrest suspends you")
	eq(int(c.suspension.get("weeks_left", 0)), t.ls_arrest_games, "for a game")
	check(bool(c.flags.get("street_racing_arrest", false)), "a story flag")
	eq((Lifestyle.state(c)["week"] as Array).size(), 1, "once a season, one Results line")


func test_trophy_room_space_comes_from_the_home() -> void:
	var c := _pro(45, 100.0)
	var room := Lifestyle.trophy_room(c, t)
	eq(room["capacity"], t.ls_trophy_shelf_small, "no home: a small shelf")
	check(not room["counts"], "no counts")
	Lifestyle.grant(c, "condo")
	eq(Lifestyle.trophy_room(c, t)["capacity"], t.ls_trophy_shelf_small, "condo: small")
	Lifestyle.grant(c, "upper_class_home")
	eq(Lifestyle.trophy_room(c, t)["capacity"], t.ls_trophy_shelf_medium, "upper class: medium")
	Lifestyle.grant(c, "mansion")
	room = Lifestyle.trophy_room(c, t)
	check(room["capacity"] == -1 and room["counts"], "mansion: everything, with counts")
	var trophies := preload("res://scripts/ui/screens/career_trophies.gd")
	var c2 := _pro()
	for id in Trophies.ids():
		Trophies.award(c2, id, {"season": 1})
	var shown: Dictionary = trophies.on_display(c2, 6)
	eq(shown.size(), 6, "six on show")
	check(shown.has(Trophies.HALL_OF_FAME), "legacy first")


# --- saves ------------------------------------------------------------------------------------

func test_old_saves_load_with_nothing_owned() -> void:
	var names := Array(DirAccess.get_files_at("res://tests/fixtures")).filter(func(f: String) -> bool:
		return f.begins_with("career_v") and f.ends_with(".json"))
	check(names.size() >= 9, "the frozen career saves")
	for name in names:
		var raw := fixture(name)
		check(not raw.has("lifestyle"), name + ": from before the shop")
		var d := CareerSave._migrate(fixture(name))
		eq(int(d["career_version"]), CareerData.VERSION, name + ": upgraded")
		var c := CareerData.from_dict(d)
		eq(Lifestyle.owned_items(c).size(), 0, name + ": nothing owned")
		check(not c.flags.keys().any(func(k: Variant) -> bool: return str(k).begins_with("owns_")), name + ": no owns_ flags")
		var again := CareerData.from_dict(CareerSave._migrate(c.to_dict()))
		eq(Lifestyle.owned_items(again).size(), 0, name + ": still nothing after a save")


func test_save_round_trip() -> void:
	var c := _pro(45, 100.0)
	for id in ["upper_class_home", "home_gym", "restaurant", "kicking_coach", "lambo"]:
		Lifestyle.grant(c, id)
	Lifestyle.state(c)["failures"]["restaurant"] = 1
	var d: Dictionary = JSON.parse_string(JSON.stringify(c.to_dict()))
	var back := CareerData.from_dict(CareerSave._migrate(d))
	for id in ["upper_class_home", "home_gym", "restaurant", "kicking_coach", "lambo"]:
		check(Lifestyle.owns(back, id), "kept: " + id)
	eq(str(Lifestyle.state(back)["addons"]["home_gym"]), "upper_class_home", "add-on placement kept")
	check(Lifestyle.failing(back, "restaurant"), "failure counter kept")
	check(bool(back.flags.get("owns_lambo", false)), "owns_ flags kept")
	d["lifestyle"]["owned"]["no_such_item"] = {"paid": 5}
	back = CareerData.from_dict(CareerSave._migrate(d))
	check(not Lifestyle.owns(back, "no_such_item"), "unknown items dropped")


func test_repossessed_home_sells_stranded_addons() -> void:
	var c := _pro(45, 100.0)
	c.contract = {}
	Lifestyle.grant(c, "mansion")
	Lifestyle.grant(c, "home_gym")
	c.glory_cash = 0
	Lifestyle.season_end(c, t, _rng())
	check(not Lifestyle.owns(c, "mansion") and not Lifestyle.owns(c, "home_gym"), "the mansion goes, the gym with it")
	var texts := _texts(Lifestyle.state(c)["report"]["lines"])
	check(texts.has("Repossessed: Mansion"), "the home's line")
	check(texts.has("Sold: Home Gym (no room left)"), "the gym is sold, not repossessed")
	check(not texts.has("Repossessed: Home Gym"), "one line for the gym")
	eq(c.glory_cash, roundi(int(Lifestyle.item("home_gym")["price"]) * t.ls_sell_addon), "the gym's sale money (nothing left owed)")


func test_contracts_pay_glory_cash() -> void:
	var k: Dictionary = Progression.rules().get("contracts", {})
	eq(int(k["min_salary"]), 45, "the league minimum: 45 GC a season")
	eq(int(Progression.contract("", "drafted", 1)["salary"]), 155, "a round-1 rookie: 155 GC")
	eq(Progression.money(155), "155 GC", "shown in Glory Cash")
	# An old save's dollar contract (and re-sign offer) arrives in Glory Cash.
	var d := fixture("career_v8_midseason.json")
	d["career_version"] = 16
	d["contract"] = {"team": "x", "team_name": "X", "years_left": 2, "salary": 750000,
		"offer": {"years": 2, "salary": 2600000}}
	var c := CareerData.from_dict(CareerSave._migrate(d))
	eq(int(c.contract["salary"]), 45, "$750K -> 45 GC")
	eq(int(c.contract["offer"]["salary"]), 156, "$2.6M -> 156 GC")
	check(not c.to_dict().has("savings"), "no dollars anywhere")
