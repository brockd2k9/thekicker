extends "res://tests/test_case.gd"
## AvatarData (the kicker's look) and the Edit Look screen: defaults, the
## saved dictionary and back, bad and old values, random looks, the save
## migration (version 20: older saves hold only {skin, hair}), and the
## creator's arrows, swatches, switches, Randomize, Reset and Save.

const SCENE := "res://scenes/screens/career_avatar.tscn"

var _keep_career: CareerManager


func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_round_trip() -> void:
	var a := AvatarData.new()
	a.skin_tone = 4
	a.face_shape = "square"
	a.eye_shape = "wide"
	a.eye_color = 2
	a.eyebrows = "heavy"
	a.nose = "broad"
	a.mouth = "smile"
	a.hair_style = "fade"
	a.hair_color = 3
	a.facial_hair = "goatee"
	a.build = "strong"
	a.eye_black = true
	a.headband = true
	var d := a.to_dict()
	eq(d.size(), AvatarData.FIELDS.size(), "every field saved")
	var back := AvatarData.from_dict(JSON.parse_string(JSON.stringify(d)))  # through JSON: numbers become floats
	eq(back.to_dict(), d, "survives a save")
	eq(typeof(back.to_dict()["skin"]), TYPE_INT, "indexes stay whole numbers")
	eq(KickerAvatar.normalize(d), d, "KickerAvatar takes the saved form as is")


func test_every_field_is_a_real_property_and_has_choices() -> void:
	var a := AvatarData.new()
	for f in AvatarData.FIELDS:
		check(f["field"] in a, "%s is a property" % f["field"])
		check(KickerAvatar.DEFAULT_LOOK.has(f["key"]), "%s is drawn by KickerAvatar" % f["key"])
		match str(f["kind"]):
			"part":
				check(AvatarData.options(f["field"]).size() >= 3, "%s has options" % f["field"])
			"color":
				check(AvatarData.colors(f["field"]).size() >= 5, "%s has colors" % f["field"])
	eq(AvatarData.new().to_dict(), KickerAvatar.DEFAULT_LOOK, "the defaults match the avatar's")


func test_old_and_bad_values() -> void:
	var old := AvatarData.from_dict({"skin": 3, "hair": 2})  # a save from before the creator
	eq(old.skin_tone, 3, "old skin kept")
	eq(old.hair_color, 2, "old hair color kept")
	eq(old.hair_style, "short", "default hair style")
	eq(old.face_shape, "oval", "default face")
	var bad := AvatarData.from_dict({"skin": 999, "hair": -4, "face": "hexagon", "hair_style": 5, "eye_black": "yes",
		"helmet": 1})
	eq(bad.skin_tone, AvatarData.colors("skin_tone").size() - 1, "skin clamped")
	eq(bad.hair_color, 0, "hair clamped")
	eq(bad.face_shape, "oval", "unknown face: the default")
	eq(bad.hair_style, KickerAvatar.HAIR_STYLES[5], "an index picks the option")
	check(not bad.eye_black and not bad.helmet, "switches only take true / false")
	eq(AvatarData.option_name("side_part"), "Side Part", "names for the screen")


func test_random_looks_are_valid_and_varied() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := {}
	for i in 40:
		var a := AvatarData.random(rng)
		eq(AvatarData.from_dict(a.to_dict()).to_dict(), a.to_dict(), "valid")
		check(not a.helmet and not a.eye_black and not a.headband, "extras off")
		seen[JSON.stringify(a.to_dict())] = true
	check(seen.size() > 30, "different looks (%d of 40)" % seen.size())


func test_saves_upgrade_to_the_full_look() -> void:
	for name in ["career_v1_stage_end.json", "career_v4_college.json", "career_v8_midseason.json"]:
		var raw := fixture(name)
		var was: Dictionary = raw["player"]["appearance"]
		var c := CareerData.from_dict(CareerSave._migrate(raw))
		var look: Dictionary = c.player["appearance"]
		eq(int(c.to_dict()["career_version"]), CareerData.VERSION, name + " upgraded")
		eq(look["skin"], int(was["skin"]), name + ": skin kept")
		eq(look["hair"], int(was["hair"]), name + ": hair color kept")
		eq(look.size(), AvatarData.FIELDS.size(), name + ": the full look")
	var c2 := CareerData.from_dict(CareerSave._migrate({"career_version": 3, "player": {"name": "No Look"}}))
	eq(c2.player["appearance"], AvatarData.new().to_dict(), "no look saved: the default")
	# A full look survives save and load.
	var m := CareerData.create("Look Keeper", CareerTuning.get_default())
	var a := AvatarData.new()
	a.hair_style = "long"
	a.facial_hair = "beard"
	a.helmet = true
	m.player["appearance"] = a.to_dict()
	var back := CareerData.from_dict(JSON.parse_string(JSON.stringify(m.to_dict())))
	eq(back.player["appearance"], a.to_dict(), "saved and loaded")


func _open_new(look: Dictionary) -> CareerAvatarScreen:
	begin()
	await tree().process_frame
	_keep_career = GameState.career
	CareerAvatarScreen.for_new = true
	CareerAvatarScreen.start_look = look
	CareerAvatarScreen.start_number = 9
	var s: CareerAvatarScreen = load(SCENE).instantiate()
	tree().root.add_child(s)
	return s


func _close(s: Node) -> void:
	tree().root.remove_child(s)
	s.queue_free()
	GameState.career = _keep_career
	CareerAvatarScreen.for_new = false
	CareerAvatarScreen.start_look = {}
	CareerNewScreen.draft = {}
	end()


func test_creator_changes_the_look() -> void:
	var s: CareerAvatarScreen = await _open_new({"skin": 2, "hair": 1})
	for i in 3:
		await tree().process_frame
	var face := s.find_child("Avatar", true, false) as KickerAvatar
	check(face != null, "a portrait")
	check(s.find_child("Badge", true, false) is KickerAvatar, "and a badge")
	eq(face.look()["skin"], 2, "opens with the given look")
	# Arrows step through a part and wrap.
	var styles := KickerAvatar.HAIR_STYLES
	s.step("hair_style", 1)
	eq(s.data.hair_style, styles[1], "next hair style")
	eq(face.look()["hair_style"], styles[1], "the portrait follows")
	s.step("hair_style", -2)
	eq(s.data.hair_style, styles[styles.size() - 1], "wraps around")
	# The real buttons: a swatch, a switch, an arrow.
	var row := s.find_child("Row_skin_tone", true, false)
	(row.find_child("Swatch4", true, false) as Button).pressed.emit()
	eq(s.data.skin_tone, 4, "a swatch sets the color")
	(s.find_child("Row_eye_black", true, false).find_child("Toggle", true, false) as Button).pressed.emit()
	check(s.data.eye_black, "a switch turns on")
	eq(face.look()["eye_black"], true, "and shows")
	(s.find_child("Row_face", true, false).find_child("Next", true, false) as Button).pressed.emit()
	eq(s.data.face_shape, KickerAvatar.FACES[1], "an arrow button steps")
	# Randomize keeps the extras; Reset goes back to the start.
	s.randomize_look()
	check(s.data.eye_black, "Randomize keeps the switches")
	s.reset_look()
	eq(s.data.to_dict(), AvatarData.from_dict({"skin": 2, "hair": 1}).to_dict(), "Reset: the look it opened with")
	_close(s)


func test_creator_saves_to_the_career() -> void:
	begin()
	await tree().process_frame
	_keep_career = GameState.career
	var c := CareerData.create("Look Saver", CareerTuning.get_default())
	c.slot = 0  # no file
	c.team = Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	var m := CareerManager.new(c, CareerTuning.get_default())
	GameState.career = m
	CareerAvatarScreen.for_new = false
	var s: CareerAvatarScreen = load(SCENE).instantiate()
	tree().root.add_child(s)
	for i in 3:
		await tree().process_frame
	s.set_value("hair_style", "afro")
	s.set_value("hair_color", 3)
	eq(c.player["appearance"]["hair_style"], "short", "nothing saved until Save")
	c.player["appearance"] = s.data.to_dict()  # what save_look writes (it also saves the slot and leaves)
	eq(KickerAvatar.for_career(c).look()["hair_style"], "afro", "every avatar of the career shows it")
	_close(s)
