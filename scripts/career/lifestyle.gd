class_name Lifestyle
extends RefCounted
## The Glory Cash lifestyle shop (Career Mode, Hub -> Shop): vehicles, homes,
## home add-ons, investments and staff, bought with Glory Cash. Separate from
## the real-money store (StoreScreen / StoreManager), which sells GC packs.
##
## Items: data/shop/items.json (tools/shop/make_items.py). Every number:
## CareerTuning "Lifestyle". State: CareerData.lifestyle:
##   owned     {id: {paid, season}}  vehicles, homes, add-ons, investments
##   addons    {add-on id: home id}  where each add-on sits
##   staff     {id: {season}}        hired staff
##   failures  {id: n}               failed seasons in a row (Restaurant)
##   ledger    [{text, gc, kind}]    this season's Income & Expenses so far
##   report    {season, lines}       the last season's Income & Expenses
##   week      [{text}]              this week's lifestyle events (Results)
##   events    {"id:kind": season}   risk events already fired this season
##   practice_carry                  fractional practice Glory Cash
## Plus CareerData.flags owns_<id> (and an item's temptation flags) while
## owned, so scenarios can trigger stories off ownership.
##
## Rules
##   Stage locks are cumulative (hs < college < pro; junior college counts as
##   college, free agents and retired players as pros). Overall (OverallRating
##   .display) is checked only when buying. One of each item.
##   Homes: the primary home is the best owned home that isn't the Lake House
##   (rank); only its effects count. The Lake House is a second home and stacks.
##   Add-ons sit in a free slot of an Upper Class Home, Lake House or Mansion.
##   Boats dock at the Lake House (requires lake_house).
##   Daily driver (commute Energy): only the best vehicle (tier 1 < 2 < 3) or a
##   Condo as the primary home. Flex followers / reputation stack with
##   diminishing returns (ls_flex_falloff).
##   Staff: no price; the season's cost is paid when hired and again at each
##   season end (the next season); let go for free.
##   Season end (CareerManager.end_week, entering the season summary): pro GC
##   salary -> investment income -> upkeep and staff. Short of Glory Cash: staff
##   go first, then the most expensive vehicle / home is repossessed until it's
##   covered (a reputation and a relationships hit).

const VEHICLES := "transportation"
const HOMES := "homes"
const ADDONS := "addons"
const INVESTMENTS := "investments"
const STAFF := "staff"
const CATEGORY_ORDER := [VEHICLES, HOMES, ADDONS, INVESTMENTS, STAFF]

const STAGE_LEVEL := {"hs": 0, "college": 1, "pro": 2}
const STAGE_NAMES := {"hs": "High school", "college": "College", "pro": "Pro"}
const SIZE := {"S": 0, "M": 1, "L": 2}

const SRC_SALARY := "Pro salary"
const SRC_BONUS := "Signing bonus"
const SRC_INVEST := "Investments"
const SRC_PRACTICE := "Practice (lifestyle)"
const SRC_ENDORSE := "Sponsor deal"

## Family and friends (people.json) that relationships effects reach.
const FAMILY := ["parent", "sibling", "best_friend", "love_interest"]
## In-season risks roll weekly; these roll once each offseason.
const OFFSEASON_RISKS := ["offseason_injury", "skip_workouts"]
const LAKE_HOUSE := "lake_house"

static var _cache: Dictionary = {}
static var _cache_path := ""


# --- data -------------------------------------------------------------------------------

static func data(t: CareerTuning = null) -> Dictionary:
	var g := t if t != null else CareerTuning.get_default()
	if _cache_path != g.lifestyle_items_path:
		_cache_path = g.lifestyle_items_path
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(_cache_path)) \
			if FileAccess.file_exists(_cache_path) else null
		_cache = raw if raw is Dictionary else {}
	return _cache


static func items() -> Array:
	var v: Variant = data().get("items", [])
	return v if v is Array else []


static func item(id: String) -> Dictionary:
	for d in items():
		if str(d.get("id", "")) == id:
			return d
	return {}


static func categories() -> Array:
	var v: Variant = data().get("categories", [])
	return v if v is Array else []


static func category_name(cat: String) -> String:
	for d in categories():
		if str(d.get("id", "")) == cat:
			return str(d.get("name", cat))
	return cat


static func category_icon(cat: String) -> String:
	for d in categories():
		if str(d.get("id", "")) == cat:
			return str(d.get("icon", "star"))
	return "star"


static func in_category(cat: String) -> Array:
	return items().filter(func(d: Dictionary) -> bool: return str(d.get("category", "")) == cat)


static func effects(d: Dictionary) -> Dictionary:
	var v: Variant = d.get("effects", {})
	return v if v is Dictionary else {}


## A magnitude (S / M / L, or a number) from a [S, M, L] tuning array.
static func size_of(arr: PackedFloat32Array, v: Variant) -> float:
	if v is String:
		var i := int(SIZE.get(str(v), -1))
		return arr[i] if i >= 0 and i < arr.size() else 0.0
	if v is bool:
		return arr[0] if v and arr.size() > 0 else 0.0
	if v is int or v is float:
		return float(v)
	return 0.0


# --- state -------------------------------------------------------------------------------

static func state(c: CareerData) -> Dictionary:
	var s := c.lifestyle
	for k in ["owned", "addons", "staff", "failures", "events", "report"]:
		if not (s.get(k) is Dictionary):
			s[k] = {}
	for k in ["ledger", "week"]:
		if not (s.get(k) is Array):
			s[k] = []
	return s


static func owns(c: CareerData, id: String) -> bool:
	var s := state(c)
	return (s["owned"] as Dictionary).has(id) or (s["staff"] as Dictionary).has(id)


## Owned items (staff included), in data order.
static func owned_items(c: CareerData) -> Array:
	return items().filter(func(d: Dictionary) -> bool: return owns(c, str(d.get("id", ""))))


static func owned_in(c: CareerData, cat: String) -> Array:
	return owned_items(c).filter(func(d: Dictionary) -> bool: return str(d.get("category", "")) == cat)


## The stage letter for this career: hs, college or pro.
static func stage_key(c: CareerData) -> String:
	match c.stage:
		CareerData.STAGE_HIGH_SCHOOL:
			return "hs"
		CareerData.STAGE_JUCO, CareerData.STAGE_COLLEGE:
			return "college"
	return "pro"


static func is_pro(c: CareerData) -> bool:
	return stage_key(c) == "pro"


static func overall(c: CareerData, t: CareerTuning) -> int:
	return OverallRating.display(c, t)


# --- homes and add-ons ------------------------------------------------------------------

## The primary home: the best owned home that isn't a second home ("" = none).
static func primary_home(c: CareerData) -> String:
	var best := ""
	var rank := -1
	for d in owned_in(c, HOMES):
		if bool(d.get("second_home", false)):
			continue
		if int(d.get("rank", 0)) > rank:
			rank = int(d.get("rank", 0))
			best = str(d["id"])
	return best


## Owned homes with add-on slots, the primary home first.
static func addon_homes(c: CareerData) -> Array:
	var out: Array = []
	var p := primary_home(c)
	if p != "" and int(item(p).get("slots", 0)) > 0:
		out.append(p)
	for d in owned_in(c, HOMES):
		if str(d["id"]) != p and int(d.get("slots", 0)) > 0:
			out.append(str(d["id"]))
	return out


static func slots_used(c: CareerData, home: String) -> int:
	var n := 0
	var a: Dictionary = state(c)["addons"]
	for k in a:
		if str(a[k]) == home:
			n += 1
	return n


## A home with a free add-on slot ("" = none), the primary home first.
static func free_slot_home(c: CareerData, except := "") -> String:
	for h in addon_homes(c):
		if h != except and slots_used(c, h) < int(item(h).get("slots", 0)):
			return h
	return ""


## Names of the homes add-ons can go in ("Upper Class Home or better").
static func addon_home_text() -> String:
	var names: Array = []
	var best := ""
	var rank := 999
	for d in in_category(HOMES):
		if int(d.get("slots", 0)) > 0 and not bool(d.get("second_home", false)) and int(d.get("rank", 0)) < rank:
			rank = int(d.get("rank", 0))
			best = str(d.get("name", ""))
	return "%s or better" % best if best != "" else "a bigger home"


# --- locks, prices -----------------------------------------------------------------------

## "Pro · 85+ OVR" (the stage and Overall an item needs).
static func requirement_text(d: Dictionary) -> String:
	var parts := PackedStringArray([str(STAGE_NAMES.get(str(d.get("stage", "hs")), "High school"))])
	if int(d.get("min_ovr", 0)) > 0:
		parts.append("%d+ OVR" % int(d["min_ovr"]))
	return " · ".join(parts)


## Why an item can't be bought yet, other than money ("" = it can): the
## stage, the Overall, what it requires (a Lake House, a home with a free
## slot), the business cap. Owned items: "Owned".
static func lock_reason(c: CareerData, id: String, t: CareerTuning) -> String:
	var d := item(id)
	if d.is_empty():
		return "Unknown item"
	if owns(c, id):
		return "Owned"
	if c.stage == CareerData.STAGE_RETIRED:
		return "Retired"
	var need := int(STAGE_LEVEL.get(str(d.get("stage", "hs")), 0))
	if int(STAGE_LEVEL.get(stage_key(c), 0)) < need or overall(c, t) < int(d.get("min_ovr", 0)):
		return requirement_text(d)
	match str(d.get("requires", "")):
		"":
			pass
		"addon_home":
			if addon_homes(c).is_empty():
				return "Needs %s" % addon_home_text()
			if free_slot_home(c) == "":
				return "No free add-on slot"
		var other:
			if not owns(c, other):
				return "Needs %s" % str(item(other).get("name", other))
	if str(d.get("category", "")) == INVESTMENTS and t.ls_max_businesses > 0 \
			and owned_in(c, INVESTMENTS).size() >= t.ls_max_businesses:
		return "Business limit reached (%d)" % t.ls_max_businesses
	return ""


static func locked(c: CareerData, id: String, t: CareerTuning) -> bool:
	var r := lock_reason(c, id, t)
	return r != "" and r != "Owned"


## Glory Cash the trade-in gives back (the used version owned: ls_trade_in of
## its price), 0 if none.
static func trade_in_value(c: CareerData, id: String, t: CareerTuning) -> int:
	var used := str(item(id).get("trade_in", ""))
	if used == "" or not owns(c, used):
		return 0
	return roundi(float(paid(c, used)) * t.ls_trade_in)


## What buying costs now: the price (staff: the season's cost) minus a trade-in.
static func net_price(c: CareerData, id: String, t: CareerTuning) -> int:
	var d := item(id)
	if str(d.get("category", "")) == STAFF:
		return int(d.get("cost_per_season", 0))
	return maxi(int(d.get("price", 0)) - trade_in_value(c, id, t), 0)


## {ok, reason, price}: reason is the lock, "Owned", or "Need X more GC".
static func can_buy(c: CareerData, id: String, t: CareerTuning) -> Dictionary:
	var r := lock_reason(c, id, t)
	var price := net_price(c, id, t)
	if r != "":
		return {"ok": false, "reason": r, "price": price}
	if c.glory_cash < price:
		return {"ok": false, "reason": "Need %d more GC" % (price - c.glory_cash), "price": price}
	return {"ok": true, "reason": "", "price": price}


## Buys (or hires) an item. Returns false if it can't.
static func buy(c: CareerData, id: String, t: CareerTuning) -> bool:
	var chk := can_buy(c, id, t)
	if not chk["ok"]:
		return false
	var d := item(id)
	var used := str(d.get("trade_in", ""))
	if used != "" and owns(c, used):
		_remove(c, used)
	c.glory_cash -= int(chk["price"])
	_grant(c, id)
	if str(d.get("category", "")) != STAFF:
		state(c)["owned"][id]["paid"] = int(d.get("price", 0))
	return true


## Adds an item without paying (buy(); tests and the debug screen).
static func grant(c: CareerData, id: String) -> void:
	if not item(id).is_empty() and not owns(c, id):
		_grant(c, id)


static func _grant(c: CareerData, id: String) -> void:
	var d := item(id)
	var s := state(c)
	if str(d.get("category", "")) == STAFF:
		s["staff"][id] = {"season": c.season}
	else:
		s["owned"][id] = {"paid": int(d.get("price", 0)), "season": c.season}
		if str(d.get("category", "")) == ADDONS:
			var h := free_slot_home(c)
			if h != "":
				s["addons"][id] = h
	_sync_flags(c)


static func paid(c: CareerData, id: String) -> int:
	var o: Variant = (state(c)["owned"] as Dictionary).get(id)
	return int(o.get("paid", item(id).get("price", 0))) if o is Dictionary else int(item(id).get("price", 0))


static func failing(c: CareerData, id: String) -> bool:
	return int((state(c)["failures"] as Dictionary).get(id, 0)) > 0


## The share of the price a sale gets back.
static func sell_rate(c: CareerData, id: String, t: CareerTuning) -> float:
	match str(item(id).get("category", "")):
		VEHICLES:
			return t.ls_sell_vehicle
		HOMES:
			return t.ls_sell_home
		ADDONS:
			return t.ls_sell_addon
		INVESTMENTS:
			return t.ls_sell_failing if failing(c, id) else t.ls_sell_investment
	return 0.0


static func sell_value(c: CareerData, id: String, t: CareerTuning) -> int:
	if str(item(id).get("category", "")) == STAFF:
		return 0
	return roundi(paid(c, id) * sell_rate(c, id, t))


## {ok, reason}: the Lake House can't go while a boat is docked there.
static func can_sell(c: CareerData, id: String) -> Dictionary:
	if not owns(c, id):
		return {"ok": false, "reason": "Not owned"}
	var boats := docked_boats(c, id)
	if not boats.is_empty():
		return {"ok": false, "reason": "Sell your %s first (it docks here)" % ", ".join(boats.map(
			func(b: String) -> String: return str(item(b).get("name", b))))}
	return {"ok": true, "reason": ""}


## Boats owned that need this home (requires it).
static func docked_boats(c: CareerData, home: String) -> Array:
	return owned_items(c).filter(func(d: Dictionary) -> bool: return str(d.get("requires", "")) == home) \
		.map(func(d: Dictionary) -> String: return str(d["id"]))


## Add-ons in a home that have nowhere else to go if it's sold (they're sold
## with it).
static func stranded_addons(c: CareerData, home: String) -> Array:
	var out: Array = []
	var free := {}
	for h in addon_homes(c):
		if h != home:
			free[h] = int(item(h).get("slots", 0)) - slots_used(c, h)
	var a: Dictionary = state(c)["addons"]
	for k in a:
		if str(a[k]) != home:
			continue
		var moved := false
		for h in free:
			if int(free[h]) > 0:
				free[h] = int(free[h]) - 1
				moved = true
				break
		if not moved:
			out.append(str(k))
	return out


## Sells an item (staff: let go). Returns the Glory Cash received (-1 = refused).
static func sell(c: CareerData, id: String, t: CareerTuning) -> int:
	if not can_sell(c, id)["ok"]:
		return -1
	var got := sell_value(c, id, t)
	if str(item(id).get("category", "")) == HOMES:
		for a in stranded_addons(c, id):
			got += sell_value(c, a, t)
			_remove(c, a)
	_remove(c, id)
	c.glory_cash += got
	return got


## Takes an item away (sold, repossessed, traded in, closed). A home's
## add-ons move to another home's free slot (stranded ones are removed by
## the caller first).
static func _remove(c: CareerData, id: String) -> void:
	var s := state(c)
	(s["owned"] as Dictionary).erase(id)
	(s["staff"] as Dictionary).erase(id)
	(s["addons"] as Dictionary).erase(id)
	(s["failures"] as Dictionary).erase(id)
	var a: Dictionary = s["addons"]
	for k in a.keys():
		if str(a[k]) == id:
			var h := free_slot_home(c)
			if h != "":
				a[k] = h
			else:
				a.erase(k)
				(s["owned"] as Dictionary).erase(k)
	_sync_flags(c)


## owns_<id> for everything owned / hired, and the owned items' temptation
## flags (data "flags"); cleared when nothing owned sets them any more.
static func _sync_flags(c: CareerData) -> void:
	var on := {}
	for d in owned_items(c):
		on["owns_" + str(d["id"])] = true
		for f in d.get("flags", []):
			on[str(f)] = true
	for d in items():
		var keys := ["owns_" + str(d["id"])]
		for f in d.get("flags", []):
			keys.append(str(f))
		for k in keys:
			if on.has(k):
				c.flags[k] = true
			else:
				c.flags.erase(k)


# --- effects -----------------------------------------------------------------------------

## Items whose effects count now: vehicles, add-ons, investments, staff, and
## of the homes only the primary home and second homes.
static func active_items(c: CareerData) -> Array:
	var p := primary_home(c)
	return owned_items(c).filter(func(d: Dictionary) -> bool:
		return str(d.get("category", "")) != HOMES or str(d["id"]) == p or bool(d.get("second_home", false)))


static func _has_effect(c: CareerData, key: String) -> bool:
	for d in active_items(c):
		if effects(d).has(key):
			return true
	return false


## Sum of one effect over the active items, sized by `arr`.
static func _total(c: CareerData, key: String, arr: PackedFloat32Array) -> float:
	var v := 0.0
	for d in active_items(c):
		var fx := effects(d)
		if fx.has(key):
			v += size_of(arr, fx[key])
	return v


## Flex stacking: the biggest counts fully, each next one x falloff more.
static func _flex(c: CareerData, key: String, arr: PackedFloat32Array, t: CareerTuning) -> float:
	var vals: Array = []
	for d in active_items(c):
		var fx := effects(d)
		if fx.has(key):
			vals.append(size_of(arr, fx[key]))
	vals.sort()
	vals.reverse()
	var out := 0.0
	var w := 1.0
	for x in vals:
		out += float(x) * w
		w *= t.ls_flex_falloff
	return out


## The daily driver tier (0 = none): the best vehicle, or a Condo as the
## primary home. Never stacks.
static func commute_tier(c: CareerData) -> int:
	var best := 0
	for d in active_items(c):
		best = maxi(best, int(effects(d).get("commute", 0)))
	return best


## This week's lifestyle stat changes (CareerManager.end_week): Energy (the
## commute, the primary home, a recovery room on game weeks, road games;
## capped), life stats and morale (capped per stat).
static func weekly_growth(c: CareerData, t: CareerTuning, game_week: bool, away: bool) -> Dictionary:
	var g := {}
	var energy := 0.0
	var tier := commute_tier(c)
	if tier > 0:
		energy += t.ls_commute_energy[clampi(tier - 1, 0, t.ls_commute_energy.size() - 1)]
	energy += _total(c, "energy", t.ls_home_energy)
	if game_week:
		energy += _total(c, "game_energy", t.ls_game_energy)
	if game_week and away:
		energy += _total(c, "road_energy", t.ls_road_energy)
	energy = minf(energy, t.ls_energy_week_cap)
	if energy > 0.0:
		g["energy"] = energy
	var life := _total(c, "life", t.ls_life)
	var fun := minf(life + _total(c, "morale", t.ls_morale), t.ls_life_week_cap)
	if fun > 0.0:
		g["fun"] = fun
	life = minf(life, t.ls_life_week_cap)
	if life > 0.0:
		g["social"] = life
		g["health"] = life
	return g


## End of week, after relationships drift: family and friends grow, and the
## primary home's floor holds them up.
static func weekly_people(c: CareerData, t: CareerTuning) -> void:
	var grow := _total(c, "relationships", t.ls_relationships)
	var floor_v := _total(c, "rel_floor", t.ls_rel_floor)
	for id in FAMILY:
		if not c.people.has(id) or not Relationships.known(c, id):
			continue
		var p: Dictionary = c.people[id]
		var v := float(p.get("value", Relationships.NEUTRAL)) + grow
		if floor_v > 0.0:
			v = maxf(v, floor_v)
		p["value"] = clampf(v, 0.0, 100.0)


## Aging: the share each attribute's decline shrinks (negative, like
## Perks.aging_change), at most ls_aging_cap.
static func aging_change(c: CareerData, stat: String, t: CareerTuning = null) -> float:
	var g := t if t != null else CareerTuning.get_default()
	var v := _total(c, "aging", g.ls_aging)
	if stat == "accuracy":
		v += _total(c, "aging_accuracy", g.ls_aging)
	return -minf(v, g.ls_aging_cap)


## Attribute upgrade discount (Kicking Coach).
static func upgrade_discount(c: CareerData, t: CareerTuning = null) -> float:
	var g := t if t != null else CareerTuning.get_default()
	return g.ls_coach_discount if _has_effect(c, "upgrade_discount") else 0.0


## Low-Energy / exhausted kick penalties x this (Recovery Room).
static func fatigue_mult(c: CareerData, t: CareerTuning) -> float:
	return 1.0 - t.ls_fatigue_soften if _has_effect(c, "fatigue_soften") else 1.0


static func psych(c: CareerData) -> bool:
	return _has_effect(c, "slump_help")


## Clean kicks a nerves slump needs to end (KickNerves).
static func slump_exit_clean(c: CareerData, t: CareerTuning) -> int:
	return maxi(t.nerves_slump_exit_clean - (t.ls_psych_slump_clean if psych(c) else 0), 1)


## Weeks of coach doubt after a slump (KickTrust.start_doubt).
static func doubt_weeks(c: CareerData, t: CareerTuning) -> int:
	return maxi(t.doubt_weeks - (t.ls_psych_doubt_weeks if psych(c) else 0), 1)


## A missed "I'm good" kick's coach change x this (KickTrust).
static func ask_miss_mult(c: CareerData, t: CareerTuning) -> float:
	return 1.0 - t.ls_psych_ask_soften if psych(c) else 1.0


## Character concerns' standing penalty x this (Charity Foundation).
static func scandal_mult(c: CareerData, t: CareerTuning) -> float:
	return 1.0 - t.ls_charity_shield if _has_effect(c, "scandal_shield") else 1.0


static func in_slump(c: CareerData) -> bool:
	return not c.coach_doubt.is_empty() or bool(c.nerves.get("slump", false))


## Low reputation (businesses fail / flop): character concerns, or pro
## standing under the re-sign line.
static func low_reputation(c: CareerData, t: CareerTuning) -> bool:
	return Reputation.state(c) == "concerns" or (is_pro(c) and c.retention_score > 0.0 and c.retention_score < t.resign_min)


## Trophy Room display from the primary home: {kind (small / medium / full),
## capacity (-1 = all), counts (x2 / x3 shown), name}.
static func trophy_room(c: CareerData, t: CareerTuning) -> Dictionary:
	if not t.ls_trophy_room_limits:
		return {"kind": "full", "capacity": -1, "counts": true, "name": "Trophy Room"}
	var kind := "small"
	for d in active_items(c):
		var k := str(d.get("trophy_room", ""))
		if k == "full" or (k == "medium" and kind == "small"):
			kind = k
	match kind:
		"full":
			return {"kind": kind, "capacity": -1, "counts": true, "name": "Full trophy room"}
		"medium":
			return {"kind": kind, "capacity": t.ls_trophy_shelf_medium, "counts": false, "name": "Trophy room"}
	return {"kind": kind, "capacity": t.ls_trophy_shelf_small, "counts": false, "name": "Small shelf"}


# --- reputation ----------------------------------------------------------------------------

## A reputation change in pro standing units (+ or -): pros' standing this
## season; before the pros x ls_rep_before_pro in recruiting / draft points.
## Hits are bigger with a Lambo in a slump and smaller with a Charity
## Foundation. Returns the change applied (standing units).
static func reputation(c: CareerData, pts: float, t: CareerTuning) -> float:
	if Reputation.off or is_zero_approx(pts):
		return 0.0
	if pts < 0.0:
		if in_slump(c) and _has_effect(c, "slump_flashy"):
			pts *= t.ls_slump_rep_mult
		pts *= scandal_mult(c, t)
	match c.stage:
		CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT:
			c.retention_bonus += pts
		CareerData.STAGE_HIGH_SCHOOL, CareerData.STAGE_JUCO:
			c.recruiting_score = maxf(c.recruiting_score + pts * t.ls_rep_before_pro * CareerData.RECRUITING_SCALE, 0.0)
		CareerData.STAGE_COLLEGE:
			c.draft_score = maxf(c.draft_score + pts * t.ls_rep_before_pro * CareerData.DRAFT_SCALE, 0.0)
		_:
			return 0.0
	return pts


static func _coach(c: CareerData, pts: float) -> void:
	if c.people.has("coach"):
		Relationships.apply(c, {"coach": -pts})


static func _family(c: CareerData, pts: float) -> void:
	var r := {}
	for id in FAMILY:
		if c.people.has(id):
			r[id] = -pts
	Relationships.apply(c, r)


# --- weekly: events and practice -------------------------------------------------------------

## This week (CareerManager._week_practice, every played / bye / benched week):
## practice-week gains, and the in-season risk events (each item's chance
## spread over the regular season's weeks, at most once a season).
static func week(c: CareerData, t: CareerTuning, rng: RandomNumberGenerator, weeks: int) -> void:
	var s := state(c)
	var gain := _total(c, "practice", t.ls_practice) * t.season_scale(c.stage) + float(s.get("practice_carry", 0.0))
	var k := floori(gain + 0.000001)
	s["practice_carry"] = maxf(gain - k, 0.0)
	if k > 0:
		GloryCash.earn(c, k, SRC_PRACTICE)
	for d in owned_items(c):
		for kind in d.get("risks", []):
			if str(kind) in OFFSEASON_RISKS:
				continue
			var key := "%s:%s" % [d["id"], kind]
			if int((s["events"] as Dictionary).get(key, -1)) == c.season:
				continue
			if rng.randf() < risk_chance(str(d["id"]), str(kind), t) / maxf(weeks, 1.0):
				s["events"][key] = c.season
				_event(c, d, str(kind), t, rng)


static func risk_chance(id: String, kind: String, t: CareerTuning) -> float:
	var r := t.ls_risk_chances
	return float(r.get("%s:%s" % [id, kind], r.get(kind, 0.0)))


static func _line(c: CareerData, text: String, notice := true) -> void:
	(state(c)["week"] as Array).append({"text": text})
	if notice:
		c.notice = text if c.notice == "" else c.notice + " " + text


static func _event(c: CareerData, d: Dictionary, kind: String, t: CareerTuning, rng: RandomNumberGenerator) -> void:
	var name := str(d.get("name", ""))
	match kind:
		"joyride", "joyride_low":
			_coach(c, t.ls_trust_hit[0])
			c.flags["lifestyle_joyride"] = true
			_line(c, "Joyride in your %s: the coach heard about it (Coach -%d)." % [name, roundi(t.ls_trust_hit[0])])
		"breakdown":
			_coach(c, t.ls_trust_hit[0])
			_line(c, "Your %s broke down: late to practice (Coach -%d)." % [name, roundi(t.ls_trust_hit[0])])
		"ticket":
			reputation(c, -t.ls_rep_hit[0], t)
			_line(c, "Speeding ticket in your %s made the news (reputation hit)." % name)
		"arrest":
			Reputation.suspend(c, t.ls_arrest_games, "street racing arrest", t)
			_coach(c, t.ls_trust_hit[1])
			reputation(c, -t.ls_rep_hit[1], t)
			c.flags["street_racing_arrest"] = true
			_line(c, "Arrested street racing your %s: suspended, and the coach is furious." % name, false)
		"crash":
			_hurt(c, t.ls_injury_crash_weeks, t)
			_line(c, "Crashed your %s: hurt for %d week%s." % [name, t.ls_injury_crash_weeks,
				"" if t.ls_injury_crash_weeks == 1 else "s"])
		"hot_take":
			if rng.randf() < t.ls_hot_take_coach_share:
				_coach(c, t.ls_trust_hit[0])
				_line(c, "A hot take on your podcast annoyed the coach (Coach -%d)." % roundi(t.ls_trust_hit[0]))
			else:
				reputation(c, -t.ls_rep_hit[0], t)
				_line(c, "A hot take on your podcast went over badly (reputation hit).")
		"bar_fight":
			reputation(c, -t.ls_rep_hit[1], t)
			_line(c, "A bar fight at your %s made the news (reputation hit)." % name)
		"controversy":
			reputation(c, -t.ls_rep_hit[1], t)
			_coach(c, t.ls_trust_hit[0])
			_line(c, "Controversy on your podcast: a reputation hit, and the coach isn't happy.")
		"offseason_injury":
			_hurt(c, t.ls_injury_minor_weeks, t)
			_line(c, "Minor injury on your %s this offseason: out %d week%s." % [name, t.ls_injury_minor_weeks,
				"" if t.ls_injury_minor_weeks == 1 else "s"])
		"skip_workouts":
			var lost := mini(t.ls_lake_skip_gc, c.glory_cash)
			c.glory_cash -= lost
			_line(c, "Lake days won out: you skipped offseason workouts (-%d Glory Cash)." % lost)


static func _hurt(c: CareerData, weeks: int, t: CareerTuning) -> void:
	if weeks <= 0:
		return
	c.injury = {"weeks_left": maxi(int(c.injury.get("weeks_left", 0)), weeks),
		"severity": maxf(float(c.injury.get("severity", 0.0)), t.ls_injury_severity)}


## The offseason (CareerManager._start_next_season, after the life stats
## reset): recovery and morale, the offseason risks, Kicking Camp fatigue.
static func offseason(c: CareerData, t: CareerTuning, rng: RandomNumberGenerator) -> void:
	state(c)["week"] = []
	var rec := _total(c, "offseason_recovery", t.ls_offseason_recovery)
	var fun := _total(c, "offseason_morale", t.ls_offseason_morale)
	var ch := {}
	if rec > 0.0:
		ch["energy"] = rec
		ch["health"] = rec
	if fun > 0.0:
		ch["fun"] = fun
	for d in active_items(c):
		if bool(d.get("camp_fatigue", false)):
			ch["energy"] = float(ch.get("energy", 0.0)) - t.ls_camp_fatigue
	for k in ch:
		c.set_stat(k, c.stat(k) + float(ch[k]))
	for d in owned_items(c):
		for kind in d.get("risks", []):
			if str(kind) in OFFSEASON_RISKS and rng.randf() < risk_chance(str(d["id"]), str(kind), t):
				_event(c, d, str(kind), t, rng)


# --- contracts and the season end -------------------------------------------------------------

## The contract tier from its salary: "min" (camp / minimum), "mid", "top".
static func contract_tier(salary: int, t: CareerTuning) -> String:
	if salary >= t.ls_top_deal_salary:
		return "top"
	if salary >= t.ls_mid_deal_salary:
		return "mid"
	return "min"


static func tier_name(tier: String) -> String:
	return str({"min": "minimum deal", "mid": "mid deal", "top": "top deal"}.get(tier, tier))


static func salary_for(tier: String, t: CareerTuning) -> int:
	return int({"min": t.ls_salary_min_deal, "mid": t.ls_salary_mid_deal, "top": t.ls_salary_top_deal}.get(tier, 0))


static func bonus_for(tier: String, t: CareerTuning) -> int:
	return int({"mid": t.ls_bonus_mid_deal, "top": t.ls_bonus_top_deal}.get(tier, 0))


## A pro contract was just signed (drafted, a tryout, a re-sign): the signing
## bonus for a mid / top deal. Returns the Glory Cash paid.
static func on_signed(c: CareerData, t: CareerTuning) -> int:
	var tier := contract_tier(int(c.contract.get("salary", 0)), t)
	var n := bonus_for(tier, t)
	if n <= 0:
		return 0
	GloryCash.earn(c, n, SRC_BONUS)
	(state(c)["ledger"] as Array).append({"text": "Signing bonus (%s)" % tier_name(tier), "gc": n, "kind": "income"})
	var text := "Signing bonus: +%d Glory Cash (%s)." % [n, tier_name(tier)]
	c.notice = text if c.notice == "" else c.notice + " " + text
	return n


## One investment's income this season: [gc, note, extra]. Rolls the
## Restaurant's failure, the Motorsports Team's race season; the Clothing Line
## follows your followers. extra: {"failed": bool, "title": bool}.
static func investment_income(c: CareerData, d: Dictionary, t: CareerTuning, rng: RandomNumberGenerator) -> Array:
	var base := int(d.get("income_per_season", 0))
	var rr: Variant = d.get("income_range", [])
	var lo := int(rr[0]) if rr is Array and rr.size() == 2 else base
	var hi := int(rr[1]) if rr is Array and rr.size() == 2 else base
	match str(d.get("income_model", "")):
		"followers":
			var f := clampf(log(maxf(float(c.followers), 1.0) / maxf(t.ls_clothing_followers_lo, 1.0))
				/ log(maxf(float(t.ls_clothing_followers_hi) / maxf(t.ls_clothing_followers_lo, 1.0), 1.0001)), 0.0, 1.0)
			var gc := roundi(lerpf(lo, hi, f))
			if low_reputation(c, t):
				return [roundi(gc * t.ls_clothing_flop_mult), "flopped: low reputation", {}]
			return [gc, "", {}]
		"race":
			var res := t.ls_motorsports_results
			var w := t.ls_motorsports_weights
			var total := 0.0
			for x in w:
				total += x
			var r := rng.randf() * total
			var pick := res.size() - 1
			for i in mini(res.size(), w.size()):
				r -= w[i]
				if r <= 0.0:
					pick = i
					break
			var top := res.size() - 1
			var gc := res[pick]
			var note := "championship season!" if pick == top else ("a losing season" if gc < 0 else "race season")
			return [gc, note, {"title": pick == top}]
	if bool(d.get("failure", false)):
		var p := t.ls_restaurant_fail_low_rep if low_reputation(c, t) else t.ls_restaurant_fail
		if rng.randf() < p:
			return [0, "a failed season", {"failed": true}]
	return [base, "", {}]


## Season end (CareerManager.end_week, entering the season summary): salary,
## investment income, upkeep and staff (repossession if short), then the
## season's followers, reputation, sponsor deals and trophies. The lines go to
## the season's Income & Expenses (state.report). Returns trophy events.
static func season_end(c: CareerData, t: CareerTuning, rng: RandomNumberGenerator) -> Array:
	var s := state(c)
	var lines: Array = s["ledger"]
	var trophies: Array = []
	# 1. Pro GC salary.
	if c.stage == CareerData.STAGE_PRO and not c.contract.is_empty():
		var tier := contract_tier(int(c.contract.get("salary", 0)), t)
		var pay := salary_for(tier, t)
		if pay > 0:
			GloryCash.earn(c, pay, SRC_SALARY)
			lines.append({"text": "Pro salary (%s)" % tier_name(tier), "gc": pay, "kind": "income"})
	# 2. Investment income, one line each.
	var losses: Array = []
	for d in owned_in(c, INVESTMENTS):
		var id := str(d["id"])
		var res := investment_income(c, d, t, rng)
		var gc := int(res[0])
		var label := str(d.get("name", id)) + ((" (%s)" % res[1]) if str(res[1]) != "" else "")
		var extra: Dictionary = res[2]
		if bool(extra.get("failed", false)):
			s["failures"][id] = int((s["failures"] as Dictionary).get(id, 0)) + 1
		elif bool(d.get("failure", false)):
			(s["failures"] as Dictionary).erase(id)
		if gc > 0:
			GloryCash.earn(c, gc, SRC_INVEST)
			lines.append({"text": label, "gc": gc, "kind": "income"})
		elif gc < 0:
			losses.append({"text": label, "gc": gc, "kind": "loss", "id": id})
		elif not bool(d.get("community_award", false)):
			lines.append({"text": label, "gc": 0, "kind": "income"})
		if bool(extra.get("title", false)):
			var e := Trophies.award(c, "pro_motorsports_title", {"label": "%s race season" % d.get("name", "")})
			if not e.is_empty():
				trophies.append(e)
		if int((s["failures"] as Dictionary).get(id, 0)) >= t.ls_close_after_fails:
			var got := roundi(paid(c, id) * t.ls_sell_failing)
			_remove(c, id)
			c.glory_cash += got
			lines.append({"text": "%s closed after %d failed seasons (sold for %d)" % [d.get("name", id),
				t.ls_close_after_fails, got], "gc": got, "kind": "sale"})
	# 3. Upkeep and staff (staff renew for next season), then losses.
	var costs: Array = []
	for d in owned_items(c):
		var n := int(d.get("upkeep_per_season", 0))
		if str(d.get("category", "")) == STAFF:
			n = int(d.get("cost_per_season", 0))
		if n > 0:
			costs.append({"text": "%s (%s)" % [d.get("name", ""), "staff, next season" if
				str(d.get("category", "")) == STAFF else "upkeep"], "gc": -n, "kind": "staff" if
				str(d.get("category", "")) == STAFF else "upkeep", "id": str(d["id"])})
	costs.append_array(losses)
	lines.append_array(_pay(c, costs, t))
	# 4. The season's effects (no Glory Cash).
	var buzz := _flex(c, "followers", t.ls_followers, t)
	if buzz > 0.0:
		var n := Followers.gain(c, buzz, "Lifestyle", t)
		lines.append({"text": "Lifestyle: %s followers" % Followers.change_text(n), "gc": 0, "kind": "note"})
	var grow := _total(c, "follower_growth", t.ls_follower_growth)
	if grow > 0.0:
		var n := Followers.gain(c, grow, "Podcast", t)
		lines.append({"text": "Podcast: %s followers" % Followers.change_text(n), "gc": 0, "kind": "note"})
	var rep := minf(_flex(c, "reputation", t.ls_reputation, t), t.ls_rep_season_cap)
	if rep > 0.0 and not is_zero_approx(reputation(c, rep, t)):
		lines.append({"text": "Lifestyle: reputation up (%s)" % ("standing" if is_pro(c) else
			("draft stock" if c.stage == CareerData.STAGE_COLLEGE else "recruiting")), "gc": 0, "kind": "note"})
	if _has_effect(c, "endorsements") and rng.randf() < t.ls_endorsement_chance:
		var deal := {"id": "podcast_sponsor_%d" % c.season, "name": "Podcast sponsor", "kind": "gc",
			"value": t.ls_endorsement_gc, "seasons_left": t.ls_endorsement_seasons}
		if Followers.add_deal(c, deal, t):
			lines.append({"text": "Podcast sponsor deal signed (next season)", "gc": 0, "kind": "note"})
		elif t.ls_endorsement_income > 0:
			GloryCash.earn(c, t.ls_endorsement_income, SRC_ENDORSE)
			lines.append({"text": "Podcast sponsor read", "gc": t.ls_endorsement_income, "kind": "income"})
	if _has_effect(c, "community_award") and c.stage == CareerData.STAGE_PRO \
			and Reputation.state(c) != "concerns" and rng.randf() < t.ls_community_award_chance:
		var e := Trophies.award(c, "pro_community_award", {"label": "Charity Foundation"})
		if not e.is_empty():
			trophies.append(e)
			lines.append({"text": "Community award for your foundation's work", "gc": 0, "kind": "note"})
	s["report"] = {"season": c.season, "lines": lines.duplicate(true)}
	s["ledger"] = []
	return trophies


## Pays the season's costs. Short: staff go first (most expensive first), then
## the most expensive vehicle / home is repossessed (its own upkeep waived)
## until the rest is covered; whatever is still owed takes the balance to 0.
## Any of that: a reputation and a relationships hit. Returns the lines.
static func _pay(c: CareerData, costs: Array, t: CareerTuning) -> Array:
	var due := 0
	for x in costs:
		due -= int(x["gc"])
	var out: Array = []
	var trouble := false
	if c.glory_cash < due:
		var staff := costs.filter(func(x: Dictionary) -> bool: return x["kind"] == "staff")
		staff.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["gc"]) < int(b["gc"]))
		for x in staff:
			if c.glory_cash >= due:
				break
			_remove(c, str(x["id"]))
			costs.erase(x)
			due += int(x["gc"])
			trouble = true
			out.append({"text": "Let go: %s (couldn't pay)" % item(str(x["id"])).get("name", ""), "gc": 0, "kind": "lost"})
		var big := owned_items(c).filter(func(d: Dictionary) -> bool:
			return str(d.get("category", "")) in [VEHICLES, HOMES])
		big.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return paid(c, str(a["id"])) > paid(c, str(b["id"])))
		for d in big:
			if c.glory_cash >= due:
				break
			var id := str(d["id"])
			if not owns(c, id):
				continue
			var gone: Array = [id] + docked_boats(c, id)
			var strand: Array = stranded_addons(c, id) if str(d.get("category", "")) == HOMES else []
			for a in strand:
				var v := sell_value(c, a, t)
				c.glory_cash += v
				out.append({"text": "Sold: %s (no room left)" % item(a).get("name", ""), "gc": v, "kind": "sale"})
			for g in gone + strand:
				for x in costs.duplicate():
					if str(x.get("id", "")) == g:
						costs.erase(x)
						due += int(x["gc"])
				_remove(c, g)
				if not (g in strand):
					out.append({"text": "Repossessed: %s" % item(g).get("name", ""), "gc": 0, "kind": "lost"})
			trouble = true
	for x in costs:
		out.append({"text": x["text"], "gc": x["gc"], "kind": x["kind"]})
	c.glory_cash = maxi(c.glory_cash - due, 0)
	if trouble:
		reputation(c, -t.ls_rep_hit[0], t)
		_family(c, t.ls_rel_hit[0])
		out.append({"text": "Unpaid bills: a reputation hit, and your family worries", "gc": 0, "kind": "note"})
		_line(c, "You couldn't cover the season's bills: staff let go and things repossessed.", true)
	return out


## The season's running costs and income for My Stuff: {upkeep, staff,
## income (investments at their listed rate), salary}.
static func season_totals(c: CareerData, t: CareerTuning) -> Dictionary:
	var up := 0
	var st := 0
	var inc := 0
	for d in owned_items(c):
		up += int(d.get("upkeep_per_season", 0))
		st += int(d.get("cost_per_season", 0))
		inc += int(d.get("income_per_season", 0))
	var sal := 0
	if c.stage == CareerData.STAGE_PRO and not c.contract.is_empty():
		sal = salary_for(contract_tier(int(c.contract.get("salary", 0)), t), t)
	return {"upkeep": up, "staff": st, "income": inc, "salary": sal}


## Short chips for an item's effects ("+ Energy recovery", "Risk: injury").
static func effect_chips(d: Dictionary) -> Array:
	var out: Array = []
	var names := {
		"commute": "+ Commute Energy", "energy": "+ Energy recovery", "game_energy": "+ Energy between games",
		"road_energy": "+ Energy after road games", "life": "+ Life stats", "morale": "+ Morale",
		"offseason_recovery": "+ Offseason recovery", "offseason_morale": "+ Offseason morale",
		"followers": "+ Followers", "follower_growth": "+ Follower growth", "reputation": "+ Reputation",
		"relationships": "+ Relationships", "rel_floor": "+ Family floor", "aging": "Slower aging",
		"aging_accuracy": "Accuracy ages slower", "practice": "+ Practice gains",
		"upgrade_discount": "Upgrades -%d%%" % roundi(CareerTuning.get_default().ls_coach_discount * 100.0),
		"slump_help": "Shorter slumps", "fatigue_soften": "Tired kicks hurt less", "scandal_shield": "Scandal shield",
		"community_award": "Community award", "endorsements": "Sponsor offers",
	}
	var fx := effects(d)
	for k in fx:
		var txt := str(names.get(k, k))
		if k == "commute":
			txt = "Daily driver: tier %d" % int(fx[k])
		elif fx[k] is String:
			txt += " (%s)" % str(fx[k])
		out.append({"text": txt, "good": true})
	if int(d.get("slots", 0)) > 0:
		out.append({"text": "%d add-on slots" % int(d["slots"]), "good": true})
	if bool(d.get("docks", false)):
		out.append({"text": "Docks boats", "good": true})
	if str(d.get("trophy_room", "")) in ["medium", "full"]:
		out.append({"text": "Trophy room" if d["trophy_room"] == "medium" else "Full trophy room", "good": true})
	if str(d.get("income_model", "")) == "followers":
		out.append({"text": "Income grows with followers", "good": true})
	var risk_names := {"joyride": "joyride", "joyride_low": "joyride", "offseason_injury": "injury",
		"breakdown": "breakdowns", "ticket": "tickets", "arrest": "arrest", "crash": "crash / injury",
		"hot_take": "hot takes", "bar_fight": "bar fights", "controversy": "controversy",
		"skip_workouts": "skipped workouts"}
	for r in d.get("risks", []):
		out.append({"text": "Risk: %s" % risk_names.get(str(r), str(r)), "good": false})
	if bool(d.get("failure", false)):
		out.append({"text": "Risk: can fail", "good": false})
	if str(d.get("income_model", "")) == "race":
		out.append({"text": "Risk: losing seasons", "good": false})
	if bool(d.get("slump_flashy", false)):
		out.append({"text": "Risk: media pressure in slumps", "good": false})
	if bool(d.get("camp_fatigue", false)):
		out.append({"text": "Risk: offseason fatigue", "good": false})
	for f in d.get("flags", []):
		out.append({"text": "Temptation", "good": false})
		break
	return out


## Data checks (tests): every item well formed.
static func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var seen := {}
	var cats: Array = categories().map(func(x: Dictionary) -> String: return str(x.get("id", "")))
	for d in items():
		var id := str(d.get("id", ""))
		if id == "" or seen.has(id):
			out.append("item id missing or repeated: '%s'" % id)
		seen[id] = true
		if not (str(d.get("category", "")) in cats):
			out.append("%s: unknown category" % id)
		if not STAGE_LEVEL.has(str(d.get("stage", ""))):
			out.append("%s: unknown stage" % id)
		for k in ["name", "pitch", "catch", "image"]:
			if str(d.get(k, "")) == "":
				out.append("%s: no %s" % [id, k])
		var req := str(d.get("requires", ""))
		if req != "" and req != "addon_home" and item(req).is_empty():
			out.append("%s: requires unknown item %s" % [id, req])
	return out
