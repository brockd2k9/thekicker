extends "res://tests/test_case.gd"
## KickerAvatar (scripts/ui/avatar): the one portrait every screen uses. Look
## defaults and bad values, skin / hair colors from world.json, the two
## framings, the current team's colors and number on the jersey, drawing every
## option without an error, and the screens that show it.

const SCENE := "res://scenes/ui/avatar/kicker_avatar.tscn"


func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_normalize_fills_defaults_and_drops_bad_values() -> void:
	var l := KickerAvatar.normalize({"skin": 3, "hair_style": "afro", "face": "hexagon", "brows": 2, "extra": 1})
	eq(l["skin"], 3, "skin kept")
	eq(l["hair_style"], "afro", "hair style kept")
	eq(l["face"], "oval", "an unknown face falls back")
	eq(l["brows"], "heavy", "an index picks the option")
	check(not l.has("extra"), "unknown keys dropped")
	for k in KickerAvatar.DEFAULT_LOOK:
		check(l.has(k), "has %s" % k)
	eq(KickerAvatar.normalize({}), KickerAvatar.DEFAULT_LOOK, "an empty look is the default look")


func test_look_colors_come_from_world_json() -> void:
	var skins: Array = CareerContent.world()["appearance"]["skin"]
	eq(KickerAvatar.look_color(2, "skin", "#000000"), Color(str(skins[2])), "index into the list")
	eq(KickerAvatar.look_color(99, "skin", "#000000"), Color(str(skins[skins.size() - 1])), "index clamped")
	eq(KickerAvatar.look_color("#123456", "hair", "#000000"), Color("#123456"), "a hex string")
	eq(KickerAvatar.look_color(Color.RED, "hair", "#000000"), Color.RED, "a Color")


func test_every_layer_has_its_method() -> void:
	var a := KickerAvatar.new()
	for layer in KickerAvatar.LAYERS:
		check(a.has_method("_layer_" + layer), "layer %s" % layer)
	a.free()


func test_framings_and_sizes() -> void:
	var p := KickerAvatar.create({}, {}, 7, "", KickerAvatar.Framing.PORTRAIT, 160.0)
	eq(p.custom_minimum_size, Vector2(160, 200), "a portrait is 4:5")
	p.set_framing(KickerAvatar.Framing.BADGE)
	eq(p.custom_minimum_size, Vector2(160, 160), "a badge is square")
	eq(p.mouse_filter, Control.MOUSE_FILTER_IGNORE, "ignores the mouse")
	p.free()
	var s: KickerAvatar = load(SCENE).instantiate()
	eq(s.framing, KickerAvatar.Framing.PORTRAIT, "the scene is a portrait")
	s.free()


func test_wears_the_current_team() -> void:
	var c := CareerData.create("Avatar Tester", CareerTuning.get_default())
	c.player["number"] = 12
	c.player["appearance"] = {"skin": 4, "hair": 1}
	c.team = Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	var a := KickerAvatar.for_career(c)
	var cols: Array = c.team["colors"]
	eq(a._kit.jersey, Color.from_string(str(cols[0]), Color.BLACK), "the jersey is the team's first color")
	eq(a._number, 12, "the player's number")
	check(a._logo != null, "the team's logo")
	eq(a.look()["skin"], 4, "the saved skin tone")
	# A new team (college, then pro): the same avatar re-dressed.
	var pro: Dictionary = TeamDatabase.pro_teams()[0]
	c.stage = CareerData.STAGE_PRO
	c.team = Progression.team_from(pro, CareerData.STAGE_PRO)
	var b := KickerAvatar.for_career(c)
	eq(b._kit.jersey, Color.from_string(str((c.team["colors"] as Array)[0]), Color.BLACK), "the new team's color")
	a.free()
	b.free()


## Every option of every part, in both framings, in the tree for a few frames.
func test_draws_every_option() -> void:
	begin()
	var box := HFlowContainer.new()
	tree().root.add_child(box)
	var team := TeamDatabase.start_team()
	var n := 0
	for pair in [["face", KickerAvatar.FACES], ["eyes", KickerAvatar.EYES], ["brows", KickerAvatar.BROWS],
			["nose", KickerAvatar.NOSES], ["mouth", KickerAvatar.MOUTHS], ["hair_style", KickerAvatar.HAIR_STYLES],
			["facial_hair", KickerAvatar.FACIAL_HAIR], ["build", KickerAvatar.BUILDS]]:
		for v in pair[1]:
			for extras in [false, true]:
				n += 1
				box.add_child(KickerAvatar.create({pair[0]: v, "skin": n % 5, "hair": n % 6, "eye_black": extras,
					"headband": extras, "helmet": extras and n % 2 == 0}, team if n % 3 > 0 else {}, n % 100, "high_school",
					KickerAvatar.Framing.BADGE if n % 2 == 0 else KickerAvatar.Framing.PORTRAIT, 64.0))
	for i in 4:
		await tree().process_frame
	eq(box.get_child_count(), n, "all drawn")
	# Out of the tree now: the next test may pick the root's last child as its host.
	tree().root.remove_child(box)
	box.queue_free()
	end()


func test_save_summary_carries_the_avatar() -> void:
	var c := CareerData.from_dict(fixture("career_v8_midseason.json"))
	check(c.player.get("appearance", {}).has("skin"), "an old save keeps its look")
	var a := KickerAvatar.for_career(c, KickerAvatar.Framing.BADGE, 96.0)
	eq(a.custom_minimum_size, Vector2(96, 96), "badge for a save slot")
	a.free()


func test_new_career_screen_shows_the_avatar() -> void:
	begin()
	var keep := tree().current_scene
	var s: Control = load("res://scenes/screens/career_new.tscn").instantiate()
	tree().root.add_child(s)
	for i in 4:
		await tree().process_frame
	var face := s.find_child("Avatar", true, false) as KickerAvatar
	check(face != null, "the New Career screen has the avatar")
	if face != null:
		eq(face.framing, KickerAvatar.Framing.PORTRAIT, "as a portrait")
		check(s.find_child("EditLook", true, false) is Button, "an Edit Look button")
		var look := AvatarData.new()
		look.skin_tone = 3
		look.hair_style = "afro"
		s.set("_look", look.to_dict())
		s.call("_refresh_look")
		eq(face.look()["skin"], 3, "the portrait follows the look")
		eq(face.look()["hair_style"], "afro", "every part of it")
	tree().root.remove_child(s)
	s.queue_free()
	check(tree().current_scene == keep, "scene unchanged")
	end()


func test_score_bug_face() -> void:
	var team := Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	var st := ScoreBugState.new()
	st.setup(team, {"name": "Oak Valley", "colors": ["#a4161a", "#111111"]}, false, 12)
	check(st.face(44.0) == null, "no look (outside a career): no face")
	st.setup(team, {"name": "Oak Valley", "colors": ["#a4161a", "#111111"]}, false, 12, {"skin": 3, "hair_style": "fade"})
	var f := st.face(44.0)
	check(f != null, "a career game: the face")
	eq(f.framing, KickerAvatar.Framing.BADGE, "as a badge")
	eq(f.custom_minimum_size, Vector2(44, 44), "at the asked size")
	eq(f._number, 12, "the player's number")
	eq(f._kit.jersey, Color.from_string(str((team["colors"] as Array)[0]), Color.BLACK), "our jersey, home or away")
	eq(f.look()["hair_style"], "fade", "the look")
	f.free()


func test_score_bug_shows_and_replaces_the_face() -> void:
	begin()
	await tree().process_frame
	var team := Progression.team_from(TeamDatabase.start_team(), CareerData.STAGE_HIGH_SCHOOL)
	var st := ScoreBugState.new()
	st.setup(team, {"name": "Oak Valley", "colors": ["#a4161a", "#111111"]}, true, 7, AvatarData.new().to_dict())
	var bug: BrandScoreBug = load("res://scenes/ui/brand/score_bug.tscn").instantiate()
	bug.bind(st)
	tree().root.add_child(bug)
	for i in 3:
		await tree().process_frame
	eq(bug.find_children("Avatar", "KickerAvatar", true, false).size(), 1, "one face on the stats line")
	bug._refresh_all()
	bug._refresh_all()
	for i in 2:
		await tree().process_frame
	eq(bug.find_children("Avatar", "KickerAvatar", true, false).size(), 1, "still one after a refresh")
	tree().root.remove_child(bug)
	bug.queue_free()
	end()
