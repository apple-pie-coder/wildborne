extends Node
## Autoload "Sounds". Plays effects by name from a fixed pool of players, so a
## busy scene can never pile up audio nodes.

## Something begins to sound. `has_place` is false for what sounds everywhere.
signal heard(sound: StringName, at: Vector3, has_place: bool)

const FOLDERS: PackedStringArray = ["res://assets/audio", "res://assets/audio/voice"]
const POOL_3D := 14
const POOL_FLAT := 6
## Outside is all of nature that walls keep out, and goes on into Ambience.
const BUSES: Dictionary[StringName, StringName] = {&"Music": &"Master", &"Ambience": &"Master", &"Effects": &"Master", &"Outside": &"Ambience", &"Voice": &"Effects"}
## What a wall lets through of the outside, in hertz.
const BEHIND_WALLS := 620.0
const OPEN_AIR := 20000.0
## What is left of any sound for ears under water.
const UNDER_WATER := 900.0

var _streams: Dictionary[StringName, Array] = {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_flat: Array[AudioStreamPlayer] = []
var _next_3d: int = 0
var _next_flat: int = 0
var _echo := AudioEffectReverb.new()
var _walls := AudioEffectLowPassFilter.new()
var _water := AudioEffectLowPassFilter.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, BUSES[bus])
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Effects"), _echo)
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Outside"), _walls)
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Effects"), _water)
	_water.cutoff_hz = UNDER_WATER
	set_space(0.0, 0.0)
	for folder in FOLDERS:
		_load_all(folder)
	for i in POOL_3D:
		var player := AudioStreamPlayer3D.new()
		player.bus = &"Effects"
		player.unit_size = 6.0
		player.max_distance = 70.0
		add_child(player)
		_pool_3d.append(player)
	for i in POOL_FLAT:
		var player := AudioStreamPlayer.new()
		player.bus = &"Effects"
		add_child(player)
		_pool_flat.append(player)


func _load_all(folder: String) -> void:
	for file in ResourceLoader.list_directory(folder):
		if not file.ends_with(".wav"):
			continue
		# "chop_1", "chop_2" and so on become variations of "chop".
		var title := file.get_basename()
		var ending := title.get_slice("_", title.get_slice_count("_") - 1)
		var group := StringName(title.trim_suffix("_" + ending) if ending.is_valid_int() else title)
		if not _streams.has(group):
			_streams[group] = []
		_streams[group].append(load(folder.path_join(file)))


## How the surroundings sound, both from 0 to 1. Rock throws everything back for long. A
## closed room answers short and dry, and keeps the high tones of the outside out.
func set_space(rock: float, room: float, is_under_water: bool = false) -> void:
	var is_rock := rock >= room
	_echo.room_size = 0.72 if is_rock else 0.2
	_echo.damping = 0.45 if is_rock else 0.8
	_echo.wet = 0.34 * rock if is_rock else 0.15 * room
	_walls.cutoff_hz = OPEN_AIR * pow(BEHIND_WALLS / OPEN_AIR, room)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Effects"), 0, maxf(rock, room) > 0.03)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Effects"), 1, is_under_water)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Outside"), 0, room > 0.03)


func has_sound(sound: StringName) -> bool:
	return _streams.has(sound)


## All variations of a sound, or none.
func variants(sound: StringName) -> Array:
	return _streams.get(sound, [])


func play_at(sound: StringName, at: Vector3, volume_db: float = 0.0, spread: float = 0.08, bus: StringName = &"Effects") -> void:
	if not _streams.has(sound):
		push_warning("There is no sound called '%s'" % sound)
		return
	var player := _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % POOL_3D
	player.stream = _streams[sound].pick_random()
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - spread, 1.0 + spread)
	player.global_position = at
	player.play()
	heard.emit(sound, at, true)


func play_flat(sound: StringName, volume_db: float = 0.0, bus: StringName = &"Effects") -> void:
	if not _streams.has(sound):
		push_warning("There is no sound called '%s'" % sound)
		return
	var player := _pool_flat[_next_flat]
	_next_flat = (_next_flat + 1) % POOL_FLAT
	player.stream = _streams[sound].pick_random()
	player.bus = bus
	player.volume_db = volume_db
	player.play()
	heard.emit(sound, Vector3.ZERO, false)


## A looping copy of a sound, for ambience.
func loop_stream(sound: StringName) -> AudioStream:
	var stream := (_streams[sound][0] as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream


func set_volume(bus: StringName, amount: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, amount <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, 0.001)))
