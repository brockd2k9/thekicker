class_name CareerAvatarScreen
extends MenuScreen
## Edit Look: the avatar creator. The portrait (and the small badge) on top
## update live; below, one row per part of AvatarData: arrows for shapes and
## styles, swatches for colors, switches for the extras. Randomize, Reset,
## Cancel and Save.
##
## Opened two ways:
##   * New Career ("Customize Look"): edit_new(look, number). Save hands the
##     look back to the New Career screen (CareerNewScreen.draft).
##   * Career Hub (tap the portrait): edit_career(). Save writes the look to
##     the open career and saves the slot.

## True when opened from New Career (no career exists yet).
static var for_new := false
## The look being edited when the screen opens (AvatarData.to_dict()).
static var start_look: Dictionary = {}
static var start_number := 3

const SWATCH := 88

var data: AvatarData
var _team: Dictionary = {}
var _number := 3
var _level := ""
var _portrait: KickerAvatar
var _badge: KickerAvatar
## field -> the row's value label (parts), swatch buttons (colors) or switch.
var _values: Dictionary = {}


## Open the creator for the career being made on the New Career screen.
static func edit_new(look: Dictionary, number: int) -> void:
	for_new = true
	start_look = look.duplicate()
	start_number = number
	Screens.go(Screens.CAREER_AVATAR)


## Open the creator for the open career (GameState.career).
static func edit_career() -> void:
	for_new = false
	Screens.go(Screens.CAREER_AVATAR)


func _ready() -> void:
	var m: CareerManager = GameState.career
	if not for_new and m == null:
		Screens.go(Screens.CAREER)
		return
	if for_new:
		data = AvatarData.from_dict(start_look)
		_team = TeamDatabase.start_team()
		_number = start_number
		_level = CareerData.STAGE_HIGH_SCHOOL
	else:
		data = AvatarData.from_dict(m.data.player.get("appearance", {}))
		_team = m.data.team
		_number = int(m.data.player.get("number", 0))
		_level = m.data.stage
	super._ready()


func _apply_look() -> void:
	if for_new:
		UiKit.reset_palette()
	else:
		CareerScreen.apply_career_look(GameState.career)


func music_cue() -> StringName:
	return &"menu" if for_new else &"training"


func _build(col: VBoxContainer) -> void:
	# Preview: the portrait, and beside it the badge and the quick buttons.
	var top := HBoxContainer.new()
	top.name = "Preview"
	top.add_theme_constant_override("separation", 16)
	col.add_child(top)
	_portrait = KickerAvatar.create(data.to_dict(), _team, _number, _level, KickerAvatar.Framing.PORTRAIT, 248.0)
	_portrait.name = "Avatar"
	top.add_child(_portrait)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 12)
	top.add_child(side)
	_badge = KickerAvatar.create(data.to_dict(), _team, _number, _level, KickerAvatar.Framing.BADGE, 104.0)
	_badge.name = "Badge"
	side.add_child(_badge)
	var random_b := UiKit.button("Randomize", randomize_look, UiKit.SECONDARY, "fast")
	random_b.name = "Randomize"
	side.add_child(random_b)
	var reset_b := UiKit.button("Reset", reset_look, UiKit.SECONDARY, "back")
	reset_b.name = "Reset"
	side.add_child(reset_b)

	var list := UiKit.scroll_list(col)
	for f in AvatarData.FIELDS:
		match str(f["kind"]):
			"part":
				list.add_child(_part_row(f))
			"color":
				list.add_child(_color_row(f))
			"toggle":
				list.add_child(_toggle_row(f))

	var save_b := UiKit.button("Save Look", save_look, UiKit.PRIMARY)
	save_b.name = "Save"
	col.add_child(CareerUi.button_row([UiKit.button("Cancel", go_back, UiKit.SECONDARY, "back"), save_b]))
	_refresh()


## "HAIR  [<]  Side Part  [>]"
func _part_row(f: Dictionary) -> Control:
	var field: String = f["field"]
	var h := _row(str(f["label"]))
	var value := UiKit.label("", 30)
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.custom_minimum_size.x = 190
	for d in [-1, 1]:
		var b := UiKit.button("", step.bind(field, d), UiKit.SECONDARY, "back" if d < 0 else "next")
		b.name = "Prev" if d < 0 else "Next"
		b.custom_minimum_size = Vector2(UiKit.BUTTON_HEIGHT, UiKit.BUTTON_HEIGHT)
		h.add_child(b)
		if d < 0:
			h.add_child(value)
	_values[field] = value
	return h.get_meta("card")


## A label over a row of color swatches.
func _color_row(f: Dictionary) -> Control:
	var field: String = f["field"]
	var parts := UiKit.card(Color(0, 0, 0, 0), 8)
	var v: VBoxContainer = parts[1]
	(parts[0] as Control).name = "Row_" + field
	v.add_child(UiKit.label(str(f["label"]).to_upper(), 24, UiKit.MUTED, UiTokens.FONT_CONDENSED))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	flow.add_theme_constant_override("v_separation", 10)
	v.add_child(flow)
	var cols := AvatarData.colors(field)
	# Shown light to dark; each swatch still saves its own index.
	var order: Array = range(cols.size())
	order.sort_custom(func(a: int, b: int) -> bool: return cols[a].get_luminance() > cols[b].get_luminance())
	var buttons := {}
	for i in order:
		var b := Button.new()
		b.name = "Swatch%d" % i
		b.custom_minimum_size = Vector2(SWATCH, SWATCH)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			UiKit.feedback(&"ui_tap")
			set_value(field, i))
		flow.add_child(b)
		buttons[i] = b
	_values[field] = buttons
	return parts[0]


## "EYE BLACK  [ On ]"
func _toggle_row(f: Dictionary) -> Control:
	var field: String = f["field"]
	var h := _row(str(f["label"]))
	var b := UiKit.button("Off", func() -> void: set_value(field, not bool(data.get(field))))
	b.name = "Toggle"
	b.custom_minimum_size.x = 190 + UiKit.BUTTON_HEIGHT * 2 + 16
	h.add_child(b)
	_values[field] = b
	return h.get_meta("card")


## A card with the row's label on the left; returns the HBox to fill.
func _row(label: String) -> HBoxContainer:
	var parts := UiKit.card(Color(0, 0, 0, 0), 8)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	(parts[1] as VBoxContainer).add_child(h)
	var l := UiKit.label(label.to_upper(), 24, UiKit.MUTED, UiTokens.FONT_CONDENSED)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	(parts[0] as Control).name = "Row_" + label.to_snake_case()
	h.set_meta("card", parts[0])
	return h


## The next (dir 1) or previous (dir -1) option of a part, wrapping around.
func step(field: String, dir: int) -> void:
	var opts := AvatarData.options(field)
	var i := opts.find(str(data.get(field)))
	set_value(field, opts[wrapi(i + dir, 0, opts.size())])


func set_value(field: String, value: Variant) -> void:
	data.set(field, value)
	_refresh()


func randomize_look() -> void:
	var keep := data
	data = AvatarData.random()
	for k in ["eye_black", "headband", "helmet"]:
		data.set(k, keep.get(k))
	_refresh()


## Back to the look the screen opened with.
func reset_look() -> void:
	data = AvatarData.from_dict(start_look if for_new else GameState.career.data.player.get("appearance", {}))
	_refresh()


func _refresh() -> void:
	var look := data.to_dict()
	_portrait.setup(look, _team, _number, _level)
	_badge.setup(look, _team, _number, _level)
	for f in AvatarData.FIELDS:
		var field: String = f["field"]
		match str(f["kind"]):
			"part":
				(_values[field] as Label).text = AvatarData.option_name(str(data.get(field)))
			"color":
				var cols := AvatarData.colors(field)
				var buttons: Dictionary = _values[field]
				for i in buttons:
					var on: bool = int(data.get(field)) == i
					var box := StyleBoxFlat.new()
					box.bg_color = cols[i]
					box.set_border_width_all(6 if on else 2)
					box.border_color = Brand.WHITE if on else Brand.INK_3
					for state in ["normal", "hover", "pressed", "focus"]:
						(buttons[i] as Button).add_theme_stylebox_override(state, box)
			"toggle":
				var b: Button = _values[field]
				var on := bool(data.get(field))
				b.text = "ON" if on else "OFF"
				b.add_theme_color_override("font_color", Brand.RED_HOT if on else UiKit.MUTED)


func save_look() -> void:
	if for_new:
		CareerNewScreen.draft["look"] = data.to_dict()
		Screens.go(Screens.CAREER_NEW)
		return
	var m: CareerManager = GameState.career
	m.data.player["appearance"] = data.to_dict()
	m.save()
	Toast.show_message("Look saved", "Your portrait is updated everywhere.")
	Screens.go(Screens.CAREER_HUB)


func go_back() -> void:
	Screens.go(Screens.CAREER_NEW if for_new else Screens.CAREER_HUB)
