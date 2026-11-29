class_name BrandSegmented
extends PanelContainer
## Segmented toggle (one of a few options, e.g. Light / Normal / Hard): a dark
## track, the selected segment white with black text.
## Scene: scenes/ui/brand/segmented_toggle.tscn, or BrandSegmented.make().
##
## The one tab / toggle component for the game: tap-safe on touch screens
## (every segment is a plain Button in a ButtonGroup that fires on release,
## like any button), and the selection is restyled in place: a pick never
## rebuilds the control, so a listener can rebuild everything around it.

signal option_selected(index: int)

@export var options: PackedStringArray = ["One", "Two"]
@export var selected := 0
## Options that can't be picked right now.
@export var disabled_options: PackedInt32Array = []
## 0: one row. N: rows of N (e.g. 2 for four long words in a narrow popup).
@export var columns := 0
## Segment text size (0: the theme's).
@export var font_size := 0

var _buttons: Array[Button] = []


## A toggle from code: options, the selected index, and what a pick does.
static func make(opts: PackedStringArray, pick: int, on_pick: Callable, cols := 0) -> BrandSegmented:
	var seg: BrandSegmented = load("res://scenes/ui/brand/segmented_toggle.tscn").instantiate()
	seg.options = opts
	seg.selected = pick
	seg.columns = cols
	seg.option_selected.connect(on_pick)
	return seg


func _ready() -> void:
	theme_type_variation = "SegmentTrack"
	var row: Container
	if columns > 0:
		var grid := GridContainer.new()
		grid.columns = columns
		grid.add_theme_constant_override("h_separation", Brand.SPACE_1)
		grid.add_theme_constant_override("v_separation", Brand.SPACE_1)
		row = grid
	else:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", Brand.SPACE_1)
		row = h
	add_child(row)
	var group := ButtonGroup.new()
	for i in options.size():
		var b := Button.new()
		b.name = "Segment%d" % i
		b.theme_type_variation = "SegmentButton"
		b.text = options[i].to_upper()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size.y = Brand.TAP
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.mouse_filter = Control.MOUSE_FILTER_STOP
		b.focus_mode = Control.FOCUS_NONE if OS.has_feature("mobile") else Control.FOCUS_ALL
		if font_size > 0:
			b.add_theme_font_size_override("font_size", font_size)
		b.disabled = i in disabled_options
		b.set_pressed_no_signal(i == selected)
		b.pressed.connect(_on_pressed.bind(i))
		row.add_child(b)
		_buttons.append(b)


func _on_pressed(i: int) -> void:
	BrandMotion.press(_buttons[i])
	UiKit.feedback(&"ui_tap")
	select(i, true)


## Selects option `i` (emit: tell listeners, as a tap does).
func select(i: int, emit := false) -> void:
	selected = i
	for j in _buttons.size():
		_buttons[j].set_pressed_no_signal(j == i)
	if emit:
		option_selected.emit(i)


## The segment buttons (tests, the UI check).
func buttons() -> Array[Button]:
	return _buttons


## Gallery: one segment as hovered / focused.
func preview_state(i: int, state: String) -> void:
	if i >= _buttons.size():
		return
	var b := _buttons[i]
	if state in ["hover", "focus"]:
		b.add_theme_stylebox_override("normal", b.get_theme_stylebox(state))
		b.add_theme_color_override("font_color", Brand.WHITE)
