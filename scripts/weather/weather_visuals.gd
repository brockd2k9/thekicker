class_name WeatherVisuals
extends Node3D
## The weather you see in the kick scene (visual only, never touches the
## kick): rain or snow falling around the camera (GPUParticles3D, sized by the
## weather's intensity and the graphics preset), snow building up on the
## field as the game goes on (the field shader's snow_cover), and breath in
## the cold. The light and fog are StageLook's (it reads the same weather).
## Numbers: WeatherTuning "Visuals". Graphics option: Weather Effects
## (VisualQuality.WEATHER): off = no particles or breath (snow on the field
## stays: it costs nothing).
##
## field_goal_game.gd adds it in _ready() when set_look() was given a weather.

## The particles fill a box around the camera, a little ahead of it.
const BOX_CENTER := Vector3(0.0, 2.0, -9.0)
const BOX_EXTENTS := Vector3(4.5, 5.0, 9.0)
## Where breath shows: the holder's face (FieldBuilder.HOLDER_POS, kneeling).
const BREATH_AT := Vector3(-0.62, 1.02, 0.3)

var weather: Dictionary = {}
## 0 at kickoff, 1 at the final whistle (snow cover builds with it).
var game_progress: float = 0.0
## Signed crosswind (mph, + = toward +X): the rain slants, the snow drifts.
var wind_mph: float = 0.0

var precipitation: GPUParticles3D
var breath: GPUParticles3D
## Snow cover set on the field (for tests / the debug readout).
var snow_cover: float = 0.0

var _t: WeatherTuning


## Builds everything. cam: the node the falling particles follow (the kick
## camera); field: the FieldBuilder (snow cover).
func build(cam: Node3D, field: FieldBuilder, q: VisualQuality = null) -> void:
	_t = WeatherTuning.get_default()
	var quality := q if q != null else VisualQuality.active()
	var type := str(weather.get("type", WeatherRoll.CLEAR))
	var indoors := WeatherRoll.indoors(weather) or weather.is_empty()
	var k := StageLook.weather_intensity(weather, _t)
	# Snow on the field: medium and heavy snow, more as the game goes on.
	if not indoors and type in [WeatherRoll.MEDIUM_SNOW, WeatherRoll.HEAVY_SNOW]:
		var full := _t.heavy_snow_cover if type == WeatherRoll.HEAVY_SNOW else _t.medium_snow_cover
		snow_cover = full * clampf(game_progress, 0.0, 1.0)
		field.set_snow_cover(snow_cover)
	if not quality.enabled(VisualQuality.WEATHER):
		return
	if k > 0.0 and cam != null:
		var top := _t.particles_high if quality.is_high() else _t.particles_low
		precipitation = _make_precipitation(type, maxi(roundi(top * k), 8))
		cam.add_child(precipitation)
		# The camera takes its place after this frame: warm the particles up
		# there (preprocess), not wherever the camera started.
		precipitation.restart.call_deferred()
	if not indoors and float(weather.get("temp_f", 60)) < _t.breath_below_f and str(weather.get("zone", "")) != "":
		breath = _make_breath()
		add_child(breath)


func _make_precipitation(type: String, amount: int) -> GPUParticles3D:
	var rain := type == WeatherRoll.RAIN
	var p := GPUParticles3D.new()
	p.name = "Rain" if rain else "Snow"
	p.amount = amount
	p.local_coords = false  # once falling, a drop stays put as the camera moves
	p.position = BOX_CENTER
	p.lifetime = 0.9 if rain else 6.0
	p.preprocess = p.lifetime  # already falling when the scene opens
	p.visibility_aabb = AABB(-BOX_EXTENTS * 2.0, BOX_EXTENTS * 4.0)
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = BOX_EXTENTS
	m.direction = Vector3(0.0, -1.0, 0.0)
	var drift := clampf(wind_mph, -55.0, 55.0)  # a blizzard blows sideways
	if rain:
		m.spread = 4.0
		m.initial_velocity_min = 14.0
		m.initial_velocity_max = 18.0
		m.gravity = Vector3(drift * 0.35, -12.0, 0.0)
		m.particle_flag_align_y = true  # streaks along the fall
	else:
		m.spread = 35.0
		m.initial_velocity_min = 0.3
		m.initial_velocity_max = 0.9
		m.gravity = Vector3(drift * 0.06, -1.1 - 0.5 * StageLook.weather_intensity(weather, _t), 0.0)
		m.damping_min = 0.2
		m.damping_max = 0.6
		m.scale_min = 0.6
		m.scale_max = 1.4
	p.process_material = m
	var q := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.disable_receive_shadows = true
	if rain:
		q.size = Vector2(0.025, 0.7)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		mat.albedo_color = Color(0.85, 0.88, 0.96, 0.45)
	else:
		q.size = Vector2(0.18, 0.18)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		mat.albedo_texture = _dot()
	q.material = mat
	p.draw_pass_1 = q
	return p


## A few soft puffs from the holder's face: cheap (a handful of particles).
func _make_breath() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "Breath"
	p.amount = 5
	p.lifetime = 1.5
	p.preprocess = 1.0
	p.position = BREATH_AT
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(1.0, 0.15, -0.2)
	m.spread = 18.0
	m.initial_velocity_min = 0.25
	m.initial_velocity_max = 0.45
	m.gravity = Vector3(0.0, 0.05, 0.0)
	m.damping_min = 0.3
	m.damping_max = 0.5
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.0))
	var sc := CurveTexture.new()
	sc.curve = grow
	m.scale_curve = sc
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.35))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.22)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _dot()
	q.material = mat
	p.draw_pass_1 = q
	return p


static var _dot_tex: Texture2D


## A soft white dot (snowflakes, breath), made once.
static func _dot() -> Texture2D:
	if _dot_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 32
		t.height = 32
		_dot_tex = t
	return _dot_tex
