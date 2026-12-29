extends Node
## Autoload "Sounds". Plays effects by name from a fixed pool of players, so a
## busy scene can never pile up audio nodes.

const FOLDER := "res://assets/audio"
const POOL_3D := 14
const POOL_FLAT := 6
const BUSES: Array[StringName] = [&"Music", &"Ambience", &"Effects"]

var _streams: Dictionary[StringName, Array] = {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_flat: Array[AudioStreamPlayer] = []
var _next_3d: int = 0
var _next_flat: int = 0
var _echo := AudioEffectReverb.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	_echo.room_size = 0.72
	_echo.damping = 0.45
	_echo.wet = 0.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Effects"), _echo)
	set_echo(0.0)
	for file in ResourceLoader.list_directory(FOLDER):
		if not file.ends_with(".wav"):
			continue
		# "chop_1", "chop_2" and so on become variations of "chop".
		var title := file.get_basename()
		var ending := title.get_slice("_", title.get_slice_count("_") - 1)
		var group := StringName(title.trim_suffix("_" + ending) if ending.is_valid_int() else title)
		if not _streams.has(group):
			_streams[group] = []
		_streams[group].append(load(FOLDER.path_join(file)))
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


## How much the rock around throws every sound back, 0 to 1.
func set_echo(amount: float) -> void:
	var bus := AudioServer.get_bus_index(&"Effects")
	_echo.wet = 0.34 * amount
	AudioServer.set_bus_effect_enabled(bus, 0, amount > 0.03)


func has_sound(sound: StringName) -> bool:
	return _streams.has(sound)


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


func play_flat(sound: StringName, volume_db: float = 0.0) -> void:
	if not _streams.has(sound):
		push_warning("There is no sound called '%s'" % sound)
		return
	var player := _pool_flat[_next_flat]
	_next_flat = (_next_flat + 1) % POOL_FLAT
	player.stream = _streams[sound].pick_random()
	player.volume_db = volume_db
	player.play()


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
