class_name AvatarData
extends Resource
## The kicker's look: everything the creator screen can change and
## KickerAvatar draws. Saved inside the career as a dictionary
## (CareerData.player["appearance"], to_dict / from_dict).
##
## Part fields hold an option id from KickerAvatar's lists ("oval",
## "side_part"); color fields hold an index into a color list (skin and hair:
## data/career/world.json "appearance"; eyes: KickerAvatar.EYE_COLORS).

@export var skin_tone := 1
@export var face_shape := "oval"
@export var eye_shape := "standard"
@export var eye_color := 0
@export var eyebrows := "straight"
@export var nose := "standard"
@export var mouth := "neutral"
@export var hair_style := "short"
@export var hair_color := 0
@export var facial_hair := "none"
@export var build := "average"
@export var eye_black := false
@export var headband := false
@export var helmet := false

## The creator screen's rows, in order: {field, key (in the saved
## dictionary), label, kind ("part", "color" or "toggle")}.
const FIELDS: Array[Dictionary] = [
	{"field": "skin_tone", "key": "skin", "label": "Skin Tone", "kind": "color"},
	{"field": "face_shape", "key": "face", "label": "Face", "kind": "part"},
	{"field": "build", "key": "build", "label": "Build", "kind": "part"},
	{"field": "hair_style", "key": "hair_style", "label": "Hair", "kind": "part"},
	{"field": "hair_color", "key": "hair", "label": "Hair Color", "kind": "color"},
	{"field": "facial_hair", "key": "facial_hair", "label": "Facial Hair", "kind": "part"},
	{"field": "eyebrows", "key": "brows", "label": "Eyebrows", "kind": "part"},
	{"field": "eye_shape", "key": "eyes", "label": "Eyes", "kind": "part"},
	{"field": "eye_color", "key": "eye_color", "label": "Eye Color", "kind": "color"},
	{"field": "nose", "key": "nose", "label": "Nose", "kind": "part"},
	{"field": "mouth", "key": "mouth", "label": "Mouth", "kind": "part"},
	{"field": "eye_black", "key": "eye_black", "label": "Eye Black", "kind": "toggle"},
	{"field": "headband", "key": "headband", "label": "Headband", "kind": "toggle"},
	{"field": "helmet", "key": "helmet", "label": "Helmet", "kind": "toggle"},
]


## A part field's option ids ("face_shape" -> ["oval", "square", ...]).
static func options(field: String) -> Array[String]:
	match field:
		"face_shape":
			return KickerAvatar.FACES
		"eye_shape":
			return KickerAvatar.EYES
		"eyebrows":
			return KickerAvatar.BROWS
		"nose":
			return KickerAvatar.NOSES
		"mouth":
			return KickerAvatar.MOUTHS
		"hair_style":
			return KickerAvatar.HAIR_STYLES
		"facial_hair":
			return KickerAvatar.FACIAL_HAIR
		"build":
			return KickerAvatar.BUILDS
	return []


## A color field's colors, in saved-index order.
static func colors(field: String) -> Array[Color]:
	var out: Array[Color] = []
	var look: Dictionary = CareerContent.world().get("appearance", {})
	var list: Array = []
	match field:
		"skin_tone":
			list = look.get("skin", [])
		"hair_color":
			list = look.get("hair", [])
		"eye_color":
			list = KickerAvatar.EYE_COLORS
	for c in list:
		out.append(Color.from_string(str(c), Color.GRAY))
	return out


## "side_part" -> "Side Part".
static func option_name(id: String) -> String:
	return id.capitalize()


## The saved form (also what KickerAvatar.setup takes).
func to_dict() -> Dictionary:
	var d := {}
	for f in FIELDS:
		d[f["key"]] = get(f["field"])
	return d


## From a saved dictionary. Missing or unknown values get the default, so the
## first saves ({skin, hair} only) load as the default face in their colors.
static func from_dict(d: Dictionary) -> AvatarData:
	var a := AvatarData.new()
	for f in FIELDS:
		if not d.has(f["key"]):
			continue
		var v: Variant = d[f["key"]]
		var field: String = f["field"]
		match str(f["kind"]):
			"part":
				var opts := options(field)
				if (v is int or v is float) and not opts.is_empty():
					a.set(field, opts[clampi(int(v), 0, opts.size() - 1)])
				elif str(v) in opts:
					a.set(field, str(v))
			"color":
				if v is int or v is float:  # JSON numbers load as floats
					a.set(field, clampi(int(v), 0, maxi(colors(field).size() - 1, 0)))
			"toggle":
				a.set(field, v is bool and v)
	return a


## A random look. Eye black, headband and helmet stay off.
static func random(rng: RandomNumberGenerator = null) -> AvatarData:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var a := AvatarData.new()
	for f in FIELDS:
		var field: String = f["field"]
		match str(f["kind"]):
			"part":
				var opts := options(field)
				a.set(field, opts[rng.randi_range(0, opts.size() - 1)])
			"color":
				a.set(field, rng.randi_range(0, maxi(colors(field).size() - 1, 0)))
	# Most kickers are clean shaven or close to it.
	if rng.randf() < 0.5:
		a.facial_hair = "none"
	return a


func copy() -> AvatarData:
	return from_dict(to_dict())
