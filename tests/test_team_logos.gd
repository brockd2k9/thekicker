extends "res://tests/test_case.gd"
## Team logos (TeamLogos, assets/logos): every high school team has its logo,
## files are square and at most 512 px, lookups by level, the fallback for
## teams without one (never null, initials, no crash), and the logo widget.


func test_every_high_school_team_has_a_logo() -> void:
	TeamDatabase.load_files()
	TeamLogos.clear_cache()
	var r := TeamLogos.audit("high_school")
	eq(r["total"], 21, "21 high school teams")
	eq(r["fallback"], [], "no high school team on the fallback")
	eq(r["orphans"], [], "no logo file without a team")
	check(TeamLogos.has_logo(TeamDatabase.start_team_id()), "Hoboken (the start team) has its logo")


func test_logo_files_are_square_and_small() -> void:
	TeamLogos.clear_cache()
	for t in TeamDatabase.high_schools():
		var tex := TeamLogos.get_team_logo(str(t["id"]), "high_school")
		check(tex is CompressedTexture2D, "%s: a logo file" % t["id"])
		check(tex.get_width() == tex.get_height(), "%s: square" % t["id"])
		check(tex.get_width() <= 512, "%s: 512 px at most" % t["id"])
		check(tex.get_width() >= 128, "%s: big enough for the largest logo size" % t["id"])


func test_level_lookup() -> void:
	eq(TeamLogos.level_of("hoboken_hs"), "high_school", "level from the team database")
	eq(TeamLogos.level_of("anything", "juco"), "college", "junior colleges use the college folder")
	eq(TeamLogos.level_of("anything", "free_agent"), "pro", "free agents: pro")
	eq(TeamLogos.level_of("unknown_team"), "high_school", "unknown team, no level: high_school")
	eq(TeamLogos.logo_path("hoboken_hs", "high_school"), "res://assets/logos/high_school/hoboken_hs.png", "path")
	# A team dictionary carries the career stage as its level (Progression.team_from).
	var opp := {"id": "hoboken_hs", "level": "high_school", "name": "Hoboken High School"}
	check(TeamLogos.for_team(opp) is CompressedTexture2D, "schedule opponent: its logo file")


func test_fallback_never_blank() -> void:
	TeamLogos.clear_cache()
	# A college team (no college logos yet), an unknown id, an empty dictionary.
	var colleges := TeamDatabase.colleges()
	if not colleges.is_empty():
		var id := str(colleges[0]["id"])
		if not TeamLogos.has_logo(id):
			var f := TeamLogos.get_team_logo(id)
			check(f is TeamLogoFallback, "college team without a file: the fallback")
			check((f as TeamLogoFallback).initials != "", "fallback has initials")
	var u := TeamLogos.get_team_logo("no_such_team", "pro")
	check(u is TeamLogoFallback, "unknown team: the fallback, not null")
	check(TeamLogos.for_team({}) is TeamLogoFallback, "empty team: the fallback")
	var custom := TeamLogos.for_team({"name": "Bay City Sharks", "colors": ["#123456"]}, "college")
	check(custom is TeamLogoFallback, "custom league team: the fallback")
	eq(custom.get_width(), TeamLogoFallback.SIZE, "fallback has a size (lays out like a logo)")
	check(custom.get_image() == null or custom.get_image().is_empty(), "fallback is drawn, not pixels")


func test_initials() -> void:
	eq(TeamLogos.initials({"name": "Ashford Ridge High School", "abbr": "ASH"}), "AR", "two words")
	eq(TeamLogos.initials({"name": "Hoboken High School", "abbr": "HOB"}), "HOB", "one word: abbreviation")
	eq(TeamLogos.initials({"name": "University of Florida"}), "FLO", "one word, no abbreviation: its first letters")
	eq(TeamLogos.initials({"name": "Cape Girardeau Coastal University"}), "CGC", "three words at most")
	eq(TeamLogos.initials({"short": "BAY"}), "BAY", "only an abbreviation")
	eq(TeamLogos.initials({"id": "xy_team"}), "XY", "nothing but an id")


func test_view_keeps_its_size() -> void:
	var v := TeamLogos.view("hoboken_hs", TeamLogos.SIZE_CARD)
	eq(v.custom_minimum_size, Vector2(TeamLogos.SIZE_CARD, TeamLogos.SIZE_CARD), "fixed square")
	eq(v.expand_mode, TextureRect.EXPAND_IGNORE_SIZE, "the texture's size doesn't push the layout")
	eq(v.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "never stretched")
	eq(v.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "mipmapped: crisp when small")
	eq(v.mouse_filter, Control.MOUSE_FILTER_IGNORE, "taps pass through to rows")
	v.free()
	var f := TeamLogos.view({"name": "Nowhere Tech"}, TeamLogos.SIZE_ROW)
	check(f.texture is TeamLogoFallback, "a team without a logo still gets a widget")
	f.free()


func test_ui_uses_the_helper_only() -> void:
	# No screen builds a logo path itself: everything goes through TeamLogos.
	var dirs := ["res://scripts/ui", "res://scripts/ui/screens", "res://scripts/ui/career", "res://scripts/ui/brand"]
	for d in dirs:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var src := FileAccess.get_file_as_string(d + "/" + f)
				check(not src.contains("assets/logos"), "%s/%s: logos only through TeamLogos" % [d, f])


## College emblems (tools/logos/maps/college_<division>.csv): every team of
## a division has its logo except the ones the map skips on purpose (generic
## letter monograms that aren't the school's initial: those keep the drawn
## initials shield).
func test_d2_logos_follow_the_map() -> void:
	_check_map("res://tools/logos/maps/college_d2.csv", "D2", 160)


func test_fcs_logos_follow_the_map() -> void:
	_check_map("res://tools/logos/maps/college_fcs.csv", "FCS", 128)


func test_fbs_logos_follow_the_map() -> void:
	_check_map("res://tools/logos/maps/college_fbs.csv", "FBS", 138)


func test_college_logos_have_teams() -> void:
	TeamDatabase.load_files()
	TeamLogos.clear_cache()
	var r := TeamLogos.audit("college")
	eq(r["orphans"], [], "no college logo file without a team")
	for id in r["with_logo"]:
		check(str(TeamDatabase.team(id).get("division", "")) in ["D2", "FCS", "FBS"], "%s: only D2, FCS and FBS have logos so far" % id)


func _check_map(path: String, division: String, files: int) -> void:
	TeamDatabase.load_files()
	TeamLogos.clear_cache()
	var f := FileAccess.open(path, FileAccess.READ)
	check(f != null, "%s is there" % path)
	if f == null:
		return
	f.get_csv_line()  # header
	var mapped := {}
	var skipped := 0
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 2 or row[0] == "":
			continue
		if row[1] == "skip":
			skipped += 1
		else:
			mapped[row[1]] = true
	eq(mapped.size() + skipped, files, "%s: every emblem file is in the map" % division)
	var teams := TeamDatabase.colleges().filter(func(t: Dictionary) -> bool: return t.get("division", "") == division)
	eq(teams.size(), files, "%d %s teams" % [files, division])
	for t in teams:
		var id := str(t["id"])
		eq(TeamLogos.has_logo(id, "college"), mapped.has(id), "%s: logo exactly when the map gives it one" % id)
		if mapped.has(id):
			var tex := TeamLogos.get_team_logo(id, "college")
			check(tex.get_width() == tex.get_height() and tex.get_width() <= 512 and tex.get_width() >= 128,
				"%s: square, 128-512 px" % id)


## Pro emblems (tools/logos/maps/pro.csv): all 32 clubs have their logo.
## Seven clubs were renamed to their emblem's mascot; their ids stayed, so
## saves, rivalries and the record book still find them.
func test_pro_logos_follow_the_map() -> void:
	TeamDatabase.load_files()
	TeamLogos.clear_cache()
	var r := TeamLogos.audit("pro")
	eq(r["total"], 32, "32 pro clubs")
	eq(r["fallback"], [], "no pro club on the fallback")
	eq(r["orphans"], [], "no pro logo file without a club")
	var renamed := {"baltimore_admirals": "Baltimore Vultures", "green_bay_blizzard": "Green Bay Wreckers",
		"nashville_renegades": "Nashville Stars", "new_york_empire": "New York Bombers",
		"philadelphia_founders": "Philadelphia Birds", "tampa_bay_tritons": "Tampa Bay Floridians",
		"st_louis_archers": "St. Louis Arches"}
	for id in renamed:
		eq(str(TeamDatabase.team(id).get("name", "")), renamed[id], "%s keeps its id under its new name" % id)

