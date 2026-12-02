#!/usr/bin/env python3
"""Builds data/shop/items.json (the Glory Cash lifestyle shop) from the base
table below.

The base numbers assume a player earns about 150 Glory Cash a season from
play. The game pays less (tools/career_sim.gd), so every price, upkeep, income
is multiplied by SCALE (0.45 = actual GC per season / 150, then x 5) and rounded
to a clean number. The same scale is applied to the motorsports results and the
sponsor income in CareerTuning "Lifestyle"; keep them in step when SCALE
changes. (Contract pay is in data/career/progression.json "contracts".)

    python3 tools/shop/make_items.py            # writes data/shop/items.json
    python3 tools/shop/make_items.py --table    # prints base vs scaled (Markdown)
"""
import json
import os
import sys

# Actual GC per season / 150 (see tools/career_sim_baseline.md, "Glory Cash
# economy"). Measured: 67 GC a season across all stages -> 0.45. Then x 5 so
# items cost like real purchases (a used truck: a few seasons of high school
# play): 0.45 x 5 = 2.25.
SCALE = 2.25
# High school and college items (and staff hired then) skip the x 5: a player
# earns about 66 GC a season before the pros and spends most of it on
# attributes, so at x 5 nobody bought a car before the pros
# (tools/career_sim.gd, spend=lifestyle). Pro items keep SCALE.
SCALE_EARLY = 0.45

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "data", "shop", "items.json")


def scale_for(stage):
    return SCALE_EARLY if stage in ("hs", "college") else SCALE


def clean(v, scale=SCALE):
    """Scaled value rounded to a clean number (keeps its sign; a cost above 0
    never rounds to 0)."""
    if v == 0:
        return 0
    s = abs(v) * scale
    if s < 10:
        r = max(1, round(s))
    elif s < 100:
        r = 5 * round(s / 5)
    elif s < 1000:
        r = 10 * round(s / 10)
    else:
        r = 50 * round(s / 50)
    return int(r if v > 0 else -r)


# --- the base table (the design doc's numbers) ------------------------------------------
# Transportation: id, name, stage, min_ovr, price, upkeep, effects, extras
VEHICLES = [
    ("used_golf_cart", "Used Golf Cart", "hs", 0, 25, 0, {"life": "S"},
     {"risks": ["joyride"], "pitch": "Cheap fun: cruise the neighborhood with your friends.",
      "catch": "Kids will be kids: there's a chance of a joyride that gets you in trouble."}),
    ("used_atv", "Used ATV", "hs", 0, 40, 2, {"offseason_morale": "S"},
     {"risks": ["offseason_injury"], "pitch": "Offseason fun in the mud keeps your spirits up.",
      "catch": "Small chance of a minor offseason injury."}),
    ("used_car", "Used Car", "hs", 0, 50, 3, {"commute": 1},
     {"risks": ["breakdown"], "pitch": "Your own ride: the commute stops draining your Energy.",
      "catch": "It breaks down sometimes: late to practice, and the coach notices."}),
    ("used_truck", "Used Truck", "hs", 0, 60, 3, {"commute": 1, "reputation": "S"},
     {"risks": ["breakdown"], "pitch": "A hometown truck: easy commute, and the locals like it.",
      "catch": "It breaks down sometimes: late to practice, and the coach notices."}),
    ("golf_cart", "Golf Cart", "college", 0, 60, 2, {"life": "S"},
     {"risks": ["joyride_low"], "trade_in": "used_golf_cart",
      "pitch": "Campus cruising: good for your Fun and Social, and more reliable than the old one.",
      "catch": "Still a joyride risk, but half the old cart's."}),
    ("atv", "ATV", "college", 0, 90, 3, {"offseason_recovery": "M"},
     {"risks": ["offseason_injury"], "trade_in": "used_atv",
      "pitch": "Trail rides recharge you over the offseason.",
      "catch": "A chance of an offseason injury."}),
    ("truck", "Truck", "college", 0, 110, 4, {"commute": 2, "reputation": "S"},
     {"trade_in": "used_truck",
      "pitch": "A new pickup: a better commute, the hometown still likes it, and it never breaks down.",
      "catch": "No risk. Just more upkeep than the old one."}),
    ("lifted_truck", "Lifted Truck", "college", 0, 140, 5,
     {"commute": 2, "followers": "S", "reputation": "S"},
     {"flags": ["tailgate_temptation"], "pitch": "Better commute, and the hometown crowd loves it.",
      "catch": "Everyone wants a tailgate party at your truck."}),
    ("utv", "UTV", "college", 0, 150, 5, {"offseason_recovery": "M", "relationships": "S"},
     {"risks": ["offseason_injury"], "pitch": "Outings with family and friends: recharge and reconnect.",
      "catch": "A chance of an offseason injury."}),
    ("muscle_car", "Muscle Car", "college", 0, 180, 8, {"commute": 2, "followers": "S", "morale": "S"},
     {"flags": ["street_race_challenge"], "pitch": "Better commute, a mood boost and some attention.",
      "catch": "Someone always wants to race you."}),
    ("sports_car", "Sports Car", "pro", 0, 300, 15, {"commute": 2, "followers": "M"},
     {"risks": ["ticket"], "pitch": "A fast commute and a following that grows.",
      "catch": "Speeding tickets make the news."}),
    ("luxury_suv", "Luxury SUV", "pro", 0, 350, 15, {"commute": 3, "road_energy": "M"},
     {"pitch": "The practical pick: the best commute and fresher legs after road games.",
      "catch": "No risk. Just the upkeep."}),
    ("hummer", "Hummer", "pro", 75, 425, 20, {"commute": 2, "followers": "M"},
     {"pitch": "Big, loud and noticed.", "catch": "Thirsty: high upkeep."}),
    ("speedboat", "Speedboat", "pro", 75, 500, 25, {"offseason_recovery": "M", "relationships": "M"},
     {"requires": "lake_house", "flags": ["party_temptation"],
      "pitch": "Lake days and dates: recharge and grow closer.",
      "catch": "Docks at your Lake House. Every weekend wants to be a party."}),
    ("street_racing_car", "Street Racing Car", "pro", 75, 550, 25, {"morale": "L", "followers": "M"},
     {"risks": ["arrest", "crash"], "pitch": "The rush: a big mood boost and a buzzing following.",
      "catch": "The real risk: an arrest can cost you a game, and crashes hurt."}),
    ("viper", "Viper", "pro", 75, 700, 35, {"commute": 2, "followers": "L"},
     {"risks": ["crash"], "pitch": "A head-turner: a big following.",
      "catch": "The highest crash and injury chance of the regular cars."}),
    ("lambo", "Lambo", "pro", 85, 1000, 50, {"followers": "L", "reputation": "M"},
     {"slump_flashy": True, "pitch": "The ultimate flex: followers and reputation.",
      "catch": "In a slump, the flashy car makes the media pile on."}),
    ("yacht", "Yacht", "pro", 90, 2000, 150,
     {"followers": "L", "reputation": "L", "offseason_recovery": "L"},
     {"requires": "lake_house", "flags": ["yacht_party"],
      "pitch": "The biggest following and the best offseason there is.",
      "catch": "Docks at your Lake House. Yacht parties lead down the wrong path. Biggest upkeep."}),
]

# Homes: id, name, stage, min_ovr, price, upkeep, rank, slots, effects, extras
HOMES = [
    ("tiny_home", "Tiny Home", "college", 0, 225, 10, 1, 0, {"energy": "S"},
     {"trophy_room": "small", "pitch": "Your first own place: sleep better, recover better.",
      "catch": "Room for only a small trophy shelf, and no add-ons."}),
    ("starter_home", "Starter Home", "pro", 0, 550, 30, 2, 0, {"energy": "M", "rel_floor": "S"},
     {"trophy_room": "small", "pitch": "Better rest, and room for family to visit.",
      "catch": "No room for add-ons."}),
    ("condo", "Condo", "pro", 75, 400, 20, 3, 0, {"energy": "M", "commute": 3, "followers": "S"},
     {"trophy_room": "small", "pitch": "Close to the facility: the shortest commute there is.",
      "catch": "No room for add-ons."}),
    ("upper_class_home", "Upper Class Home", "pro", 75, 1250, 60, 4, 3,
     {"energy": "L", "rel_floor": "M"},
     {"trophy_room": "medium", "pitch": "Great rest, family close, 3 add-on slots and a trophy room.",
      "catch": "Real upkeep."}),
    ("lake_house", "Lake House", "pro", 75, 1400, 75, 0, 3, {"offseason_recovery": "L", "aging": "S"},
     {"second_home": True, "docks": True, "risks": ["skip_workouts"],
      "pitch": "A second home: the best offseason, a slower decline, docks for boats, 3 add-on slots.",
      "catch": "Some offseasons you'll skip workouts at the lake (lose offseason Glory Cash)."}),
    ("mansion", "Mansion", "pro", 90, 2750, 150, 5, 3, {"energy": "L", "followers": "M"},
     {"trophy_room": "full", "flags": ["entourage"],
      "pitch": "The best rest there is, a following, 3 add-on slots and the full trophy room.",
      "catch": "An entourage moves in. Biggest home upkeep."}),
]

ADDONS = [
    ("home_gym", "Home Gym", 120, 5, {"practice": "M", "aging": "S"},
     {"pitch": "Train any time: more from practice weeks and a slower decline.",
      "catch": "Takes an add-on slot."}),
    ("home_podcast_studio", "Home Podcast Studio", 150, 5, {"follower_growth": "M"},
     {"risks": ["hot_take"], "pitch": "Steady follower growth every season.",
      "catch": "Hot takes: some episodes upset the coach or the press."}),
    ("recovery_room", "Recovery Room", 275, 10, {"game_energy": "L", "fatigue_soften": True},
     {"pitch": "Bounce back between games, and tired legs cost you less on kicks.",
      "catch": "Takes an add-on slot."}),
]

# Investments: id, name, min_ovr, price, income, effects, extras
INVESTMENTS = [
    ("car_wash", "Car Wash", 0, 400, 105, {}, {"pitch": "Safe, steady income.", "catch": "None. It just washes cars."}),
    ("gym", "Gym", 0, 950, 255, {"practice": "S"},
     {"pitch": "Income, and your own place to train.", "catch": "Takes a while to pay for itself."}),
    ("restaurant", "Restaurant", 75, 800, 225, {},
     {"failure": True, "pitch": "Good income while it's busy.",
      "catch": "Can fail (more often when your reputation is low). Two bad seasons in a row and it closes."}),
    ("sports_bar", "Sports Bar", 75, 1100, 330, {},
     {"risks": ["bar_fight"], "flags": ["late_night_temptation"], "pitch": "Strong income from game-day crowds.",
      "catch": "Late nights, and bar fights make the news."}),
    ("movie_theater", "Movie Theater", 75, 1600, 405, {"reputation": "S"},
     {"pitch": "Income, and the community loves it.", "catch": "Expensive to buy."}),
    ("kicking_camp", "Kicking Camp", 85, 400, 75, {"reputation": "M", "aging_accuracy": "S"},
     {"camp_fatigue": True, "pitch": "Teach kids: reputation, and your Accuracy ages slower.",
      "catch": "Running camps tires you out in the offseason."}),
    ("charity_foundation", "Charity Foundation", 85, 700, 0,
     {"reputation": "L", "scandal_shield": True, "community_award": True},
     {"pitch": "Legacy and protection: reputation, a shot at the community award, scandals hurt less.",
      "catch": "No income at all."}),
    ("pro_podcast_studio", "Professional Podcast Studio", 85, 1350, 375,
     {"followers": "L", "endorsements": True},
     {"risks": ["controversy"], "pitch": "Income, a big following and sponsor offers.",
      "catch": "A bigger audience means bigger controversies."}),
    ("car_dealership", "Car Dealership", 85, 2750, 750, {},
     {"pitch": "Big, steady income. No risk.", "catch": "The most expensive business to buy but one."}),
    ("clothing_line", "Clothing Line", 90, 2000, 255, {},
     {"income_range": [255, 895], "income_model": "followers",
      "pitch": "Income that grows with your followers.",
      "catch": "Flops (income near 0) when your reputation is low."}),
    ("motorsports_team", "Motorsports Team", 90, 3500, 0, {"followers": "M"},
     {"income_range": [-200, 1030], "income_model": "race",
      "pitch": "A race season every year, followers, and a championship trophy on the best results.",
      "catch": "Some seasons lose money."}),
]

STAFF = [
    ("kicking_coach", "Kicking Coach", "hs", 30, {"upgrade_discount": True, "practice": "S"},
     {"pitch": "Attribute upgrades cost less, and practice weeks pay a bit more.",
      "catch": "A cost every season."}),
    ("nutritionist", "Nutritionist", "college", 50, {"life": "M", "aging": "S"},
     {"pitch": "Healthier life stats, and a slower decline later.", "catch": "A cost every season."}),
    ("sports_psychologist", "Sports Psychologist", "college", 75, {"slump_help": True},
     {"pitch": "Slumps end faster, and a miss after 'I'm good' costs less of the coach's trust.",
      "catch": "A cost every season."}),
]

CATEGORIES = [
    {"id": "transportation", "name": "Transportation", "icon": "fast"},
    {"id": "homes", "name": "Homes", "icon": "home"},
    {"id": "addons", "name": "Add-ons", "icon": "plus"},
    {"id": "investments", "name": "Investments", "icon": "money"},
    {"id": "staff", "name": "Training & Support", "icon": "whistle"},
]


def base_item(iid, name, cat, stage, min_ovr, price, upkeep=0, income=0, cost=0):
    return {"id": iid, "name": name, "category": cat, "stage": stage, "min_ovr": min_ovr,
            "price": price, "upkeep_per_season": upkeep, "income_per_season": income,
            "cost_per_season": cost, "effects": {}, "requires": "",
            "image": "res://assets/shop/items/%s.png" % iid, "pitch": "", "catch": ""}


def finish(it, effects, extras):
    it["effects"] = dict(effects)
    for k, v in extras.items():
        if k in ("pitch", "catch", "requires"):
            it[k] = v
        else:
            it[k] = v
    return it


def build(scaled=True):
    def at(stage):
        sc = scale_for(stage)
        return (lambda v: clean(v, sc)) if scaled else (lambda v: v)
    f = at("pro")
    items = []
    for iid, name, stage, ovr, price, upkeep, fx, ex in VEHICLES:
        g = at(stage)
        items.append(finish(base_item(iid, name, "transportation", stage, ovr, g(price), g(upkeep)), fx, ex))
    for iid, name, stage, ovr, price, upkeep, rank, slots, fx, ex in HOMES:
        g = at(stage)
        it = finish(base_item(iid, name, "homes", stage, ovr, g(price), g(upkeep)), fx, ex)
        it["rank"] = rank
        it["slots"] = slots
        items.append(it)
    for iid, name, price, upkeep, fx, ex in ADDONS:
        it = finish(base_item(iid, name, "addons", "pro", 0, f(price), f(upkeep)), fx, ex)
        it["requires"] = "addon_home"
        items.append(it)
    for iid, name, ovr, price, income, fx, ex in INVESTMENTS:
        it = finish(base_item(iid, name, "investments", "pro", ovr, f(price), 0, f(income)), fx, ex)
        if "income_range" in it:
            it["income_range"] = [f(x) for x in it["income_range"]]
        items.append(it)
    for iid, name, stage, cost, fx, ex in STAFF:
        items.append(finish(base_item(iid, name, "staff", stage, 0, 0, 0, 0, at(stage)(cost)), fx, ex))
    return items


def table():
    base = {i["id"]: i for i in build(False)}
    rows = ["| Item | Price | Upkeep / season | Income / season | Cost / season |", "|---|---|---|---|---|"]
    for it in build(True):
        b = base[it["id"]]

        def pair(k):
            if b[k] == 0 and it[k] == 0:
                return "-"
            return "%s -> **%s**" % (b[k], it[k])
        inc = pair("income_per_season")
        if "income_range" in it:
            inc = "%s to %s -> **%s to %s**" % tuple(b["income_range"] + it["income_range"])
        rows.append("| %s | %s | %s | %s | %s |" % (it["name"], pair("price"), pair("upkeep_per_season"),
                                                    inc, pair("cost_per_season")))
    return "\n".join(rows)


def main():
    if "--table" in sys.argv:
        print(table())
        return
    doc = {
        "_doc": "Glory Cash lifestyle shop (Career Mode). Built by tools/shop/make_items.py: edit the "
                "base table there and rerun. Prices, upkeep, income and staff costs are the design "
                "numbers x %.2f (the game's real GC per season / 150 = 0.45, then x 5); high school and college "
                "items (and their staff) x %.2f. Effects: S / M / L magnitudes "
                "per effect type in CareerTuning \"Lifestyle\" (tuning/career_tuning.tres); rules: "
                "scripts/career/lifestyle.gd." % (SCALE, SCALE_EARLY),
        "scale": SCALE,
        "scale_early": SCALE_EARLY,
        "categories": CATEGORIES,
        "items": build(True),
    }
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as fh:
        json.dump(doc, fh, indent=1)
        fh.write("\n")
    print("wrote", os.path.normpath(OUT), len(doc["items"]), "items")


if __name__ == "__main__":
    main()
