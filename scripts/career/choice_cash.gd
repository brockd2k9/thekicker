class_name ChoiceCash
extends RefCounted
## A scenario choice's "money": Glory Cash gained or spent off the field (a
## summer job, a fine, a bad investment), at any stage. Glory Cash is the
## game's only currency: there are no dollars and no savings.
##
##   + n   earned like any Glory Cash (source "Money"); not counted against
##         gc_scenario_awards_per_season (that cap is for effort rewards, the
##         choice's own "glory_cash").
##   - n   spent from your balance; a cost bigger than your balance takes
##         what's there (the balance never goes below 0).
## Scenarios can require Glory Cash in hand: requires {"min": {"savings": 90}}
## (or "max"; the key keeps its old name). Data values were converted from
## dollars by tools/convert_money_to_gc.py.

const SOURCE := "Money"
## The biggest "money" a single choice may carry, either way (validator).
const MAX_CHOICE := 1000


## A choice's "money": the actual change (a cost stops at 0).
static func from_choice(c: CareerData, ch: Dictionary) -> int:
	if not ch.has("money"):
		return 0
	var n := int(ch["money"])
	if n > 0:
		GloryCash.earn(c, n, SOURCE)
		return n
	var take := mini(-n, c.glory_cash)
	c.glory_cash -= take
	c.gc_sources[SOURCE] = int(c.gc_sources.get(SOURCE, 0)) - take
	return -take


## What a choice would change (the scenario card).
static func preview(c: CareerData, ch: Dictionary) -> int:
	return maxi(int(ch.get("money", 0)), -c.glory_cash)


## "45 GC" (no sign).
static func text(n: int) -> String:
	return "%d GC" % absi(n)


## "+45 GC" / "-12 GC".
static func change_text(n: int) -> String:
	return ("+" if n >= 0 else "-") + text(n)


## Problems with a choice's "money" field (CareerContent.validate).
static func problems(where: String, ch: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if not ch.has("money"):
		return out
	var m: Variant = ch["money"]
	if not (m is int or m is float) or float(m) != floorf(float(m)) or absf(float(m)) > MAX_CHOICE:
		out.append("%s: money must be a whole number of Glory Cash, -%d..%d" % [where, MAX_CHOICE, MAX_CHOICE])
	return out
