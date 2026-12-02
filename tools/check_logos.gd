extends Node
## Team logo check (dev tool): for every level (or one), lists the teams that
## have a logo file and the ones that use the fallback emblem (TeamLogos),
## plus logo files that match no team (a typo in a file name).
##   godot --headless --path . res://tools/check_logos.tscn
##   godot --headless --path . res://tools/check_logos.tscn -- level=high_school
##   godot --headless --path . res://tools/check_logos.tscn -- level=college division=D2
## Counts per division; each team on the fallback is listed for a division
## that has some logos, or the one named with division=.
## Exit code: the number of teams listed on the fallback.


func _ready() -> void:
	var levels: Array = TeamLogos.LEVELS
	var division := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("level="):
			levels = [a.trim_prefix("level=")]
		elif a.begins_with("division="):
			division = a.trim_prefix("division=")
	var missing := 0
	for lv in levels:
		var r := TeamLogos.audit(lv)
		print("%s: %d / %d teams have a logo" % [lv, r["with_logo"].size(), r["total"]])
		# Per division (college: FBS / FCS / D2 / JUCO): count, and each team on
		# the fallback in a division that has some logos (or the one named).
		var divs := {}
		for t in TeamDatabase.teams(lv):
			var d := str(t.get("division", ""))
			if not divs.has(d):
				divs[d] = {"with": 0, "without": []}
			if TeamLogos.has_logo(str(t["id"]), lv):
				divs[d]["with"] += 1
			else:
				divs[d]["without"].append(str(t["id"]))
		for d in divs:
			if division != "" and d != division:
				continue
			var row: Dictionary = divs[d]
			var total: int = row["with"] + (row["without"] as Array).size()
			if divs.size() > 1:
				print("  %s: %d / %d" % [d, row["with"], total])
			if row["with"] == 0 and division == "":
				continue  # no logos for this division yet: every team uses the fallback
			for id in row["without"]:
				print("    FALLBACK  %s  (%s)  expects %s" % [id, TeamDatabase.team(id).get("name", ""),
					TeamLogos.logo_path(id, lv)])
			missing += (row["without"] as Array).size()
		for f in r["orphans"]:
			print("  NO TEAM   %s%s/%s  (no team with that id)" % [TeamLogos.ROOT, lv, f])
	print("LOGOS: %d team(s) on the fallback in divisions that have logos" % missing)
	get_tree().quit(missing)
