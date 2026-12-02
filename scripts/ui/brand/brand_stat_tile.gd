class_name BrandStatTile
extends PanelContainer
## A number with a label: the eyebrow caption, a big white numeral (counts up
## when shown), an optional unit and a delta. highlight: a red rule on top
## (the key number of a screen). Scene: scenes/ui/brand/stat_tile.tscn.

@export var caption := "Stat"
@export var value := 0.0
## Number format: "%d", "%s" (with commas), "%.1f".
@export var number_format := "%d"
@export var unit := ""
## "+3" / "-2": shown under the number (white gain, red loss).
@export var delta := ""
@export var highlight := false
@export var count_up := true
## Size the number for the widest of these as well as the value: a tile whose
## number will grow ("9,999", "88.8K") keeps one size from the start instead of
## shrinking later. Empty: sized for the value alone.
var fit_samples: PackedStringArray = []
## Size the number as if a currency emblem sat beside it (a plain tile in a row
## with currency tiles then matches them).
var fit_coin_room := false
## Tiles that share one number size and one caption size: the smallest any of
## them needs (a row of tiles reads as one set). Includes this tile.
var group: Array = []
var _want_num := 0
var _want_cap := 0

var _num: Label
var _row: HBoxContainer
var _cap: Label
## The Glory Cash coin beside the number (a Glory Cash tile only).
var _coin: TextureRect
var _currency := ""  ## BrandIcons.currency_icon of the caption ("" = no coin)


func _ready() -> void:
	theme_type_variation = "TileHighlight" if highlight else "Tile"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(v)
	var cap := BrandTheme.label(caption, "Eyebrow")
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # one line when _fit can shrink it
	v.add_child(cap)
	_cap = cap
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Brand.SPACE_2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	# A Glory Cash tile: the coin beside the number (the caption stays one line),
	# sized with the number (_fit). Balances from 10,000 up read 12.3K / 1.2M,
	# so the tile never squeezes them; the full amount is on Skills and Stats.
	_currency = BrandIcons.currency_icon(caption)
	if _currency != "":
		_coin = TextureRect.new()
		_coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_coin)
		number_format = "%k"
		_size_coin(int(Brand.TYPE["Display"][1]))
	_num = BrandTheme.label(BrandMotion.number_text(value, number_format), "Display")
	row.add_child(_num)
	_row = row
	if unit != "":
		var u := BrandTheme.label(unit, "Subhead", Brand.GREY)
		u.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(u)
	if delta != "":
		v.add_child(BrandTheme.label(delta, "Caption", Brand.RED_HOT if delta.begins_with("-") else Brand.WHITE))
	if count_up and value != 0.0:
		BrandMotion.count_up(_num, 0.0, value, number_format)
	resized.connect(_fit)
	_fit.call_deferred()


## Big numbers shrink (from Display down to Heading size) until the final
## value fits the tile: long numbers are never cut off.
func _fit() -> void:
	if _num == null:
		return
	_want_cap = _caption_px()
	var font := _num.get_theme_font("font")
	var others := _row.get_combined_minimum_size().x - _num.get_combined_minimum_size().x
	if _coin != null:
		others -= _coin.custom_minimum_size.x  # the coin is sized with the number below
	var room := size.x - Brand.PAD_X * 2 - others
	var texts := _fit_texts()
	var px := int(Brand.TYPE["Display"][1])
	var floor_px := int(Brand.TYPE["Heading"][1])
	while px > floor_px and _widest(font, texts, px) + _coin_px(px) > room:
		px -= 4
	_want_num = px
	var members: Array = group.filter(func(t: Variant) -> bool: return is_instance_valid(t)) if not group.is_empty() else [self]
	var num_px := px
	var cap_px := _want_cap
	for t in members:
		if t._want_num > 0:
			num_px = mini(num_px, t._want_num)
		if t._want_cap > 0:
			cap_px = mini(cap_px, t._want_cap)
	for t in members:
		t._apply(num_px, cap_px)


## The value's text and every fit sample (what the number must have room for).
func _fit_texts() -> PackedStringArray:
	var texts := PackedStringArray([BrandMotion.number_text(value, number_format)])
	texts.append_array(fit_samples)
	return texts


static func _widest(font: Font, texts: PackedStringArray, px: int) -> float:
	var w := 0.0
	for s in texts:
		w = maxf(w, font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return w


## Applies a number size and a caption size (the group's shared ones).
func _apply(num_px: int, cap_px: int) -> void:
	if _num == null:
		return
	_size_coin(num_px)
	var font := _num.get_theme_font("font")
	_num.add_theme_font_size_override("font_size", num_px)
	# Room for the widest sample too, so the tile never changes as the value grows.
	_num.custom_minimum_size.x = _widest(font, _fit_texts(), num_px)
	var cfont := _cap.get_theme_font("font")
	var ctext := _cap.text.to_upper() if _cap.uppercase else _cap.text
	_cap.add_theme_font_size_override("font_size", cap_px)
	var fits := cfont.get_string_size(ctext, HORIZONTAL_ALIGNMENT_LEFT, -1, cap_px).x <= size.x - Brand.PAD_X * 2
	_cap.autowrap_mode = TextServer.AUTOWRAP_OFF if fits else TextServer.AUTOWRAP_WORD_SMART


## A long caption ("GLORY POINTS" on a third-width tile) stays on one line:
## the size it needs, shrinking a little (down to 3/4 of Eyebrow size) so the
## tile keeps the same height as its neighbours. Only past that does it wrap.
func _caption_px() -> int:
	var font := _cap.get_theme_font("font")
	var text := _cap.text.to_upper() if _cap.uppercase else _cap.text
	var room := size.x - Brand.PAD_X * 2
	var px := int(Brand.TYPE["Eyebrow"][1])
	var floor_px := roundi(px * 0.75)
	while px > floor_px and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	return px


## The coin's width (with its gap) beside a number of `px` (0 without a coin).
func _coin_px(px: int) -> float:
	return 0.0 if _coin == null and not fit_coin_room else roundf(px * 0.55) + Brand.SPACE_2


func _size_coin(px: int) -> void:
	if _coin == null:
		return
	var c := roundi(px * 0.55)
	_coin.texture = BrandIcons.texture(_currency, Brand.WHITE, c)
	_coin.custom_minimum_size = Vector2(c, c)


## Sets the number (counting up from the old one).
func set_value(v: float) -> void:
	var old := value
	value = v
	if _num != null:
		BrandMotion.count_up(_num, old, v, number_format)
