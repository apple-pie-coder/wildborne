class_name Ambience
extends Node
## Wind, water, birds by day and crickets by night, following time and place.

const FADE := 1.2

var world: GameWorld
var listener: Node3D

var _wind: AudioStreamPlayer
var _water: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _next_call: float = 4.0


func _ready() -> void:
	_wind = _loop(&"wind_loop")
	_water = _loop(&"water_loop")
	_crickets = _loop(&"crickets_loop")


func _process(delta: float) -> void:
	if world == null or listener == null or world.sampler == null:
		return
	var at := listener.global_position
	var day := DayNight.daylight(world.clock.hour())
	var forest := world.sampler.forest_density(at.x, at.z)
	var to_lake := Vector2(at.x, at.z).distance_to(world.sampler.lake_centre) - world.sampler.lake_radius
	_fade(_wind, lerpf(0.30, 0.55, clampf(at.y / 40.0, 0.0, 1.0)) * lerpf(1.0, 0.75, forest), delta)
	_fade(_water, 0.6 * smoothstep(26.0, 0.0, to_lake), delta)
	_fade(_crickets, 0.30 * (1.0 - day) * lerpf(1.0, 0.5, forest), delta)
	_next_call -= delta
	if _next_call <= 0.0:
		_next_call = randf_range(3.0, 9.0) if day > 0.6 else randf_range(16.0, 38.0)
		var sound: StringName = &"bird" if day > 0.35 else &"owl"
		var around := Vector2.from_angle(randf() * TAU) * randf_range(14.0, 34.0)
		Sounds.play_at(sound, at + Vector3(around.x, randf_range(5.0, 11.0), around.y), -5.0, 0.12, &"Ambience")


func _loop(sound: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = Sounds.loop_stream(sound)
	player.bus = &"Ambience"
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


func _fade(player: AudioStreamPlayer, amount: float, delta: float) -> void:
	var now := db_to_linear(player.volume_db)
	player.volume_db = linear_to_db(maxf(lerpf(now, amount, 1.0 - exp(-FADE * delta)), 0.0001))
