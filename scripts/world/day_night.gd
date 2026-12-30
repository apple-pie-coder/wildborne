class_name DayNight
extends Node3D
## Turns the time of day into light, sky and fog.

const SUNRISE := 6.0
const SUNSET := 20.0
## Height of the noon sun that all the light is made for.
const HIGHEST := 0.88
const NOON := (SUNRISE + SUNSET) * 0.5

@export var sun: DirectionalLight3D
@export var moon: DirectionalLight3D
@export var world_environment: WorldEnvironment

## How far the player is under a roof, from 0 to 1. Eyes get used to the dark, and the
## light in a room comes off the walls more than from the sky.
var indoors: float = 0.0
## How much daylight reaches the player, 1 in the open and 0 deep in a cave.
var sky_reach: float = 1.0
## Shows noon wherever and whenever it is.
var is_always_day: bool = false
## What falls thickens the air.
var thickness: float = 0.0

const EXPOSURE := 1.05
const INDOOR_EXPOSURE := 2.1
## In the deepest dark, eyes still make out this much.
const DEEPEST := 0.05
const CAVE_EXPOSURE := 1.7
const ROOM_LIGHT := Color(0.46, 0.38, 0.28)

## Clouds as dense as this close the sky, and the light turns flat and grey.
const CLOSING := Vector2(0.5, 0.95)

## A bolt lights up the land, 1 at its brightest.
var flash: float = 0.0

var _sky: ShaderMaterial
var _air_light := Vector3.ONE * 0.6
## How far the wind has carried the clouds.
var _drift := Vector2.ZERO
var _calm := SkyState.new()
var _cloud_shadow := CloudShadow.new()

## Sun height (-1 to 1) to colours. Keys must stay in ascending order.
var _zenith := _gradient([-0.30, Color(0.032, 0.052, 0.125), -0.08, Color(0.035, 0.055, 0.13), 0.04, Color(0.12, 0.20, 0.38), 0.25, Color(0.10, 0.24, 0.52), 1.0, Color(0.07, 0.21, 0.52)])
var _horizon := _gradient([-0.30, Color(0.085, 0.120, 0.205), -0.08, Color(0.16, 0.13, 0.17), 0.02, Color(0.66, 0.40, 0.26), 0.18, Color(0.62, 0.60, 0.56), 0.45, Color(0.52, 0.64, 0.75), 1.0, Color(0.50, 0.65, 0.80)])
var _sunlight := _gradient([-0.05, Color(1.0, 0.36, 0.14), 0.06, Color(1.0, 0.52, 0.27), 0.25, Color(1.0, 0.80, 0.58), 0.6, Color(1.0, 0.93, 0.82), 1.0, Color(1.0, 0.96, 0.89)])


func _ready() -> void:
	_sky = world_environment.environment.sky.sky_material as ShaderMaterial
	Clouds.prepare(_sky.get_shader_parameter(&"cloud_noise") as NoiseTexture2D)
	add_child(_cloud_shadow)


## 1 at full daylight, 0 at night.
static func daylight(hour: float) -> float:
	return smoothstep(-0.12, 0.16, sun_height(hour))


## Sine-like height of the sun, negative while it is below the horizon.
static func sun_height(hour: float) -> float:
	var length := SUNSET - SUNRISE
	if hour >= SUNRISE and hour <= SUNSET:
		return sin((hour - SUNRISE) / length * PI) * HIGHEST
	var since := fposmod(hour - SUNSET, 24.0)
	return -sin(since / (24.0 - length) * PI) * 0.75


## How bright and in what colour something small in the air looks, like a raindrop.
func air_light() -> Vector3:
	return _air_light


func show_sky(clock: WorldClock, sky: SkyState) -> void:
	_drift += sky.wind_direction() * (0.6 + sky.wind * 3.0) * get_process_delta_time()
	show_time(NOON if is_always_day else clock.sun_hour(), Calendar.around(Calendar.NOON_HEIGHTS, clock.year()), sky)


## The place that the sky is seen from. Who walks towards a cloud gets nearer to it.
func _seen_from() -> Vector2:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return Vector2(camera.global_position.x, camera.global_position.z) if camera != null else Vector2.ZERO


## `noon` is how high the sun climbs today.
func show_time(hour: float, noon: float = HIGHEST, sky: SkyState = null) -> void:
	if sky == null:
		sky = _calm
	var open_sky := 1.0 if is_always_day else sky_reach
	var height := sun_height(hour)
	if height > 0.0:
		height *= noon / HIGHEST
	var closed := smoothstep(CLOSING.x, CLOSING.y, sky.cloud)
	# Thick clouds let less light through than thin ones.
	var gloom := closed * (0.20 * sky.falling + 0.22 * sky.storm)
	var day := daylight(hour)
	var angle := (hour - SUNRISE) / (SUNSET - SUNRISE) * PI
	var towards_sun := Vector3(cos(angle), height, 0.42).normalized()
	var towards_moon := Vector3(-cos(angle) * 0.8, maxf(-height, 0.0) * 1.1 + 0.18, -0.45).normalized()
	_aim(sun, towards_sun)
	_aim(moon, towards_moon)
	var up := smoothstep(-0.03, 0.10, height)
	var cover := lerpf(0.12, 1.0, sky.cloud)
	var eye := _seen_from()
	var drift := _drift * 0.001
	# One cloud before the sun. A closed cover is reckoned with as a whole.
	var shaded := Clouds.thickness(Clouds.before_the_sun(eye, towards_sun, drift), cover) * (1.0 - closed)
	sun.light_energy = 2.9 * up * lerpf(1.0, 0.05, closed) * lerpf(1.0, Clouds.THROUGH, shaded * CloudShadow.left_to_the_sun())
	sun.light_color = _sunlight.sample(height)
	sun.visible = up > 0.001
	var veiled := Clouds.thickness(Clouds.before_the_sun(eye, towards_moon, drift), cover) * (1.0 - closed)
	moon.light_energy = 0.45 * (1.0 - day) * (1.0 - 0.75 * closed) * (1.0 - 0.6 * veiled) + flash * 2.5
	moon.visible = day < 0.95 or flash > 0.0
	var zenith := _zenith.sample(height)
	var horizon := _horizon.sample(height)
	var grey := horizon.lerp(zenith, 0.35).get_luminance() * (1.0 - gloom)
	zenith = zenith.lerp(Color(0.93, 0.98, 1.06) * grey * 0.86, closed * 0.92)
	horizon = horizon.lerp(Color(0.97, 1.0, 1.04) * grey * 1.08, closed * 0.88)
	var bolt := Color(0.75, 0.82, 1.0) * flash * 0.7
	zenith += bolt
	horizon += bolt
	_sky.set_shader_parameter("sun_direction", towards_sun)
	_sky.set_shader_parameter("moon_direction", towards_moon)
	_sky.set_shader_parameter("zenith", zenith)
	_sky.set_shader_parameter("horizon", horizon)
	_sky.set_shader_parameter("sun_colour", sun.light_color)
	_sky.set_shader_parameter("glow", lerpf(1.6, 0.5, smoothstep(0.0, 0.4, height)) * smoothstep(-0.2, 0.0, height) * (1.0 - closed))
	_sky.set_shader_parameter("night", 1.0 - day)
	_sky.set_shader_parameter("cloud_cover", cover)
	_sky.set_shader_parameter("overcast", closed)
	_sky.set_shader_parameter("cloud_drift", drift + eye * Clouds.PER_METRE)
	_sky.set_shader_parameter("cloud_light", horizon.lerp(Color(1.0, 0.99, 0.97), 0.72 * day * (1.0 - closed * 0.85)))
	_sky.set_shader_parameter("cloud_shadow", horizon.lerp(zenith, 0.45) * lerpf(0.7, 0.92, day))
	var air := horizon.lerp(zenith, 0.2).srgb_to_linear() * lerpf(0.35, 1.25, day)
	_air_light = Vector3(air.r, air.g, air.b) * (1.0 + 0.5 * closed * day)
	if DisplayServer.get_name() != "headless":
		var sheen := horizon.srgb_to_linear() * (1.0 - day) * 0.8
		RenderingServer.global_shader_parameter_set(&"night_sheen", Vector3(sheen.r, sheen.g, sheen.b) * open_sky)
		RenderingServer.global_shader_parameter_set(&"moon_now", Vector4(towards_moon.x, towards_moon.y, towards_moon.z, (1.0 - day) * (1.0 - closed) * (1.0 - veiled) * open_sky))
		RenderingServer.global_shader_parameter_set(&"sky_reach", maxf(open_sky, DEEPEST))
	var environment := world_environment.environment
	# A low sun leaves the ground to the sky, which has to carry more of the light then.
	environment.ambient_light_energy = lerpf(3.6, 1.9, day) + 0.9 * exp(-pow((height - 0.08) / 0.16, 2.0)) + 1.0 * closed * day
	var inside := indoors * day
	environment.tonemap_exposure = EXPOSURE * lerpf(1.0, INDOOR_EXPOSURE, inside) * (1.0 + 0.75 * closed * day * (1.0 - inside))
	var reach := maxf(open_sky, DEEPEST)
	environment.tonemap_exposure *= lerpf(CAVE_EXPOSURE, 1.0, open_sky)
	environment.ambient_light_energy *= reach
	environment.ambient_light_color = ROOM_LIGHT
	environment.ambient_light_sky_contribution = 1.0 - 0.6 * inside
	environment.fog_light_color = horizon.lerp(zenith, 0.25)
	environment.fog_light_energy = lerpf(0.75, 0.85, day) * reach
	environment.fog_sun_scatter = lerpf(0.30, 0.10, smoothstep(0.0, 0.4, height)) * up
	# Mist gathers over the valley around dawn.
	var mist := exp(-pow((hour - 6.6) / 1.3, 2.0)) * (1.0 - smoothstep(0.3, 0.7, sky.wind)) * (1.0 - 0.6 * closed)
	environment.fog_density = lerpf(0.0011, 0.0045, mist) + 0.0006 * (1.0 - day) + 0.032 * pow(sky.fog, 1.5) + thickness
	environment.fog_sky_affect = lerpf(0.12, 0.92, clampf(sky.fog * 1.3 + thickness * 60.0, 0.0, 1.0))
	environment.fog_height_density = 0.10 * mist
	RoomLight.outside = day
	_cloud_shadow.show_clouds(_sky.get_shader_parameter(&"cloud_noise") as Texture2D, cover, Clouds.before_the_sun(Vector2.ZERO, towards_sun, drift), up * (1.0 - closed) * open_sky, shaded, environment.fog_density)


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

