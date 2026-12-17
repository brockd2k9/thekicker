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
## _hair(v), the kit colors), lit point by point (_shaded and the _shade_*
## functions: a rounded head and shoulder pads under one light), so the same shapes serve every skin tone, hair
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
## Set for the length of one draw: the face's measurements and the figure's
## transform (for rotated text).
var _f: FaceDims
var _fig_xf := Transform2D.IDENTITY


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
	_fig_xf = Transform2D(0.0, Vector2(fig, fig), 0.0, fig_offset)
	_f = _face_dims()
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
	var half := [Vector2(0, 150), Vector2(80, 160), Vector2(112, 230), Vector2(118, 330), Vector2(122, 410),
		Vector2(96, 446), Vector2(40, 440), Vector2(0, 438)]
	var back := _mirror_closed(half)
	_shaded(back, func(p: Vector2) -> Color: return _hair(0.55 + 0.25 * clampf((p.x - CX) / 120.0, -1.0, 1.0)), 16.0)


## The body under the jersey: its build sets the shoulders.
func _layer_body() -> void:
	_fill(_torso_outline(), Brand.INK_0)


## The jersey, cut like a football jersey: wide over the shoulder pads, short
## sleeves with stripes, a tight V collar, small numbers on the shoulders, the
## logo at the collar and the number on the chest.
func _layer_jersey() -> void:
	var b := _build_px()
	_shaded(_torso_outline(), _shade_jersey, 14.0)
	var num_col := _number_color()
	for sx in [-1.0, 1.0]:
		# Where the shoulder pad ends under the cloth: a soft ridge across the chest.
		var ridge := _smooth(PackedVector2Array([_p(sx * 74, 484), _p(sx * 122, 498), _p(sx * (172 + b), 498)]), false, 8)
		draw_polyline(ridge, Color(0, 0, 0, 0.10), 7.0, true)
		draw_polyline(_offset(ridge, Vector2(0, -5)), Color(1, 1, 1, 0.05), 3.0, true)
		# The sleeve seam, and the sleeve's two stripes outside it.
		var seam := _smooth(PackedVector2Array([_p(sx * (170 + b), 422), _p(sx * (184 + b), 510),
			_p(sx * (182 + b), 640)]), false, 8)
		var x0 := 184.0 + b
		var x1 := 223.0 + b
		_fill(PackedVector2Array([_p(sx * x0, 550), _p(sx * x1, 544), _p(sx * x1, 566), _p(sx * x0, 572)]), _kit.trim, false)
		_fill(PackedVector2Array([_p(sx * x0, 580), _p(sx * x1, 574), _p(sx * x1, 586), _p(sx * x0, 592)]), num_col, false)
		draw_polyline(seam, Color(0, 0, 0, 0.30), 2.5, true)
		draw_polyline(_offset(seam, Vector2(-sx * 3.0, 0)), Color(1, 1, 1, 0.06), 2.0, true)
		# The yoke seam from the collar out over the pad.
		draw_polyline(_smooth(PackedVector2Array([_p(sx * 88, 432), _p(sx * 130, 438), _p(sx * (172 + b), 440)]), false, 8),
			Color(0, 0, 0, 0.14), 2.0, true)
		# Folds under the pad, toward the armpit.
		draw_polyline(_smooth(PackedVector2Array([_p(sx * (140 + b), 520), _p(sx * (154 + b), 580), _p(sx * (156 + b), 640)]), false, 6),
			Color(0, 0, 0, 0.10), 6.0, true)
		_shoulder_number(sx, b, num_col)
	# Collar: a tight V with a thick band.
	var outer := [Vector2(0, 482), Vector2(34, 467), Vector2(64, 446), Vector2(85, 424), Vector2(72, 413)]
	var inner := [Vector2(0, 463), Vector2(28, 450), Vector2(52, 433), Vector2(66, 417)]
	var collar := PackedVector2Array()
	for p in outer:
		collar.append(_p(p.x, p.y))
	for i in range(inner.size() - 1, -1, -1):
		collar.append(_p(inner[i].x, inner[i].y))
	for i in range(1, inner.size()):
		collar.append(_p(-inner[i].x, inner[i].y))
	for i in range(outer.size() - 1, 0, -1):
		collar.append(_p(-outer[i].x, outer[i].y))
	_fill_lit(collar, _kit.trim, 0.25)
	draw_polyline(_close(collar), Color(0, 0, 0, 0.30), 1.6, true)
	# The band's ribbing, and the stitched shadow it throws on the jersey.
	for sx in [-1.0, 1.0]:
		draw_polyline(_smooth(PackedVector2Array([_p(sx * 14, 471), _p(sx * 44, 453), _p(sx * 74, 420)]), false, 6),
			Color(0, 0, 0, 0.16), 1.6, true)
		draw_polyline(_smooth(PackedVector2Array([_p(0, 488), _p(sx * 38, 472), _p(sx * 70, 450), _p(sx * 91, 427)]), false, 6),
			Color(0, 0, 0, 0.16), 4.0, true)
	if _logo != null:
		draw_texture_rect(_logo, Rect2(CX - 15, 492, 30, 30), false)
	_draw_number()


## The neck, round, with the shadow the jaw throws on it.
func _layer_neck() -> void:
	var w := _neck_w()
	var half := [Vector2(0, 340), Vector2(w - 6, 352), Vector2(w, 398), Vector2(w + 12, 422), Vector2(w, 432),
		Vector2(30, 456), Vector2(0, 470)]
	_shaded(_mirror_closed(half, 4), _shade_neck, 10.0)
	# The muscles from behind the ear down to the collar: two soft lines.
	for sx in [-1.0, 1.0]:
		draw_polyline(_smooth(PackedVector2Array([_p(sx * (w - 12), 372), _p(sx * 30, 420), _p(sx * 12, 458)]), false, 8),
			Color(_skin(0.5), 0.16), 5.0, true)


## Ears, then the face: shaded as a rounded head lit from the upper right,
## with the brow, eye sockets, nose, cheeks, lips and chin modelled in.
func _layer_face() -> void:
	var f := _f
	if not _look["helmet"]:
		for sx in [-1.0, 1.0]:
			var ear := _smooth(PackedVector2Array([_p(sx * (f.cheek - 2), 262), _p(sx * (f.cheek + 12), 258),
				_p(sx * (f.cheek + 17), 280), _p(sx * (f.cheek + 12), 306), _p(sx * (f.cheek + 2), 318),
				_p(sx * (f.cheek - 4), 300)]), true, 5)
			_fill_lit(ear, _flesh(0.86 if sx > 0 else 0.70, 0.10), 0.2)
			draw_polyline(_smooth(PackedVector2Array([_p(sx * (f.cheek + 5), 268), _p(sx * (f.cheek + 11), 282),
				_p(sx * (f.cheek + 6), 300)]), false, 5), Color(_skin(0.45), 0.55), 2.4, true)
			draw_polyline(_smooth(PackedVector2Array([_p(sx * (f.cheek + 2), 280), _p(sx * (f.cheek + 6), 288),
				_p(sx * (f.cheek + 2), 296)]), false, 4), Color(_skin(0.4), 0.45), 2.0, true)
	_shaded(_head_outline(0.0), _shade_face, 8.0)


func _layer_eyes() -> void:
	var open := 1.0
	var wide := 1.0
	match str(_look["eyes"]):
		"narrow":
			open = 0.72
		"wide":
			open = 1.18
			wide = 1.06
	const K := 0.84  # the whole eye's size
	for sx in [-1.0, 1.0]:
		var c := _p(sx * 43, 271)
		var shape := PackedVector2Array([Vector2(-19 * wide, 2.5) * K, Vector2(-9, -7.5 * open) * K, Vector2(5, -9 * open) * K,
			Vector2(19 * wide, -1) * K, Vector2(8, 6.5 * open) * K, Vector2(-7, 7 * open) * K])
		var eye := PackedVector2Array()
		for p in _smooth(shape, true, 6):
			eye.append(c + Vector2(p.x * -sx, p.y))
		# The white is never pure white: shaded by the lid above it.
		_fill(eye, Color(0.86, 0.84, 0.81))
		_fill(_ellipse(c + Vector2(0, 3.0 * K), Vector2(13 * wide, 4.5 * open) * K, 14), Color(0.96, 0.95, 0.93, 0.8), false)
		var r := minf(7.6, 8.0 * open) * K + 0.6
		var iris_c := c + Vector2(0, -0.6)
		_fill(_ellipse(iris_c, Vector2(r, r), 20), _eye_c.darkened(0.45))
		_fill(_ellipse(iris_c, Vector2(r - 1.3, r - 1.3), 18), _eye_c)
		_fill(_ellipse(iris_c + Vector2(0, 1.6), Vector2(r - 3.0, r - 3.6), 14), Color(_eye_c.lightened(0.25), 0.55), false)
		_fill(_ellipse(iris_c, Vector2(2.9, 2.9), 14), Color(0.02, 0.02, 0.03))
		_fill(_ellipse(iris_c + Vector2(2.2, -2.6), Vector2(1.5, 1.5), 10), Color(1, 1, 1, 0.85), false)
		# Upper lid (dark, over the top of the iris), its crease, the lower lid.
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		for p in _smooth(PackedVector2Array([shape[0], shape[1], shape[2], shape[3]]), false, 8):
			top.append(c + Vector2(p.x * -sx, p.y - 0.4))
		for p in _smooth(PackedVector2Array([shape[3], shape[4], shape[5], shape[0]]), false, 8):
			bottom.append(c + Vector2(p.x * -sx, p.y + 0.4))
		draw_polyline(_offset(top, Vector2(0, 2.0)), Color(0, 0, 0, 0.22), 3.0, true)
		draw_polyline(top, Color(0.09, 0.06, 0.05), 2.8, true)
		draw_polyline(bottom, Color(_skin(0.45), 0.55), 1.4, true)
		var crease := PackedVector2Array()
		for p in top:
			crease.append(p + Vector2(0, -5.0))
		draw_polyline(crease, Color(_skin(0.42), 0.50), 1.8, true)
		# The bag under the eye: a faint line.
		draw_polyline(_smooth(PackedVector2Array([c + Vector2(-sx * -13, 9), c + Vector2(0, 12), c + Vector2(-sx * 13, 9)]), false, 6),
			Color(_skin(0.5), 0.20), 2.0, true)


func _layer_brows() -> void:
	var arch := 2.5
	var thick := 6.5
	match str(_look["brows"]):
		"arched":
			arch = 7.5
		"heavy":
			thick = 9.5
			arch = 1.5
	var col := _hair(0.70) if _hair_c.get_luminance() < 0.5 else _hair(0.55)
	for sx in [-1.0, 1.0]:
		var top := _smooth(PackedVector2Array([_p(sx * 19, 253), _p(sx * 42, 247 - arch), _p(sx * 68, 253)]), false, 10)
		var poly := PackedVector2Array(top)
		for i in range(top.size() - 1, -1, -1):
			var t := float(i) / float(top.size() - 1)
			poly.append(top[i] + Vector2(0, lerpf(thick, 2.0, t)))
		_fill(poly, Color(col, 0.92))
		# Hairs: short strokes leaning outward.
		for i in range(1, top.size() - 1, 2):
			var t := float(i) / float(top.size() - 1)
			var from := top[i] + Vector2(0, lerpf(thick, 2.0, t) * 0.9)
			draw_line(from, top[i] + Vector2(sx * 5.0, -1.0), Color(_hair(0.45), 0.55), 1.2, true)


func _layer_nose_mouth() -> void:
	var nw := _nose_w()
	# The face's shading models the bridge and tip; here the wings and nostrils.
	for sx in [-1.0, 1.0]:
		draw_polyline(_smooth(PackedVector2Array([_p(sx * 12 * nw, 316), _p(sx * 18 * nw, 326), _p(sx * 12 * nw, 334)]),
			false, 6), Color(_skin(0.42), 0.55), 2.2, true)
		_fill(_ellipse(_p(sx * 7.5 * nw, 333), Vector2(4.6 * nw, 2.6), 10), Color(_skin(0.22), 0.85), false)
	draw_polyline(_smooth(PackedVector2Array([_p(-10 * nw, 336), _p(0, 339), _p(10 * nw, 336)]), false, 6),
		Color(_skin(0.42), 0.45), 2.0, true)
	# The groove from the nose to the lip.
	for sx in [-1.0, 1.0]:
		draw_polyline(PackedVector2Array([_p(sx * 4.5, 342), _p(sx * 5.5, 353)]), Color(_skin(0.5), 0.22), 2.0, true)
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
	_shaded(poly, _shade_hair, 11.0)
	_hair_texture(poly, style, v)
	# A soft hairline: the hair thins where it meets the forehead.
	var line := PackedVector2Array(back)
	line.append_array(left_in.slice(1))
	draw_polyline(line, Color(_hair(0.9), 0.30), 5.0, true)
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
	var rim := Color(1, 1, 1, 0.42)
	# A bare head is lit by its own shading; a helmet's shell catches the rim.
	if _look["helmet"]:
		var head := [Vector2(74, 114), Vector2(119, 162), Vector2(133, 236), Vector2(127, 316), Vector2(106, 366)]
		var line := _smooth(_pts(head, 1.0), false, 8)
		draw_polyline(line, Color(rim, 0.14), 9.0, true)
		draw_polyline(line, Color(rim, 0.36), 2.4, true)
	var b := _build_px()
	var shoulder := _smooth(PackedVector2Array([_p(92, 414), _p(140, 415), _p(186 + b, 425), _p(211 + b, 448),
		_p(221 + b, 498)]), false, 8)
	draw_polyline(shoulder, Color(rim, 0.12), 9.0, true)
	draw_polyline(shoulder, Color(rim, 0.34), 2.4, true)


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
	var fs := 96
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pos := Vector2(CX - w * 0.5, 618)
	var col := _number_color()
	var edge := Brand.INK_0 if col.get_luminance() > 0.5 else Brand.WHITE
	draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(edge, 0.55))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## The number's color: the team's second color when it reads on the jersey,
## else white or ink.
func _number_color() -> Color:
	var col := _secondary
	if Brand.contrast(col, _kit.jersey) < 3.0:
		col = Brand.WHITE if _kit.jersey.get_luminance() < 0.55 else Brand.INK_1
	return col


## The small number on top of a shoulder pad, turned to follow the shoulder.
func _shoulder_number(sx: float, b: float, col: Color) -> void:
	if _number <= 0:
		return
	var font: Font = load(Brand.FONT_NUMBER)
	var s := str(_number)
	var fs := 30
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_set_transform_matrix(_fig_xf * Transform2D(sx * 0.10, _p(sx * (134 + b * 0.5), 462)))
	draw_string_outline(font, Vector2(-w * 0.5, 8), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.35))
	draw_string(font, Vector2(-w * 0.5, 8), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col, 0.92))
	draw_set_transform_matrix(_fig_xf)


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


## Shoulders and chest, down to the bottom of the canvas: wide and square
## over the shoulder pads.
func _torso_outline() -> PackedVector2Array:
	var b := _build_px()
	var half := [Vector2(0, 426), Vector2(58, 426), Vector2(88, 414), Vector2(140, 415), Vector2(186 + b, 425),
		Vector2(211 + b, 448), Vector2(222 + b, 500), Vector2(224 + b, 640)]
	var right := _smooth(_pts(half, 1.0), false, 6)
	var pts := PackedVector2Array(right)
	pts.append(_p(224 + b, 640))
	pts.append(_p(-(224 + b), 640))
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
			return -20.0
		"strong":
			return 12.0
	return 0.0


func _neck_w() -> float:
	return 68.0 + _build_px() * 0.4


func _nose_w() -> float:
	match str(_look["nose"]):
		"narrow":
			return 0.82
		"broad":
			return 1.22
	return 1.0


# --- shading ----------------------------------------------------------------------------

## A soft spot around c (1 at the center, fading over radius r).
static func _spot(p: Vector2, c: Vector2, r: Vector2) -> float:
	var d := (p - c) / r
	return exp(-d.length_squared())


## Skin at brightness v (1 = the tone). Shadows turn warmer, not grey; light
## turns pale; blush adds red (lips, cheeks, ears, nose).
func _flesh(v: float, blush := 0.0) -> Color:
	var c := _skin(minf(v, 1.0))
	if v < 1.0:
		c.g *= lerpf(0.86, 1.0, v)
		c.b *= lerpf(0.78, 1.0, v)
	else:
		c = c.lerp(Color(1.0, 0.96, 0.90), clampf((v - 1.0) * 0.9, 0.0, 0.6))
	if blush > 0.0:
		c = c.lerp(Color(0.74, 0.27, 0.24) * minf(v, 1.0), blush * (0.45 + 0.55 * _skin_c.get_luminance()))
	return c


## The face's color at a point: a rounded head lit from the upper right, then
## the brow, eye sockets, nose, cheeks, mouth and chin.
func _shade_face(p: Vector2) -> Color:
	var f := _f
	var q := Vector2(p.x - CX, p.y)
	var n := Vector2(q.x / (f.cheek + 12.0), (q.y - 262.0) / 152.0)
	var nz := sqrt(maxf(1.0 - n.length_squared(), 0.0))
	var lit := maxf(n.x * 0.40 - n.y * 0.34 + nz * 0.85, 0.0)
	var v := 0.56 + 0.50 * lit
	var nw := _nose_w()
	for sx in [-1.0, 1.0]:
		var far: float = 1.0 if sx < 0.0 else 0.6  # the left side is turned from the light
		v -= 0.15 * _spot(q, Vector2(sx * 43, 266), Vector2(27, 13))        # eye socket
		v -= 0.09 * _spot(q, Vector2(sx * 21, 270), Vector2(9, 14))         # beside the bridge
		v += 0.05 * _spot(q, Vector2(sx * 46, 243), Vector2(30, 7))         # brow bone
		v += 0.07 * (1.6 - far) * _spot(q, Vector2(sx * 54, 304), Vector2(24, 15))  # cheekbone
		v -= 0.07 * far * _spot(q, Vector2(sx * (f.cheek - 22), 340), Vector2(20, 24))  # hollow of the cheek
		v -= 0.06 * _spot(q, Vector2(sx * 30 * nw, 346), Vector2(7, 16))    # fold from nose to mouth
		v -= 0.05 * _spot(q, Vector2(sx * 28, 366), Vector2(7, 6))          # corner of the mouth
		v -= 0.10 * far * _spot(q, Vector2(sx * (f.cheek + 2), 250), Vector2(18, 60))  # temple
	v += 0.07 * _spot(q, Vector2(14, 200), Vector2(58, 26))                 # forehead
	v += 0.13 * _spot(q, Vector2(3, 292), Vector2(5.5 * nw, 30))            # bridge of the nose
	v += 0.13 * _spot(q, Vector2(3, 323), Vector2(10 * nw, 7))              # tip
	v -= 0.13 * _spot(q, Vector2(-13 * nw, 304), Vector2(6, 26))            # the nose's shaded side
	v -= 0.05 * _spot(q, Vector2(15 * nw, 310), Vector2(5, 18))
	v -= 0.17 * _spot(q, Vector2(0, 341), Vector2(19 * nw, 5.5))            # under the nose
	v += 0.04 * _spot(q, Vector2(2, 349), Vector2(14, 5))                   # above the lip
	v -= 0.13 * _spot(q, Vector2(0, 381), Vector2(22, 6))                   # under the lower lip
	v += 0.07 * _spot(q, Vector2(3, f.chin_y - 13), Vector2(17, 9))         # chin
	v -= 0.10 * _spot(q, Vector2(0, f.chin_y + 4), Vector2(70, 10))         # under the jaw
	var blush := 0.0
	for sx in [-1.0, 1.0]:
		blush += 0.16 * _spot(q, Vector2(sx * 52, 320), Vector2(26, 16))
	blush += 0.10 * _spot(q, Vector2(0, 324), Vector2(13 * nw, 9))
	return _flesh(v, blush)


## The neck: a column lit from the right, dark under the jaw.
func _shade_neck(p: Vector2) -> Color:
	var nx := clampf((p.x - CX) / (_neck_w() + 16.0), -1.0, 1.0)
	var v := 0.46 + 0.40 * sqrt(1.0 - nx * nx) + 0.12 * nx
	v -= 0.26 * clampf(1.0 - (p.y - (_f.chin_y - 26.0)) / 64.0, 0.0, 1.0)  # the jaw's shadow
	v -= 0.10 * _spot(p, _p(0, 462), Vector2(26, 14))                       # the pit of the throat
	return _flesh(v)


## Hair: a dome lit from the upper right, with a band of sheen.
func _shade_hair(p: Vector2) -> Color:
	var vol := _hair_volume()
	var q := Vector2(p.x - CX, p.y)
	var n := Vector2(q.x / (_f.cheek + 30.0 + vol), (q.y - 215.0) / (110.0 + vol))
	var nz := sqrt(maxf(1.0 - n.length_squared(), 0.0))
	var lit := maxf(n.x * 0.45 - n.y * 0.40 + nz * 0.80, 0.0)
	var v := 0.62 + 0.50 * lit
	v += 0.20 * _spot(q, Vector2(34, 158 - vol * 0.7), Vector2(64, 13))
	return _hair(v)


## The jersey: lighter on top of the pads, darker under them and down the
## far side.
func _shade_jersey(p: Vector2) -> Color:
	var q := Vector2(p.x - CX, p.y)
	var v := 0.90 + 0.08 * clampf(q.x / 240.0, -1.0, 1.0)
	for sx in [-1.0, 1.0]:
		v += (0.20 if sx > 0.0 else 0.11) * _spot(q, Vector2(sx * 150, 436), Vector2(80, 22))  # top of the pad
		v -= 0.10 * _spot(q, Vector2(sx * 140, 520), Vector2(70, 22))                         # under the pad
	v += 0.06 * _spot(q, Vector2(10, 560), Vector2(70, 50))    # the chest
	v -= 0.16 * _spot(q, Vector2(0, 470), Vector2(80, 26))     # the neck's shadow at the collar
	v -= 0.12 * clampf((q.y - 570.0) / 70.0, 0.0, 1.0)
	return _tone(_kit.jersey, v)


## Strands, curls or stubble drawn over a hair shape.
func _hair_texture(poly: PackedVector2Array, style: String, vol: float) -> void:
	var light := Color(_hair(1.35), 0.10)
	var dark := Color(_hair(0.45), 0.16)
	match style:
		"curly", "afro":
			# Curls: small arcs scattered over the shape.
			for i in 90:
				var a := float(i) * 2.399963  # golden angle: an even scatter
				var r := sqrt(float(i) / 90.0)
				var c := _p(cos(a) * r * (_f.cheek + 20.0 + vol), 200.0 - vol * 0.4 + sin(a) * r * (70.0 + vol))
				if Geometry2D.is_point_in_polygon(c, poly):
					draw_arc(c, 5.0 + float(i % 3), a, a + 3.6, 8, dark if i % 2 == 0 else light, 2.0, true)
		"buzz":
			# Stubble: short flecks.
			for i in 140:
				var a := float(i) * 2.399963
				var r := sqrt(float(i) / 140.0)
				var c := _p(cos(a) * r * (_f.cheek + 4.0), 196.0 + sin(a) * r * 58.0)
				if Geometry2D.is_point_in_polygon(c, poly):
					draw_line(c, c + Vector2(1.5, -3.0), dark, 1.3, true)
		_:
			# Strands combed back from the hairline, fanning to the sides.
			for i in 15:
				var t := (float(i) + 0.5) / 15.0 * 2.0 - 1.0
				var from := _p(t * (_f.cheek - 14.0), 190.0 + absf(t) * 34.0)
				var mid := _p(t * (_f.cheek + 2.0), 164.0 - vol * 0.5 + absf(t) * 30.0)
				var to := _p(t * (_f.cheek - 24.0) + 8.0, 142.0 - vol + absf(t) * 34.0)
				var strand := PackedVector2Array()
				for q in _smooth(PackedVector2Array([from, mid, to]), false, 8):
					if Geometry2D.is_point_in_polygon(q, poly):
						strand.append(q)
				if strand.size() >= 2:
					draw_polyline(strand, dark if i % 2 == 0 else light, 2.2, true)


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


## A shape shaded point by point: shade.call(point) gives the color there, so
## light and shadow blend smoothly and stop exactly at the shape's edge. The
## shape is filled with a mesh of points `step` apart.
func _shaded(pts: PackedVector2Array, shade: Callable, step := 10.0) -> void:
	if pts.size() < 3:
		return
	var lo := pts[0]
	var hi := pts[0]
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var verts := PackedVector2Array(pts)
	var row := 0
	var y := lo.y + step * 0.5
	while y < hi.y:
		var x := lo.x + (step * 0.5 if row % 2 == 0 else step)
		while x < hi.x:
			var q := Vector2(x, y)
			if Geometry2D.is_point_in_polygon(q, pts):
				verts.append(q)
			x += step
		y += step * 0.87
		row += 1
	var tris := Geometry2D.triangulate_delaunay(verts)
	var idx := PackedInt32Array()
	for i in range(0, tris.size(), 3):
		var mid := (verts[tris[i]] + verts[tris[i + 1]] + verts[tris[i + 2]]) / 3.0
		if Geometry2D.is_point_in_polygon(mid, pts):
			idx.append(tris[i])
			idx.append(tris[i + 1])
			idx.append(tris[i + 2])
	if idx.is_empty():
		return
	var cols := PackedColorArray()
	for q in verts:
		cols.append(shade.call(q))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), idx, verts, cols)
	# Polygons have hard edges: an antialiased outline in the edge's own colors.
	var edge := PackedColorArray()
	for i in pts.size():
		edge.append(cols[i])
	draw_polyline_colors(_close(pts), _close_colors(edge), 1.4, true)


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
