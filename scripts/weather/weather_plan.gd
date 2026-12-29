class_name WeatherPlan
extends RefCounted
## The weather of an island as a pure function of its seed and the time. Nothing the
## player does changes it, and any moment, past or to come, can be asked for.

## How likely clouds and rain are around the year; see Calendar.
const DAMPNESS: PackedFloat32Array = [0.02, 0.05, 0.0, -0.04, 0.0, 0.07, 0.06, 0.03]
const THUNDER: PackedFloat32Array = [0.1, 0.5, 0.9, 1.0, 0.7, 0.2, 0.0, 0.0]
const FOGGINESS: PackedFloat32Array = [0.55, 0.45, 0.3, 0.25, 0.6, 0.9, 0.6, 0.4]
## A new game begins dry, and the weather finds its own way from then on.
const GENTLE_UNTIL_H := 30.0
const FULL_FROM_H := 54.0

var world_seed: int


func _init(p_seed: int) -> void:
	world_seed = p_seed


## `hours` since midnight before the first day, `year` from 0 to 1, `sun_hour` see Calendar.
func at(hours: float, year: float, sun_hour: float) -> SkyState:
	var sky := SkyState.new()
	# Fronts come every few days, showers with breaks between them every few hours.
	var front := _wave(1, hours / 41.0) * 0.62 + _wave(2, hours / 13.0) * 0.38 + Calendar.around(DAMPNESS, year)
	front -= 0.45 * (1.0 - smoothstep(GENTLE_UNTIL_H, FULL_FROM_H, hours))
	sky.cloud = clampf(smoothstep(0.28, 0.66, front) + (_wave(3, hours / 7.0) - 0.5) * 0.35, 0.0, 1.0)
	var shower := smoothstep(0.20, 0.55, _wave(4, hours / 3.1))
	sky.falling = smoothstep(0.625, 0.82, front) * lerpf(-0.12, 1.0, shower)
	if sky.falling < 0.03:
		sky.falling = 0.0
	sky.cloud = maxf(sky.cloud, smoothstep(0.0, 0.12, sky.falling))
	var rough := _wave(5, hours / 19.0)
	sky.storm = clampf(smoothstep(0.35, 0.7, sky.falling) * smoothstep(0.45, 0.75, rough) * Calendar.around(THUNDER, year), 0.0, 1.0)
	sky.wind = clampf(0.08 + rough * rough * 0.62 + sky.falling * 0.28 + (_wave(6, hours / 2.3) - 0.5) * 0.18, 0.02, 1.0)
	sky.wind_angle = (_wave(7, hours / 63.0) * 2.0 + _wave(8, hours / 11.0) * 0.25) * TAU
	# Mist needs still, damp air and a low sun.
	var morning := exp(-pow((sun_hour - 6.3) / 1.9, 2.0)) + 0.45 * smoothstep(20.0, 23.5, sun_hour)
	sky.fog = clampf(morning * smoothstep(0.42, 0.80, _wave(9, hours / 17.0) + Calendar.around(FOGGINESS, year) * 0.3) * smoothstep(0.42, 0.18, sky.wind), 0.0, 1.0)
	sky.shift_c = (_wave(10, hours / 57.0) - 0.5) * 9.0 - sky.falling * 2.5
	return sky


## Smooth noise between 0 and 1 that turns about once in every whole step of `t`.
func _wave(salt: int, t: float) -> float:
	var step := floori(t)
	var part := t - step
	return lerpf(_dice(salt, step), _dice(salt, step + 1), part * part * (3.0 - 2.0 * part))


func _dice(salt: int, step: int) -> float:
	return float(hash(Vector4i(world_seed & 0x7fffffff, (world_seed >> 31) & 0x7fffffff, salt, step)) & 0xffffff) / 16777215.0
