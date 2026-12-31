class_name CaptionList
extends VBoxContainer
## Says in words what can be heard and from where, for whoever plays without sound.

const SECONDS := 4.5
const LIMIT := 4
## Closer than this a sound has no direction worth telling.
const HERE_M := 2.5
## Only what matters: the player sees the own blows.
const WORDS: Dictionary[StringName, String] = {
	&"wolf_howl": "A wolf howls", &"wolf_growl": "A wolf growls", &"wolf_yelp": "A wolf yelps",
	&"boar_grunt": "A boar grunts", &"boar_squeal": "A boar squeals", &"boar_charge": "A boar charges", &"wolf_snarl": "A wolf attacks", &"deer_alarm": "A deer barks in alarm",
	&"fox_bark": "A fox barks", &"hare_squeal": "A hare squeals", &"duck_quack": "A duck quacks",
	&"goat_bleat": "A goat bleats", &"kid_bleat": "A kid calls", &"hen_cluck": "Hens cluck", &"hen_alarm": "Hens are frightened", &"chick_peep": "Chicks peep",
	&"cock_crow": "A cock crows", &"horse_neigh": "A horse neighs", &"horse_snort": "A horse snorts",
	&"owl": "An owl calls", &"bird": "Birds sing",
	&"thunder_near": "Thunder, very close", &"thunder_far": "Distant thunder",
	&"fish_bite": "The float goes under", &"trap_snap": "A snare snaps shut", &"extinguish": "A fire hisses out",
	&"collapse": "Something collapses", &"tree_fall": "A tree falls", &"tool_break": "Your tool breaks",
	&"ice_crack": "The ice cracks", &"ice_break": "The ice breaks", &"gasp": "You gasp for air",
	&"splash": "A splash", &"craft_done": "Something is finished", &"hurt": "You are hurt",
	&"voice_gasp": "You gasp for air", &"voice_pant": "You are out of breath", &"voice_cough": "You cough", &"voice_sneeze": "You sneeze", &"voice_yawn": "You yawn",
}
const DANGERS: Array[StringName] = [&"wolf_howl", &"wolf_growl", &"boar_grunt", &"boar_squeal", &"boar_charge", &"wolf_snarl", &"thunder_near", &"hurt", &"ice_crack", &"ice_break"]

## Rows by text, with the seconds they still have.
var _rows: Dictionary[String, Dictionary] = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 4)
	alignment = BoxContainer.ALIGNMENT_END
	Sounds.heard.connect(_on_heard)


func _process(delta: float) -> void:
	for text: String in _rows.keys():
		_rows[text]["left"] -= delta
		var row: Control = _rows[text]["row"]
		row.modulate.a = clampf(_rows[text]["left"] / 0.6, 0.0, 1.0)
		if _rows[text]["left"] <= 0.0:
			_rows.erase(text)
			row.queue_free()


## Something that is not one sound, such as birds that fall silent.
func tell(text: String, is_danger: bool = false) -> void:
	if not Settings.read(&"captions"):
		return
	if _rows.has(text):
		_rows[text]["left"] = SECONDS
		return
	if _rows.size() >= LIMIT:
		var oldest: String = _rows.keys()[0]
		(_rows[oldest]["row"] as Control).queue_free()
		_rows.erase(oldest)
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", WildTheme.box(Color(0.02, 0.03, 0.02, 0.8), 4, Color.TRANSPARENT, 4, 12))
	row.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(WildTheme.label(text, 20, WildTheme.EMBER if is_danger else WildTheme.TEXT))
	add_child(row)
	_rows[text] = {"left": SECONDS, "row": row}


func texts() -> PackedStringArray:
	return PackedStringArray(_rows.keys())


func _on_heard(sound: StringName, at: Vector3, has_place: bool) -> void:
	if not WORDS.has(sound):
		return
	var text := WORDS[sound]
	var camera := get_viewport().get_camera_3d()
	if has_place and camera != null:
		text += where(camera.global_transform, at)
	tell(text, sound in DANGERS)


## Seen from the camera: ahead, to one side, or behind.
static func where(eye: Transform3D, at: Vector3) -> String:
	var way := eye.basis.inverse() * (at - eye.origin)
	var flat := Vector2(way.x, -way.z)
	if flat.length() < HERE_M:
		return ""
	var turn := rad_to_deg(atan2(flat.x, flat.y))
	if absf(turn) < 35.0:
		return ", ahead"
	if absf(turn) > 135.0:
		return ", behind you"
	return ", to your right" if turn > 0.0 else ", to your left"
