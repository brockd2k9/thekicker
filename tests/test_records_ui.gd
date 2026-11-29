extends "res://tests/test_case.gd"
## Records Book screen with real taps: touch events go through Input (the
## project emulates the mouse from touch, as on a phone or the web build),
## then the test checks the selection changed and the list was rebuilt.
## Covers the level tabs, Season | Career, the category arrows and picker,
## the scope picker's League / Conference / Division / Team tabs and their
## choices, and a list drag that must not block (or fire) a tap.

const REC := preload("res://scripts/ui/screens/career_records.gd")
const SCENE := "res://scenes/screens/career_records.tscn"

var _keep_career: CareerManager


func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n := 4) -> void:
	for i in n:
		await tree().process_frame


## A pro kicker on the Buffalo Bisons (so "Your team" exists), one season.
func _career(stage := CareerData.STAGE_PRO, team := "buffalo_bisons") -> CareerData:
	var c := CareerData.create("Tap Tester", CareerTuning.get_default())
	c.slot = 0
	c.stage = stage
	c.season = 1
	c.team = Progression.team_from(TeamDatabase.team(team), stage)
	c.kick_log = []
	c.season_stats = CareerData.empty_kick_totals()
	c.history = []
	c.records = {}
	return c


func _open(c: CareerData, lv := "", scope := {}, span := RecordBook.SEASON, cat := "fg_made") -> Control:
	begin()
	_keep_career = GameState.career
	GameState.career = CareerManager.new(c)
	REC.level = lv
	REC.scope = scope.duplicate()
	REC.span = span
	REC.cat = cat
	var scr: Control = load(SCENE).instantiate()
	tree().root.add_child.call_deferred(scr)  # the runner's _ready may be setting up the root
	await _until_loaded(scr)
	return scr


func _close(scr: Control) -> void:
	scr.queue_free()
	await _frames(2)
	GameState.career = _keep_career
	REC.level = ""
	REC.scope = {}
	REC.span = RecordBook.SEASON
	REC.cat = "fg_made"
	end()


func _until_loaded(scr: Control) -> void:
	await _frames(3)
	for i in 600:
		if REC.level != "" and RecordBook.is_cached(REC.level, scr._scope_key()) and scr._task < 0:
			break
		await tree().process_frame
	await _frames(3)


## Every test opens the screen with _open (begin) and closes it with _close (end).

## The screen position (window pixels) of a control's center.
func _at(c: Control) -> Vector2:
	return c.get_viewport().get_final_transform() * c.get_global_rect().get_center()


func _touch(at: Vector2, pressed: bool) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = at
	t.pressed = pressed
	Input.parse_input_event(t)


func tap(c: Control) -> void:
	var at := _at(c)
	_touch(at, true)
	await _frames(2)
	_touch(at, false)
	await _frames(3)


## A finger drag from a control's center by `by` (in steps, like a swipe).
func drag(c: Control, by: Vector2) -> void:
	var at := _at(c)
	_touch(at, true)
	await _frames(1)
	for i in 8:
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = at + by * (i + 1) / 8.0
		d.relative = by / 8.0
		Input.parse_input_event(d)
		await _frames(1)
	_touch(at + by, false)
	await _frames(3)


func _seg(scr: Node, name: String) -> BrandSegmented:
	return scr.find_child(name, true, false) as BrandSegmented


func _live(n: Node) -> bool:
	return n.is_inside_tree() and not n.is_queued_for_deletion() and (n as CanvasItem).is_visible_in_tree()


## The values on the visible rows, top to bottom.
func _shown(scr: Node) -> Array:
	var out: Array = []
	for r in scr.find_children("*", "RecordRow", true, false):
		if _live(r):
			out.append("%s|%s" % [r.get_node("%Name").text, r.get_node("%Value").text])
	return out


## What the list should show for the screen's current picks.
func _expected(scr: Node) -> Array:
	var out: Array = []
	for e in RecordBook.ranked(REC.level, scr._scope_key(), REC.span, REC.cat, GameState.career.data):
		out.append("%s|%s" % [e["name"], RecordBook.value_text(float(e["value"]), REC.cat)])
	return out


func _modal(scr: Node) -> Control:
	var m := scr.get_node_or_null("Modal")
	return m if m != null and not m.is_queued_for_deletion() else null


## The scope picker's choices: [text, is_button] in order.
func _choices(m: Node) -> Array:
	var out: Array = []
	var holder := m.find_child("Choices", true, false)
	for n in holder.find_children("*", "", true, false):
		if not _live(n):
			continue
		if n is Button:
			out.append([(n as Button).text, true])
		elif n is Label and n.has_meta(&"header"):
			out.append([(n as Label).text, false])
	return out


func _choice_button(m: Node, text: String) -> Button:
	for n in m.find_child("Choices", true, false).find_children("*", "Button", true, false):
		if _live(n) and (n as Button).text == text.to_upper():
			return n
	return null


# --- the header -----------------------------------------------------------------------------

func test_level_tabs_switch_on_tap() -> void:
	var scr := await _open(_career())
	eq(REC.level, RecordBook.LEVEL_PRO, "opens on your level")
	for i in [1, 0, 2]:
		var seg := _seg(scr, "Levels")
		check(seg != null, "level tabs")
		if seg == null:
			break
		await tap(seg.buttons()[i])
		await _until_loaded(scr)
		eq(REC.level, RecordBook.LEVELS[i], "tap level tab %d" % i)
		eq(_seg(scr, "Levels").selected, i, "tab %d shows selected" % i)
		check(_seg(scr, "Levels").buttons()[i].button_pressed, "tab %d drawn pressed" % i)
		var shown := _shown(scr)
		check(not shown.is_empty(), "%s: a list" % REC.level)
		eq(shown, _expected(scr), "%s: the list was rebuilt" % REC.level)
	await _close(scr)


func test_season_career_toggle_on_tap() -> void:
	var scr := await _open(_career(), RecordBook.LEVEL_PRO, {RecordBook.LEVEL_PRO: "level"})
	var season := _shown(scr)
	await tap(_seg(scr, "Spans").buttons()[1])
	await _until_loaded(scr)
	eq(REC.span, RecordBook.CAREER, "Career")
	check(_seg(scr, "Spans").buttons()[1].button_pressed, "Career drawn selected")
	var career := _shown(scr)
	eq(career, _expected(scr), "career list shown")
	check(career != season, "the list changed")
	eq(career.size(), 50, "career FGs made: top 50")
	await tap(_seg(scr, "Spans").buttons()[0])
	await _until_loaded(scr)
	eq(REC.span, RecordBook.SEASON, "back to Season")
	eq(_shown(scr), season, "season list again")
	await _close(scr)


func test_category_arrows_and_picker() -> void:
	var scr := await _open(_career(), RecordBook.LEVEL_PRO, {RecordBook.LEVEL_PRO: "level"})
	var i := RecordBook.CATS.find(REC.cat)
	await tap(scr.find_child("Next", true, false))
	eq(REC.cat, RecordBook.CATS[(i + 1) % RecordBook.CATS.size()], "next category")
	eq(_shown(scr), _expected(scr), "list follows the next arrow")
	await tap(scr.find_child("Prev", true, false))
	await tap(scr.find_child("Prev", true, false))
	eq(REC.cat, RecordBook.CATS[posmod(i - 1, RecordBook.CATS.size())], "previous category")
	eq(_shown(scr), _expected(scr), "list follows the back arrow")
	await tap(scr.find_child("Category", true, false))
	var m := _modal(scr)
	check(m != null, "category picker opens")
	if m != null:
		var pick: Button = null
		for b in m.find_children("*", "Button", true, false):
			if (b as Button).text == RecordBook.CAT_NAMES["long"].to_upper():
				pick = b
		# The last category is below the fold: scroll it up first.
		(m.find_child("Scroll", true, false) as ScrollContainer).ensure_control_visible(pick)
		await _frames(3)
		await tap(pick)
		eq(REC.cat, "long", "picked Longest Field Goal")
		check(_modal(scr) == null, "picker closed")
		eq(_shown(scr), _expected(scr), "longest list shown")
	await _close(scr)


# --- the scope picker -----------------------------------------------------------------------

func test_scope_picker_tabs_pro() -> void:
	var scr := await _open(_career(), RecordBook.LEVEL_PRO)
	eq(scr._scope_key(), "team:buffalo_bisons", "opens on your team")
	await tap(scr.find_child("Scope", true, false))
	var m := _modal(scr)
	check(m != null, "tapping the scope card opens the picker")
	if m == null:
		await _close(scr)
		return
	var kinds: BrandSegmented = m.find_child("Kinds", true, false)
	eq(kinds.selected, RecordBook.KINDS[RecordBook.LEVEL_PRO].find("team"), "Team tab selected")
	for k in ["level", "division", "conference", "team"]:
		var i: int = RecordBook.KINDS[RecordBook.LEVEL_PRO].find(k)
		await tap(kinds.buttons()[i])
		eq(kinds.selected, i, "%s tab selected" % k)
		check(kinds.buttons()[i].button_pressed, "%s tab drawn selected" % k)
		var got := _choices(m)
		var buttons := got.filter(func(x: Array) -> bool: return x[1])
		if k == "team":
			eq(str(got[0][0]), "YOUR TEAM: BUFFALO BISONS", "Your team first")
			eq(buttons.size(), 33, "your team + 32 teams")
			eq(got.size() - buttons.size(), 8, "under 8 division headers")
			eq(str(got[1][0]), RecordBook.scopes(RecordBook.LEVEL_PRO, "conference")[0]["name"].to_upper(),
				"then the first division")
		else:
			var want: Array = RecordBook.scopes(RecordBook.LEVEL_PRO, k).map(func(s: Dictionary) -> String:
				return str(s["name"]).to_upper())
			eq(buttons.map(func(x: Array) -> String: return x[0]), want, "%s choices" % k)
	# Pick a division: the picker closes and its list shows.
	var div: Dictionary = RecordBook.scopes(RecordBook.LEVEL_PRO, "conference")[1]
	await tap(kinds.buttons()[RecordBook.KINDS[RecordBook.LEVEL_PRO].find("conference")])
	await tap(_choice_button(m, str(div["name"])))
	await _until_loaded(scr)
	eq(scr._scope_key(), str(div["key"]), "picked %s" % div["name"])
	check(_modal(scr) == null, "picker closed")
	eq(_shown(scr), _expected(scr), "its list shown")
	await _close(scr)


func test_scope_picker_tabs_high_school() -> void:
	var scr := await _open(_career(CareerData.STAGE_HIGH_SCHOOL, "hoboken_hs"))
	eq(REC.level, RecordBook.LEVEL_HS, "high school")
	await tap(scr.find_child("Scope", true, false))
	var m := _modal(scr)
	var kinds: BrandSegmented = m.find_child("Kinds", true, false)
	eq(kinds.options, PackedStringArray(["League", "Division", "Team"]), "high school tabs")
	await tap(kinds.buttons()[1])
	eq(_choices(m).size(), RecordBook.scopes(RecordBook.LEVEL_HS, "conference").size(), "divisions listed")
	await tap(kinds.buttons()[2])
	var got := _choices(m)
	eq(str(got[0][0]), "YOUR TEAM: " + str(TeamDatabase.team("hoboken_hs")["name"]).to_upper(), "Your team first")
	eq(got.size(), 1 + RecordBook.scopes(RecordBook.LEVEL_HS, "team").size(), "every team")
	await tap(kinds.buttons()[0])
	await tap(_choice_button(m, RecordBook.scope_name(RecordBook.LEVEL_HS, "level")))
	await _until_loaded(scr)
	eq(scr._scope_key(), "level", "picked the league")
	eq(_shown(scr), _expected(scr), "league list shown")
	await _close(scr)


func test_scope_picker_college_teams_by_conference() -> void:
	var scr := await _open(_career(), RecordBook.LEVEL_COLLEGE, {RecordBook.LEVEL_COLLEGE: "division:FBS"})
	await tap(scr.find_child("Scope", true, false))
	var m := _modal(scr)
	var kinds: BrandSegmented = m.find_child("Kinds", true, false)
	await tap(kinds.buttons()[2])
	var confs := RecordBook.scopes(RecordBook.LEVEL_COLLEGE, "conference")
	eq(_choices(m).size(), confs.size(), "college teams: pick a conference first")
	var first: Dictionary = confs[0]
	await tap(_choice_button(m, scr._conf_text(first) + "  ›"))
	var got := _choices(m)
	check(got.size() > 3, "a conference's teams")
	eq(str(got[0][0]), "‹  ALL CONFERENCES", "a way back")
	eq(str(got[1][0]), scr._conf_text(first).to_upper(), "under its header")
	var team_btn: Array = got[2]
	await tap(_choice_button(m, str(team_btn[0])))
	await _until_loaded(scr)
	check(scr._scope_key().begins_with("team:"), "picked a team (%s)" % scr._scope_key())
	eq(_shown(scr), _expected(scr), "its list shown")
	await _close(scr)


# --- drags and taps -------------------------------------------------------------------------

## A drag that scrolls the list doesn't pick anything and doesn't stop the
## next tap on a tab from working.
func test_scrolling_then_tapping_a_tab() -> void:
	var scr := await _open(_career(), RecordBook.LEVEL_PRO, {RecordBook.LEVEL_PRO: "level"}, RecordBook.CAREER)
	var rows := scr.find_children("*", "RecordRow", true, false)
	var sc: ScrollContainer = rows[0].get_parent().get_parent().get_parent()
	await drag(rows[3], Vector2(0, -400))
	# ScrollContainer drag-scrolls only on a touch screen (not the headless
	# test display); there, the drag must at least not pick anything.
	if DisplayServer.is_touchscreen_available():
		check(sc.scroll_vertical > 100, "the list scrolled (%d)" % sc.scroll_vertical)
	else:
		sc.scroll_vertical = 600
		await _frames(2)
	eq(REC.span, RecordBook.CAREER, "nothing picked by the drag")
	await tap(_seg(scr, "Spans").buttons()[0])
	await _until_loaded(scr)
	eq(REC.span, RecordBook.SEASON, "the tab works right after a scroll")
	await tap(_seg(scr, "Levels").buttons()[1])
	await _until_loaded(scr)
	eq(REC.level, RecordBook.LEVEL_COLLEGE, "and the level tab")
	# In the picker: dragging the team list doesn't pick a team, then a tab works.
	REC.level = RecordBook.LEVEL_PRO
	scr._refresh()
	await _until_loaded(scr)
	await tap(scr.find_child("Scope", true, false))
	var m := _modal(scr)
	var kinds: BrandSegmented = m.find_child("Kinds", true, false)
	await tap(kinds.buttons()[3])
	var b := _choice_button(m, "Buffalo Bisons")
	var before: String = scr._scope_key()
	await drag(b, Vector2(0, -300))
	eq(scr._scope_key(), before, "a drag over a team doesn't pick it")
	check(_modal(scr) != null, "picker still open")
	await tap(kinds.buttons()[0])
	eq(kinds.selected, 0, "League tab works after the drag")
	eq(_choices(m).size(), 1, "the league")
	await _close(scr)
