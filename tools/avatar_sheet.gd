extends Node
## Avatar sheet (dev tool, not part of the game): draws a grid of KickerAvatar
## looks (every hair style, face, facial hair, build, skin tone, team level,
## the extras, the badge sizes) and saves it as one picture, to review the
## art without opening the game.
##   godot --path . --resolution 1500x1900 res://tools/avatar_sheet.tscn -- out=/tmp/avatars.png
## Needs a window (not --headless): the sheet is rendered.


func _ready() -> void:
	var out := "user://avatar_sheet.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	TeamDatabase.load_files()
	var bg := ColorRect.new()
	bg.color = Brand.INK_1
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var flow := HFlowContainer.new()
	flow.set_anchors_preset(Control.PRESET_FULL_RECT)
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	add_child(flow)
	var teams: Array = [[TeamDatabase.start_team(), "high_school"]]
	var colleges: Array = TeamDatabase.colleges()
	var pros: Array = TeamDatabase.pro_teams()
	for i in 3:
		if colleges.size() > i * 7:
			teams.append([colleges[i * 7], "college"])
		if pros.size() > i * 5:
			teams.append([pros[i * 5], "pro"])
	var count := [0]
	var add := func(look: Dictionary, framing := KickerAvatar.Framing.PORTRAIT, w := 200.0) -> void:
		var n: int = count[0]
		var t: Array = teams[n % teams.size()]
		flow.add_child(KickerAvatar.create(look, t[0], 1 + (n * 7) % 99, t[1], framing, w))
		count[0] = n + 1
	for i in KickerAvatar.HAIR_STYLES.size():
		add.call({"hair_style": i, "skin": i % 5, "hair": i % 6, "face": i % 4, "eye_color": i % 6})
	for i in KickerAvatar.FACIAL_HAIR.size():
		add.call({"facial_hair": i, "skin": (i + 2) % 5, "hair": (i + 1) % 6, "hair_style": ["fade", "short", "buzz", "bald",
			"side_part"][i], "brows": i % 3, "mouth": i % 3, "nose": i % 3, "eyes": i % 3, "build": i % 3})
	add.call({"eye_black": true, "skin": 3, "hair_style": "buzz", "build": "strong", "face": "square"})
	add.call({"headband": true, "skin": 2, "hair_style": "curly", "hair": 4})
	add.call({"headband": true, "eye_black": true, "skin": 0, "hair_style": "long", "hair": 3, "facial_hair": "stubble"})
	add.call({"helmet": true, "skin": 1})
	add.call({"helmet": true, "skin": 4, "eye_black": true, "facial_hair": "beard"})
	for w in [160.0, 120.0, 96.0, 72.0, 56.0, 40.0]:
		add.call({"skin": int(w) % 5, "hair_style": int(w) % 8, "facial_hair": int(w) % 5}, KickerAvatar.Framing.BADGE, w)
	add.call({}, KickerAvatar.Framing.PORTRAIT, 120.0)
	add.call({"skin": 4, "hair_style": "afro"}, KickerAvatar.Framing.PORTRAIT, 80.0)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("AVATAR SHEET: ", out)
	get_tree().quit()
