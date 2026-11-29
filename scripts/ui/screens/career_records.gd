extends CareerScreen
## Records Book (Hub → Records): all-time record lists (RecordBook).
##   Level:  High School | College | Pro
##   Scope:  League / Conference / Division / Team (a picker; the team scope
##           starts at your team), and Single Season | Career
##   Category: ◀ name ▶ (tap the name for the full list of categories)
## The list shows rank, name, team, years and value, with your entries
## highlighted; "Your best" (pinned above Back) says how far you are from the
## next rank and from #1. Rows are pooled RecordRow scenes; a scope's lists
## are built the first time they're shown (big ones on a worker thread).

const ROW := preload("res://scenes/ui/record_row.tscn")

## Remembered while the game runs, so coming back opens the same list.
static var level := ""
static var scope := {}  # level -> scope key
static var span := RecordBook.SEASON
static var cat := "fg_made"

var _head: VBoxContainer
var _list: VBoxContainer
var _rows: Array = []
var _note: Label
var _best: VBoxContainer
var _task := -1


func _build(col: VBoxContainer) -> void:
	col.add_child(UiKit.title_block("Records", "All-time record book"))
	if level == "":
		level = CareerRecords.level_of(CareerScreen.look_stage(career.data))
	_head = VBoxContainer.new()
	_head.add_theme_constant_override("separation", 10)
	col.add_child(_head)
	_list = UiKit.scroll_list(col)
	_list.add_theme_constant_override("separation", 8)
	_note = UiKit.label("", 26, UiKit.MUTED)
	_list.add_child(_note)
	var parts := UiKit.card(UiKit.ACCENT, 2)
	_best = parts[1]
	col.add_child(parts[0])
	col.add_child(UiKit.button("Back", go_back, UiKit.SECONDARY, "back"))
	_refresh()


func _exit_tree() -> void:
	if _task >= 0 and OS.has_feature("threads"):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## The scope shown for a level: the one picked before, else your team there
## (the last you played for), else the level's widest scope.
func _scope_key() -> String:
	if scope.has(level):
		return str(scope[level])
	var key := ""
	var team := _my_team(level)
	if team != "":
		key = "team:" + team
	else:
		key = str(RecordBook.scopes(level, RecordBook.KINDS[level][0])[0]["key"])
	scope[level] = key
	return key


## Your team at a level: the one you play for now, else the last you played
## for there ("" if none has a record book).
func _my_team(lv: String) -> String:
	var team := str(career.data.team.get("id", "")) if CareerRecords.level_of(career.data.stage) == lv else ""
	if team == "":
		var mine := RecordBook.my_seasons(career.data, lv)
		if not mine.is_empty():
			team = str(mine[mine.size() - 1]["team"])
	return team if team != "" and not RecordBook.scopes_of_team(lv, team).is_empty() else ""


func _refresh() -> void:
	_build_head()
	_show_list()


# --- header: level, scope + span, category ---------------------------------------------------

func _build_head() -> void:
	for ch in _head.get_children():
		_head.remove_child(ch)  # out now: the new header takes its names
		ch.queue_free()
	var names := PackedStringArray()
	for lv in RecordBook.LEVELS:
		names.append(CareerRecords.LEVEL_SHORT[lv] if lv == CareerRecords.LEVEL_HS else CareerRecords.LEVEL_NAMES[lv])
	var levels := BrandSegmented.make(names, RecordBook.LEVELS.find(level), _pick_level)
	levels.name = "Levels"
	_head.add_child(levels)
	var key := _scope_key()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	# The scope as a tappable card: names can be long, so they wrap.
	var parts := CareerUi.card(_pick_scope)
	var sc: PanelContainer = parts[0]
	sc.name = "Scope"
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box: VBoxContainer = parts[1]
	box.add_theme_constant_override("separation", 0)
	box.add_child(UiKit.line(RecordBook.kind_name(level, RecordBook.kind_of(key)).to_upper(), 20, UiKit.ACCENT,
		UiTokens.FONT_CONDENSED))
	box.add_child(UiKit.label(_short_scope(key), 26))
	row.add_child(sc)
	var spans := BrandSegmented.make(PackedStringArray(["Season", "Career"]), RecordBook.SPANS.find(span), _pick_span)
	spans.name = "Spans"
	spans.font_size = 24
	spans.custom_minimum_size.x = 300
	spans.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(spans)
	_head.add_child(row)
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 10)
	cr.add_child(_arrow("back", -1))
	var cb := UiKit.button(RecordBook.CAT_NAMES[cat], _pick_cat, UiKit.PRIMARY)
	cb.name = "Category"
	cb.add_theme_font_size_override("font_size", 28)
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cb.custom_minimum_size.y = UiTokens.TAP_MIN
	cr.add_child(cb)
	cr.add_child(_arrow("next", 1))
	_head.add_child(cr)


func _pick_level(i: int) -> void:
	level = RecordBook.LEVELS[i]
	_refresh()


func _pick_span(i: int) -> void:
	span = RecordBook.SPANS[i]
	_refresh()


## The category arrows (step -1 / +1 through RecordBook.CATS).
func step_cat(step: int) -> void:
	cat = RecordBook.CATS[posmod(RecordBook.CATS.find(cat) + step, RecordBook.CATS.size())]
	_refresh()


## A scope's name for the button: team abbreviations stay readable on phones.
func _short_scope(key: String) -> String:
	if RecordBook.kind_of(key) == "team":
		var t := TeamDatabase.team(key.substr(5))
		return str(t.get("name", ""))
	return RecordBook.scope_name(level, key)


func _arrow(icon: String, step: int) -> Button:
	var b := UiKit.button("", step_cat.bind(step), UiKit.SECONDARY, icon)
	b.name = "Prev" if step < 0 else "Next"
	b.custom_minimum_size = Vector2(UiTokens.TAP_MIN, UiTokens.TAP_MIN)
	return b


# --- the list -----------------------------------------------------------------------------------

func _show_list() -> void:
	var key := _scope_key()
	if not RecordBook.is_cached(level, key):
		_set_rows([])
		_note.text = "Opening the record book..."
		_note.visible = true
		_fill_best({})
		_load(level, key)
		return
	var list := RecordBook.ranked(level, key, span, cat, career.data)
	_set_rows(list)
	_note.visible = list.is_empty()
	_note.text = _empty_text()
	_fill_best(RecordBook.standing(level, key, span, cat, career.data))


## Builds a scope's lists on a worker thread; the screen shows them when done.
## Web builds without threads (itch.io) would run the task inside the tap that
## asked for it, freezing the screen before "Opening..." shows: there the list
## is built on the main thread a couple of frames later instead.
func _load(lv: String, key: String) -> void:
	if _task >= 0:
		return  # _process starts the newest request when this one finishes
	if not OS.has_feature("threads"):
		_task = 0
		_load_inline.call_deferred(lv, key)
		return
	_task = WorkerThreadPool.add_task(RecordBook.baseline.bind(lv, key), false, "record book")
	set_process(true)


func _load_inline(lv: String, key: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	RecordBook.baseline(lv, key)
	_task = -1
	if RecordBook.is_cached(level, _scope_key()):
		_show_list()
	else:
		_load(level, _scope_key())


func _process(_delta: float) -> void:
	if _task < 0:
		set_process(false)
		return
	if not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	# Show the list picked now (it may have changed while loading).
	if RecordBook.is_cached(level, _scope_key()):
		_show_list()
	else:
		_load(level, _scope_key())


func _set_rows(list: Array) -> void:
	while _rows.size() < list.size():
		var r: RecordRow = ROW.instantiate()
		_list.add_child(r)
		_rows.append(r)
	for i in _rows.size():
		var r: RecordRow = _rows[i]
		r.visible = i < list.size()
		if r.visible:
			var e: Dictionary = list[i]
			var tied := (i > 0 and int(list[i - 1]["rank"]) == int(e["rank"])) \
				or (i + 1 < list.size() and int(list[i + 1]["rank"]) == int(e["rank"]))
			r.show_entry(e, cat, tied)
	_list.move_child(_note, 0)


func _empty_text() -> String:
	if cat == "made_60":
		return "Nobody has made a 60-yard field goal here yet."
	if cat == "fg_pct":
		return "No one has the %d attempts needed to qualify yet." % RecordBook.min_att(level, span)
	return "No entries yet."


# --- your best ----------------------------------------------------------------------------------

func _fill_best(st: Dictionary) -> void:
	for ch in _best.get_children():
		ch.queue_free()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_best.add_child(top)
	var cap := UiKit.line("YOUR BEST", 22, UiKit.ACCENT, UiTokens.FONT_CONDENSED)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(cap)
	if st.is_empty():
		_best.add_child(UiKit.label("...", 24, UiKit.MUTED))
		return
	if not st.get("have", false):
		top.add_child(UiKit.line("-", 32, UiKit.MUTED, UiTokens.FONT_DISPLAY))
		_best.add_child(UiKit.label(str(st.get("text", "")), 24, UiKit.MUTED))
		return
	var rank := int(st["rank"])
	if rank > 0:
		top.add_child(UiKit.chip("#%d" % rank, UiKit.GOOD if rank == 1 else UiKit.ACCENT, rank == 1, "", 22))
	var e: Dictionary = st["entry"]
	var when := str(e.get("years", ""))
	if bool(e.get("current", false)):
		when += " (in progress)" if span == RecordBook.SEASON else " (active)"
	top.add_child(UiKit.line(when, 22, UiKit.MUTED, UiTokens.FONT_CONDENSED))
	top.add_child(UiKit.line(RecordBook.value_text(float(st["value"]), cat), 34, UiKit.TEXT, UiTokens.FONT_DISPLAY))
	_best.add_child(UiKit.label(str(st["text"]), 24, UiKit.MUTED))


# --- pickers ------------------------------------------------------------------------------------

func _pick_cat() -> void:
	var v := UiKit.modal(self, "Category")
	var sc := _modal_scroll(v, RecordBook.CATS.size())
	for ct in RecordBook.CATS:
		var b := UiKit.button(RecordBook.CAT_NAMES[ct], _choose_cat.bind(v, ct),
			UiKit.PRIMARY if ct == cat else UiKit.SECONDARY)
		b.add_theme_font_size_override("font_size", 28)
		sc.add_child(b)
	v.add_child(UiKit.button("Cancel", UiKit.modal_root(v).queue_free, UiKit.SECONDARY, "back"))


func _choose_cat(v: VBoxContainer, ct: String) -> void:
	cat = ct
	UiKit.modal_root(v).queue_free()
	_refresh()


## League / Conference / Division / Team, then the scope. The kind tabs are
## built once; a tap restyles them and refills the choices under them:
##   League      the level
##   Conference  the level's conferences (pro: AFC / NFC; college: FBS ...)
##   Division    its divisions / conferences
##   Team        "Your team" first, then every team under its conference
##               header; college (400+ teams) goes through its conferences.
func _pick_scope() -> void:
	var v := UiKit.modal(self, "Record book")
	var kinds: Array = RecordBook.KINDS[level]
	var names := PackedStringArray()
	for k in kinds:
		names.append(RecordBook.kind_name(level, k))
	# One list height for every tab (the longest one's), so the tabs don't move between taps.
	var rows := 1
	for k in kinds:
		rows = maxi(rows, RecordBook.scopes(level, k).size())
	var pick := {"kind": RecordBook.kind_of(_scope_key()), "conf": "", "rows": rows + 2}
	var tabs := BrandSegmented.make(names, kinds.find(pick["kind"]), func(i: int) -> void:
		pick["kind"] = str(kinds[i])
		pick["conf"] = ""
		_fill_scopes(v, pick), 2 if kinds.size() > 3 else 0)
	tabs.name = "Kinds"
	tabs.font_size = 24
	v.add_child(tabs)
	var holder := VBoxContainer.new()
	holder.name = "Choices"
	v.add_child(holder)
	v.add_child(UiKit.button("Cancel", UiKit.modal_root(v).queue_free, UiKit.SECONDARY, "back"))
	_fill_scopes(v, pick)


## The scope picker's choices for pick.kind (and pick.conf, a college
## conference opened from the Team tab).
func _fill_scopes(v: VBoxContainer, pick: Dictionary) -> void:
	var holder: VBoxContainer = v.get_node("Choices")
	for ch in holder.get_children():
		holder.remove_child(ch)
		ch.queue_free()
	var items: Array = []  # [text, Callable or null (a header), selected]
	var kind := str(pick["kind"])
	var here := _scope_key()
	if kind == "team":
		var my_team := _my_team(level)
		var conf := str(pick["conf"])
		if my_team != "" and conf == "":
			items.append(["Your team: " + str(TeamDatabase.team(my_team)["name"]),
				_choose_scope.bind(v, "team:" + my_team), "team:" + my_team == here])
		var confs := RecordBook.scopes(level, "conference")
		var teams := RecordBook.scopes(level, "team")
		if level == RecordBook.LEVEL_COLLEGE and conf == "":
			for cs in confs:
				items.append([_conf_text(cs) + "  ›", _open_conf.bind(v, pick, str(cs["key"])), false])
		else:
			if conf != "":
				items.append(["‹  All conferences", _open_conf.bind(v, pick, ""), false])
			for cs in confs:
				if conf != "" and str(cs["key"]) != conf:
					continue
				var in_conf := teams.filter(func(t: Dictionary) -> bool:
					return RecordBook.team_in(TeamDatabase.team(str(t["key"]).substr(5)), str(cs["key"])))
				if in_conf.is_empty():
					continue
				if confs.size() > 1 or conf != "":
					items.append([_conf_text(cs), null, false])
				for t in in_conf:
					items.append([str(t["name"]), _choose_scope.bind(v, str(t["key"])), str(t["key"]) == here])
	else:
		for s in RecordBook.scopes(level, kind):
			var text := _conf_text(s) if kind == "conference" else str(s["name"])
			items.append([text, _choose_scope.bind(v, str(s["key"])), str(s["key"]) == here])
	var sc := _modal_scroll(holder, int(pick["rows"]))
	for it in items:
		if it[1] == null:
			var head := UiKit.line(str(it[0]).to_upper(), 20, UiKit.ACCENT, UiTokens.FONT_CONDENSED)
			head.set_meta(&"header", true)
			sc.add_child(head)
		else:
			sc.add_child(_pick_button(str(it[0]), it[1], bool(it[2])))


func _open_conf(v: VBoxContainer, pick: Dictionary, conf: String) -> void:
	pick["conf"] = conf
	_fill_scopes(v, pick)


func _choose_scope(v: VBoxContainer, key: String) -> void:
	scope[level] = key
	UiKit.modal_root(v).queue_free()
	_refresh()


## College conference names can repeat across divisions: "FBS · Mountain
## States Conference" (the division's short id keeps it on one line). Pro divisions already say AFC / NFC.
func _conf_text(sc: Dictionary) -> String:
	var div := str(sc.get("division", ""))
	if level != RecordBook.LEVEL_COLLEGE or div == "":
		return str(sc["name"])
	return "%s · %s" % [div, sc["name"]]


func _pick_button(text: String, on: Callable, selected := false) -> Button:
	var b := UiKit.button(text, on, UiKit.PRIMARY if selected else UiKit.SECONDARY)
	b.add_theme_font_size_override("font_size", 25)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	# Long conference names wrap onto a second line instead of being cut off.
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = UiTokens.TAP_MIN
	return b


## A scroll list inside a modal: as tall as its rows (about `rows` of them),
## at most most of the screen.
func _modal_scroll(parent: Control, rows := 99) -> VBoxContainer:
	var sc := TouchScroll.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = minf(minf(get_viewport_rect().size.y * 0.55, 820.0),
		maxf(rows, 1) * (UiTokens.TAP_MIN + 8.0))
	parent.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	sc.add_child(list)
	return list
