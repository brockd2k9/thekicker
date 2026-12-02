class_name Aging
extends RefCounted
## From age 30 (CareerTuning "Aging"), each football attribute declines at
## the end of every season, a little more every year:
##   decline = (aging_base + aging_per_year * (age - aging_start_age)
##              + aging_late_per_year * (age - aging_late_start_age) ^ aging_late_exponent) * rate
##   (the last term only past aging_late_start_age, 35: decline speeds up every year).
## Power and Toughness fade fastest, Accuracy slower, Resilience slowest
## (experience). Perks can slow one attribute (Iron Leg: Power at half);
## lifestyle items slow them a little (Lifestyle.aging_change: Lake House,
## Home Gym, Nutritionist, Kicking Camp for Accuracy).
## On the Skills screen (Maintenance) you can preserve an attribute for the
## season with Glory Cash: decline * (cost of its next point) * maintain_cost_mult.
## Preserved attributes skip that season's decline. A careful player can hold
## a high level into the mid-30s, but the cost keeps climbing.

const STATS := ["power", "accuracy", "resilience", "toughness"]


static func rate(stat: String, t: CareerTuning) -> float:
	match stat:
		"power":
			return t.aging_rate_power
		"toughness":
			return t.aging_rate_toughness
		"accuracy":
			return t.aging_rate_accuracy
		"resilience":
			return t.aging_rate_resilience
	return 0.0


## Is aging on for this career (this season counts)?
static func active(c: CareerData, t: CareerTuning) -> bool:
	return c.age >= t.aging_start_age and c.stage != CareerData.STAGE_RETIRED


## Points `stat` loses at the end of this season (0 before aging starts).
static func decline(c: CareerData, stat: String, t: CareerTuning) -> float:
	if not active(c, t):
		return 0.0
	var d := (t.aging_base + t.aging_per_year * float(c.age - t.aging_start_age) + late(c.age, t)) * rate(stat, t)
	d *= maxf(1.0 + Perks.aging_change(c, stat) + Lifestyle.aging_change(c, stat, t), 0.0)
	return snappedf(minf(d, c.stat(stat)), 0.1)


## The late-aging part of the decline at `age` (before the rate; 0 up to
## aging_late_start_age): grows faster every year.
static func late(age: int, t: CareerTuning) -> float:
	var y := age - t.aging_late_start_age
	return t.aging_late_per_year * pow(float(y), t.aging_late_exponent) if y > 0 else 0.0


## Veteran body: the extra weekly injury chance from aging_injury_start_age
## (40) on, growing every year; Toughness 90+ and Energy 70+ keep it small,
## low Energy makes it worse. 0 before 40 (KickProfile adds it).
static func injury_risk(c: CareerData, t: CareerTuning) -> float:
	var y := c.age - t.aging_injury_start_age + 1
	if y <= 0 or c.stage == CareerData.STAGE_RETIRED:
		return 0.0
	var r := t.aging_injury_per_year * pow(float(y), t.aging_injury_exponent)
	if c.stat("toughness") >= t.aging_injury_toughness:
		r *= t.aging_injury_tough_mult
	var e := c.stat("energy")
	if e >= t.aging_injury_energy:
		r *= t.aging_injury_rested_mult
	elif e < t.low_energy_threshold:
		r *= t.aging_injury_tired_mult
	return r


## Extra weeks an injury lasts at this age (one per aging_injury_weeks_every
## years past aging_injury_start_age).
static func injury_extra_weeks(age: int, t: CareerTuning) -> int:
	if age < t.aging_injury_start_age or t.aging_injury_weeks_every <= 0:
		return 0
	return (age - t.aging_injury_start_age) / t.aging_injury_weeks_every


## Glory Cash to preserve `stat` this season (0 = nothing to preserve).
static func maintain_cost(c: CareerData, stat: String, t: CareerTuning) -> int:
	var d := decline(c, stat, t)
	if d <= 0.0:
		return 0
	return int(ceilf(d * GloryCash.cost_at(c.stat(stat), t) * t.maintain_cost_mult))


static func maintained(c: CareerData, stat: String) -> bool:
	return int(c.maintained.get(stat, -1)) == c.season


static func can_maintain(c: CareerData, stat: String, t: CareerTuning) -> bool:
	var cost := maintain_cost(c, stat, t)
	return cost > 0 and not maintained(c, stat) and c.glory_cash >= cost


static func maintain(c: CareerData, stat: String, t: CareerTuning) -> bool:
	if not can_maintain(c, stat, t):
		return false
	c.glory_cash -= maintain_cost(c, stat, t)
	c.maintained[stat] = c.season
	return true


## Season end: unpreserved attributes decline. Returns {stat: -points} (what
## dropped) and clears this season's maintenance.
static func apply_season_end(c: CareerData, t: CareerTuning) -> Dictionary:
	var out := {}
	if not active(c, t):
		return out
	for s in STATS:
		if maintained(c, s):
			continue
		var d := decline(c, s, t)
		if d > 0.0:
			c.set_stat(s, c.stat(s) - d)
			out[s] = -d
	c.maintained.clear()
	return out
