class_name TrophyArt
extends RefCounted
## Trophy images for the Trophy Room and the unlock banner.
##   res://assets/trophies/<trophy id>.png   one per trophy (Trophies.DEFS)
##   res://assets/trophies/pro_league_ring.png   the ring next to League Champions
## A missing PNG falls back to a generic placeholder (a drawn trophy / ring
## icon), so the game runs before the art exists. Locked trophies use the same
## image through silhouette_material() (a dark silhouette).

const DIR := "res://assets/trophies/"
const SILHOUETTE := "res://shaders/trophy_silhouette.gdshader"
const PLACEHOLDER_PX := 256

static var _textures := {}
static var _material: ShaderMaterial


static func path(id: String) -> String:
	return DIR + id + ".png"


## True when the real art for `id` is in the project.
static func has_art(id: String) -> bool:
	return id != "" and ResourceLoader.exists(path(id))


## The image for trophy `id` (or Trophies.RING_ID): the PNG, else the placeholder.
static func texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var tex: Texture2D = null
	if has_art(id):
		var r: Variant = load(path(id))
		tex = r if r is Texture2D else null
	if tex == null:
		tex = placeholder(id)
	_textures[id] = tex
	return tex


## The generic stand-in: a white trophy (a medal for the ring), drawn from the
## UI icon set so it needs no file.
static func placeholder(id: String) -> Texture2D:
	return BrandIcons.texture("medal" if id == Trophies.RING_ID else "trophy", Brand.WHITE, PLACEHOLDER_PX)


static func is_placeholder(tex: Texture2D) -> bool:
	return tex != null and (tex == placeholder("") or tex == placeholder(Trophies.RING_ID))


## Locked look: the image as a dark silhouette (shader); null if the shader
## can't load (the caller then darkens with modulate).
static func silhouette_material() -> ShaderMaterial:
	if _material == null and ResourceLoader.exists(SILHOUETTE):
		var sh: Variant = load(SILHOUETTE)
		if sh is Shader:
			_material = ShaderMaterial.new()
			_material.shader = sh
	return _material


## A TextureRect showing trophy `id`, locked (silhouette) or not.
static func rect(id: String, px: float, locked: bool) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture(id)
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if locked:
		var m := silhouette_material()
		if m != null:
			r.material = m
		else:
			r.modulate = Color(0.12, 0.12, 0.13)
	return r


## Tests: forget loaded textures (art added or removed).
static func clear_cache() -> void:
	_textures.clear()
