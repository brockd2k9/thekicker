class_name TeamLogos
extends RefCounted
## Team logos: THE one place the game gets a team's logo. UI never builds a
## logo path itself; it calls TeamLogos.view() (a sized widget) or
## TeamLogos.get_team_logo() (the texture).
##
## Files: res://assets/logos/<level>/<team_id>.png, level = high_school /
## college / pro (the TeamDatabase level; junior colleges are "college").
## Adding logos for a level needs no code change: drop <team_id>.png files in
## its folder. tools/logos/normalize_logos.py makes them from any folder of
## logo PNGs (matches file names to team ids, cleans and squares them, and
## writes the crisp import settings: lossless, mipmaps on).
##
## A team without a logo gets a fallback, never a blank: a shield in the
## broadcast style (black, a team-color rim, white initials over a red rule),
## drawn as vectors at any size (TeamLogoFallback).
##
## Check which teams still use the fallback:
##   godot --headless --path . res://tools/check_logos.tscn            (every level)
##   godot --headless --path . res://tools/check_logos.tscn -- level=high_school

const ROOT := "res://assets/logos/"
const LEVELS := ["high_school", "college", "pro"]

## The only logo sizes the UI uses (square, base-viewport px). Pick by place,
## so the same kind of place always shows the same size.
const SIZE_ROW := 40     ## standings / schedule rows, score bug rows, bracket lines
const SIZE_CARD := 64    ## cards: next game, a result, a team header line
const SIZE_BOARD := 96   ## scoreboards (pregame preview, postgame)
const SIZE_HERO := 128   ## the player's team header

static var _textures := {}   # "level/id" -> Texture2D or null (no file)
static var _fallbacks := {}  # "level/id" -> TeamLogoFallback


## The team's logo texture; the fallback emblem when the team has no logo
## (never null). level: optional; by default the team's TeamDatabase level.
static func get_team_logo(team_id: String, level := "") -> Texture2D:
	var lv := level_of(team_id, level)
	var tex := _file_texture(team_id, lv)
	if tex != null:
		return tex
	return fallback(TeamDatabase.team(team_id) if TeamDatabase.has_team(team_id) else {"id": team_id}, lv)


## A team dictionary's logo: a TeamDatabase record, a schedule opponent or
## CareerData.team (any dictionary with "id"; "name" / "colors" make the
## fallback for teams outside the database, like custom league teams).
static func for_team(t: Dictionary, level := "") -> Texture2D:
	var id := str(t.get("id", ""))
	var lv := level_of(id, level if level != "" else str(t.get("level", "")))
	var tex := _file_texture(id, lv)
	if tex != null:
		return tex
	var src := t
	if id != "" and TeamDatabase.has_team(id):
		src = TeamDatabase.team(id)
	return fallback(src, lv)


## True when the team has a logo file (false: it uses the fallback).
static func has_logo(team_id: String, level := "") -> bool:
	return _file_texture(team_id, level_of(team_id, level)) != null


## res://assets/logos/<level>/<team_id>.png (whether or not it exists).
static func logo_path(team_id: String, level: String) -> String:
	return ROOT + level + "/" + team_id + ".png"


## The logo folder for a team: the given level / career stage (juco -> college,
## free agent -> pro), else the team's TeamDatabase level, else high_school.
static func level_of(team_id: String, level := "") -> String:
	var lv := level.strip_edges().to_lower()
	match lv:
		"juco":
			return "college"
		"free_agent":
			return "pro"
		"hs":
			return "high_school"
	if lv in LEVELS:
		return lv
	if team_id != "" and TeamDatabase.has_team(team_id):
		var rec_lv := str(TeamDatabase.team(team_id).get("level", ""))
		if rec_lv in LEVELS:
			return rec_lv
	return "high_school"


## The logo widget: a fixed square (size px) that shows the logo centered,
## never stretched, with mipmapped filtering so it stays crisp when small.
## team: a team dictionary (see for_team) or a team id. Ignores the mouse.
static func view(team: Variant, size: int = SIZE_ROW, level := "") -> TextureRect:
	var r := TextureRect.new()
	r.name = "TeamLogo"
	r.texture = for_team(team, level) if team is Dictionary else get_team_logo(str(team), level)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The fallback emblem for a team dictionary (cached per team).
static func fallback(t: Dictionary, level := "") -> TeamLogoFallback:
	var key := level + "/" + str(t.get("id", t.get("name", "")))
	if not _fallbacks.has(key):
		var f := TeamLogoFallback.new()
		f.initials = initials(t)
		var cols: Array = t.get("colors", [])
		f.team_color = Brand.team_accent(Color.from_string(str(cols[0]) if not cols.is_empty() else "", Brand.GREY))
		_fallbacks[key] = f
	return _fallbacks[key]


## A team's initials for the fallback: the first letters of a two- or
## three-word school / club name ("Ashford Ridge High School" -> "AR"), else
## its abbreviation ("Hoboken High School" -> "HOB").
static func initials(t: Dictionary) -> String:
	var name := str(t.get("name", t.get("town", ""))).strip_edges()
	var words := PackedStringArray()
	for w in name.replace("-", " ").split(" ", false):
		if not (w.to_lower() in ["high", "school", "hs", "university", "college", "of", "the", "at", "and", "&"]):
			words.append(w)
	if words.size() >= 2:
		var s := ""
		for w in words.slice(0, 3):
			s += w.left(1)
		return s.to_upper()
	var abbr := str(t.get("abbr", t.get("short", ""))).strip_edges()
	if abbr != "" and abbr != "???":
		return abbr.left(3).to_upper()
	if not words.is_empty():
		return words[0].left(3).to_upper()
	return str(t.get("id", "?")).left(2).to_upper()


## Which teams of a level have a logo and which use the fallback:
## {"level", "total", "with_logo": [ids], "fallback": [ids], "orphans": [file
## names in the folder that match no team]}.
static func audit(level: String) -> Dictionary:
	var out := {"level": level, "total": 0, "with_logo": [], "fallback": [], "orphans": []}
	var ids := {}
	for t in TeamDatabase.teams(level):
		var id := str(t["id"])
		ids[id] = true
		out["total"] += 1
		(out["with_logo"] if has_logo(id, level) else out["fallback"]).append(id)
	var dir := DirAccess.open(ROOT + level)
	if dir != null:
		for f in dir.get_files():
			# Exported builds list the imported names (.png.import / .png.remap).
			var n := f.trim_suffix(".import").trim_suffix(".remap")
			if n.ends_with(".png") and not ids.has(n.trim_suffix(".png")) and not (n in out["orphans"]):
				out["orphans"].append(n)
	return out


## Forget loaded logos (tests; after adding files while the game runs).
static func clear_cache() -> void:
	_textures.clear()
	_fallbacks.clear()


static func _file_texture(team_id: String, level: String) -> Texture2D:
	if team_id == "":
		return null
	var key := level + "/" + team_id
	if not _textures.has(key):
		var path := logo_path(team_id, level)
		_textures[key] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _textures[key]
