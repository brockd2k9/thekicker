extends "res://tests/test_case.gd"
## Recruiting Board: each school's Glory Points bar stays hidden. The board
## shows a school's interest, conference and offer, never how many points it
## needs (no "needs 262", no "Needs 262" chip), on every level tab and on the
## larger school card.

const BOARD := preload("res://scripts/ui/screens/career_recruiting_board.gd")
const SCENE := "res://scenes/screens/career_recruiting_board.tscn"
## "needs 262", "Needs 1,250", "need 300 GP": a points requirement in text.
const NEEDS := "(?i)\\bneeds?\\b[^A-Za-z]{0,3}[0-9][0-9,]*"

var _keep: CareerManager


func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _frames(n := 4) -> void:
	for i in n:
		await tree().process_frame


## A high school senior with enough Glory Points that schools are interested.
func _career() -> CareerData:
	var c := CareerData.create("Board Tester", CareerTuning.get_default())
	c.slot = 0
	c.stage = CareerData.STAGE_HIGH_SCHOOL
	c.season = 4
	c.season_in_stage = 4
	c.team = Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	c.glory_points = 400.0
	return c


## Every text the screen shows (labels and buttons).
static func _texts(n: Node, out: PackedStringArray) -> PackedStringArray:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for ch in n.get_children():
		_texts(ch, out)
	return out


func test_no_school_shows_the_points_it_needs() -> void:
	begin()
	_keep = GameState.career
	GameState.career = CareerManager.new(_career())
	var re := RegEx.create_from_string(NEEDS)
	for div in ["FBS", "FCS", "D2"]:
		BOARD.division_shown = div
		var scr: Control = load(SCENE).instantiate()
		tree().root.add_child.call_deferred(scr)
		await _frames(8)
		var texts := _texts(scr, PackedStringArray())
		check(texts.size() > 20, "%s: the board lists its schools" % div)
		for t in texts:
			var m := re.search(t)
			check(m == null, "%s: no school shows what it needs (found '%s' in '%s')" % [div,
				m.get_string() if m != null else "", t])
		# The larger school card (one entry of the same list).
		var e: Dictionary = CareerRecords.all_schools(GameState.career.data, div)[0]
		var card: Control = scr._school_row(e)
		for t in _texts(card, PackedStringArray()):
			check(re.search(t) == null, "%s school card: no points needed (%s)" % [div, t])
		card.free()
		scr.queue_free()
		await _frames(2)
	BOARD.division_shown = ""
	GameState.career = _keep
	end()
