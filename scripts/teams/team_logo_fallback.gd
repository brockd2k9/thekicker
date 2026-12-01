class_name TeamLogoFallback
extends Texture2D
## The logo of a team without a logo file (TeamLogos.fallback): a shield in
## the broadcast style, drawn as vectors so it's sharp at any size:
## a black shield, a team-color rim, white initials and a short red rule.
## Colors come from Brand; the team color only as the rim (an accent).
## Works anywhere a texture is drawn as a rectangle (TextureRect, Button
## icons, draw_texture_rect); it has no pixels (get_image() is empty).

## Nominal size; the shield scales to whatever rectangle it's drawn in.
const SIZE := 256
## Shield outline in a unit square (x, y in 0-1): flat top with clipped
## corners (the broadcast cut), straight sides, curved to a point.
const _SHIELD_TOP := [Vector2(0.17, 0.06), Vector2(0.83, 0.06), Vector2(0.91, 0.14), Vector2(0.91, 0.52)]

var initials := "?"
var team_color: Color = Brand.GREY

var _outline: PackedVector2Array


func _get_width() -> int:
	return SIZE


func _get_height() -> int:
	return SIZE


func _has_alpha() -> bool:
	return true


func _is_pixel_opaque(x: int, y: int) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(x, y) / float(SIZE), _shape())


func _draw(to_canvas_item: RID, pos: Vector2, modulate: Color, _transpose: bool) -> void:
	_paint(to_canvas_item, Rect2(pos, Vector2(SIZE, SIZE)), modulate)


func _draw_rect(to_canvas_item: RID, rect: Rect2, _tile: bool, modulate: Color, _transpose: bool) -> void:
	_paint(to_canvas_item, rect, modulate)


func _draw_rect_region(to_canvas_item: RID, rect: Rect2, _src_rect: Rect2, modulate: Color,
		_transpose: bool, _clip_uv: bool) -> void:
	_paint(to_canvas_item, rect, modulate)


## The shield outline (unit square), built once.
func _shape() -> PackedVector2Array:
	if _outline.is_empty():
		var pts := PackedVector2Array(_SHIELD_TOP)
		# Right side curves down to the point at the bottom center, then up the left.
		var right := [Vector2(0.91, 0.52), Vector2(0.91, 0.76), Vector2(0.70, 0.88), Vector2(0.5, 0.96)]
		for i in range(1, 13):
			pts.append(_bezier(right, i / 12.0))
		for i in range(11, -1, -1):
			var p := _bezier(right, i / 12.0)
			pts.append(Vector2(1.0 - p.x, p.y))
		for i in range(_SHIELD_TOP.size() - 2, 0, -1):
			var q: Vector2 = _SHIELD_TOP[i]
			pts.append(Vector2(1.0 - q.x, q.y))
		_outline = pts
	return _outline


static func _bezier(c: Array, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * u * c[0] + 3.0 * u * u * t * c[1] + 3.0 * u * t * t * c[2] + t * t * t * c[3]


## The shape scaled into a square of side s at origin o, shrunk toward the
## center by inset (share of the side).
func _placed(o: Vector2, s: float, inset: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var c := Vector2(0.5, 0.52)
	var k := 1.0 - 2.0 * inset
	for p in _shape():
		out.append(o + ((p - c) * k + c) * s)
	return out


func _paint(ci: RID, rect: Rect2, modulate: Color) -> void:
	# Square, centered in the rectangle (never stretched).
	var s := minf(rect.size.x, rect.size.y)
	var o := rect.position + (rect.size - Vector2(s, s)) * 0.5
	var layers := [[0.0, Brand.INK_0], [0.035, team_color], [0.085, Brand.INK_1]]
	for l in layers:
		var poly := _placed(o, s, l[0])
		RenderingServer.canvas_item_add_polygon(ci, poly, PackedColorArray([(l[1] as Color) * modulate]))
	# Red rule under the initials.
	var rule := Rect2(o + Vector2(s * 0.34, s * 0.64), Vector2(s * 0.32, maxf(s * 0.035, 1.0)))
	RenderingServer.canvas_item_add_rect(ci, rule, Brand.RED * modulate)
	# White initials, sized to fit the shield's width.
	var font := BrandTheme.font(Brand.FONT_HEAD)
	var n := maxi(initials.length(), 1)
	var fs := maxi(int(s * (0.36 if n <= 2 else 0.29)), 6)
	var w := font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var max_w := s * 0.62
	if w > max_w:
		fs = maxi(int(fs * max_w / w), 6)
		w = font.get_string_size(initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	# Baseline so the capitals (about 0.72 of the ascent tall) center above the rule.
	var base_y := o.y + s * 0.45 + font.get_ascent(fs) * 0.36
	font.draw_string(ci, Vector2(o.x + (s - w) * 0.5, base_y), initials, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
		Brand.WHITE * modulate)
