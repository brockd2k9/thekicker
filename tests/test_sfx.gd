extends "res://tests/test_case.gd"
## Sfx: every sound event the game code fires (Sfx.play / UiKit.feedback with a
## literal &"name") has a file in res://audio/ that loads. A new event without a
## sound fails here (add one: tools/audio/make_sfx.py, or drop in a file).

const SFX := preload("res://scripts/autoload/sfx.gd")


func _scripts(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		_scripts(dir.path_join(d), out)


func _events() -> Dictionary:
	var call := RegEx.create_from_string("(?:Sfx\\.play|feedback)\\((.*)\\)")
	var name := RegEx.create_from_string("&\"([a-z_]+)\"")
	var found := {}
	var files: Array = []
	_scripts("res://scripts", files)
	for path in files:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			for m in call.search_all(line):
				for n in name.search_all(m.get_string(1)):
					found[n.get_string(1)] = path
	return found


func test_every_event_has_a_sound() -> void:
	var events := _events()
	check(events.size() >= 15, "found the game's sound events (%d)" % events.size())
	for e in ["kick", "snap", "catch", "good", "miss", "block", "ui_tap", "game_winner"]:
		check(events.has(e), "scan finds '%s'" % e)
	var sfx: Node = SFX.new()
	for e in events:
		var stream: AudioStream = sfx._find(StringName(e))
		check(stream != null, "res://audio/%s.(ogg|wav|mp3) exists for %s" % [e, events[e]])
		if stream != null:
			check(stream.get_length() > 0.02 and stream.get_length() < 4.0,
				"%s is a short effect (%.2f s)" % [e, stream.get_length()])
	sfx.free()
