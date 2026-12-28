class_name DayNight
extends Node3D
## Turns the time of day into light, sky and fog.

const SUNRISE := 6.0
const SUNSET := 20.0

@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var world_environment: WorldEnvironment

## How far the player is under a roof, from 0 to 1. Eyes get used to the dark, and the
## light in a room comes off the walls more than from the sky.
var indoors: float = 0.0

const EXPOSURE := 1.05
const INDOOR_EXPOSURE := 2.1
const ROOM_LIGHT := Color(0.46, 0.38, 0.28)

var _sky: ShaderMaterial

## Sun height (-1 to 1) to colours. Keys must stay in ascending order.
var _zenith := _gradient([-0.30, Color(0.032, 0.052, 0.125), -0.08, Color(0.035, 0.055, 0.13), 0.04, Color(0.12, 0.20, 0.38), 0.25, Color(0.10, 0.24, 0.52), 1.0, Color(0.07, 0.21, 0.52)])
var _horizon := _gradient([-0.30, Color(0.085, 0.120, 0.205), -0.08, Color(0.16, 0.13, 0.17), 0.02, Color(0.66, 0.40, 0.26), 0.18, Color(0.62, 0.60, 0.56), 0.45, Color(0.52, 0.64, 0.75), 1.0, Color(0.50, 0.65, 0.80)])
var _sunlight := _gradient([-0.05, Color(1.0, 0.36, 0.14), 0.06, Color(1.0, 0.52, 0.27), 0.25, Color(1.0, 0.80, 0.58), 0.6, Color(1.0, 0.93, 0.82), 1.0, Color(1.0, 0.96, 0.89)])


func _ready() -> void:
	_sky = world_environment.environment.sky.sky_material as ShaderMaterial


## 1 at full daylight, 0 at night.
static func daylight(hour: float) -> float:
	return smoothstep(-0.12, 0.16, sun_height(hour))


## Sine-like height of the sun, negative while it is below the horizon.
static func sun_height(hour: float) -> float:
	var length := SUNSET - SUNRISE
	if hour >= SUNRISE and hour <= SUNSET:
		return sin((hour - SUNRISE) / length * PI) * 0.88
	var since := fposmod(hour - SUNSET, 24.0)
	return -sin(since / (24.0 - length) * PI) * 0.75


func show_time(hour: float) -> void:
	var height := sun_height(hour)
	var day := daylight(hour)
	var angle := (hour - SUNRISE) / (SUNSET - SUNRISE) * PI
	var towards_sun := Vector3(cos(angle), height, 0.42).normalized()
	var towards_moon := Vector3(-cos(angle) * 0.8, maxf(-height, 0.0) * 1.1 + 0.18, -0.45).normalized()
	_aim(sun, towards_sun)
	_aim(moon, towards_moon)
	var up := smoothstep(-0.03, 0.10, height)
	sun.light_energy = 2.9 * up
	sun.light_color = _sunlight.sample(height)
	sun.visible = up > 0.001
	moon.light_energy = 0.45 * (1.0 - day)
	moon.visible = day < 0.95
	var zenith := _zenith.sample(height)
	var horizon := _horizon.sample(height)
	_sky.set_shader_parameter("sun_direction", towards_sun)
	_sky.set_shader_parameter("moon_direction", towards_moon)
	_sky.set_shader_parameter("zenith", zenith)
	_sky.set_shader_parameter("horizon", horizon)
	_sky.set_shader_parameter("sun_colour", sun.light_color)
	_sky.set_shader_parameter("glow", lerpf(1.6, 0.5, smoothstep(0.0, 0.4, height)) * smoothstep(-0.2, 0.0, height))
	_sky.set_shader_parameter("night", 1.0 - day)
	_sky.set_shader_parameter("cloud_light", horizon.lerp(Color(1.0, 0.99, 0.97), 0.72 * day))
	_sky.set_shader_parameter("cloud_shadow", horizon.lerp(zenith, 0.45) * lerpf(0.7, 0.92, day))
	if DisplayServer.get_name() != "headless":
		var sheen := horizon.srgb_to_linear() * (1.0 - day) * 0.8
		RenderingServer.global_shader_parameter_set(&"night_sheen", Vector3(sheen.r, sheen.g, sheen.b))
	var environment := world_environment.environment
	# A low sun leaves the ground to the sky, which has to carry more of the light then.
	environment.ambient_light_energy = lerpf(3.6, 1.9, day) + 0.9 * exp(-pow((height - 0.08) / 0.16, 2.0))
	var inside := indoors * day
	environment.tonemap_exposure = EXPOSURE * lerpf(1.0, INDOOR_EXPOSURE, inside)
	environment.ambient_light_color = ROOM_LIGHT
	environment.ambient_light_sky_contribution = 1.0 - 0.6 * inside
	environment.fog_light_color = horizon.lerp(zenith, 0.25)
	environment.fog_light_energy = lerpf(0.75, 0.85, day)
	environment.fog_sun_scatter = lerpf(0.30, 0.10, smoothstep(0.0, 0.4, height)) * up
	# Mist gathers over the valley around dawn.
	var mist := exp(-pow((hour - 6.6) / 1.3, 2.0))
	environment.fog_density = lerpf(0.0011, 0.0045, mist) + 0.0006 * (1.0 - day)
	environment.fog_height_density = 0.10 * mist


func _aim(light: DirectionalLight3D, towards: Vector3) -> void:
	light.look_at_from_position(towards * 10.0, Vector3.ZERO, Vector3.UP if absf(towards.y) < 0.99 else Vector3.RIGHT)


static func _gradient(keys: Array) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array()
	gradient.colors = PackedColorArray()
	var offsets := PackedFloat32Array()
	var colours := PackedColorArray()
	for i in range(0, keys.size(), 2):
		offsets.append(keys[i])
		colours.append(keys[i + 1])
	gradient.offsets = offsets
	gradient.colors = colours
	return gradient

