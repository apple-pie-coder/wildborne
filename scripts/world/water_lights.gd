class_name WaterLights
extends Node
## Tells the water which fires, torches and lanterns are near enough to be mirrored in it.
## The sky mirrors itself; flames are too small and too short-lived for that.

## As many as the water looks at. The same number as in shaders/water.gdshader.
const MOST := 8
const REACH := 160.0
## Seconds between two looks at which ones count.
const EVERY := 0.5
const COLOUR := Color(1.0, 0.50, 0.18)

## func(at: Vector3) -> bool, whether walls hide a light there from the outside.
var is_shut_in := Callable()

var _picture := Image.create(MOST, 2, false, Image.FORMAT_RGBAF)
var _texture := ImageTexture.create_from_image(_picture)
var _chosen: Array[FireView] = []
var _wait: float = 0.0


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		RenderingServer.global_shader_parameter_set(&"lights_now", _texture)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = EVERY
		var camera := get_viewport().get_camera_3d()
		_chosen = _choose(camera.global_position) if camera != null else []
	_picture.fill(Color(0, 0, 0, 0))
	var count := 0
	for fire in _chosen:
		if not is_instance_valid(fire) or not fire.is_inside_tree() or fire.shine() <= 0.01:
			continue
		var at := fire.flame_at()
		_picture.set_pixel(count, 0, Color(at.x, at.y, at.z, fire.shine()))
		_picture.set_pixel(count, 1, COLOUR)
		count += 1
	_texture.update(_picture)


func shown() -> int:
	return _chosen.size()


func _choose(eye: Vector3) -> Array[FireView]:
	var found: Array[FireView] = []
	for fire: FireView in get_tree().get_nodes_in_group(FireView.GROUP):
		if fire.shine() > 0.01 and fire.flame_at().distance_to(eye) < REACH:
			found.append(fire)
	found.sort_custom(func(a: FireView, b: FireView) -> bool: return weight(a.shine(), a.flame_at(), eye) > weight(b.shine(), b.flame_at(), eye))
	var chosen: Array[FireView] = []
	for fire in found:
		if chosen.size() < MOST and not (is_shut_in.is_valid() and is_shut_in.call(fire.flame_at())):
			chosen.append(fire)
	return chosen


## The brighter and the nearer, the sooner it counts.
static func weight(shine: float, at: Vector3, eye: Vector3) -> float:
	return shine / (1.0 + at.distance_squared_to(eye) * 0.01)
