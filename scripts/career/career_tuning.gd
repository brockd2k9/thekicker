class_name CareerTuning
extends Resource
## Every Career Mode balance number lives here: the stat -> kick curves, low-stat
## penalties, caps, stat-gain rules, season lengths and stage settings.
##
## Two ways to tweak (same as KickTuning):
##   1. Open res://tuning/career_tuning.tres in the Inspector (values saved there
##      override the defaults below).
##   2. Change the defaults in this file.
##
## Stats are 0..100. "at 0" / "at 100" pairs are the value of a kick-profile
## field when the stat is 0 or 100; in between it follows the curve exponent
## (1 = straight line, >1 = the stat pays off late, <1 = early).
## Use the Career Debug screen (debug builds, Career Mode menu) to watch the
## resulting KickProfile while you drag the stats around.

const DEFAULT_PATH := "res://tuning/career_tuning.tres"

@export_group("Power -> Range")
## Field goal range (yards): the longest kick a full-strength flick clears
## with no wind. Two pieces (KickRange.fg_from_power):
##   Power range_power_start (a new freshman) .. range_knee_power:
##     range_at_start -> range_at_knee along x^range_curve, where
##     x = (Power - range_power_start) / (range_knee_power - range_power_start).
##     A curve below 1 means early points buy more yards (the levels players
##     really reach: Power ~44 at the end of high school, ~53 of college).
##   Power range_knee_power .. 100: straight on to range_at_100 (the elite leg).
## Perks add to it; game-day life stats add or take a few yards (below).
## Power 30/40/44/50/53/60/70/80/90/95/98/100 ->
##   40/47.7/49.6/52.1/53.2/55.7/59.0/61.9/64.7/66/68.4/70 yd.
## (Before: linear 40 -> 66, range_curve 1.0: 45 / 48.5 yd at the end of HS /
## college, under the 48-50 / 52-55 targets.)
@export var range_power_start: float = 30.0
@export var range_at_start: float = 40.0
@export var range_knee_power: float = 95.0
@export var range_at_knee: float = 66.0
@export var range_at_100: float = 70.0
@export_range(0.3, 2.0) var range_curve: float = 0.65
## Hard cap on range after perks and game-day changes; and the shortest it can get.
## Power 100 kicks 70; Big Leg and Cannon (+2 each) take it to 74.
@export var range_cap: float = 74.0
@export var range_min: float = 30.0
## The kick's launch speed is set so 100% power clears the crossbar at
## range + this (so a kick right at your range doesn't clip the bar).
@export var range_physics_margin_yd: float = 0.5
## Range physics, copied into each new career (CareerData.range_physics; the
## Career Debug screen can flip it for a loaded career, then Save):
##   ON:  the launch speed comes from the range above, so a full flick reaches
##        exactly today's field goal range.
##   OFF: the ball flies as it did before Glory Cash: launch speed from Power
##        on the old curve below (+ game-day yards / legacy_power_mult_yards).
## Either way the Hub, the Outlook and the coach use the range above, and a
## full kickoff carries exactly the kickoff range (CareerGameMode).
@export var range_physics: bool = true
## Physics OFF only: launch-speed multiplier at Power 0 / 100 (the pre-skill-
## points values). Swipe power needed (no wind) for 30 / 40 / 50 / 60 yd:
##   0.82 -> 47 / 66 / 83 / 99%    1.00 -> 33 / 46 / 58 / 69%    1.08 -> 29 / 41 / 51 / 61%
@export var power_mult_at_0: float = 0.82
@export var power_mult_at_100: float = 1.08
@export_range(0.3, 3.0) var power_curve: float = 1.0
## Kickoff range (yards of carry at a full flick): its own Power curve.
## Power 30/50/70/100 -> 52/61/67/75 yd. A touchback needs 60 (high school,
## tee on the 40) or 65 (college and pro, tee on the 35).
@export var kickoff_at_start: float = 52.0
@export var kickoff_at_100: float = 75.0
@export_range(0.3, 2.0) var kickoff_curve: float = 0.75
@export var kickoff_range_cap: float = 80.0

@export_group("Game Day Range")
## Yards added or taken on game day by life stats (shown on the Outlook).
## Energy at or above rested_energy: +rested_range_yd.
@export var rested_energy: float = 75.0
@export var rested_range_yd: float = 2.0
## Health at or above healthy_health: +healthy_range_yd.
@export var healthy_health: float = 85.0
@export var healthy_range_yd: float = 1.0
## Yards lost at Energy 0 / Health 0 (grows from the low threshold down).
@export var low_energy_range_yd: float = 4.0
@export var low_health_range_yd: float = 3.0
## Yards lost while injured at severity 1 (Toughness shields part of it).
@export var injury_range_yd: float = 6.0
## Game-day modifiers in data that still use the old "power_mult" key are read
## as this many yards per 1.0 (so -0.05 = -2 yd).
@export var legacy_power_mult_yards: float = 40.0

## Weather (where, when and what it does): data/weather_zones.json and
## tuning/weather_tuning.tres (WeatherRoll, WeatherEffects).

@export_group("Aging")
## From this age on, football attributes decline at the end of every season
## unless preserved with Glory Cash (Skills screen, Maintenance).
## Decline (points) = (aging_base + aging_per_year * (age - aging_start_age))
## * the attribute's rate. Ages 30 / 33 / 36 / 38 -> 1.5 / 4.5 / 7.5 / 9.5 at rate 1
## (steep on purpose: buying lost points back costs more than preserving).
@export var aging_start_age: int = 30
@export var aging_base: float = 1.5
@export var aging_per_year: float = 1.0
## Late aging: from aging_late_start_age on, the decline grows faster every
## year: + aging_late_per_year * (age - aging_late_start_age) ^ aging_late_exponent
## (before the rate). At rate 1: +0.5 at 36, +5.6 at 40, +15.8 at 45, +29 at 50,
## so Power at 40 / 45 / 50 drops 17 / 32 / 50 points a season. There's no age
## cap: careers go as long as you can keep kicking, and keeping everything
## preserved (Maintenance) gets dearer every year past 35.
@export var aging_late_start_age: int = 35
@export var aging_late_per_year: float = 0.5
@export_range(1.0, 3.0) var aging_late_exponent: float = 1.5
## Veteran body: from aging_injury_start_age on, a weekly injury chance on top
## of the usual one: aging_injury_per_year * (age - aging_injury_start_age + 1)
## ^ aging_injury_exponent (~1% at 40, ~10% at 45, ~23% at 50 a week), x
## aging_injury_tough_mult with Toughness at aging_injury_toughness or more and
## x aging_injury_rested_mult with Energy at aging_injury_energy or more (both:
## ~1% at 45, ~3% at 50); x aging_injury_tired_mult with Energy under
## low_energy_threshold. Injuries also last a week longer for every
## aging_injury_weeks_every years past the start age.
@export var aging_injury_start_age: int = 40
@export var aging_injury_per_year: float = 0.012
@export_range(1.0, 3.0) var aging_injury_exponent: float = 1.3
@export var aging_injury_toughness: float = 90.0
@export_range(0.0, 1.0) var aging_injury_tough_mult: float = 0.25
@export var aging_injury_energy: float = 70.0
@export_range(0.0, 1.0) var aging_injury_rested_mult: float = 0.5
@export var aging_injury_tired_mult: float = 1.5
@export var aging_injury_weeks_every: int = 3
@export var aging_rate_power: float = 1.0
@export var aging_rate_toughness: float = 1.0
@export var aging_rate_accuracy: float = 0.6
@export var aging_rate_resilience: float = 0.3
## Preserving an attribute for a season costs decline * (cost of its next
## point) * this, rounded up. Power 85 at age 30 / 33 / 36 / 38: 12 / 35 / 57 / 72 GC.
@export var maintain_cost_mult: float = 0.28

@export_group("Accuracy -> Aim")
## Random aim error at release (std-dev, degrees) at Accuracy 0.
@export var spread_at_0: float = 2.2
## Random aim error at release (std-dev, degrees) at Accuracy 100.
@export var spread_at_100: float = 0.2
@export_range(0.3, 3.0) var accuracy_curve: float = 1.0
## Pressure wobble multiplier at Accuracy 0 / 100.
@export var wobble_at_0: float = 1.35
@export var wobble_at_100: float = 0.75
## Kick-window (time to swipe after the hold) multiplier at Accuracy 0 / 100.
@export var window_at_0: float = 0.92
@export var window_at_100: float = 1.08

@export_group("Resilience -> Pressure")
## How hard situation pressure hits (wobble + shorter window) at Resilience 0 / 100.
@export var pressure_sens_at_0: float = 1.35
@export var pressure_sens_at_100: float = 0.7
## Extra pressure (0..1 scale) added per miss in a row during a game.
@export var miss_streak_pressure: float = 0.12
## Misses beyond this don't add more.
@export var miss_streak_cap: int = 3
## At Resilience 100 a miss streak hurts this much less (0.8 = 80% less).
@export_range(0.0, 1.0) var resilience_streak_shield: float = 0.8

@export_group("Toughness -> Wind & Injuries")
## Wind push multiplier at Toughness 0 / 100.
@export var wind_mult_at_0: float = 1.3
@export var wind_mult_at_100: float = 0.8
## At Toughness 100, injury penalties are this much smaller (0.6 = 60% smaller).
@export_range(0.0, 1.0) var toughness_injury_shield: float = 0.6
## Weekly injury chance is lowered by this much at Toughness 100.
@export var toughness_injury_risk_cut: float = 0.03

@export_group("Low Life Stats")
## Below its threshold a life stat starts to hurt; the penalty grows linearly to
## its full size at 0.
@export var low_energy_threshold: float = 40.0
## Wobble multiplier added at Energy 0.
@export var low_energy_wobble: float = 0.35
@export var low_health_threshold: float = 40.0
## Aim error (degrees) added at Health 0.
@export var low_health_spread: float = 1.0
## Weekly injury chance added at Health 0.
@export var low_health_injury: float = 0.12
@export var low_fun_threshold: float = 40.0
## Resilience gains are multiplied by this while Fun is low.
@export_range(0.0, 1.0) var low_fun_resilience_gain_mult: float = 0.5
@export var low_social_threshold: float = 40.0
## Pressure sensitivity added at Social 0 (low morale).
@export var low_social_pressure: float = 0.15

@export_group("Injuries")
## Base weekly chance of picking up an injury.
@export var injury_base_risk: float = 0.03
## Aim error (degrees) added while playing hurt at severity 1 (before Toughness).
@export var injury_spread: float = 1.2

@export_group("Profile Caps")
## Final clamps on the kick profile, after stats, traits and game-day modifiers.
@export var spread_max: float = 4.0
@export var wobble_mult_min: float = 0.5
@export var wobble_mult_max: float = 2.0
@export var window_mult_min: float = 0.8
@export var window_mult_max: float = 1.2
@export var pressure_sens_min: float = 0.5
@export var pressure_sens_max: float = 1.8
@export var pressure_add_max: float = 0.4
@export var wind_mult_min: float = 0.6
@export var wind_mult_max: float = 1.5
@export var injury_risk_max: float = 0.35

@export_group("Stat Gains")
## Football stat gains shrink as the stat climbs: gain *= 1 - this * value/100.
## 0 = no diminishing returns, 0.6 = a gain at 100 is 40% of a gain at 0.
@export_range(0.0, 1.0) var football_diminishing: float = 0.85
## Increases to Fun and Social (scenarios, wins, recovery) are multiplied by
## this, so they don't sit near 100; Fun and Social have to be looked after.
@export_range(0.0, 2.0) var fun_social_gain_mult: float = 0.7
## Personality changes are multiplied by this ("they change slowly").
@export_range(0.0, 2.0) var personality_change_scale: float = 0.3

@export_group("New Career")
## Age at the start of the first high school season (freshman year).
@export var start_age: int = 14
@export var start_life: float = 70.0
@export var start_football: float = 30.0
@export var start_personality: float = 35.0

@export_group("Seasons")
## Seasons in each stage. Junior college counts as a short college detour.
@export var high_school_seasons: int = 4
@export var juco_seasons: int = 1
@export var college_seasons: int = 4
## Regular-season games per season: high school (games_per_season),
## junior college, college and pro (games_for). Bye weeks: all stages.
@export var games_per_season: int = 10
@export var games_per_season_juco: int = 10
@export var games_per_season_college: int = 12
@export var games_per_season_pro: int = 17
@export var byes_per_season: int = 1
## The bye falls in a random week between these (inclusive).
@export var bye_week_earliest: int = 4
@export var bye_week_latest: int = 8
## Team strength (0-100) drifts by up to this much between seasons.
@export var team_strength_drift: float = 6.0

@export_group("Weekly Loop")
## Off-field scenarios in a game week: 1, plus a second one with this chance.
@export_range(0.0, 1.0) var second_scenario_chance: float = 0.4
## Scenarios in a bye week and in the offseason.
@export var bye_scenarios: int = 2
@export var offseason_scenarios: int = 2
## Applied at the end of every week (through the stat rules). Energy and
## Health recover. (Football attributes only grow through Glory Cash,
## group "Glory Cash", and scenario choices.)
@export var weekly_energy_recovery: float = 10.0
@export var weekly_health_recovery: float = 2.0
## Every week each life stat also moves this fraction of the way back toward
## life_baseline, so streaks of good or bad weeks don't pin them at 0 or 100.
## 0 = off.
@export_range(0.0, 0.5) var weekly_life_drift: float = 0.1
## Where life stats settle when nothing is happening (the weekly drift target).
## Below start_life on purpose: you have to keep them up.
@export var life_baseline: float = 60.0
## Extra recovery at the end of a bye week.
@export var bye_energy_recovery: float = 15.0
@export var bye_health_recovery: float = 10.0
## Between seasons life stats move this fraction of the way back to start_life.
@export_range(0.0, 1.0) var offseason_life_reset: float = 0.5
## Injury picked up in the weekly roll: weeks out of full health and severity.
@export var injury_weeks_min: int = 1
@export var injury_weeks_max: int = 3
@export var injury_severity_min: float = 0.3
@export var injury_severity_max: float = 0.8

@export_group("Scenario Picks")
## Repetition guard: the same scenario at most this many times per season.
@export var max_scenario_repeats_per_season: int = 2
## Each time a category already appeared this season, its scenarios' weight is
## multiplied by this (0.5 = half as likely after one, a quarter after two).
@export_range(0.0, 1.0) var category_repeat_decay: float = 0.5
## Never two scenarios of the same category in one week.
@export var no_repeat_category_in_week: bool = true
## While Social is below low_social_threshold, scenarios in these categories
## are this much less likely (fewer invitations when you're isolated).
@export_range(0.0, 1.0) var low_social_weight_mult: float = 0.3
@export var social_categories: PackedStringArray = PackedStringArray(["social", "romance", "media", "community"])
## Story scenarios ("story": true in the data) are this much more likely while
## their week window is open; in the window's last week they're forced.
@export var story_weight_mult: float = 4.0
## At most this many forced scenarios a week (story scenarios at the end of
## their window, due follow-ups, story beats). Follow-ups and beats over the
## cap wait a week; random picks still fill up to the week's normal count.
@export var max_forced_per_week: int = 2

@export_group("Scenario Impact")
## A scene's "impact" in the data: "minor", "normal" (default) or "major"
## (ScenarioEngine.impact). It scales the choice's stat changes (life,
## football, personality; after scenario_football_scale) and decides whether
## the full result screen shows (ScenarioEngine.result_reasons).
@export_range(0.0, 3.0) var impact_scale_minor: float = 0.75
@export_range(0.0, 3.0) var impact_scale_normal: float = 1.0
@export_range(0.0, 3.0) var impact_scale_major: float = 1.35
## A normal scene shows its full result only when the choice crosses one of
## these (a minor scene never does, a major one always does): any flag set or
## cleared, any conduct tag, a suspension, draft points, recruiting points of
## at least result_recruiting_min, a money change of at least result_money_min
## Glory Cash (either way), one relationship moving by result_rel_min or more, followers
## buzz of result_followers_min or more (either way) or a new follower tier, a
## brand deal, a new trait, a follow-up scene, or a kick challenge.
@export var result_money_min: int = 6
@export var result_rel_min: float = 6.0
@export var result_followers_min: float = 4.0
@export var result_recruiting_min: float = 30.0
## How many past choices the Hub's "Recent choices" keeps (CareerData.choice_log).
@export var choice_log_size: int = 30
## Choice cards: stakes chips under each answer (Football, Life, Coach,
## Money...). Off by default: the card shows the answer's label only.
@export var show_stakes: bool = false
## With show_stakes on: false = the chips only name what an answer
## touches (Money, Coach, Grades), no plus / minus or numbers; true = add the
## direction, and the number on choices without a real downside.
@export var stakes_show_direction: bool = false

@export_group("Game Sim")
## Drives per team per half. More drives = more kicks per game.
@export var drives_per_half: int = 4
## Minutes per quarter (shown on the game clock).
@export var quarter_minutes: int = 12
## Drive outcome odds for evenly matched teams; strength difference shifts
## them by strength_effect per 100 points of difference.
@export_range(0.0, 1.0) var base_td_chance: float = 0.27
@export_range(0.0, 1.0) var base_fg_chance: float = 0.17
@export var strength_effect: float = 0.5
## Chance an opponent's extra point is good (theirs are simulated).
@export_range(0.0, 1.0) var opponent_pat_chance: float = 0.9
## Chance an opponent's field goal is good (simulated).
@export_range(0.0, 1.0) var opponent_fg_chance: float = 0.65
## Field goal attempt distances (yards) at this stage.
@export var hs_fg_min_yards: int = 20
@export var hs_fg_max_yards: int = 48
## Extra point distance (yards) at this stage.
@export var hs_pat_yards: int = 20
## The coach knows your range: the longest field goal he calls is your
## game-day range minus this margin (plus the coach relationship and minus
## coach doubt, group "Relationships").
@export var coach_range_margin_yd: float = 2.0
## Each field goal chance moves the coach's limit up or down this many yards
## (never past today's range).
@export var coach_call_random_yd: int = 2
## Situation pressure by quarter (Q1..Q4).
@export var quarter_pressure: PackedFloat32Array = PackedFloat32Array([0.1, 0.2, 0.3, 0.45])
## Extra pressure in a one-score game in the 4th quarter.
@export var close_game_pressure: float = 0.25
## Pressure for a kick that ties or wins it in the final 2 minutes.
@export var game_winner_pressure: float = 1.0
## Extra points carry this fraction of the situation pressure.
@export_range(0.0, 1.0) var pat_pressure_scale: float = 0.6
## Base crosswind for a game: up to this many mph, plus kick-to-kick jitter.
@export var game_wind_max_mph: float = 16.0
@export var kick_wind_jitter_mph: float = 3.0
@export_range(0.0, 1.0) var game_gust_chance: float = 0.35

@export_group("Game Results")
## Life-stat changes from the team result.
@export var win_fun: float = 3.0
@export var win_social: float = 2.0
@export var loss_fun: float = -4.0
@export var loss_social: float = -1.0
## Every game costs this (before the weekly recovery).
@export var game_energy_cost: float = -12.0
@export var game_health_cost: float = -3.0
## Your kicks change life and personality stats only; football attributes
## grow through Glory Cash (group "Glory Cash").
## A make from this far or more, or within long_make_range_yd of your range,
## counts as a long make (followers).
@export var long_make_yards: int = 45
@export var long_make_range_yd: float = 3.0
## A make under this much pressure is a clutch make (followers, Charisma).
@export_range(0.0, 1.0) var clutch_pressure: float = 0.6
@export var clutch_charisma_gain: float = 2.0
@export var miss_fun: float = -2.0
## A perfect day (2+ kicks, no misses) adds this Fun.
@export var perfect_day_fun: float = 2.0

@export_group("Sideline Kicks")
## Kickoffs, onside kicks and the sideline warmup net (all in the 3D kick scene).
## Carry (yards) at 100% swipe power and power_mult 1.0.
@export var kickoff_max_carry_yards: float = 75.0
## Kicking off from your own 40 (high school): carry >= 60 lands in the end zone.
@export var kickoff_spot_yards: int = 40
## College and pro kick off from their own 35 (75 yards of carry for a touchback).
@export var kickoff_spot_yards_college: int = 35
@export var kickoff_spot_yards_pro: int = 35
## Where the receiving team starts after a touchback, per stage.
@export var touchback_spot_hs: int = 20
@export var touchback_spot_college: int = 25
@export var touchback_spot_pro: int = 30
## Where the receiving team starts after a kickoff out of bounds, per stage.
@export var kickoff_oob_spot_hs: int = 35
@export var kickoff_oob_spot_college: int = 35
@export var kickoff_oob_spot_pro: int = 40
## Kickoff return: yards gained from where the ball is fielded (random in this
## range), minus kickoff_return_hang_cut per second of hang time over 3 s.
@export var kickoff_return_min_yards: float = 15.0
@export var kickoff_return_max_yards: float = 30.0
@export var kickoff_return_hang_cut: float = 4.0
## Only used by the balance simulator's stand-in kickoffs now (the 3D kickoff
## judges out of bounds from where the ball lands, wind included).
## Aim more than this far off (degrees) = out of bounds.
@export var kickoff_oob_deg: float = 12.0
## How much a bad kickoff helps the opponent's next drive (TD chance + this * (1 - quality)).
@export var kickoff_quality_effect: float = 0.12
## Onside: carry must be in this window (yards) and aim within onside_aim_deg.
@export var onside_min_yards: float = 10.0
@export var onside_max_yards: float = 18.0
@export var onside_aim_deg: float = 15.0
## Recovery chance for a good / poor onside kick.
@export_range(0.0, 1.0) var onside_good_chance: float = 0.45
@export_range(0.0, 1.0) var onside_poor_chance: float = 0.08
## Onside kicks are called after a 4th-quarter score when trailing with this
## many seconds or fewer left.
@export var onside_clock_sec: int = 300
## Warmup net: a "pure" strike is power in this band and aim within net_aim_deg.
@export var net_power_min: float = 0.5
@export var net_power_max: float = 0.92
@export var net_aim_deg: float = 6.0
@export var net_kicks: int = 3
## Pure strikes needed for the best warmup result.
@export var net_pure_needed: int = 2

@export_group("Stage Difficulty")
## Field goal attempt distances and extra point distance (yards) per stage.
## A college's tier can lower the college max (progression.json fg_max_yards).
@export var college_fg_min_yards: int = 22
@export var college_fg_max_yards: int = 55
@export var college_pat_yards: int = 20
@export var pro_fg_min_yards: int = 25
@export var pro_fg_max_yards: int = 58
@export var pro_pat_yards: int = 33
## Extra situation pressure on every kick (bigger crowds, bigger stakes).
## College tiers add their own pressure_bonus on top.
@export var college_pressure_bonus: float = 0.05
@export var pro_pressure_bonus: float = 0.12
## Strongest game-day crosswind per stage (high school uses game_wind_max_mph).
@export var college_wind_max_mph: float = 18.0
@export var pro_wind_max_mph: float = 20.0

@export_group("Academics")
## GPA on a 0-4 scale. Scenario choices change it ("grades" in the data).
@export var start_gpa: float = 2.9
## Each season GPA moves by this * (Intelligence - 50) / 50.
@export var gpa_intelligence_drift: float = 0.12
## In college, below this GPA you're academically ineligible: you sit out
## games until it's back up (the game is simulated without you).
@export var college_min_gpa: float = 2.0

@export_group("Recruiting")
## Recruiting points (0 and up, no cap) gained at the end of each high school season:
## season_weight * (base + fg_pct * (FG% - 65) + long * yards past 35 +
## record * (wins - losses) + leg * ((Power + Accuracy) / 2 - 50)),
## plus scenario choices ("recruiting" in the data) and trait bonuses.
@export var recruiting_season_weights: PackedFloat32Array = PackedFloat32Array([0.4, 0.7, 1.0, 1.0])
@export var recruiting_base: float = 11.25
@export var recruiting_fg_pct: float = 2.25
@export var recruiting_long: float = 3.75
@export var recruiting_record: float = 3.75
@export var recruiting_leg: float = 1.125
## (Power + Accuracy) / 2 above this adds recruiting_leg per point, below it costs.
@export var recruiting_leg_from: float = 42.0
## Points per yard of field goal range past recruiting_range_from.
@export var recruiting_range: float = 2.25
@export var recruiting_range_from: float = 41.0
## A junior college season counts this much (then offers come again).
@export var juco_recruiting_weight: float = 1.4

@export_group("Recruiting per game")
## Points straight from each game you kick in (Progression.game_recruiting),
## the same values at every stage: recruiting points (high school, junior
## college), Draft Points (college), Glory Points (pros); on top of the season
## formula: every
## made extra point, every made field goal by distance (rec_fg_by_band:
## 20-29, 30-39, 40-49, 50-59, 60+), every miss (field goal or extra point), a
## perfect game (every field goal and extra point made, at least one), a
## regular-season win, a playoff win, the championship game won (instead of
## the playoff win) and each school record you break. A made game-winning or
## overtime field goal adds rec_clutch_fg once (not twice for an overtime
## game winner).
@export var rec_xp: float = 1.0
@export var rec_fg_by_band: PackedFloat32Array = PackedFloat32Array([2.0, 3.0, 4.0, 5.0, 6.0])
@export var rec_miss: float = -5.0
@export var rec_perfect_game: float = 5.0
@export var rec_win: float = 3.0
@export var rec_playoff_win: float = 5.0
@export var rec_title_win: float = 10.0
@export var rec_record: float = 3.0
@export var rec_clutch_fg: float = 3.0
## Every stage pays the per-game values above (and records broken) times
## this. 0.75 with the recruiting points retune (most careers end at
## 2-3 stars). Each achievement is scaled then rounded to a whole number
## (Progression.rec_pay), so at 0.75: extra point 1, miss -4, perfect game 4, win 2, playoff win 4, championship 8, clutch
## field goal 2, record 2.
@export var rec_hs_scale: float = 0.75
## Field goals pay these points as is at every stage (not times
## rec_hs_scale): under 40 yd (10, 20 and 30 yd all count the same), 40-49,
## 50-59, 60+. (rec_fg_by_band above is no longer used per game.)
@export var rec_hs_fg_by_band: PackedFloat32Array = PackedFloat32Array([3.0, 3.0, 4.0, 5.0, 6.0])
## Points for each sideline warmup you take (pure or loose; not a skipped
## one), as is, at every stage.
@export var rec_warmup: float = 1.0
## Every stage: a game's points (Progression.game_recruiting, before awards)
## are multiplied in a rivalry game (your team's or the opponent's "rival" in
## the team data), a playoff game, or the championship game. Only the biggest
## one applies (a playoff game against your rival is x3, not x6).
@export var mult_rivalry: float = 2.0
@export var mult_playoff: float = 3.0
@export var mult_championship: float = 5.0
## High school only: recruiting points the first time your shown Overall
## reaches each value (Progression.overall_recruiting), once per career.
@export var rec_overall_milestones: Dictionary = {40: 9.0, 45: 9.0, 50: 18.0, 55: 18.0}
## Overall milestones every overall_milestone_step from overall_milestone_first
## to overall_milestone_last: each pays once per career, in the currency of the
## stage where you first reach it. High school / junior college: recruiting
## points (rec_overall_milestones above for 40-55, else the milestone's number);
## college: that many Draft Points; pros: that many Glory Points (Hall of Fame).
## So a milestone missed in high school still pays in college, and one missed in
## college still pays as a pro.
@export var overall_milestone_first: int = 40
## Glory Points (pros, Hall of Fame): every pro game pays like a high school
## game pays recruiting points (the rec_* kick, perfect-game, win, record and
## clutch values above), except the playoffs: a playoff win glory_playoff_win,
## the conference championship glory_conference_title, the league championship
## glory_league_title. A contract pays each pro season from glory_contract_min
## (the minimum salary) to glory_contract_max (glory_contract_max_salary GC a
## season or more).
## Individual awards pay glory_award each (no awards exist yet).
## game pays exactly what a high school game pays in recruiting points (the
## rec_* values above; the conference championship counts as a playoff win, the
## league championship as the championship). glory_playoff_win,
## glory_conference_title and glory_league_title are no longer used per game. A contract pays each pro season from glory_contract_min
## (the minimum salary) to glory_contract_max (glory_contract_max_salary or more).
## Individual awards pay glory_award each, at every stage, in that stage's
## points: Kicker of the Week, Pro Bowl, All-Pro, the Game Ball and the season
## honors in the Trophy Room (All-Region, All-State, All-Conference,
## All-American, Golden Boot, All-Star, First-Team All-Pro, Kicker of the Year).
@export var glory_playoff_win: float = 5.0
@export var glory_conference_title: float = 10.0
@export var glory_league_title: float = 15.0
@export var glory_contract_min: float = 15.0
@export var glory_contract_max: float = 50.0
@export var glory_contract_max_salary: int = 180
@export var glory_award: float = 5.0
## Awards (pros; Progression.game_awards / season_awards). Kicker of the Week:
## a game with no missed field goal or extra point and at least kotw_min_fg made
## field goals, or a made field goal of kotw_long+ yards, or a made game winner.
## Pro Bowl: a season at pro_bowl_pct+ field goal % on pro_bowl_min_att+
## attempts. All-Pro: all_pro_pct+ on all_pro_min_att+ attempts and a make of
## all_pro_long+ yards (an All-Pro is a Pro Bowler too).
@export var kotw_min_fg: int = 3
@export var kotw_long: int = 50
@export var pro_bowl_pct: float = 0.90
@export var pro_bowl_min_att: int = 20
@export var all_pro_pct: float = 0.95
@export var all_pro_min_att: int = 25
@export var all_pro_long: int = 50
@export var overall_milestone_last: int = 100
@export var overall_milestone_step: int = 5

@export_group("Draft")
## Draft points (0 and up, no cap; x15 the old 0-100 scale) gained each college season, times the school's exposure:
## season_weight * (base + fg_pct * (FG% - 70) + long * yards past 40 +
## record * (wins - losses) + leg * ((Power + Accuracy) / 2 - draft_leg_from)),
## plus choices ("draft" in the data) and trait bonuses.
@export var draft_season_weights: PackedFloat32Array = PackedFloat32Array([0.4, 0.6, 0.9, 1.1])
## (draft_base 155, draft_record 6. 185 / 3 was a stopgap while college teams
## lost nearly every game. After the college strength fix (45-75 within a
## division) 125 put pro at about 62% / drafted 34% with the old recruiting
## values; the recruiting retune (offer bars x0.7, most careers at 2-3 stars)
## sends fewer kickers to high-exposure Top programs, and 165 gave pro 64%,
## drafted 36% with both. 155 after the story session's senior-year gates
## moved drafted to 38%.)
@export var draft_base: float = 155.0
@export var draft_fg_pct: float = 5.25
@export var draft_long: float = 7.5
@export var draft_record: float = 6.0
@export var draft_leg: float = 3.0
## The leg term counts from this (Power + Accuracy) / 2.
@export var draft_leg_from: float = 42.0
## Points per yard of field goal range past draft_range_from.
@export var draft_range: float = 4.5
@export var draft_range_from: float = 44.0

@export_group("Pro Contracts")
## Retention (0-100) at the end of each pro season: 50 + fg_pct * (FG% - ref)
## + long * yards past 45 + clutch * game winners - age * years past 32,
## plus this season's choices ("retention" in the data) and trait bonuses.
## FG% that keeps standing at 50 (neutral); retention_fg_pct points per % above.
## 0.61: 0.6 for the per-stage attribute caps (Leveling), +0.01 for the
## 17-game pro season (longer seasons run a little more accurate).
@export_range(0.5, 1.0) var retention_fg_ref: float = 0.61
@export var retention_fg_pct: float = 1.2
@export var retention_long: float = 0.6
@export var retention_clutch: float = 4.0
@export var retention_age: float = 3.0
## Standing per attribute preserved (Skills, Maintenance) that season, from
## aging_start_age: careful veterans stay in the league.
@export var retention_maintained: float = 3.0
## Points per yard of field goal range past retention_range_from.
@export var retention_range: float = 0.15
@export var retention_range_from: float = 49.0
## Below this you're released (even mid-contract).
@export var release_below: float = 35.0
## At contract end the team re-signs you at this retention or more.
@export var resign_min: float = 50.0

@export_group("Relationships")
## The recurring cast (data/career/people.json). Values are 0..100 and start at
## rel_start. Every effect below is "at 100"; it scales linearly to 0 at 50 and
## flips sign below 50 (at 0 it's the full amount the other way). So a fresh
## career (everyone at 50) plays exactly as without relationships.
@export var rel_start: float = 50.0
## Someone new in a role (a choice's "recast") starts here.
@export var rel_recast_start: float = 55.0
## Each week every value moves this fraction of the way back toward 50.
@export_range(0.0, 0.5) var rel_weekly_drift: float = 0.02
## Head coach: change in pressure sensitivity (negative = calmer kicks).
@export var rel_coach_pressure: float = -0.12
## Head coach: yards added to (at 100) or taken from (at 0) the longest field
## goal he calls.
@export var rel_coach_range_yd: float = 2.0
## Holder: change in aim spread in degrees (negative = cleaner holds).
@export var rel_holder_spread: float = -0.25
## Dad and your little brother: extra Energy recovered every week (each).
@export var rel_family_energy: float = 1.5
## Best friend and someone special: weekly Fun and Social drift (each).
@export var rel_friend_fun: float = 1.0
@export var rel_friend_social: float = 1.0
## Teacher / academic advisor: GPA points added each season.
@export var rel_teacher_gpa: float = 0.08
## Tyler Brooks (once you've met him). Friend side (above 50): pressure
## sensitivity change at 100. Rival side (below 50): extra Glory Cash per
## week at 0 (he pushes you; rel_tyler_rival_growth, the old direct football
## growth, is 0). Each applies only on its own side.
@export var rel_tyler_friend_pressure: float = -0.06
@export var rel_tyler_rival_growth: float = 0.0
@export var rel_tyler_rival_gc: float = 1.0
## Playing against Tyler's team: pressure_add at 0 (bitter rival) and the
## same amount off at 100 (friend). Linear through 50 like the rest.
@export var rel_tyler_game_pressure: float = 0.06
## Recruiting, final high school (or junior college) season only: a coach at
## or above rec_high recommends you (+rel_rec_bonus recruiting points); at or
## below rec_low the coach's lukewarm word costs rel_rec_penalty.
@export var rel_rec_high: float = 70.0
@export var rel_rec_bonus: float = 45.0
@export var rel_rec_low: float = 25.0
@export var rel_rec_penalty: float = 30.0
## A teacher at or above this vouches for you: college GPA minimums are
## checked against your GPA plus rel_teacher_gpa_grace.
@export var rel_teacher_vouch: float = 70.0
@export var rel_teacher_gpa_grace: float = 0.1
## Team standing (your teammates' trust): pressure sensitivity change at 100.
@export var rel_team_pressure: float = -0.08
## The Team: weekly Social drift at 100 (like the best friend), reversed at 0.
@export var rel_team_social: float = 1.0
## Trust (coach recommendation): rel_trust_coach_weight * Coach + the rest * Team.
## Recruiting uses it in the final high school / junior college season (the
## rec_high / rec_low thresholds above); the draft gets up to +/- rel_draft_rec
## points every college season, scaled linearly from 50.
@export_range(0.0, 1.0) var rel_trust_coach_weight: float = 0.7
@export var rel_draft_rec: float = 45.0

## --- Kick results (every field goal and extra point you kick) ---
## Base change to Coach / Team for a miss and for a make, before multipliers.
@export var kick_miss_coach: float = -4.0
@export var kick_miss_team: float = -3.0
@export var kick_make_coach: float = 1.5
@export var kick_make_team: float = 1.0
## Situation: the largest that applies. A game winner is a go-ahead kick in
## the final 2 minutes (the GAME WINNER tag); go-ahead and tying are 4th quarter.
@export var kick_mult_game_winner: float = 3.0
@export var kick_mult_go_ahead: float = 2.0
@export var kick_mult_tying: float = 1.8
@export var kick_mult_close_late: float = 1.6
@export var kick_mult_high_pressure: float = 1.4
@export var kick_mult_q4: float = 1.25
## "Close" for close_late: a 4th-quarter kick with the score within this many points.
@export var kick_close_points: int = 8
## High pressure: situation pressure at or above this.
@export_range(0.0, 1.0) var kick_high_pressure: float = 0.6
## Difficulty. Easy: at most kick_easy_yards, or at most kick_easy_range_frac of
## your range. Edge: within kick_edge_yards of your range.
@export var kick_easy_yards: int = 30
@export_range(0.0, 1.0) var kick_easy_range_frac: float = 0.55
@export var kick_edge_yards: int = 5
@export var kick_easy_miss_mult: float = 1.5
@export var kick_easy_make_mult: float = 0.7
@export var kick_edge_miss_mult: float = 0.5
@export var kick_edge_make_mult: float = 1.5
## Extra points count this much (miss / make).
@export var kick_pat_miss_mult: float = 0.5
@export var kick_pat_make_mult: float = 0.25
## Softening on misses: Resilience (both) and Leadership (Team only), at 100.
@export_range(0.0, 1.0) var kick_resilience_soften: float = 0.25
@export_range(0.0, 1.0) var kick_leadership_soften: float = 0.3
## Recovery: while the coach is below 50, makes count this much more at
## Resilience 100 (0.3 = 30% more), and double while the coach doubts you.
@export var kick_recovery_resilience: float = 0.3
@export var kick_doubt_make_mult: float = 2.0
## --- Bad stretch ---
## Under stretch_pct over your last stretch_window field goals (at least
## stretch_min_att): Coach and Team lose trust, this stage's progress score
## (recruiting / draft / retention) drops, flag coach_lost_faith; then not
## again for stretch_cooldown_weeks.
@export var stretch_window: int = 10
@export var stretch_min_att: int = 8
@export_range(0.0, 1.0) var stretch_pct: float = 0.5
@export var stretch_coach: float = -8.0
@export var stretch_team: float = -3.0
@export var stretch_progress: float = -2.0
@export var stretch_cooldown_weeks: int = 5

## --- Too many misses (coach doubt) ---
## Window: your last kick_window field goal attempts (across games).
## A slump: kick_window_misses or more misses in the window, OR a season FG%
## below kick_season_pct after at least kick_season_min_att attempts.
@export var kick_window: int = 10
@export var kick_window_misses: int = 6
@export_range(0.0, 1.0) var kick_season_pct: float = 0.5
@export var kick_season_min_att: int = 12
## When a slump starts: the coach loses this much, and doubts you for
## doubt_weeks weeks: his longest call drops doubt_range_yd and he goes for
## field goals doubt_fg_chance_mult as often. Doubt ends early once the window
## has at most doubt_clear_misses misses.
@export var kick_slump_coach: float = -5.0
@export var doubt_weeks: int = 3
@export var doubt_range_yd: float = 6.0
@export_range(0.0, 1.0) var doubt_fg_chance_mult: float = 0.75
@export var doubt_clear_misses: int = 2

@export_group("Coach Asks")
## "Coach asks: are you good to kick?" (CoachAsk, Career games only). Every
## number for it is in this block. max_range = today's field goal range
## (KickProfile.fg_range: Power, aging, perks, life stats).
## --- When the coach asks ---
## Near band: dist in [max_range - ask_near_band_yd, max_range].
## Outside band: dist in (max_range, max_range + ask_outside_band_yd], or up to
## max_range + ask_clock_band_yd in the final ask_clock_window_sec of the 2nd
## and 4th quarters. Shorter than the near band: never asks (normal call).
@export var ask_enabled: bool = true
@export var ask_near_band_yd: float = 5.0
@export var ask_outside_band_yd: float = 5.0
@export var ask_clock_band_yd: float = 10.0
@export var ask_clock_window_sec: float = 120.0
## Chance he asks: ask_chance_near_low at the short edge of the near band,
## rising to ask_chance_at_max at max_range; ask_chance_outside beyond it.
## Never twice in one drive. If he doesn't ask, the old rule applies (kick if
## inside his limit, else he waves it off).
@export_range(0.0, 1.0) var ask_chance_near_low: float = 0.2
@export_range(0.0, 1.0) var ask_chance_at_max: float = 0.6
@export_range(0.0, 1.0) var ask_chance_outside: float = 0.85
## Low trust: below ask_trust_low (Coach 0-100) the chance shrinks, down to
## ask_trust_min_mult of itself at trust 0 (he stops asking). At or below
## ask_trust_story after a game: flags coach_stopped_asking and
## coach_lost_faith (story scenes, college / pro).
@export var ask_trust_low: float = 40.0
@export_range(0.0, 1.0) var ask_trust_min_mult: float = 0.15
@export var ask_trust_story: float = 20.0
## --- You said yes (on top of the normal make / miss trust change) ---
@export var ask_make_near: float = 1.0
@export var ask_make_outside: float = 3.0
@export var ask_make_outside_clock: float = 5.0
## A miss after saying yes: ask_miss_base, times each multiplier that applies
## (outside max range, late game = clock rule, already in a slump = coach
## doubt or nerves slump). Keep it clearly larger than the make bonuses.
@export var ask_miss_base: float = -8.0
@export var ask_miss_outside_mult: float = 1.5
@export var ask_miss_clock_mult: float = 1.5
@export var ask_miss_slump_mult: float = 1.4
## --- You said no ---
## Outside max range: ask_decline_outside (0: he asked for a stretch).
## Inside max range: ask_decline_inside, ask_decline_inside_clock late.
@export var ask_decline_outside: float = 0.0
@export var ask_decline_inside: float = -1.5
@export var ask_decline_inside_clock: float = -4.0
## After a no (STUB: GameSim had no 4th-down logic): punt, unless it's the
## 4th quarter's final ask_clock_window_sec and you're behind; then go for it:
## ask_go_convert_chance to convert, then ask_go_td_chance of a touchdown.
@export_range(0.0, 1.0) var ask_go_convert_chance: float = 0.45
@export_range(0.0, 1.0) var ask_go_td_chance: float = 0.5

@export_group("Glory Cash")
## GAME GLORY CASH (GloryCash.game_lines): every game you kick in pays
## one Results line per item, the exact amounts below (not scaled by the
## season's length). Benched, suspended and grades weeks, kick challenges,
## tryouts and practice mode earn none. The balance never goes below 0.
## A field goal made, by distance: under 30 / 30-39 / 40-49 / 50-59 / 60+ yards.
@export var gc_fg_under_30: int = 3
@export var gc_fg_30s: int = 3
@export var gc_fg_40s: int = 4
@export var gc_fg_50s: int = 5
@export var gc_fg_60_plus: int = 6
## An extra point made.
@export var gc_pat_made: int = 1
## A missed kick, field goal or extra point (blocks count). Negative.
@export var gc_miss: int = -5
## Extra on a made kick in overtime, and on a made game-winning kick (a made
## overtime game winner gets both). A missed one costs only gc_miss.
@export var gc_overtime_make: int = 3
@export var gc_game_winner: int = 3
## A perfect game: no misses, at least gc_perfect_min_fg field goals tried.
@export var gc_perfect_game: int = 5
@export var gc_perfect_min_fg: int = 2
## One win line per game: a regular-season win / a postseason win (playoff,
## bowl, conference title game) / winning the bracket's final.
@export var gc_team_win: int = 3
@export var gc_playoff_win: int = 5
@export var gc_championship_win: int = 10
## Breaking a record (RecordBook "record" events: #1 on a list; ties and
## "entered top N" don't count): gc_record a game, at most
## gc_record_max_per_game records counted; and the same at season end
## (records only the final check can set, e.g. FG%).
@export var gc_record: int = 3
@export var gc_record_max_per_game: int = 1
## ... and in practice: every week (game or bye); low Energy costs some.
@export var gc_weekly_practice: int = 1
@export var gc_weekly_practice_tired: int = 0
## End of season: FG% at good_pct+ (at least poor_min_attempts tries) / great_pct+.
@export var gc_good_season: int = 6
@export var gc_great_season: int = 9
@export_range(0.0, 1.0) var gc_good_season_pct: float = 0.8
@export_range(0.0, 1.0) var gc_great_season_pct: float = 0.9
## Offseason training (once between seasons).
@export var gc_offseason: int = 6
## Sideline warmups (game_day.json "glory_cash"): at most this many a game
## day, and this many a season.
@export var gc_warmup_max_per_game: int = 1
@export var gc_warmup_max_per_season: int = 5
## Scenario choices' "glory_cash" are multiplied by this.
@export var gc_scenario_scale: float = 1.0
## Scenario GC is awarded less often: at most this many choices a season pay
## Glory Cash (the offseason counts toward the season after it; kick
## challenge results don't count, their rewards are shown up front). Later
## choices still apply everything else. Lost GC (negative) always applies.
## 0 = no limit.
@export var gc_scenario_awards_per_season: int = 3
## Scenario choices still change football stats directly ("stats": {"football"});
## those changes are multiplied by this (the simulator checks total growth).
@export_range(0.0, 2.0) var scenario_football_scale: float = 0.5
## Scenario choices' "recruiting" and "draft" points are multiplied by these
## (the story graphs give many of them; the simulator checks pro / draft rates).
@export_range(0.0, 2.0) var scenario_recruiting_scale: float = 0.28
@export_range(0.0, 2.0) var scenario_draft_scale: float = 1.0
## Upgrade cost (GloryCash.cost_at), GC to raise an attribute from L to L + 1:
##   ceil(gc_cost_base + gc_cost_scale * (L / 100) ^ gc_cost_exponent)
## Defaults 2 / 28 / 1.6 with the top step 3 from 85: 7 GC at 30, 12 at 50, 18
## at 70, 22 at 80, 27 at 85, 44 at 90, 75 at 99 (dearer low down, where game
## income rose most; steep at the top so a 90% kicker reaches 70 yd rarely).
## The old curve 2 / 36 / 2.6: 4 / 8 / 17 / 23 / 30 / 38.
## Aging maintenance and buying back points lost to exhaustion use this price
## too. (The attribute caps stay in LevelingConfig, res://tuning/leveling.tres.)
@export var gc_cost_base: float = 2.0
@export var gc_cost_scale: float = 28.0
@export_range(1.0, 5.0) var gc_cost_exponent: float = 1.6
## The top of the curve is steeper: from level gc_cost_top_from up, each
## point costs gc_cost_top_step more per level past it
## (+ gc_cost_top_step * (L - gc_cost_top_from + 1)), so an elite kicker's last
## points stay dear and 70 yd stays rare. 0 = off.
@export var gc_cost_top_from: float = 85.0
@export var gc_cost_top_step: float = 3.0
## Perk prices: data/career/perks.json "cost" times this, rounded up (Perks.cost).
@export var perk_cost_mult: float = 1.5
## Saves from before Glory Cash (version < 4) start with this many per
## season played in high school / at college or junior college / in the pros.
@export var gc_migrate_hs_per_season: int = 5
@export var gc_migrate_college: int = 30
@export var gc_migrate_pro: int = 50

@export_group("Benching")
## On thin ice (the warning, shown on the Hub and the Game Day Outlook) at the
## start of a week when the coach doubts you or a bad stretch is still fresh,
## AND trust (Relationships.trust: Coach and Team) is at or below bench_warn_trust.
@export var bench_warn_trust: float = 40.0
## Benched at the end of a game week that STARTED on thin ice (so the warning
## always comes first), if you missed bench_week_misses field goals that week and trust is at
## or below bench_trust afterwards. Never before bench_min_week, and at most
## bench_max_per_season times a season.
@export var bench_trust: float = 35.0
## Field goals you must miss in that game to be benched (a genuinely bad week).
@export var bench_week_misses: int = 2
## ...or just one, when this season's field goal % is below bench_poor_season_pct
## (after at least bench_poor_season_min_att attempts).
@export_range(0.0, 1.0) var bench_poor_season_pct: float = 0.5
@export var bench_poor_season_min_att: int = 8
@export var bench_min_week: int = 3
@export var bench_max_per_season: int = 1
## 1 week on the bench, 2 when trust is at or below bench_long_trust.
@export var bench_long_trust: float = 25.0
## The backup's make chance on field goals, per stage.
@export_range(0.0, 1.0) var backup_make_hs: float = 0.65
@export_range(0.0, 1.0) var backup_make_college: float = 0.72
@export_range(0.0, 1.0) var backup_make_pro: float = 0.8
## When benched: Team standing (less when the backup is Tyler and you're
## friends), Fun (more when he's your rival).
@export var bench_team: float = -2.0
@export var bench_team_friend: float = -1.0
@export var bench_fun: float = -4.0
@export var bench_rival_fun: float = -2.0
## Each benched week: this stage's progress score (recruiting / draft /
## retention); passing the audition refunds this share of it.
@export var bench_progress_per_week: float = -1.5
@export_range(0.0, 1.0) var bench_audition_refund: float = 0.5
## The audition: make audition_need of these (yards; clamped to your range - 1).
@export var audition_distances_hs: PackedInt32Array = PackedInt32Array([30, 33, 35, 37, 40])
@export var audition_distances: PackedInt32Array = PackedInt32Array([35, 38, 40, 42, 45])
@export var audition_need: int = 3
@export_range(0.0, 1.0) var audition_pressure: float = 0.4
@export var audition_wind_max: float = 8.0
## Passing: the job back, plus this much Coach and Team.
@export var audition_coach: float = 5.0
@export var audition_team: float = 3.0
## After this many failed auditions you're reinstated anyway.
@export var audition_max_fails: int = 2

@export_group("Followers")
## Social media followers (Followers). Players only ever see real follower
## counts. Internally every event is worth some "buzz" (also what a scenario
## choice's "followers" field holds), turned into followers by the stage:
## followers gained = buzz x followers_per_buzz (stage) x (1 + Charisma bonus).
@export var followers_per_buzz_hs: float = 15.0
@export var followers_per_buzz_juco: float = 60.0
@export var followers_per_buzz_college: float = 200.0
@export var followers_per_buzz_free_agent: float = 750.0
@export var followers_per_buzz_pro: float = 1500.0
## Gains (not losses) x (1 + this x Charisma / 100).
@export var buzz_charisma_bonus: float = 0.2
## Field goals of yours in a game: a make, a long make (long_make_yards+ or near
## your range, long_make_range_yd), a clutch make, a game winner, a perfect game,
## and a missed game-winning kick (a high-profile miss).
@export var buzz_make: float = 1.0
@export var buzz_long_make: float = 2.0
@export var buzz_clutch_make: float = 2.0
@export var buzz_game_winner: float = 8.0
@export var buzz_perfect_game: float = 3.0
@export var buzz_missed_game_winner: float = -6.0
## End of season: FG% at gc_good_season_pct / gc_great_season_pct.
@export var buzz_good_season: float = 10.0
@export var buzz_great_season: float = 20.0
## Benching: when it starts, each benched week; winning the audition.
@export var buzz_benched: float = -8.0
@export var buzz_bench_week: float = -2.0
@export var buzz_audition_won: float = 5.0
## A scenario choice's "conduct": good / bad / scandal (a scandal also ends
## your brand deals).
@export var buzz_conduct_good: float = 3.0
@export var buzz_conduct_bad: float = -4.0
@export var buzz_conduct_scandal: float = -15.0
## Viral moments: a made game winner, or a make from viral_long_yards+, goes
## viral with this chance (buzz x viral_mult). A missed game winner turns into a
## viral blooper with viral_miss_chance (its loss x viral_miss_mult). Rare.
@export_range(0.0, 1.0) var viral_chance_game_winner: float = 0.25
@export_range(0.0, 1.0) var viral_chance_long: float = 0.2
@export var viral_long_yards: int = 55
@export var viral_mult: float = 4.0
@export_range(0.0, 1.0) var viral_miss_chance: float = 0.06
@export var viral_miss_mult: float = 2.0
## Follower tiers: Local Name, Hometown Hero, Rising Star, Campus Celebrity,
## Verified, Fan Favorite, Household Name (follower counts).
@export var follower_tiers: PackedInt32Array = PackedInt32Array([0, 500, 5000, 25000, 100000, 500000, 2000000])
## A week with at least this much buzz gained: +Fun / +Social ("your phone's
## buzzing"); this much lost: -Fun.
@export var buzz_week_good: float = 12.0
@export var buzz_week_bad: float = -8.0
@export var followers_week_fun: float = 1.0
@export var followers_week_social: float = 1.0
@export var followers_week_bad_fun: float = -2.0
## First time at a tier: Glory Cash (gear sponsors) and Team standing.
@export var tier_up_gc: int = 2
@export var tier_up_team: float = 1.0
## Glory Cash from followers (tiers, brand deals): at most this many a season.
@export var followers_gc_season_cap: int = 5
## End of season: recruiting (high school, junior college) / draft stock
## (college) / standing (pros) + followers_progress_per_tier per tier above
## Hometown Hero, at most followers_progress_cap (before the pros) or
## followers_standing_cap (pros). The simulator found even +0.5 a season of
## recruiting / draft moved the draft rate 4-5 points, so it's off (0) before
## the pros; standing in the pros doesn't change who gets there.
@export var followers_progress_per_tier: float = 0.5
@export var followers_progress_cap: float = 0.0
@export var followers_standing_cap: float = 1.0
## Pro contracts: salary + this per tier, at most followers_salary_cap.
@export_range(0.0, 0.1) var followers_salary_per_tier: float = 0.02
@export_range(0.0, 0.5) var followers_salary_cap: float = 0.1
## Fans are watching: kicks in a close 4th quarter get this much pressure per
## tier above Rising Star, at most fan_pressure_cap (Resilience softens it).
## (Game-winning kicks are already at full pressure.)
@export var fan_pressure_per_tier: float = 0.015
@export var fan_pressure_cap: float = 0.06
## Brand deals (a choice's "deal"): at most this many at once; each costs this
## much Energy a week (photo shoots).
@export var deals_max: int = 2
@export var deal_energy_week: float = -1.0
## Saves from before followers (version < 6) start with: high school base +
## per season played, junior college, college base + per season, pros base +
## per pro season.
@export var followers_migrate_hs: int = 100
@export var followers_migrate_hs_per_season: int = 150
@export var followers_migrate_juco: int = 1000
@export var followers_migrate_college: int = 2500
@export var followers_migrate_college_per_season: int = 4000
@export var followers_migrate_pro: int = 30000
@export var followers_migrate_pro_per_season: int = 40000

@export_group("Fatigue")
## Low Energy hurts (Fatigue). Tired below low_energy_threshold: injury chance
## up to low_energy_injury at Energy 0 (on top of the kick penalty above).
@export_range(0.0, 0.3) var low_energy_injury: float = 0.08
## Exhausted below this at the end of a week: a further temporary penalty
## (exhausted_range_yd, exhausted_spread) and the "Running on empty" warning.
@export var exhausted_energy: float = 20.0
@export var exhausted_range_yd: float = 2.0
@export var exhausted_spread: float = 0.5
## The second exhausted week in a row (after the warning) and every one after:
## this much Power and Toughness lost, at most fatigue_loss_season_cap times a season.
@export var fatigue_loss_points: float = 1.0
@export var fatigue_loss_season_cap: int = 3
## Weekly practice intensity (Hub): light / hard Energy change, hard's extra
## Glory Cash and injury chance (light gives no practice Glory Cash).
@export var practice_light_energy: float = 6.0
@export var practice_hard_energy: float = -6.0
@export var practice_hard_gc: int = 1
@export_range(0.0, 0.1) var practice_hard_injury: float = 0.01
## Good habits: good_habits_weeks weeks in a row ending at good_habits_energy+
## Energy pay good_habits_gc, at most good_habits_season_cap times a season.
@export var good_habits_energy: float = 70.0
@export var good_habits_weeks: int = 3
@export var good_habits_gc: int = 1
@export var good_habits_season_cap: int = 3

@export_group("Currency")
## No dollars: Glory Cash is the only currency. Old saves' dollar contracts are
## divided by this (save version 18; $750K, the old league minimum, = 45 GC),
## the rate tools/convert_money_to_gc.py used for scenario money.
@export var dollars_per_gc: int = 16667

@export_group("Lifestyle")
## The Glory Cash lifestyle shop (Lifestyle, Shop screen): vehicles, homes,
## add-ons, investments and staff bought with Glory Cash. Items (price,
## upkeep, income, staff cost, effects, S / M / L sizes): data/shop/items.json,
## built by tools/shop/make_items.py at the game's real economy (the design's
## numbers x 0.45 for players earning ~67 GC a season, not the 150 the design
## assumed, then x 5 so items feel like real purchases: x 2.25 in all).
## Every amount below that is Glory Cash is already at that scale.
@export var lifestyle_items_path: String = "res://data/shop/items.json"
## PRO SALARY: the contract's pay in Glory Cash (data/career/progression.json
## "contracts": the league minimum 45 a season, a round-1 rookie 155, re-signs
## 48 + 2.4 per standing point past 50), paid at the season end (Income &
## Expenses), on top of what games pay. The signing bonus, paid when a contract
## is signed, comes by tier: below ls_mid_deal_salary GC a season = camp /
## minimum deal (none); from ls_top_deal_salary = top deal.
@export var ls_bonus_mid_deal: int = 70
@export var ls_bonus_top_deal: int = 140
@export var ls_mid_deal_salary: int = 60
@export var ls_top_deal_salary: int = 120
## Selling back: share of the price paid. Investments that are failing (a
## failed season on record) sell for ls_sell_failing. Staff are let go for free.
@export_range(0.0, 1.0) var ls_sell_vehicle: float = 0.5
@export_range(0.0, 1.0) var ls_sell_home: float = 0.8
@export_range(0.0, 1.0) var ls_sell_addon: float = 0.5
@export_range(0.0, 1.0) var ls_sell_investment: float = 0.6
@export_range(0.0, 1.0) var ls_sell_failing: float = 0.3
## Buying the new version of a used item (Golf Cart over Used Golf Cart, ATV
## over Used ATV) trades the used one in for this share of its price.
@export_range(0.0, 1.0) var ls_trade_in: float = 0.5
## Investments owned at once (0 = no cap).
@export var ls_max_businesses: int = 0
## EFFECT SIZES: [Small, Medium, Large] per effect type, sized to each system.
## Energy (per week; the weekly loop settles Energy where recovery + drift
## (10% a week toward 60) meet the game's cost, so +1 a week moves a typical
## week's Energy up ~10 points): the commute (daily driver tiers 1 / 2 / 3, the
## best vehicle only, or a Condo as the primary home), the primary home, a
## recovery room on game weeks, a Luxury SUV after road games.
@export var ls_commute_energy: PackedFloat32Array = PackedFloat32Array([0.3, 0.6, 0.9])
@export var ls_home_energy: PackedFloat32Array = PackedFloat32Array([0.5, 1.0, 1.5])
@export var ls_game_energy: PackedFloat32Array = PackedFloat32Array([0.5, 1.0, 1.5])
@export var ls_road_energy: PackedFloat32Array = PackedFloat32Array([0.5, 1.0, 1.5])
## All lifestyle Energy in one week, at most this much.
@export var ls_energy_week_cap: float = 3.0
## Life stats (Fun, Social, Health per week) and morale (Fun per week), each
## stat at most ls_life_week_cap a week from lifestyle.
@export var ls_life: PackedFloat32Array = PackedFloat32Array([0.3, 0.6, 1.0])
@export var ls_morale: PackedFloat32Array = PackedFloat32Array([0.4, 0.8, 1.2])
@export var ls_life_week_cap: float = 1.5
## Offseason (once, when the next season starts): recovery (Energy and
## Health) and morale (Fun). The offseason already moves life stats halfway
## back to 70.
@export var ls_offseason_recovery: PackedFloat32Array = PackedFloat32Array([4.0, 7.0, 10.0])
@export var ls_offseason_morale: PackedFloat32Array = PackedFloat32Array([3.0, 5.0, 8.0])
## Followers: buzz a season (Followers: buzz x the stage's followers per buzz;
## a good season is 10, a great one 20). "Flex" items stack with diminishing
## returns: the biggest counts fully, each next one x ls_flex_falloff more.
## Steady growth (a podcast studio) doesn't count as flex.
@export var ls_followers: PackedFloat32Array = PackedFloat32Array([3.0, 6.0, 10.0])
@export var ls_follower_growth: PackedFloat32Array = PackedFloat32Array([2.0, 4.0, 7.0])
@export_range(0.0, 1.0) var ls_flex_falloff: float = 0.5
## Reputation has no number of its own: it is the stage's standing. Pros:
## retention points a season (release below 35, re-signed from 50; a
## preserved attribute is worth 3). Before the pros: x ls_rep_before_pro, in
## recruiting / draft points (x10 / x15, CareerData.progress_unit). Flex
## stacking as followers; at most ls_rep_season_cap a season.
@export var ls_reputation: PackedFloat32Array = PackedFloat32Array([0.5, 1.0, 1.5])
@export var ls_rep_season_cap: float = 2.5
@export_range(0.0, 1.0) var ls_rep_before_pro: float = 0.5
## Reputation hits from lifestyle events (and unpaid bills), same units.
@export var ls_rep_hit: PackedFloat32Array = PackedFloat32Array([1.0, 2.0, 4.0])
## In a slump (coach doubt or a nerves slump) a Lambo makes reputation hits
## this much bigger; a Charity Foundation makes scandal hits (lifestyle events
## and character concerns' standing penalty) this much smaller.
@export var ls_slump_rep_mult: float = 1.5
@export_range(0.0, 1.0) var ls_charity_shield: float = 0.5
## Relationships: family and friends (Dad, Little Brother, Best Friend,
## Someone Special; 0-100, drifting 2% a week toward 50) gain this a week; the
## primary home keeps them from falling below a floor.
@export var ls_relationships: PackedFloat32Array = PackedFloat32Array([0.25, 0.5, 0.8])
@export var ls_rel_floor: PackedFloat32Array = PackedFloat32Array([40.0, 45.0, 50.0])
## Event hits to the coach (trust) and to family (relationships), points.
@export var ls_trust_hit: PackedFloat32Array = PackedFloat32Array([2.0, 4.0, 6.0])
@export var ls_rel_hit: PackedFloat32Array = PackedFloat32Array([2.0, 4.0, 6.0])
## Aging (Aging.decline): each source slows the decline by this share (all
## four attributes; "aging_accuracy" Accuracy only), at most ls_aging_cap in all.
@export var ls_aging: PackedFloat32Array = PackedFloat32Array([0.08, 0.12, 0.18])
@export_range(0.0, 1.0) var ls_aging_cap: float = 0.3
## Practice-week gains: extra practice Glory Cash a week (normal practice
## pays 1; season-length scaled like practice).
@export var ls_practice: PackedFloat32Array = PackedFloat32Array([0.15, 0.3, 0.5])
## Kicking Coach: attribute upgrades cost this much less (maintenance doesn't).
@export_range(0.0, 0.5) var ls_coach_discount: float = 0.1
## Sports Psychologist: a nerves slump needs this many fewer clean kicks to
## end, coach doubt lasts this many fewer weeks, and a missed kick after
## telling the coach "I'm good" costs this share less trust.
@export var ls_psych_slump_clean: int = 1
@export var ls_psych_doubt_weeks: int = 1
@export_range(0.0, 1.0) var ls_psych_ask_soften: float = 0.35
## Recovery Room: the low-Energy and exhausted kick penalties x (1 - this).
@export_range(0.0, 1.0) var ls_fatigue_soften: float = 0.25
## Risk events: chance per season (in-season ones roll each week at
## chance / regular-season weeks, at most once a season per item; offseason
## ones roll once when the next season starts). Key: the risk kind, or
## "item_id:kind" for one item. Event sizes below.
@export var ls_risk_chances: Dictionary = {
	"joyride": 0.1, "joyride_low": 0.05, "offseason_injury": 0.08, "breakdown": 0.05,
	"ticket": 0.12, "arrest": 0.08, "crash": 0.05, "viper:crash": 0.1, "hot_take": 0.15,
	"bar_fight": 0.1, "controversy": 0.15, "skip_workouts": 0.3,
}
## A podcast hot take upsets the coach with this chance (else the press:
## a reputation hit).
@export_range(0.0, 1.0) var ls_hot_take_coach_share: float = 0.5
## Injuries from lifestyle events: minor (offseason) / a crash.
@export var ls_injury_minor_weeks: int = 1
@export var ls_injury_crash_weeks: int = 2
@export_range(0.0, 1.0) var ls_injury_severity: float = 0.3
## An arrest: suspended this many games.
@export var ls_arrest_games: int = 1
## Lake House: skipping offseason workouts costs this much of the offseason
## training Glory Cash. Kicking Camp: this much Energy every offseason.
@export var ls_lake_skip_gc: int = 3
@export var ls_camp_fatigue: float = 4.0
## Restaurant: failure chance a season (higher when reputation is low:
## character concerns, or pro standing under resign_min). A failed season pays
## 0; ls_close_after_fails in a row and it closes (sold at ls_sell_failing).
@export_range(0.0, 1.0) var ls_restaurant_fail: float = 0.12
@export_range(0.0, 1.0) var ls_restaurant_fail_low_rep: float = 0.3
@export var ls_close_after_fails: int = 2
## Clothing Line: income from its income_range low to high as followers go
## from ls_clothing_followers_lo to ls_clothing_followers_hi (log scale);
## with low reputation it flops: income x ls_clothing_flop_mult.
@export var ls_clothing_followers_lo: int = 25000
@export var ls_clothing_followers_hi: int = 2000000
@export_range(0.0, 1.0) var ls_clothing_flop_mult: float = 0.1
## Motorsports Team: each season's race result (Glory Cash) is one of these,
## by weight (mean ~+550: losing seasons happen, the average is positive). The
## top result wins the team championship trophy.
@export var ls_motorsports_results: PackedInt32Array = PackedInt32Array([-450, 0, 340, 900, 1600, 2300])
@export var ls_motorsports_weights: PackedFloat32Array = PackedFloat32Array([0.2, 0.15, 0.25, 0.2, 0.12, 0.08])
## Charity Foundation: the community award (trophy) each pro season with this
## chance (a clean record needed). Professional Podcast Studio: a sponsor deal
## offer each season with this chance (Followers brand deals, ls_endorsement_gc
## a week for a season); with no room for another deal, ls_endorsement_income
## Glory Cash instead.
@export_range(0.0, 1.0) var ls_community_award_chance: float = 0.35
@export_range(0.0, 1.0) var ls_endorsement_chance: float = 0.5
@export var ls_endorsement_gc: float = 1.0
## Seasons a sponsor deal lasts (counted down at each new season, so 2 = the
## next season).
@export var ls_endorsement_seasons: int = 2
@export var ls_endorsement_income: int = 90
## Trophy Room display (the primary home): earned trophies on show with no
## home / Tiny / Starter / Condo (a small shelf) and an Upper Class Home (a
## medium room); a Mansion shows them all, with the x2 / x3 counts. The rest
## wait in storage. Off: every trophy on show with counts.
@export var ls_trophy_room_limits: bool = true
@export var ls_trophy_shelf_small: int = 6
@export var ls_trophy_shelf_medium: int = 12

@export_group("Hall of Fame")
## The Hall of Fame vote at retirement (scripts/career/hall_of_fame.gd): the pro
## stat lines below plus every Glory Point of the career (high school on). The
## tier bars are on that total. Glory Points only add up, so every pro bar
## sits above the draft's 1st-round bar (progression.json "draft"; a test
## checks it). Every tier takes 15+ pro seasons: in the balance simulator no
## career under 15 seasons scored over 4,970; the earliest to reach the Ring
## of Honor played 18, the Hall of Fame 21 (9% / 8% / 5% / ~1.5% of careers).
@export var hof_per_season: float = 2.5
@export var hof_season_cap: float = 50.0
@export var hof_min_attempts: int = 150
@export var hof_acc_ref: float = 75.0
@export var hof_acc_above: float = 2.5
@export var hof_acc_below: float = 1.0
@export var hof_acc_below_cap: float = 15.0
@export var hof_per_made: float = 0.1
@export var hof_per_game_winner: float = 3.0
@export var hof_clutch_cap: float = 30.0
@export var hof_per_long50: float = 1.0
@export var hof_long50_cap: float = 15.0
@export var hof_long60_bonus: float = 5.0
@export var hof_fame_max: float = 5.0
@export var hof_per_suspension: float = -8.0
@export var hof_concerns: float = -10.0
@export var hof_dismissed: float = -25.0
@export var hof_ring_of_honor: int = 5250
@export var hof_finalist: int = 5750
@export var hof_inducted: int = 6250
@export var hof_first_ballot: int = 6750

@export_group("Stadiums")
## Stadiums (scripts/career/stadiums.gd): the home team's stadium by stage.
## High school always plays at night; these are the night shares elsewhere
## (prime-time games), picked per game from the week so a resume never changes it.
@export_range(0.0, 1.0) var college_night_share: float = 0.25
@export_range(0.0, 1.0) var pro_night_share: float = 0.2
## Strength bands where a team has no capacity: below the first, tier 1; below
## the second, tier 2; else tier 3 (high school and pro; college uses its tier).
@export var stadium_hs_strength: Vector2 = Vector2(50, 62)
@export var stadium_pro_strength: Vector2 = Vector2(60, 67)
## Capacity bands when a team has "capacity" in world.json (it then decides).
@export var stadium_hs_capacity: Vector2 = Vector2(3000, 8000)
@export var stadium_college_capacity: Vector2 = Vector2(30000, 60000)
@export var stadium_pro_capacity: Vector2 = Vector2(62000, 70000)

@export_group("Overtime")
## A tie after four quarters goes to overtime (GameSim), by stage:
##   high school (Kansas plan): each team gets the ball at the opponent's 10
##     (field goals of about ot_hs_fg_yards); rounds until one team leads after
##     both have had it, at most ot_hs_rounds, then it stays a tie.
##   college: alternating possessions at the opponent's 25 (field goals of
##     about ot_college_fg_yards) in rounds 1-2; from round 3 two-point tries
##     only (the kicker sits out); no ties.
##   pro: one ot_pro_minutes period; both teams get the ball unless the first
##     scores a touchdown, then sudden death; field goals from wherever the
##     coach calls them; a tie when time runs out.
## Every overtime kick is high pressure (ot_pressure); a kick that wins the
## game is game_winner_pressure and labeled "OT - GAME WINNER".
@export_range(0.0, 1.0) var ot_pressure: float = 0.9
@export var ot_hs_rounds: int = 4
@export var ot_hs_fg_yards: int = 27
@export_range(0.0, 1.0) var ot_hs_td_chance: float = 0.4
@export var ot_college_fg_yards: int = 42
@export_range(0.0, 1.0) var ot_college_td_chance: float = 0.4
@export_range(0.0, 1.0) var ot_two_point_chance: float = 0.45
@export var ot_pro_minutes: float = 10.0
## A pro overtime possession uses this many seconds of the clock (random in range).
@export var ot_pro_drive_sec_min: float = 90.0
@export var ot_pro_drive_sec_max: float = 180.0
## Chance an overtime possession ends in field goal range (when it isn't a
## touchdown); the rest stall or turn the ball over.
@export_range(0.0, 1.0) var ot_fg_range_chance: float = 0.75

@export_group("Kick Challenges")
## A scenario choice's "kick_challenge" (showcases, camps, combines, kicker
## battles): real kicks in the kick scene (KickChallenge). Distances are
## clamped to your field goal range - 1 (never under challenge_min_yards).
@export var challenge_min_yards: int = 20
## "pressure": low / medium / high (pressure also builds 0.08 a kick).
@export_range(0.0, 1.0) var challenge_pressure_low: float = 0.2
@export_range(0.0, 1.0) var challenge_pressure_medium: float = 0.35
@export_range(0.0, 1.0) var challenge_pressure_high: float = 0.5
## "wind": calm / breezy / windy (max mph; each kick's wind is seeded).
@export var challenge_wind_calm: float = 3.0
@export var challenge_wind_breezy: float = 8.0
@export var challenge_wind_windy: float = 14.0
## Followers (buzz) for a pass when on_pass has no "followers", by kind.
@export var buzz_challenge_showcase: float = 4.0
@export var buzz_challenge_camp: float = 3.0
@export var buzz_challenge_combine: float = 6.0
@export var buzz_challenge_competition: float = 5.0
@export var buzz_challenge_battle: float = 1.0
@export var buzz_challenge_tryout: float = 2.0
## Every kick made: Glory Cash (source "Challenge") and followers (buzz).
@export var gc_perfect_challenge: int = 1
@export var buzz_perfect_challenge: float = 2.0

@export_group("Reputation")
## Story flags from the college "wrong path" (Reputation). character_concerns:
## draft stock added on draft day, and pro standing (retention) in the first
## rep_pro_seasons pro seasons. rebuilt_reputation replaces both (it wins
## when both are set): no draft penalty, a little early standing.
@export var rep_concerns_draft: float = -300.0
@export var rep_rebuilt_draft: float = 0.0
@export var rep_concerns_retention: float = -6.0
@export var rep_rebuilt_retention: float = 2.0
@export var rep_pro_seasons: int = 2
## A choice's suspend_weeks: games sat out (at most this many at once), and
## what a suspended game costs (like sitting out for grades, plus Team).
@export var suspend_max_weeks: int = 3
## In the pros (and free agency) a suspension can be longer: up to a season.
@export var suspend_max_weeks_pro: int = 11
@export var suspend_fun: float = -4.0
@export var suspend_social: float = -2.0
@export var suspend_team: float = -2.0

@export_group("Career End")
## A season is "poor" with an FG% below this (at least poor_min_attempts tries).
@export_range(0.0, 1.0) var poor_fg_pct: float = 0.6
@export var poor_min_attempts: int = 3
## This many poor seasons / failed tryouts in a row, with no offer on the
## table, ends the career.
@export var career_end_poor_streak: int = 4
## Open free-agent tryouts you get in one spell of free agency before your
## playing days are over.
@export var free_agent_attempts: int = 4
## Pro tryouts (training camp, free agent): no field goal longer than your
## range - 1 (as kick challenges do), so an undrafted kicker isn't asked for
## kicks a full swing can't reach. Off = the distances in progression.json.
## (On: the simulator's pro rate 44-51% -> 61-66%, drafted unchanged.)
@export var tryout_clamp_to_range: bool = true
## No age cap: careers end through decline, release or retiring. Older free
## agents get fewer tryouts: the chance a club calls is 1 at fa_age_from and
## drops fa_age_drop a year after (a year with no call uses up one of the
## free_agent_attempts).
@export var fa_age_from: int = 36
@export var fa_age_drop: float = 0.1
## Elite form keeps the door open at any age: when the last season played had
## at least fa_elite_min_attempts field goals at fa_elite_fg or better, the
## call chance never drops below fa_elite_floor.
@export_range(0.0, 1.0) var fa_elite_fg: float = 0.9
@export var fa_elite_min_attempts: int = 20
@export_range(0.0, 1.0) var fa_elite_floor: float = 0.5

@export_group("Goalposts")
## Inner width between the uprights, meters, per stage (used from Stage 5).
## Regulation: 7.11 m (23 ft 4 in) high school, 5.64 m (18 ft 6 in) college/pro.
## Pro is tightened a little on purpose for difficulty.
@export var goal_width_high_school: float = 7.11
@export var goal_width_college: float = 5.64
@export var goal_width_pro: float = 5.3


static var _cached: CareerTuning

@export_group("Overall")
## The player's Overall rating (OverallRating, scripts/career/overall_rating.gd).
## It's computed from the attributes and perks you own, never stored:
##   x  = sum of weight * attribute (overall_attributes / overall_weights,
##        weights normalized to sum 1) + overall_perk_points * n / (n + overall_perk_half)
##   L  = (x - overall_start_score) / (stage scale - overall_start_score)
##   Overall = overall_start + (ceiling - overall_start) * L / (1 + L^N)^(1/N)
## with N = overall_sharpness. The fraction is below 1 for EVERY input, so the
## Overall is always below the stage's ceiling (no clamp). The stage scale is
## not a number here: it's the best weighted score the stage's attribute caps
## (tuning/leveling.tres) allow, + overall_perk_points.
## Game-day things (energy, injuries, weather, brand deals, modifiers) are not
## inputs, so they never change it.
@export var overall_start: float = 35.0
## The weighted attribute score of a new freshman (every attribute starts at
## start_football).
@export var overall_start_score: float = 30.0
## Ceilings: never reached. Junior college uses college's; free agents and
## retired kickers use pro's (retired: the stage they retired from).
@export var overall_ceiling_high_school: float = 55.0
@export var overall_ceiling_college: float = 80.0
## Pro is above 100 so a maxed-out pro (every attribute 100, many perks) can
## just reach Overall 100 (the last Glory Points milestone): about 101 at most.
@export var overall_ceiling_pro: float = 106.0
## Attributes in the blend and their weights (same order). Add an attribute by
## adding its key and a weight (provisional until the kick retune sets them).
@export var overall_attributes: PackedStringArray = PackedStringArray(["power", "accuracy", "resilience", "toughness"])
@export var overall_weights: PackedFloat32Array = PackedFloat32Array([0.35, 0.35, 0.15, 0.15])
## Perks owned add up to overall_perk_points of weighted score (never all of it):
## n perks add overall_perk_points * n / (n + overall_perk_half).
@export var overall_perk_points: float = 4.0
@export var overall_perk_half: float = 4.0
## How late the curve bends toward the ceiling (higher = straighter for longer).
@export_range(1.0, 30.0) var overall_sharpness: float = 10.0
## At a new stage's scale (high school -> college -> pro) the Overall re-rates
## up; 0 = at once (one Hub notice), N = blended over the stage's first N weeks.
@export var overall_rerate_weeks: int = 0

@export_group("Kick Nerves")
## When off-field life goes badly, a crooked swipe costs more: KickNerves
## builds straightness_penalty_mult (1 = normal), which scales ONLY the
## sideways miss of a crooked swipe (KickDifficulty's aim error and hook). A
## straight swipe, power, distance and wind are never affected. Career only.
## mult = 1 + energy + life + decisions (energy and life x slump_amplify in a
## slump) + slump, clamped to [nerves_min_mult, nerves_max_mult].
@export var nerves_min_mult: float = 1.0
@export var nerves_max_mult: float = 2.0
## Energy below this adds up to nerves_energy_max (scales with how far below).
@export var nerves_energy_threshold: float = 40.0
@export var nerves_energy_max: float = 0.25
## Health, Fun and Social below this each add up to nerves_life_max.
@export var nerves_life_threshold: float = 35.0
@export var nerves_life_max: float = 0.12
## Wrong decisions (a choice with conduct "bad" / "scandal", or one that sets a
## negative character flag: character_concerns or dismissed) add this much,
## stored and capped at nerves_decision_cap.
@export var nerves_bad_choice: float = 0.08
@export var nerves_scandal_choice: float = 0.2
@export var nerves_negative_flag: float = 0.1
@export var nerves_decision_cap: float = 0.4
## It fades: every week without a wrong decision takes this much off, and a
## good choice (conduct "good", rebuilt_reputation, or concerns cleared) this much more.
@export var nerves_decision_fade_week: float = 0.04
@export var nerves_good_choice: float = 0.04
## Slump: entered after nerves_slump_misses missed kicks in a row, or when
## the last nerves_slump_window kicks are under nerves_slump_pct made.
@export var nerves_slump_misses: int = 3
@export var nerves_slump_window: int = 8
@export_range(0.0, 1.0) var nerves_slump_pct: float = 0.4
## Out of a slump: nerves_slump_exit_clean straight, made kicks in a row
## (higher than nerves_slump_misses, so you can't bounce in and out). Any miss
## or crooked make starts the count again.
@export var nerves_slump_exit_clean: int = 5
## In a slump: this much extra, eased by nerves_slump_ease per clean kick in
## the current run, never below nerves_slump_floor of it until you're out.
@export var nerves_slump_extra: float = 0.25
@export_range(0.0, 1.0) var nerves_slump_ease: float = 0.12
@export_range(0.0, 1.0) var nerves_slump_floor: float = 0.4
## In a slump, low energy and life stats hit this much harder.
@export var nerves_slump_amplify: float = 1.5
## A kick counts as "straight" if its crooked-swipe penalty is at most this (0..1).
@export_range(0.0, 1.0) var nerves_straight_penalty: float = 0.05
## Status shown to the player: "Shaky" from this multiplier up ("In a slump" always shows).
@export var nerves_shaky_at: float = 1.1


## The tuning resource the game uses (loads the .tres once).
static func get_default() -> CareerTuning:
	if _cached == null:
		var t: Variant = load(DEFAULT_PATH) if ResourceLoader.exists(DEFAULT_PATH) else null
		_cached = t if t is CareerTuning else CareerTuning.new()
	return _cached


## Linear (or curved) blend between an "at 0" and "at 100" value.
static func blend(at_0: float, at_100: float, stat: float, curve: float = 1.0) -> float:
	var x := clampf(stat / 100.0, 0.0, 1.0)
	return lerpf(at_0, at_100, pow(x, curve))


## 0 above the threshold, rising to 1 at stat 0.
static func lowness(stat: float, threshold: float) -> float:
	if threshold <= 0.0:
		return 0.0
	return clampf((threshold - stat) / threshold, 0.0, 1.0)


func goal_width_for(stage: String) -> float:
	match stage:
		CareerData.STAGE_HIGH_SCHOOL:
			return goal_width_high_school
		CareerData.STAGE_COLLEGE, CareerData.STAGE_JUCO:
			return goal_width_college
	return goal_width_pro


## How much one game or game week counts this season: games_per_season (the
## 10-game high school season the per-game numbers were tuned on) / this
## stage's games. 1 in high school, 10/12 in college, 10/17 in pro. Per-game
## and per-week amounts that add up over a season (Glory Cash from games,
## practice and choices; the win-loss and game-winner terms of the draft and
## pro retention scores) are multiplied by it, so a season is worth the same
## whatever its length.
func season_scale(stage: String) -> float:
	return float(games_per_season) / float(maxi(games_for(stage), 1))


## Weight of a season's FG% (points above / below the reference) in the pro
## retention score: sqrt(games / 10). A 17-game FG% is steadier
## than a 10-game one; this keeps good and bad seasons as common as they were
## (1 in high school, 1.10 in college, 1.30 in pro).
func season_pct_weight(stage: String) -> float:
	return sqrt(1.0 / season_scale(stage))


## A "this season, after at least n attempts" threshold tuned for 10 games,
## for this stage's season: n / season_scale (12 -> 14 in college, 20 in pro).
func season_attempts(n: int, stage: String) -> int:
	return roundi(n / season_scale(stage))


## Regular-season games for a stage (high school 10, college 12, pro 17).
func games_for(stage: String) -> int:
	match stage:
		CareerData.STAGE_COLLEGE:
			return games_per_season_college
		CareerData.STAGE_JUCO:
			return games_per_season_juco
		CareerData.STAGE_PRO, CareerData.STAGE_FREE_AGENT:
			return games_per_season_pro
	return games_per_season
