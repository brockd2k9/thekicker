class_name LevelingConfig
extends Resource
## The per-stage attribute caps in Career Mode. Edit res://tuning/leveling.tres
## in the Inspector (or the defaults here). Read through Leveling.config().
## (The skill point cost curve is in CareerTuning "Skill Points",
## res://tuning/career_tuning.tres.)
##
## Attribute average = the average of the four football attributes (Power,
## Accuracy, Resilience, Toughness), see Leveling.overall().
## The caps are hard limits, enforced everywhere attributes rise (skill point
## upgrades and every CareerStats change) and again when a stage ends.

@export_group("Attribute Max")
## No attribute goes past this in any stage.
@export var attribute_max: float = 100.0

@export_group("Stage Caps")
## Highest attribute average (average of the four football attributes) and highest
## single attribute allowed in each stage. Leaving high school above
## hs_overall_cap is impossible (the guarantee the tests check).
@export var hs_overall_cap: float = 55.0
@export var hs_attribute_cap: float = 65.0
## Junior college is a short college detour: it uses the college caps.
@export var college_overall_cap: float = 78.0
@export var college_attribute_cap: float = 88.0
@export var pro_overall_cap: float = 100.0
@export var pro_attribute_cap: float = 100.0

@export_group("Old Saves")
## When a loaded career is over its stage's caps (saves from before these caps),
## attributes are lowered to fit and the skill points those points would cost
## now are refunded, times this (1 = full refund, 0 = none).
@export_range(0.0, 1.0) var clamp_refund_mult: float = 1.0
