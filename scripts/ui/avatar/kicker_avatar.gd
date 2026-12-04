class_name KickerAvatar
extends Control
## The kicker's portrait: ONE component every screen uses, so a change to the
## look shows up everywhere. Drawn from vectors (no image files), in layers on
## a fixed 512 x 640 canvas that scales to the control:
##
##   card, shadow, hair (back), body, jersey, neck, face, eyes, eyebrows,
##   nose + mouth, facial hair, hair, eye black, headband, helmet, finish
##
## Skin, hair and jersey are painted as shades of ONE tint each (_skin(v),
## _hair(v), the kit colors), so the same shapes serve every skin tone, hair
## color and team. The jersey wears the player's CURRENT team colors, number
## and logo (TeamKit.from_colors, TeamLogos).
##
## Two framings: PORTRAIT (head and shoulders on a card, 4:5) and BADGE (a
## square crop of the face, for rows and small spots).
##
##   var a := KickerAvatar.for_career(career.data, KickerAvatar.Framing.PORTRAIT, 150)
##   var b := KickerAvatar.create(look, team, 7, "college", KickerAvatar.Framing.BADGE, 72)
##
## The look is a dictionary (see DEFAULT_LOOK). Saves hold {skin, hair} as
## indexes into data/career/world.json "appearance"; every other key falls
## back to its default until the creator screen sets it.

enum Framing { PORTRAIT, BADGE }

## The drawing canvas. Every coordinate below is in these units.
const CANVAS := Vector2(512, 640)
## The square of the canvas a badge shows (the face and the collar).
const BADGE_REGION := Rect2(91, 62, 330, 330)
const CX := 256.0

## Layers, back to front (each is _layer_<name>).
const LAYERS: Array[String] = ["card", "shadow", "hair_back", "body", "jersey", "neck", "face", "eyes",
	"brows", "nose_mouth", "facial_hair", "hair", "eye_black", "headband", "helmet", "rim_light", "vignette"]
## Layers drawn in card space; the rest are the figure, which is drawn larger
## (FIGURE_SCALE, from the bottom center) so the head fills the card.
const CARD_LAYERS: Array[String] = ["card", "vignette"]
const FIGURE_SCALE := 1.10

const FACES: Array[String] = ["oval", "square", "round", "long"]
const EYES: Array[String] = ["standard", "narrow", "wide"]
const BROWS: Array[String] = ["straight", "arched", "heavy"]
const NOSES: Array[String] = ["standard", "narrow", "broad"]
const MOUTHS: Array[String] = ["neutral", "smile", "firm"]
const HAIR_STYLES: Array[String] = ["short", "buzz", "bald", "fade", "curly", "afro", "long", "side_part"]
const FACIAL_HAIR: Array[String] = ["none", "stubble", "mustache", "goatee", "beard"]
const BUILDS: Array[String] = ["average", "slim", "strong"]
const EYE_COLORS: Array[String] = ["#4a2f1b", "#2e1c10", "#3f6e8c", "#5b7d4a", "#7d8a94", "#8a5a2b"]

## Every key a look can hold. skin / hair: an index into the world.json
## lists, or a color ("#c68642" or a Color).
const DEFAULT_LOOK := {
	"skin": 1, "hair": 0, "face": "oval", "eyes": "standard", "eye_color": 0, "brows": "straight",
	"nose": "standard", "mouth": "neutral", "hair_style": "short", "facial_hair": "none",
	"build": "average", "eye_black": false, "headband": false, "helmet": false,
}

const _FALLBACK_SKIN := "#e0ac7e"
const _FALLBACK_HAIR := "#2b1d0e"

## PORTRAIT or BADGE. Set before the first draw, or call set_framing().
@export var framing: Framing = Framing.PORTRAIT

var _look: Dictionary = DEFAULT_LOOK.duplicate()
var _team: Dictionary = {}
var _number := 0
var _level := ""
var _skin_c := Color(_FALLBACK_SKIN)
var _hair_c := Color(_FALLBACK_HAIR)
var _eye_c := Color(EYE_COLORS[0])
var _kit: TeamKit = TeamKit.from_colors(Brand.INK_3, Brand.WHITE)
var _primary: Color = Brand.INK_3
var _secondary: Color = Brand.WHITE
var _logo: Texture2D


## An avatar for a look, a team dictionary (colors, logo), a jersey number and
## the level ("high_school", "college", "pro": which logo folder). width: the
## control's width in px (a portrait is 4:5, a badge square).
static func create(look: Dictionary, team: Dictionary, number: int, level := "",
		framing_: Framing = Framing.PORTRAIT, width := 160.0) -> KickerAvatar:
	var a := KickerAvatar.new()
	a.framing = framing_
	a.set_width(width)
	a.setup(look, team, number, level)
	return a


## The avatar of a career's player, in the current team's jersey.
static func for_career(c: CareerData, framing_: Framing = Framing.PORTRAIT, width := 160.0) -> KickerAvatar:
	return create(c.player.get("appearance", {}), c.team, int(c.player.get("number", 0)), c.stage,
		framing_, width)


## A look with every key filled in (unknown values fall back to the default).
static func normalize(look: Dictionary) -> Dictionary:
	var out := DEFAULT_LOOK.duplicate()
	for k in look:
		if out.has(k):
			out[k] = look[k]
	for pair in [["face", FACES], ["eyes", EYES], ["brows", BROWS], ["nose", NOSES], ["mouth", MOUTHS],
			["hair_style", HAIR_STYLES], ["facial_hair", FACIAL_HAIR], ["build", BUILDS]]:
		var options: Array[String] = pair[1]
		var v: Variant = out[pair[0]]
		if v is int or v is float:  # an index works too
			out[pair[0]] = options[clampi(int(v), 0, options.size() - 1)]
		elif not (str(v) in options):
			out[pair[0]] = DEFAULT_LOOK[pair[0]]
	for k in ["eye_black", "headband", "helmet"]:
		out[k] = bool(out[k])
	return out


## The color for a look's skin / hair value: an index into the world.json
## list, a "#rrggbb" string or a Color.
static func look_color(value: Variant, list_key: String, fallback: String) -> Color:
	if value is Color:
		return value
	if value is String:
		return Color.from_string(value, Color(fallback))
	var list: Array = CareerContent.world().get("appearance", {}).get(list_key, [fallback])
	if list.is_empty():
		return Color(fallback)
	return Color.from_string(str(list[clampi(int(value), 0, list.size() - 1)]), Color(fallback))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if custom_minimum_size == Vector2.ZERO:
		set_width(160.0)


## Who to draw. Safe to call again (a new team, a new number, a new look).
func setup(look: Dictionary, team: Dictionary, number: int, level := "") -> void:
	_look = normalize(look)
	_team = team
	_number = number
	_level = level
	_skin_c = look_color(_look["skin"], "skin", _FALLBACK_SKIN)
	_hair_c = look_color(_look["hair"], "hair", _FALLBACK_HAIR)
	_eye_c = Color(EYE_COLORS[clampi(int(_look["eye_color"]), 0, EYE_COLORS.size() - 1)])
	var cols: Array = team.get("colors", [])
	_primary = Color.from_string(str(cols[0]) if cols.size() > 0 else "", Brand.INK_3)
	_secondary = Color.from_string(str(cols[1]) if cols.size() > 1 else "", Brand.WHITE)
	_kit = TeamKit.from_colors(_primary, _secondary)
	_logo = TeamLogos.for_team(team, level) if not team.is_empty() else null
	queue_redraw()


## Change one key of the look ("hair_style", "skin", ...).
func set_look_value(key: String, value: Variant) -> void:
	var l := _look.duplicate()
	l[key] = value
	setup(l, _team, _number, _level)


func look() -> Dictionary:
	return _look.duplicate()


func set_framing(f: Framing) -> void:
	framing = f
	set_width(custom_minimum_size.x)
	queue_redraw()


## The control's width in px; the height follows the framing.
func set_width(w: float) -> void:
	custom_minimum_size = Vector2(w, w if framing == Framing.BADGE else w * CANVAS.y / CANVAS.x)


func _draw() -> void:
	var region := BADGE_REGION if framing == Framing.BADGE else Rect2(Vector2.ZERO, CANVAS)
	var s := minf(size.x / region.size.x, size.y / region.size.y)
	var offset := (size - region.size * s) * 0.5 - region.position * s
	# The figure grows from the bottom center of the canvas.
	var fig := s * FIGURE_SCALE
	var fig_offset := offset + Vector2(CX, CANVAS.y) * (s - fig)
	for layer in LAYERS:
		if layer in CARD_LAYERS:
			draw_set_transform(offset, 0.0, Vector2(s, s))
		else:
			draw_set_transform(fig_offset, 0.0, Vector2(fig, fig))
		call("_layer_" + layer)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_frame()


# --- layers ---------------------------------------------------------------------------

## The card: ink, a glow of the team color behind the head, speed lines, the
## team logo in the corner.
func _layer_card() -> void:
	var accent := Brand.team_accent(_primary)
	_quad_v(Rect2(Vector2.ZERO, CANVAS), Brand.INK_3, Brand.INK_0)
	_radial(Vector2(CX, 300), 330, Color(accent, 0.55), Color(accent, 0.0))
	_radial(Vector2(CX, 250), 170, Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.0))
	var x := -CANVAS.y
	while x < CANVAS.x:
		draw_line(Vector2(x, CANVAS.y), Vector2(x + CANVAS.y, 0), Color(1, 1, 1, 0.035), 2.0, true)
		x += 26.0
	# Two broad bands of the team colors, low on the card, behind the shoulders.
	_fill(PackedVector2Array([Vector2(0, 560), Vector2(512, 430), Vector2(512, 470), Vector2(0, 600)]),
		Color(accent, 0.30), false)
	_fill(PackedVector2Array([Vector2(0, 606), Vector2(512, 476), Vector2(512, 490), Vector2(0, 620)]),
		Color(_secondary, 0.22), false)
	if framing == Framing.PORTRAIT and _logo != null:
		draw_texture_rect(_logo, Rect2(22, 22, 84, 84), false)


## A soft shadow of the figure on the card, down and to the left (the key
## light is up and to the right... the rim light is on the right edge).
func _layer_shadow() -> void:
	for i in 3:
		var off := Vector2(-10.0 - i * 5.0, 8.0 + i * 5.0)
		var col := Color(0, 0, 0, 0.16)
		_fill(_offset(_head_outline(_hair_volume() + 2.0), off), col, false)
		_fill(_offset(_torso_outline(), off), col, false)


## Long hair falls behind the neck and onto the shoulders.
func _layer_hair_back() -> void:
	if _look["hair_style"] != "long" or _look["helmet"]:
		return
	var half := [Vector2(0, 150), Vector2(80, 160), Vector2(112, 230), Vector2(118, 330), Vector2(122, 420),
		Vector2(96, 462), Vector2(40, 456), Vector2(0, 454)]
	_fill_lit(_mirror_closed(half), _hair(0.82), 0.25)


## The body under the jersey: its build sets the shoulders.
func _layer_body() -> void:
	_fill(_torso_outline(), Brand.INK_0)


## The jersey: team color, shoulder stripes, collar, logo and number.
func _layer_jersey() -> void:
	var b := _build_px()
	var torso := _torso_outline()
	_fill_lit(torso, _kit.jersey, 0.34)
	# Shoulder pads read as a lighter cap over each shoulder.
	for sx in [-1.0, 1.0]:
		var cap := PackedVector2Array([_p(sx * 98, 444), _p(sx * (152 + b * 0.5), 452), _p(sx * (210 + b), 470),
			_p(sx * (229 + b), 522), _p(sx * (160 + b * 0.6), 500), _p(sx * 108, 482)])
		_fill(_smooth(cap, true, 5), Color(1, 1, 1, 0.07 if sx > 0 else 0.03), false)
		# Sleeve stripes: two bands in the trim color over the shoulder.
		for band in 2:
			var d := band * 15.0
			var stripe := PackedVector2Array([_p(sx * (188 + b - d), 461 - d * 0.22), _p(sx * (201 + b - d), 464 - d * 0.22),
				_p(sx * (232 + b - d), 640), _p(sx * (218 + b - d), 640)])
			_fill(stripe, _kit.trim if band == 0 else _kit.number_color)
	# Collar: a V in the trim color, the undershirt inside it.
	var outer := [Vector2(0, 502), Vector2(36, 480), Vector2(74, 452), Vector2(92, 436), Vector2(64, 428)]
	var inner := [Vector2(0, 482), Vector2(28, 466), Vector2(56, 444), Vector2(66, 430)]
	var collar := PackedVector2Array()
	for p in outer:
		collar.append(_p(p.x, p.y))
	for i in range(inner.size() - 1, -1, -1):
		collar.append(_p(inner[i].x, inner[i].y))
	for i in range(1, inner.size()):
		collar.append(_p(-inner[i].x, inner[i].y))
	for i in range(outer.size() - 1, 0, -1):
		collar.append(_p(-outer[i].x, outer[i].y))
	_fill(collar, _kit.trim)
	draw_polyline(_close(collar), Color(0, 0, 0, 0.25), 1.5, true)
	# Folds: soft shading from the collar toward the armpits.
	for sx in [-1.0, 1.0]:
		draw_polyline(_smooth(PackedVector2Array([_p(sx * 100, 484), _p(sx * 132, 550), _p(sx * 150, 640)]), false, 6),
			Color(0, 0, 0, 0.10), 5.0, true)
	if _logo != null:
		draw_texture_rect(_logo, Rect2(CX - 16, 510, 32, 32), false)
	_draw_number()


## The neck, with the shadow the jaw throws on it.
func _layer_neck() -> void:
	var w := 64.0 + _build_px() * 0.35
	var half := [Vector2(0, 340), Vector2(w - 6, 352), Vector2(w, 404), Vector2(w + 14, 434), Vector2(w - 4, 446),
		Vector2(30, 468), Vector2(0, 484)]
	var neck := _mirror_closed(half, 4)
	_fill_lit(neck, _skin(0.90), 0.22)
	var shade := _mirror_closed([Vector2(0, 372), Vector2(w - 2, 356), Vector2(w, 396), Vector2(40, 422), Vector2(0, 430)], 5)
	_fill(shade, Color(_skin(0.45), 0.55), false)
	# Throat: a faint line down each side.
	for sx in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([_p(sx * 20, 428), _p(sx * 12, 470)]), Color(_skin(0.6), 0.35), 3.0, true)


## Ears, then the face shape, with the light from the upper right.
func _layer_face() -> void:
	var f := _face_dims()
	if not _look["helmet"]:
		for sx in [-1.0, 1.0]:
			var ear := _ellipse(_p(sx * (f.cheek + 3), 288), Vector2(15, 30), 20)
			_fill_lit(ear, _skin(0.88), 0.2)
			draw_polyline(_smooth(PackedVector2Array([_p(sx * (f.cheek + 7), 270), _p(sx * (f.cheek + 11), 286),
				_p(sx * (f.cheek + 5), 302)]), false, 5), Color(_skin(0.55), 0.6), 2.5, true)
	var head := _head_outline(0.0)
	_fill_lit(head, _skin(1.0), 0.20)
	# Cheek and jaw shading on the far (left) side, a soft light on the near side.
	var shade := _smooth(PackedVector2Array([_p(-f.cheek + 2, 232), _p(-f.cheek + 30, 300), _p(-f.jaw + 28, 350),
		_p(-f.chin + 6, f.chin_y - 8), _p(-f.jaw + 3, 348), _p(-f.cheek + 1, 290)]), true, 5)
	_fill(shade, Color(_skin(0.55), 0.38), false)
	_fill(_ellipse(_p(8, 208), Vector2(56, 22), 22), Color(1, 1, 1, 0.07), false)


func _layer_eyes() -> void:
	var open := 1.0
	var wide := 1.0
	match str(_look["eyes"]):
		"narrow":
			open = 0.72
		"wide":
			open = 1.2
			wide = 1.06
	for sx in [-1.0, 1.0]:
		var c := _p(sx * 44, 272)
		# Socket shadow.
		_fill(_ellipse(c + Vector2(0, -3), Vector2(30, 19), 20), Color(_skin(0.55), 0.28), false)
		var shape := PackedVector2Array([Vector2(-19 * wide, 2), Vector2(-9, -8 * open), Vector2(5, -9.5 * open),
			Vector2(19 * wide, -1), Vector2(8, 7 * open), Vector2(-7, 7.5 * open)])
		var eye := PackedVector2Array()
		for p in _smooth(shape, true, 6):
			eye.append(c + Vector2(p.x * -sx, p.y))
		_fill(eye, Color(0.93, 0.92, 0.90))
		var r := minf(8.6, 8.8 * open)
		var iris_c := c + Vector2(0, -0.8)
		_fill(_ellipse(iris_c, Vector2(r, r), 20), _eye_c.darkened(0.25))
		_fill(_ellipse(iris_c, Vector2(r - 1.6, r - 1.6), 18), _eye_c)
		_fill(_ellipse(iris_c, Vector2(3.6, 3.6), 14), Color(0.03, 0.03, 0.04))
		_fill(_ellipse(iris_c + Vector2(2.8, -3.0), Vector2(1.9, 1.9), 10), Color(1, 1, 1, 0.9), false)
		# Upper lid (dark, over the top of the iris), lash line, lower lid.
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		for p in _smooth(PackedVector2Array([shape[0], shape[1], shape[2], shape[3]]), false, 8):
			top.append(c + Vector2(p.x * -sx, p.y - 0.5))
		for p in _smooth(PackedVector2Array([shape[3], shape[4], shape[5], shape[0]]), false, 8):
			bottom.append(c + Vector2(p.x * -sx, p.y + 0.5))
		draw_polyline(top, Color(0.10, 0.07, 0.06), 3.4, true)
		draw_polyline(bottom, Color(_skin(0.5), 0.7), 1.6, true)
		# The crease above the lid.
		var crease := PackedVector2Array()
		for p in top:
			crease.append(p + Vector2(0, -6.5))
		draw_polyline(crease, Color(_skin(0.55), 0.55), 2.0, true)


func _layer_brows() -> void:
	var arch := 3.0
	var thick := 7.5
	match str(_look["brows"]):
		"arched":
			arch = 9.0
		"heavy":
			thick = 11.0
			arch = 2.0
	var col := _hair(0.75) if _hair_c.get_luminance() < 0.5 else _hair(0.6)
	for sx in [-1.0, 1.0]:
		var top := _smooth(PackedVector2Array([_p(sx * 20, 249), _p(sx * 44, 243 - arch), _p(sx * 72, 250)]), false, 8)
		var poly := PackedVector2Array(top)
		for i in range(top.size() - 1, -1, -1):
			var t := float(i) / float(top.size() - 1)
			poly.append(top[i] + Vector2(0, lerpf(thick, 2.5, t)))
		_fill(poly, col)


func _layer_nose_mouth() -> void:
	var nw := 1.0
	match str(_look["nose"]):
		"narrow":
			nw = 0.82
		"broad":
			nw = 1.22
	# Bridge: shadow down the far side, light down the near side.
	draw_polyline(_smooth(PackedVector2Array([_p(-9, 262), _p(-7, 296), _p(-15 * nw, 322)]), false, 8),
		Color(_skin(0.55), 0.40), 4.5, true)
	draw_polyline(PackedVector2Array([_p(3, 268), _p(4, 312)]), Color(1, 1, 1, 0.10), 5.0, true)
	# Tip and wings.
	_fill(_ellipse(_p(0, 322), Vector2(13 * nw, 9), 16), Color(_skin(1.08), 0.55), false)
	for sx in [-1.0, 1.0]:
		draw_polyline(_smooth(PackedVector2Array([_p(sx * 13 * nw, 314), _p(sx * 19 * nw, 325), _p(sx * 12 * nw, 333)]),
			false, 6), Color(_skin(0.5), 0.65), 2.6, true)
		_fill(_ellipse(_p(sx * 8 * nw, 332), Vector2(5 * nw, 2.8), 10), Color(_skin(0.28), 0.85), false)
	draw_polyline(_smooth(PackedVector2Array([_p(-11 * nw, 335), _p(0, 338), _p(11 * nw, 335)]), false, 6),
		Color(_skin(0.5), 0.5), 2.4, true)
	_draw_mouth()


func _layer_facial_hair() -> void:
	var style := str(_look["facial_hair"])
	if style == "none":
		return
	var f := _face_dims()
	var col := _hair(0.85)
	var full := func() -> PackedVector2Array:
		return _mirror_closed([Vector2(0, 340), Vector2(30, 345), Vector2(62, 324), Vector2(f.cheek - 13, 286),
			Vector2(f.cheek - 7, 256), Vector2(f.cheek, 262), Vector2(f.cheek, 300), Vector2(f.jaw + 2, 347),
			Vector2(f.chin + 3, f.chin_y - 8), Vector2(0, f.chin_y + 5)], 5)
	var mustache := func() -> PackedVector2Array:
		return _mirror_closed([Vector2(0, 340), Vector2(16, 339), Vector2(34, 348), Vector2(38, 362), Vector2(24, 354),
			Vector2(0, 351)], 5)
	match style:
		"stubble":
			_fill(_lower_face(f), Color(col, 0.20), false)
			_fill(mustache.call(), Color(col, 0.16), false)
		"mustache":
			_fill_lit(mustache.call(), col, 0.2)
		"goatee":
			_fill_lit(mustache.call(), col, 0.2)
			var ring := _mirror_closed([Vector2(0, 372), Vector2(24, 366), Vector2(36, 352), Vector2(42, 368),
				Vector2(f.chin - 2, f.chin_y - 10), Vector2(0, f.chin_y + 2)], 5)
			_fill_lit(ring, col, 0.2)
		"beard":
			_fill_lit(full.call(), col, 0.25)
	if style == "beard" or style == "goatee":
		_draw_mouth()


## The hair on top of the head.
func _layer_hair() -> void:
	var style := str(_look["hair_style"])
	if style == "bald" or _look["helmet"]:
		return
	var v := _hair_volume()
	var f := _face_dims()
	var hairline := 186.0
	var temple := Vector2(f.cheek - 3, 240)
	var outer: Array = [Vector2(0, 138 - v), Vector2(52, 146 - v * 0.95), Vector2(88 + v * 0.5, 182 - v * 0.6),
		Vector2(f.cheek + 2 + v * 0.55, 232), Vector2(f.cheek + 1 + v * 0.2, 258)]
	var inner: Array = [Vector2(temple.x - 2, 252), Vector2(temple.x - 8, 214), Vector2(54, hairline + 4),
		Vector2(0, hairline)]
	match style:
		"buzz":
			inner = [Vector2(temple.x - 2, 246), Vector2(temple.x - 9, 208), Vector2(52, 184), Vector2(0, 178)]
		"fade":
			outer = [Vector2(0, 132 - v), Vector2(54, 140 - v), Vector2(86, 176), Vector2(f.cheek, 210),
				Vector2(f.cheek - 2, 222)]
			inner = [Vector2(temple.x - 8, 216), Vector2(66, 196), Vector2(36, 184), Vector2(0, 180)]
		"curly":
			inner = [Vector2(temple.x - 2, 250), Vector2(temple.x - 10, 212), Vector2(50, 192), Vector2(0, 190)]
		"afro":
			outer = [Vector2(0, 138 - v), Vector2(60, 142 - v * 0.95), Vector2(100 + v * 0.55, 190 - v * 0.6),
				Vector2(f.cheek + 4 + v * 0.6, 244), Vector2(f.cheek + 2, 270)]
			inner = [Vector2(temple.x - 2, 252), Vector2(temple.x - 10, 214), Vector2(50, 194), Vector2(0, 192)]
		"long":
			outer = [Vector2(0, 134 - v), Vector2(56, 142 - v), Vector2(94 + v * 0.5, 186), Vector2(f.cheek + 12, 250),
				Vector2(f.cheek + 12, 320), Vector2(f.cheek + 2, 330)]
			inner = [Vector2(f.cheek - 2, 300), Vector2(temple.x - 4, 236), Vector2(60, 196), Vector2(0, 186)]
		"side_part":
			inner = [Vector2(temple.x - 2, 250), Vector2(temple.x - 8, 216), Vector2(56, 196), Vector2(0, 176)]
	var right := _smooth(_pts(outer, 1.0), false, 6)
	var back := _smooth(_pts(inner, 1.0), false, 6)
	var left_in := _smooth(_pts(inner, -1.0), false, 6)
	var left_out := _smooth(_pts(outer, -1.0), false, 6)
	left_in.reverse()
	left_out.reverse()
	if style == "side_part":  # the hairline sweeps across: lower on the far side
		for i in left_in.size():
			left_in[i].y += 16.0 * sin(PI * float(i) / float(left_in.size() - 1))
	var poly := PackedVector2Array()
	poly.append_array(right)
	poly.append_array(back)
	poly.append_array(left_in.slice(1))
	poly.append_array(left_out.slice(0, left_out.size() - 1))
	if style == "curly" or style == "afro":
		poly = _bumpy(poly, right.size(), left_out.size() - 1, 7.0 if style == "afro" else 5.0)
	if style == "fade":
		# The faded sides: the same color, thinning toward the ear.
		for sx in [-1.0, 1.0]:
			var side := _smooth(PackedVector2Array([_p(sx * 84, 178), _p(sx * (f.cheek + 1), 214), _p(sx * (f.cheek + 1), 258),
				_p(sx * (temple.x - 4), 250), _p(sx * (temple.x - 10), 214), _p(sx * 64, 194)]), true, 5)
			_fill(side, Color(_hair(0.9), 0.42), false)
	_fill_lit(poly, _hair(1.0), 0.30)
	# Sheen: a couple of soft strokes following the top of the head.
	if style != "buzz":
		for k in 2:
			var d := 10.0 + k * 12.0
			draw_polyline(_smooth(PackedVector2Array([_p(-20 + k * 30, 148 - v + d), _p(30 + k * 16, 150 - v + d),
				_p(66 + k * 6, 170 - v * 0.6 + d)]), false, 8), Color(1, 1, 1, 0.07), 5.0, true)
	if style == "side_part":
		draw_polyline(_smooth(PackedVector2Array([_p(-40, 190), _p(-46, 164), _p(-40, 140 - v)]), false, 6),
			Color(0, 0, 0, 0.35), 2.5, true)
	if style == "buzz":
		_fill(_ellipse(_p(20, 158), Vector2(52, 14), 20), Color(1, 1, 1, 0.06), false)


## Eye black: a bar under each eye.
func _layer_eye_black() -> void:
	if not _look["eye_black"]:
		return
	for sx in [-1.0, 1.0]:
		var bar := _smooth(PackedVector2Array([_p(sx * 22, 292), _p(sx * 44, 289), _p(sx * 68, 291), _p(sx * 66, 302),
			_p(sx * 44, 303), _p(sx * 24, 301)]), true, 5)
		_fill(bar, Color(0.04, 0.04, 0.05, 0.92))
		draw_polyline(PackedVector2Array([_p(sx * 30, 293), _p(sx * 60, 292)]), Color(1, 1, 1, 0.10), 1.5, true)


## A headband in the team's second color, across the forehead.
func _layer_headband() -> void:
	if not _look["headband"] or _look["helmet"]:
		return
	var f := _face_dims()
	var v := _hair_volume()
	var w := f.cheek + 2 + minf(v, 10.0) * 0.4
	var band := _secondary if _secondary.get_luminance() > 0.25 else Brand.WHITE
	var top := _smooth(PackedVector2Array([_p(-w, 214), _p(-50, 190), _p(0, 184), _p(50, 190), _p(w, 214)]), false, 8)
	var poly := PackedVector2Array(top)
	for i in range(top.size() - 1, -1, -1):
		poly.append(top[i] + Vector2(0, 24))
	_fill_lit(poly, band, 0.22)
	draw_polyline(top, Color(0, 0, 0, 0.25), 1.5, true)
	var low := PackedVector2Array()
	for p in top:
		low.append(p + Vector2(0, 24))
	draw_polyline(low, Color(0, 0, 0, 0.35), 2.0, true)
	var mid := PackedVector2Array()
	for p in top:
		mid.append(p + Vector2(0, 12))
	draw_polyline(mid, Color(_primary, 0.9), 3.0, true)


## The helmet (optional): shell, stripe, ear holes and facemask.
func _layer_helmet() -> void:
	if not _look["helmet"]:
		return
	var shell := _kit.helmet
	var half := [Vector2(0, 104), Vector2(70, 112), Vector2(120, 160), Vector2(134, 236), Vector2(128, 318),
		Vector2(104, 372), Vector2(86, 366), Vector2(92, 300), Vector2(96, 240), Vector2(60, 214), Vector2(0, 208)]
	_fill_lit(_mirror_closed(half, 5), shell, 0.40)
	# Center stripe.
	_fill(PackedVector2Array([_p(-13, 105), _p(13, 105), _p(15, 208), _p(-15, 208)]), _kit.helmet_stripe)
	# The shine on the crown.
	_fill(_ellipse(_p(52, 146), Vector2(34, 16), 18), Color(1, 1, 1, 0.16), false)
	for sx in [-1.0, 1.0]:
		_fill(_ellipse(_p(sx * 112, 300), Vector2(7, 10), 12), Color(0, 0, 0, 0.55), false)
	# Facemask: two bars across, one down the middle, the side hooks.
	var mask := _kit.facemask
	for y in [322.0, 356.0]:
		var bar := _smooth(PackedVector2Array([_p(-106, y - 14), _p(-60, y + 6), _p(0, y + 10), _p(60, y + 6),
			_p(106, y - 14)]), false, 8)
		draw_polyline(bar, mask.darkened(0.45), 10.0, true)
		draw_polyline(bar, mask, 6.5, true)
	draw_polyline(PackedVector2Array([_p(0, 322), _p(0, 372)]), mask.darkened(0.45), 9.0, true)
	draw_polyline(PackedVector2Array([_p(0, 322), _p(0, 372)]), mask, 6.0, true)
	# The edge of the face opening.
	var edge := _smooth(_pts([Vector2(-86, 366), Vector2(-92, 300), Vector2(-96, 240), Vector2(-60, 214), Vector2(0, 208),
		Vector2(60, 214), Vector2(96, 240), Vector2(92, 300), Vector2(86, 366)], 1.0), false, 5)
	draw_polyline(edge, Color(0, 0, 0, 0.45), 4.0, true)


## The rim light along the right edge of the figure.
func _layer_rim_light() -> void:
	var f := _face_dims()
	var v := (22.0 if _look["helmet"] else _hair_volume())
	var rim := Color(1, 1, 1, 0.42)
	var head: Array
	if _look["helmet"]:
		head = [Vector2(74, 114), Vector2(119, 162), Vector2(133, 236), Vector2(127, 316), Vector2(106, 366)]
	else:
		head = [Vector2(58, 148 - v * 0.9), Vector2(88 + v * 0.5, 184 - v * 0.6), Vector2(f.cheek + 1 + v * 0.3, 228),
			Vector2(f.cheek + (12.0 if _look["hair_style"] == "long" else 0.0), 290), Vector2(f.jaw, 343)]
	var line := _smooth(_pts(head, 1.0), false, 8)
	draw_polyline(line, Color(rim, 0.16), 9.0, true)
	draw_polyline(line, rim, 2.6, true)
	var b := _build_px()
	var shoulder := _smooth(PackedVector2Array([_p(128, 447), _p(211 + b, 465), _p(233 + b, 530), _p(237 + b, 640)]), false, 8)
	draw_polyline(shoulder, Color(rim, 0.14), 9.0, true)
	draw_polyline(shoulder, Color(rim, 0.34), 2.6, true)


## Vignette: clear in the middle, dark at the edges; heavier at the bottom.
func _layer_vignette() -> void:
	var r := Rect2(Vector2.ZERO, CANVAS)
	_ring(r, r.grow(-CANVAS.x * 0.30), Color(0, 0, 0, 0.50), Color(0, 0, 0, 0.0))
	_quad_v(Rect2(0, 540, CANVAS.x, 100), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.22))


## The frame, in screen px (crisp at any size): a red rule under a white
## hairline, in the broadcast style. A badge gets the hairline and a red foot.
func _frame() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var w := clampf(size.x / 48.0, 2.0, 5.0)
	draw_rect(r.grow(-w * 0.5), Brand.INK_0, false, w)
	draw_rect(r.grow(-w - 0.5), Color(1, 1, 1, 0.85), false, 1.0)
	var foot := maxf(w * 1.6, 4.0)
	draw_rect(Rect2(0, size.y - foot, size.x, foot), Brand.RED)
	if framing == Framing.PORTRAIT:
		# The clipped corner tab of the brand cards, top right.
		var c := size.x * 0.11
		draw_colored_polygon(PackedVector2Array([Vector2(size.x - c, 0), Vector2(size.x, 0), Vector2(size.x, c)]),
			Brand.RED)


# --- parts shared by layers -------------------------------------------------------------

func _draw_mouth() -> void:
	var lift := 0.0
	var w := 27.0
	match str(_look["mouth"]):
		"smile":
			lift = 5.0
			w = 30.0
		"firm":
			lift = -1.5
			w = 25.0
	var lip := _skin(0.80).lerp(Color(0.62, 0.30, 0.28), 0.30)
	var upper := _smooth(PackedVector2Array([_p(-w, 358 - lift), _p(-10, 353), _p(0, 355.5), _p(10, 353), _p(w, 358 - lift),
		_p(10, 360), _p(0, 360.5), _p(-10, 360)]), true, 5)
	_fill(upper, lip.darkened(0.12))
	var lower := _smooth(PackedVector2Array([_p(-w + 4, 359.5 - lift * 0.7), _p(0, 360.5), _p(w - 4, 359.5 - lift * 0.7),
		_p(14, 371), _p(0, 373), _p(-14, 371)]), true, 5)
	_fill(lower, lip)
	_fill(_ellipse(_p(4, 366), Vector2(9, 3), 10), Color(1, 1, 1, 0.12), false)
	draw_polyline(_smooth(PackedVector2Array([_p(-w, 358 - lift), _p(-10, 359.5), _p(0, 360.5), _p(10, 359.5),
		_p(w, 358 - lift)]), false, 8), Color(0.16, 0.07, 0.07, 0.9), 2.2, true)
	# The shadow under the lower lip.
	draw_polyline(_smooth(PackedVector2Array([_p(-13, 377), _p(0, 379), _p(13, 377)]), false, 6),
		Color(_skin(0.5), 0.45), 3.0, true)


func _draw_number() -> void:
	if _number <= 0:
		return
	var font: Font = load(Brand.FONT_NUMBER)
	var s := str(_number)
	var fs := 92
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(CX - w * 0.5, 616)
	# The team's second color when it reads on the jersey, else white or ink.
	var col := _secondary
	if Brand.contrast(col, _kit.jersey) < 3.0:
		col = Brand.WHITE if _kit.jersey.get_luminance() < 0.55 else Brand.INK_1
	var edge := Brand.INK_0 if col.get_luminance() > 0.5 else Brand.WHITE
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(edge, 0.55))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Face measurements: half widths at the cheek, jaw and chin, and where the
## chin ends.
class FaceDims:
	var cheek: float
	var jaw: float
	var chin: float
	var chin_y: float

	func _init(cheek_: float, jaw_: float, chin_: float, chin_y_: float) -> void:
		cheek = cheek_
		jaw = jaw_
		chin = chin_
		chin_y = chin_y_


func _face_dims() -> FaceDims:
	match str(_look["face"]):
		"square":
			return FaceDims.new(95.0, 88.0, 54.0, 396.0)
		"round":
			return FaceDims.new(100.0, 86.0, 46.0, 392.0)
		"long":
			return FaceDims.new(89.0, 74.0, 38.0, 408.0)
	return FaceDims.new(93.0, 83.0, 45.0, 398.0)


## The head's outline, grown by `grow` px (the hair's volume, for shadows).
func _head_outline(grow: float) -> PackedVector2Array:
	var f := _face_dims()
	var g := grow
	var half := [Vector2(0, 138 - g), Vector2(52, 146 - g * 0.95), Vector2(84 + g * 0.5, 182 - g * 0.6),
		Vector2(f.cheek + g * 0.5, 232), Vector2(f.cheek, 288), Vector2(f.jaw, 345), Vector2(f.chin, f.chin_y - 11),
		Vector2(0, f.chin_y)]
	return _mirror_closed(half, 6)


## The cheeks, jaw and chin below the nose (stubble, a beard's shadow).
func _lower_face(f: FaceDims) -> PackedVector2Array:
	return _mirror_closed([Vector2(0, 334), Vector2(40, 330), Vector2(f.cheek - 6, 296), Vector2(f.jaw - 1, 345),
		Vector2(f.chin, f.chin_y - 12), Vector2(0, f.chin_y - 2)], 5)


## Shoulders and chest, down to the bottom of the canvas.
func _torso_outline() -> PackedVector2Array:
	var b := _build_px()
	var half := [Vector2(0, 430), Vector2(64, 430), Vector2(128, 446), Vector2(212 + b, 466), Vector2(234 + b, 530),
		Vector2(238 + b, 640)]
	var right := _smooth(_pts(half, 1.0), false, 6)
	var pts := PackedVector2Array(right)
	pts.append(_p(-(238 + b), 640))
	var left := _smooth(_pts(half, -1.0), false, 6)
	left.reverse()
	pts.append_array(left.slice(1, left.size() - 1))
	return pts


## How far the hair stands off the head, in px.
func _hair_volume() -> float:
	if _look["helmet"]:
		return 0.0
	match str(_look["hair_style"]):
		"bald":
			return 0.0
		"buzz":
			return 3.0
		"fade":
			return 14.0
		"curly":
			return 20.0
		"afro":
			return 46.0
		"long":
			return 14.0
		"side_part":
			return 14.0
	return 10.0


## Shoulder width change by build, in px.
func _build_px() -> float:
	match str(_look["build"]):
		"slim":
			return -22.0
		"strong":
			return 14.0
	return 0.0


## A shade of the skin tone: 1 = the tone, below = shadow, above = light.
func _skin(v: float) -> Color:
	return _tone(_skin_c, v)


func _hair(v: float) -> Color:
	return _tone(_hair_c, v)


static func _tone(c: Color, v: float) -> Color:
	if v <= 1.0:
		return Color(c.r * v, c.g * v, c.b * v, c.a)
	return c.lerp(Color.WHITE, clampf(v - 1.0, 0.0, 1.0))


# --- drawing helpers --------------------------------------------------------------------

## A point in canvas units, x measured from the center line.
func _p(x: float, y: float) -> Vector2:
	return Vector2(CX + x, y)


func _pts(list: Array, sx: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list:
		out.append(_p(p.x * sx, p.y))
	return out


func _offset(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + by)
	return out


func _close(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	out.append(pts[0])
	return out


## A filled shape; edge: an antialiased outline in the same color (polygons
## alone have hard edges).
func _fill(pts: PackedVector2Array, col: Color, edge := true) -> void:
	if pts.size() < 3 or Geometry2D.triangulate_polygon(pts).is_empty():
		return
	draw_colored_polygon(pts, col)
	if edge:
		draw_polyline(_close(pts), col, 1.4, true)


## A filled shape lit from the upper right: lighter there, darker toward the
## lower left, by `amount`.
func _fill_lit(pts: PackedVector2Array, col: Color, amount := 0.2) -> void:
	if pts.size() < 3 or Geometry2D.triangulate_polygon(pts).is_empty():
		return
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var span := (hi - lo).max(Vector2.ONE)
	var cols := PackedColorArray()
	for p in pts:
		var n := (p - lo) / span
		cols.append(_tone(col, 1.0 + amount * ((n.x - 0.5) * 0.9 + (0.5 - n.y) * 1.1)))
	draw_polygon(pts, cols)
	draw_polyline_colors(_close(pts), _close_colors(cols), 1.4, true)


func _close_colors(cols: PackedColorArray) -> PackedColorArray:
	var out := PackedColorArray(cols)
	out.append(cols[0])
	return out


## A rectangle fading from one color at the top to another at the bottom.
func _quad_v(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


## A round glow: `inside` at the center fading to `outside` at radius r.
func _radial(center: Vector2, r: float, inside: Color, outside: Color) -> void:
	var n := 28
	var pts := PackedVector2Array([center])
	var cols := PackedColorArray([inside])
	for i in n:
		pts.append(center + Vector2.from_angle(TAU * float(i) / float(n)) * r)
		cols.append(outside)
	var idx := PackedInt32Array()
	for i in n:
		idx.append_array([0, 1 + i, 1 + (i + 1) % n])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, pts, cols)


## A frame between two rectangles: `outside` at the outer edge fading to
## `inside` at the inner one.
func _ring(outer: Rect2, inner: Rect2, outside: Color, inside: Color) -> void:
	var o := [outer.position, Vector2(outer.end.x, outer.position.y), outer.end, Vector2(outer.position.x, outer.end.y)]
	var i := [inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]
	for k in 4:
		var k2 := (k + 1) % 4
		draw_polygon(PackedVector2Array([o[k], o[k2], i[k2], i[k]]), PackedColorArray([outside, outside, inside, inside]))


func _ellipse(center: Vector2, radius: Vector2, steps := 24) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps:
		var a := TAU * float(i) / float(steps)
		out.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return out


## The right half of a shape (x from the center line, from the top center
## point to the bottom center point) mirrored into a smooth closed outline.
func _mirror_closed(half: Array, steps := 6) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in half:
		pts.append(_p(p.x, p.y))
	for i in range(half.size() - 2, 0, -1):
		pts.append(_p(-half[i].x, half[i].y))
	return _smooth(pts, true, steps)


## A smooth curve through the points (Catmull-Rom), `steps` pieces per span.
static func _smooth(pts: PackedVector2Array, closed: bool, steps := 6) -> PackedVector2Array:
	var n := pts.size()
	if n < 3:
		return pts
	var out := PackedVector2Array()
	var spans := n if closed else n - 1
	for i in spans:
		var p0 := pts[(i - 1 + n) % n] if closed else pts[maxi(i - 1, 0)]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n] if closed else pts[mini(i + 1, n - 1)]
		var p3 := pts[(i + 2) % n] if closed else pts[mini(i + 2, n - 1)]
		for s in steps:
			var t := float(s) / float(steps)
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t * t * t))
	if not closed:
		out.append(pts[n - 1])
	return out


## Curls: pushes the outer edge of a hair shape (the first `right_n` points
## and the last `left_n`) in and out.
func _bumpy(poly: PackedVector2Array, right_n: int, left_n: int, depth: float) -> PackedVector2Array:
	var out := PackedVector2Array(poly)
	var center := _p(0, 230)
	for i in poly.size():
		if i >= right_n and i < poly.size() - left_n:
			continue
		var dir := (poly[i] - center).normalized()
		out[i] = poly[i] + dir * depth * (0.5 + 0.5 * sin(float(i) * 2.1))
	return out
