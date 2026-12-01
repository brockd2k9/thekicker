extends Node
## Team logo check (dev tool): for every level (or one), lists the teams that
## have a logo file and the ones that use the fallback emblem (TeamLogos),
## plus logo files that match no team (a typo in a file name).
##   godot --headless --path . res://tools/check_logos.tscn
##   godot --headless --path . res://tools/check_logos.tscn -- level=high_school
## Each team on the fallback is listed for a level named with level=, or a
## level that has some logos (one with none prints just its count).
## Exit code: the number of teams listed on the fallback.


func _ready() -> void:
	var levels: Array = TeamLogos.LEVELS
	var named := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("level="):
			levels = [a.trim_prefix("level=")]
			named = true
	var missing := 0
	for lv in levels:
		var r := TeamLogos.audit(lv)
		print("%s: %d / %d teams have a logo" % [lv, r["with_logo"].size(), r["total"]])
		if not named and r["with_logo"].is_empty():
			print("  (no logos for this level yet: every team uses the fallback)")
			continue
		for id in r["fallback"]:
			print("  FALLBACK  %s  (%s)  expects %s" % [id, TeamDatabase.team(id).get("name", ""),
				TeamLogos.logo_path(id, lv)])
		for f in r["orphans"]:
			print("  NO TEAM   %s%s/%s  (no team with that id)" % [TeamLogos.ROOT, lv, f])
		missing += r["fallback"].size()
	print("LOGOS: %d team(s) using the fallback" % missing)
	get_tree().quit(missing)
