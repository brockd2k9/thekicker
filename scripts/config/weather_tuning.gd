class_name WeatherTuning
extends Resource
## Every number for what weather does in a game: the kick (WeatherEffects,
## through KickProfile) and the look (WeatherVisuals). Edit
## res://tuning/weather_tuning.tres in the inspector while play-testing.
## When and where weather happens is data: data/weather_zones.json.
##
## Distance losses are shares of the kicker's max distance today (field goal
## and kickoff range): 0.10 = a 50-yard range becomes 45. Cold and the weather
## stack (added), capped at max_total_distance_loss.
## Aim noise is a random aim error (degrees, standard deviation) added to the
## career's own (independent errors: they add in quadrature).

const PATH := "res://tuning/weather_tuning.tres"

@export_group("Cold")
## At or above this temperature (°F) cold costs nothing.
@export var cold_from_f: float = 50.0
## At or below this temperature the full cold loss applies.
@export var cold_full_at_f: float = 10.0
## Distance lost at cold_full_at_f (the hard ball doesn't travel).
@export_range(0.0, 0.5) var cold_max_distance_loss: float = 0.10
## Shape between the two: 1 = steady (straight line), above 1 = gentle at first.
@export_range(0.3, 3.0) var cold_curve: float = 1.0
## Below freezing a crooked swipe is punished more (scales its sideways miss,
## like KickNerves): this much extra at freezing_f, growing to
## freezing_straightness_max at cold_full_at_f.
@export var freezing_f: float = 32.0
@export_range(0.0, 1.0) var freezing_straightness: float = 0.10
@export_range(0.0, 1.0) var freezing_straightness_max: float = 0.20

@export_group("Rain")
@export_range(0.0, 0.5) var rain_distance_loss: float = 0.03
@export var rain_aim_noise_deg: float = 0.35
## Chance per kick that the plant foot slips (adds a hook / slice).
@export_range(0.0, 1.0) var rain_slip_chance: float = 0.06

@export_group("Light Snow")
@export_range(0.0, 0.5) var light_snow_distance_loss: float = 0.03
@export var light_snow_aim_noise_deg: float = 0.25
@export_range(0.0, 1.0) var light_snow_slip_chance: float = 0.0

@export_group("Medium Snow")
@export_range(0.0, 0.5) var medium_snow_distance_loss: float = 0.07
@export var medium_snow_aim_noise_deg: float = 0.55
@export_range(0.0, 1.0) var medium_snow_slip_chance: float = 0.05

@export_group("Heavy Snow")
@export_range(0.0, 0.5) var heavy_snow_distance_loss: float = 0.12
@export var heavy_snow_aim_noise_deg: float = 0.95
@export_range(0.0, 1.0) var heavy_snow_slip_chance: float = 0.10

@export_group("Total")
## Cold + weather never cost more than this share of max distance: long kicks
## get brutal, never impossible.
@export_range(0.0, 0.6) var max_total_distance_loss: float = 0.20

@export_group("Wind")
## Rain and snow: each mph of wind above wet_wind_from_mph pushes the ball
## (1 + wet_wind_extra) times harder, on top of KickTuning's strong-wind
## curve (a wet, heavy ball in a gale).
@export var wet_wind_from_mph: float = 20.0
@export var wet_wind_extra: float = 0.5

@export_group("Slip")
## A slip pushes the kick sideways (random side): this many degrees of aim
## (times 0.5-1.0) plus a hook / slice in flight (m/s^2), and costs power.
@export var slip_aim_deg: float = 3.0
@export var slip_hook_accel: float = 0.8
@export_range(0.0, 0.5) var slip_power_loss: float = 0.05

@export_group("Visuals")
## Particles at full intensity (heavy snow / hard rain), per preset.
@export var particles_high: int = 2400
@export var particles_low: int = 800
## Intensity 0..1 per type (scales particle count, fog, overcast).
@export_range(0.0, 1.0) var rain_intensity: float = 0.7
@export_range(0.0, 1.0) var light_snow_intensity: float = 0.3
@export_range(0.0, 1.0) var medium_snow_intensity: float = 0.6
@export_range(0.0, 1.0) var heavy_snow_intensity: float = 1.0
## Overcast: how much the sun / stadium light dims and the sky greys (0..1).
@export_range(0.0, 1.0) var overcast_dim: float = 0.35
## Heavy snow fog (visual only: the uprights fade a little). Exponential fog
## density at full intensity.
@export var heavy_snow_fog_density: float = 0.022
@export var snow_fog_color: Color = Color(0.68, 0.7, 0.75)
## Snow on the field: cover at the end of a game (0..1), medium / heavy snow.
## It builds from 0 at kickoff with the game clock.
@export_range(0.0, 1.0) var medium_snow_cover: float = 0.45
@export_range(0.0, 1.0) var heavy_snow_cover: float = 0.85
## Visible breath below this temperature (°F).
@export var breath_below_f: float = 35.0


static var _default: WeatherTuning


static func get_default() -> WeatherTuning:
	if _default == null:
		var r: Variant = load(PATH) if ResourceLoader.exists(PATH) else null
		_default = r if r is WeatherTuning else WeatherTuning.new()
	return _default


## distance_loss / aim_noise_deg / slip_chance / intensity for a weather type.
func for_type(type: String) -> Dictionary:
	match type:
		WeatherRoll.RAIN:
			return {"distance_loss": rain_distance_loss, "aim_noise_deg": rain_aim_noise_deg,
				"slip_chance": rain_slip_chance, "intensity": rain_intensity}
		WeatherRoll.LIGHT_SNOW:
			return {"distance_loss": light_snow_distance_loss, "aim_noise_deg": light_snow_aim_noise_deg,
				"slip_chance": light_snow_slip_chance, "intensity": light_snow_intensity}
		WeatherRoll.MEDIUM_SNOW:
			return {"distance_loss": medium_snow_distance_loss, "aim_noise_deg": medium_snow_aim_noise_deg,
				"slip_chance": medium_snow_slip_chance, "intensity": medium_snow_intensity}
		WeatherRoll.HEAVY_SNOW:
			return {"distance_loss": heavy_snow_distance_loss, "aim_noise_deg": heavy_snow_aim_noise_deg,
				"slip_chance": heavy_snow_slip_chance, "intensity": heavy_snow_intensity}
	return {"distance_loss": 0.0, "aim_noise_deg": 0.0, "slip_chance": 0.0, "intensity": 0.0}
