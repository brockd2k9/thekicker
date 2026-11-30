class_name KickModifiers
extends RefCounted
## The kick code only ever reads these multipliers, never raw player stats.
## Career Mode builds them with KickProfile.build(...).to_kick_modifiers()
## (scripts/career/kick_profile.gd). Practice and Challenge use the neutral
## defaults below (1.0 / 0.0 = no effect).

## Power -> scales the top launch speed.
var power_mult: float = 1.0
## Accuracy -> random aim error (std-dev, degrees) added at release.
var accuracy_spread_deg: float = 0.0
## Resilience -> scales how hard situation pressure hits (wobble + window).
var pressure_sensitivity: float = 1.0
## Accuracy -> scales the time you get to kick after the snap.
var window_mult: float = 1.0
## Accuracy / Energy -> scales the pressure aim wobble.
var wobble_mult: float = 1.0
## Toughness -> scales how hard the wind pushes the ball.
var wind_mult: float = 1.0
## Career nerves (KickNerves: low energy / life stats, bad decisions, a slump)
## -> scales the SIDEWAYS deviation a crooked swipe causes (KickDifficulty's
## extra aim error and hook / slice). A straight swipe has none, so it's
## unaffected. 1.0 = normal (Practice, Challenge).
var straightness_penalty_mult: float = 1.0
## Career kickoff range: yards of carry a full-strength kickoff flick reaches
## (0 = not set: Practice / Challenge). kickoff_mult = kickoff_range_yd /
## KickoffRules' default max_carry_yards, for kickoff code that scales carry
## directly. (The current kickoff reads KickoffRules.max_carry_yards * power_mult;
## CareerGameMode.kickoff_rules_for() sets max_carry so that also lands here.)
var kickoff_range_yd: float = 0.0
var kickoff_mult: float = 1.0
## Weather (rain, snow): above wet_wind_from_mph each mph of wind pushes
## (1 + wet_wind_extra) times harder still (Wind.push_mph). 0 = no extra.
var wet_wind_from_mph: float = 20.0
var wet_wind_extra: float = 0.0
## Weather (Career: rain, snow; WeatherEffects): chance per kick that the
## plant foot slips, and what a slip does: up to slip_aim_deg of aim to a
## random side, a hook / slice in flight (m/s^2) and a share of power lost.
## 0 = never (Practice, Challenge, clear days).
var slip_chance: float = 0.0
var slip_aim_deg: float = 0.0
var slip_hook_accel: float = 0.0
var slip_power_loss: float = 0.0
