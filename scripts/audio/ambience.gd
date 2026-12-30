class_name Ambience
extends Node
## Wind, water, birds by day and crickets by night, following time and place. Birds and
## crickets fall silent while a hunter is about, and birds also shortly before it rains, so
## whoever listens is warned.

## The birds stop at once, because of a hunter or of rain that is coming.
signal birds_fell_silent(is_hunter: bool)

const FADE := 1.2
const UNHEARD := 0.0008
const SMALLEST_STEP_DB := 0.002
## Minutes on the clock that birds know about rain in advance, about four real ones.
const FORESIGHT_MINUTES := 50.0

var world: GameWorld
var listener: Node3D
## How much of the sky a roof keeps out, from 0 to 1.
var roofed: float = 0.0
## How closed the room around the listener is, from 0 to 1.
var indoors: float = 0.0
## 0 outside, 1 deep in a cave.
var depth: float = 0.0
## 0 all is well, 1 a hunter is close by.
var danger: float = 0.0

var _wind: AudioStreamPlayer
var _water: AudioStreamPlayer
var _crickets: AudioStreamPlayer
var _rain: AudioStreamPlayer
var _rain_on_roof: AudioStreamPlayer
var _storm: AudioStreamPlayer
var _room: AudioStreamPlayer
var _next_creak: float = 8.0
## What is heard of the room now. Doors do not switch it on like a lamp.
var _inside: float = 0.0
var _next_call: float = 4.0
var _look_wait: float = 0.0
var _were_quiet: bool = false
## The ears are below the surface.
var is_under_water: bool = false

var _under: AudioStreamPlayer
var _forest: float = 0.0
var _water_near: float = 0.0


func _ready() -> void:
	_wind = _loop(&"wind_loop")
	_water = _loop(&"water_loop")
	_crickets = _loop(&"crickets_loop")
	_rain = _loop(&"rain_loop")
	_rain_on_roof = _loop(&"rain_roof_loop", &"Ambience")
	_storm = _loop(&"storm_loop")
	_room = _loop(&"room_loop", &"Ambience")
	_under = _loop(&"underwater_loop", &"Ambience")


func _process(delta: float) -> void:
	if world == null or listener == null or world.sampler == null:
		return
	var at := listener.global_position
	var day := DayNight.daylight(world.clock.sun_hour())
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = 0.4
		_look_around(at)
		var now := world.weather.now
		var are_quiet := are_birds_quiet(danger, now, world.weather.sky_at(world.clock.total_minutes + FORESIGHT_MINUTES))
		if are_quiet and not _were_quiet and day > 0.35 and depth < 0.5 and now.falling <= 0.12:
			birds_fell_silent.emit(danger > 0.4)
		_were_quiet = are_quiet
	var forest := _forest
	var calm := 1.0 - danger
	var sky := world.weather.now
	var rain := sky.rain_at(world.weather.air_c(at))
	var loud := pow(rain, 0.6)
	# Snow swallows sound, and so does a roof.
	var rock := 1.0 - 0.94 * depth
	var hush := (1.0 - 0.45 * roofed) * rock
	_fade(_rain, 0.62 * loud * (1.0 - 0.7 * roofed) * rock, delta)
	_fade(_rain_on_roof, 0.6 * loud * roofed, delta)
	_fade(_storm, 0.75 * smoothstep(0.45, 1.0, sky.wind) * hush, delta)
	_fade(_wind, lerpf(0.30, 0.55, clampf(at.y / 40.0, 0.0, 1.0)) * lerpf(1.0, 0.75, forest) * (0.6 + sky.wind) * hush, delta)
	_fade(_water, _water_near * rock, delta)
	_fade(_crickets, 0.30 * rock * calm * (1.0 - day) * (1.0 - minf(rain * 4.0, 1.0)) * smoothstep(3.0, 10.0, world.weather.air_c(at)) * lerpf(1.0, 0.5, forest), delta)
	_inside = move_toward(_inside, indoors, delta * 1.6)
	# Water shuts the world out like a wall.
	Sounds.set_space(depth, 1.0 if is_under_water else _inside, is_under_water)
	_fade(_room, 0.5 * _inside, delta)
	_fade(_under, 0.75 * float(is_under_water), delta)
	_next_creak -= delta * (0.35 + 2.2 * sky.wind * sky.wind)
	if _next_creak <= 0.0:
		# The beams work in the wind.
		_next_creak = randf_range(5.0, 16.0)
		if _inside > 0.5:
			var where := Vector2.from_angle(randf() * TAU) * 2.4
			Sounds.play_at(&"creak", at + Vector3(where.x, 2.2, where.y), lerpf(-20.0, -9.0, sky.wind), 0.15, &"Ambience")
	_next_call -= delta
	if _next_call <= 0.0 and depth > 0.5:
		_next_call = randf_range(0.8, 5.0)
		var side := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 11.0)
		Sounds.play_at(&"drip", at + Vector3(side.x, 0.3, side.y), -9.0, 0.2, &"Effects")
	elif _next_call <= 0.0 and sky.falling > 0.12:
		# Birds and owls sit still in the wet.
		_next_call = 6.0
	elif _next_call <= 0.0 and _were_quiet:
		_next_call = 3.0
	elif _next_call <= 0.0:
		_next_call = randf_range(3.0, 9.0) if day > 0.6 else randf_range(16.0, 38.0)
		var sound: StringName = &"bird" if day > 0.35 else &"owl"
		var around := Vector2.from_angle(randf() * TAU) * randf_range(14.0, 34.0)
		Sounds.play_at(sound, at + Vector3(around.x, randf_range(5.0, 11.0), around.y), -5.0, 0.12, &"Outside")


static func are_birds_quiet(hunter: float, now: SkyState, soon: SkyState) -> bool:
	return hunter > 0.4 or now.falling > 0.12 or soon.falling > 0.25


## Water is close enough to be heard.
func is_by_water() -> bool:
	return _water_near > 0.12


func play_thunder(distance_m: float) -> void:
	var is_near := distance_m < 900.0
	Sounds.play_flat(&"thunder_near" if is_near else &"thunder_far", lerpf(0.0, -13.0, clampf(distance_m / 3200.0, 0.0, 1.0)) - 5.0 * roofed, &"Outside")


## Listens for water in a few directions. Rivers are louder than lakes.
func _look_around(at: Vector3) -> void:
	_forest = world.sampler.cover(at.x, at.z, at.y).r
	_water_near = 0.0
	for distance: float in [0.0, 5.0, 12.0, 24.0]:
		for direction in 6:
			var spot := Vector2(at.x, at.z) + Vector2.from_angle(direction * TAU / 6.0 + distance) * distance
			var here := world.sampler.sample(spot.x, spot.y)
			if here.y > here.x:
				var speed := world.sampler.current(spot.x, spot.y).length()
				_water_near = maxf(_water_near, (0.55 + 0.25 * minf(speed, 1.6)) * (1.0 - distance / 30.0))
			if distance == 0.0:
				break


func _loop(sound: StringName, bus: StringName = &"Outside") -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = Sounds.loop_stream(sound)
	player.bus = bus
	player.volume_db = -80.0
	add_child(player)
	player.play()
	return player


func _fade(player: AudioStreamPlayer, amount: float, delta: float) -> void:
	var now := db_to_linear(player.volume_db)
	var next := lerpf(now, amount, 1.0 - exp(-FADE * delta))
	# What cannot be heard does not have to be mixed either.
	var is_silent := maxf(next, amount) < UNHEARD
	if player.stream_paused != is_silent:
		player.stream_paused = is_silent
	var volume := linear_to_db(maxf(next, 0.0001))
	# Every change is work for the mixer, and most of the time nothing changes.
	if absf(volume - player.volume_db) > SMALLEST_STEP_DB:
		player.volume_db = volume
