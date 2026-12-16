class_name CareerNewScreen
extends MenuScreen
## New Career: name, jersey number, look (the KickerAvatar portrait), starting school
## (data/career/world.json). Creates the career in the chosen slot and opens
## the Hub.

## Set by the Career menu before opening this screen.
static var slot: int = 1
## Dev/testing: show the web name chooser on any platform (tools/ui_check).
static var force_name_chooser := false
## What's been entered so far ({name, number, look}), kept while the Edit
## Look screen is open. Cleared when the career is made or the screen is left.
static var draft: Dictionary = {}
## How many suggested names the chooser shows at a time.
const SUGGESTIONS := 6

var _name: LineEdit
var _number := 3
## The look (AvatarData.to_dict()): set on the Edit Look screen or by Random.
var _look: Dictionary = AvatarData.new().to_dict()
var _school := ""
var _number_label: Label
var _face: KickerAvatar
var _start: Button


func _build(col: VBoxContainer) -> void:
	if draft.has("look"):
		_look = AvatarData.from_dict(draft["look"]).to_dict()
	_number = int(draft.get("number", _number))
	_name = LineEdit.new()
	_name.placeholder_text = "Your name"
	_name.max_length = 20
	_name.custom_minimum_size.y = 88
	_name.add_theme_font_size_override("font_size", 34)
	_name.text_changed.connect(func(_t: String) -> void: _update_start())
	# Phones (native apps): ask for the on-screen keyboard explicitly on every
	# tap (Godot's own request can be missed), and close it on Enter / Done.
	# Phone browsers can't open it this way: they get the name chooser instead.
	if not uses_name_chooser():
		_name.virtual_keyboard_enabled = true
		_name.virtual_keyboard_show_on_focus = true
		_name.focus_mode = Control.FOCUS_ALL
		_name.gui_input.connect(_on_name_input)
		_name.text_submitted.connect(func(_t: String) -> void: _name.release_focus())
	col.add_child(_name)

	# Number + appearance.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_face = KickerAvatar.create({}, TeamDatabase.start_team(), _number, CareerData.STAGE_HIGH_SCHOOL,
		KickerAvatar.Framing.PORTRAIT, 176.0)
	_face.name = "Avatar"
	row.add_child(_face)
	var opts := VBoxContainer.new()
	opts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opts.add_theme_constant_override("separation", 8)
	row.add_child(opts)
	var num_row := HBoxContainer.new()
	opts.add_child(num_row)
	_number_label = UiKit.label("", 30)
	_number_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	num_row.add_child(_number_label)
	for d in [-1, 1]:
		var b := UiKit.button("-" if d < 0 else "+", func() -> void:
			_number = wrapi(_number + d, 1, 100)
			_refresh_look())
		b.custom_minimum_size = Vector2(UiKit.BUTTON_HEIGHT, UiKit.BUTTON_HEIGHT)
		num_row.add_child(b)
	var edit_b := UiKit.button("Edit Look", func() -> void:
		draft = {"name": _name.text, "number": _number, "look": _look}
		CareerAvatarScreen.edit_new(_look, _number), UiKit.SECONDARY, "pencil")
	edit_b.name = "EditLook"
	var random_b := UiKit.button("Random", func() -> void:
		_look = AvatarData.random().to_dict()
		_refresh_look())
	random_b.name = "RandomLook"
	for b in [edit_b, random_b]:
		b.add_theme_font_size_override("font_size", 28)
	opts.add_child(CareerUi.button_row([edit_b, random_b]))

	# Every career starts at Hoboken High School (TeamDatabase.start_team).
	col.add_child(UiKit.section("YOUR SCHOOL"))
	var s := TeamDatabase.start_team()
	var parts := UiKit.card(CareerUi.html_color(str(s.get("colors", ["#7d838c"])[0])), 4)
	(parts[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var school_row := HBoxContainer.new()
	school_row.add_theme_constant_override("separation", UiTokens.GAP)
	school_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parts[1] as VBoxContainer).add_child(school_row)
	var logo := TeamLogos.view(s, TeamLogos.SIZE_HERO)
	logo.name = "SchoolLogo"
	school_row.add_child(logo)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	school_row.add_child(v)
	v.add_child(UiKit.label("%s %s" % [s.get("name", ""), s.get("nickname", "")], 30))
	v.add_child(UiKit.label("%s  -  %s" % [s.get("city", ""), s.get("conference", "")], 22, UiKit.MUTED))
	v.add_child(UiKit.label("Every career starts here: freshman kicker at %s." % s.get("name", ""), 22, UiKit.MUTED))
	col.add_child(parts[0])
	_school = str(s.get("id", ""))
	_start = UiKit.button("Start Career", _create, UiKit.PRIMARY)
	col.add_child(CareerUi.button_row([UiKit.button("Back", go_back), _start]))
	if uses_name_chooser():
		_setup_name_chooser()
	if str(draft.get("name", "")) != "":
		_name.text = str(draft["name"])
	_refresh_look()
	_update_start()


func go_back() -> void:
	draft = {}
	Screens.go(Screens.CAREER)


func _on_name_input(e: InputEvent) -> void:
	var released: bool = (e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT \
			and not e.pressed) or (e is InputEventScreenTouch and not e.pressed)
	if released:
		_show_keyboard.call_deferred()


func _show_keyboard() -> void:
	if not is_instance_valid(_name) or not _name.is_inside_tree():
		return
	if not _name.has_focus():
		_name.grab_focus()
	_name.edit()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(_name.text, _name.get_global_rect(),
			DisplayServer.KEYBOARD_TYPE_DEFAULT, _name.max_length, _name.caret_column)


## Leaving the screen closes the keyboard.
func _exit_tree() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()


func _refresh_look() -> void:
	var s := TeamDatabase.team(_school)
	_face.setup(_look, s if not s.is_empty() else TeamDatabase.start_team(), _number,
		CareerData.STAGE_HIGH_SCHOOL)
	_number_label.text = "Jersey  #%d" % _number


# --- name chooser (web build on touch devices) -----------------------------------------
# Phone browsers often don't open their keyboard for a Godot text field (the
# page can only raise the keyboard from inside the tap itself, and Godot reads
# taps a frame later). So on the web on touch devices the name field becomes
# a button: it opens a list of suggested names (data/career/world.json
# "names") with a Shuffle button. Desktop, Android and iOS apps type as before.

## True on the web build when the device has a touch screen (phones, tablets).
static func uses_name_chooser() -> bool:
	if force_name_chooser:
		return true
	return OS.has_feature("web") and (OS.has_feature("web_android") or OS.has_feature("web_ios")
		or DisplayServer.is_touchscreen_available())


func _setup_name_chooser() -> void:
	_name.editable = false
	_name.focus_mode = Control.FOCUS_NONE
	_name.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_name.placeholder_text = "Tap to pick a name"
	_name.add_theme_color_override("font_uneditable_color", UiKit.TEXT)
	_name.right_icon = UiIcons.texture("pencil", UiKit.ACCENT, 32)
	_name.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			UiKit.feedback(&"ui_tap")
			_open_name_chooser())
	# Start with a name filled in, so nothing blocks the first career.
	_set_name(_random_names(1)[0])


func _set_name(n: String) -> void:
	_name.text = n.left(_name.max_length)
	_update_start()


## n different "First Last" names from the world's name lists.
func _random_names(n: int) -> Array:
	var names: Dictionary = CareerContent.world().get("names", {})
	var firsts: Array = names.get("first", ["Sam"])
	var lasts: Array = names.get("last", ["Kicker"])
	var out: Array = []
	var guard := 0
	while out.size() < n and guard < 200:
		guard += 1
		var full := "%s %s" % [firsts.pick_random(), lasts.pick_random()]
		if not full in out and full != _name.text:
			out.append(full)
	return out


func _open_name_chooser() -> void:
	if get_node_or_null("Modal") != null:
		return
	var v := UiKit.modal(self, "Pick a Name")
	var root := UiKit.modal_root(v)
	var grid := GridContainer.new()
	grid.columns = 1  # one name per row: long names never clip
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	v.add_child(grid)
	var fill := func() -> void:
		for ch in grid.get_children():
			ch.queue_free()
		for n in _random_names(SUGGESTIONS):
			var b := UiKit.button(n, func() -> void:
				_set_name(n)
				root.queue_free())
			b.text = n  # a name keeps its own case (upper case runs too wide)
			b.clip_text = true
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(b)
	fill.call()
	v.add_child(UiKit.button("Shuffle", fill, UiKit.PRIMARY, "fast"))
	v.add_child(UiKit.button("Cancel", root.queue_free, UiKit.SECONDARY, "back"))


func _update_start() -> void:
	_start.disabled = _school == "" or _name.text.strip_edges() == ""
	_start.text = "Start Career" if not _start.disabled else \
		("Pick a Name" if uses_name_chooser() else "Enter a Name")


func _create() -> void:
	var m := CareerManager.create(slot, _name.text.strip_edges(), _number,
		_look)
	draft = {}
	GameState.career = m
	GameState.store_deliver()  # Glory Cash bought before this career existed
	Screens.go(Screens.CAREER_HUB)
