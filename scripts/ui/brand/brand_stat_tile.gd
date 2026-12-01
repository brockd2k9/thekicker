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
	_fit_caption()
	var final_text := BrandMotion.number_text(value, number_format)
	var font := _num.get_theme_font("font")
	var others := _row.get_combined_minimum_size().x - _num.get_combined_minimum_size().x
	if _coin != null:
		others -= _coin.custom_minimum_size.x  # the coin is sized with the number below
	var room := size.x - Brand.PAD_X * 2 - others
	var px := int(Brand.TYPE["Display"][1])
	var floor_px := int(Brand.TYPE["Heading"][1])
	while px > floor_px and font.get_string_size(final_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x \
			+ _coin_px(px) > room:
		px -= 4
	_size_coin(px)
	_num.add_theme_font_size_override("font_size", px)
	_num.custom_minimum_size.x = font.get_string_size(final_text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


## A long caption ("GLORY POINTS" on a third-width tile) stays on one line:
## its text shrinks a little (down to 3/4 of Eyebrow size) so the tile keeps
## the same height as its neighbours. Only past that does it wrap.
func _fit_caption() -> void:
	var font := _cap.get_theme_font("font")
	var text := _cap.text.to_upper() if _cap.uppercase else _cap.text
	var room := size.x - Brand.PAD_X * 2
	var px := int(Brand.TYPE["Eyebrow"][1])
	var floor_px := roundi(px * 0.75)
	while px > floor_px and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	var fits := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room
	_cap.add_theme_font_size_override("font_size", px)
	_cap.autowrap_mode = TextServer.AUTOWRAP_OFF if fits else TextServer.AUTOWRAP_WORD_SMART


## The coin's width (with its gap) beside a number of `px` (0 without a coin).
func _coin_px(px: int) -> float:
	return 0.0 if _coin == null else roundf(px * 0.55) + Brand.SPACE_2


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
