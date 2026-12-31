class_name RoomLight
extends MeshInstance3D
## Shows the daylight inside one house (see Daylight). Worked out anew on another thread
## whenever a wall, a door or a shutter changes, and faded over, as eyes would do it.

const SEEN_TO := 90.0
const MOST_FIRES := 6
## Seconds that the light takes to change after a door was opened.
const CHANGES_IN := 0.5

## How bright it is outside, 0 to 1. Set by the game.
static var outside: float = 1.0
## The house that the eyes are in. Trees beside it keep their boughs out of it.
static var _around: RoomLight

var daylight: Daylight

var _building: Building
var _look := ShaderMaterial.new()
var _task: int = -1
var _coming: Daylight
var _coming_pictures: Array[Image] = []
var _is_old: bool = true
var _rooms: Texture2DArray
var _faded: float = 1.0
var _fire_wait: float = 0.0


func setup(building: Building) -> void:
	_building = building
	_look.shader = preload("res://shaders/room_light.gdshader")
	# After the glow of flames, before the shadows of clouds.
	_look.render_priority = 80
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = SEEN_TO
	mesh = BoxMesh.new()
	visible = false
	building.changed.connect(func() -> void: _is_old = true)
	building.worn.connect(func(matters: bool) -> void: _is_old = _is_old or matters)


func _exit_tree() -> void:
	finish()
	if _around == self:
		_keep_boughs_out(false)


## Waits for what is being worked out, and takes it over.
func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_take_over()


func _process(delta: float) -> void:
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			finish()
	elif _is_old:
		_begin()
	if not visible:
		return
	if _faded < 1.0:
		_faded = minf(_faded + delta / CHANGES_IN, 1.0)
		_look.set_shader_parameter(&"faded", smoothstep(0.0, 1.0, _faded))
	_look.set_shader_parameter(&"outside", outside)
	var camera := get_viewport().get_camera_3d()
	var is_inside := camera != null and holds(camera.global_position)
	if is_inside != (_around == self):
		_keep_boughs_out(is_inside)
	_fire_wait -= delta
	if _fire_wait <= 0.0:
		_fire_wait = 0.2
		_find_fires()


## The walls all around and what is between them, in the space of the house.
func inside() -> AABB:
	if daylight == null or daylight.storeys.is_empty():
		return AABB()
	var low := Vector2(daylight.corner + Vector2i.ONE) * BuildingGrid.CELL
	var size := Vector2(daylight.cells - Vector2i.ONE * 2) * BuildingGrid.CELL
	var foot := daylight.storeys[0].level * BuildingGrid.STEP
	return AABB(Vector3(low.x, foot, low.y), Vector3(size.x, position.y + (mesh as BoxMesh).size.y * 0.5 - foot, size.y))


## Whether a point in the world is in one of its rooms.
func holds(at: Vector3) -> bool:
	return daylight != null and inside().has_point(_building.frame.affine_inverse() * at)


func _keep_boughs_out(is_inside: bool) -> void:
	_around = self if is_inside else null
	if DisplayServer.get_name() == "headless":
		return
	var box := inside()
	var middle := _building.frame * box.get_center()
	var along := _building.frame.basis.x
	RenderingServer.global_shader_parameter_set(&"house_place", Vector4(middle.x, middle.z, along.x, along.z))
	var floor_at := (_building.frame * box.position).y
	RenderingServer.global_shader_parameter_set(&"house_size", Vector4(box.size.x * 0.5, box.size.z * 0.5, floor_at, floor_at + box.size.y) if is_inside else Vector4(-1.0, -1.0, 0.0, 0.0))


func _begin() -> void:
	_is_old = false
	_coming = Daylight.survey(_building)
	var coming := _coming
	# Before the land that is being loaded: whoever opens a door is looking.
	_task = WorkerThreadPool.add_task(func() -> void:
		coming.spread()
		_coming_pictures = coming.pictures(), true, "Daylight in a house")


func _take_over() -> void:
	var is_same_size := daylight != null and daylight.cells == _coming.cells and daylight.corner == _coming.corner and daylight.storeys.size() == _coming.storeys.size()
	daylight = _coming
	visible = not _coming_pictures.is_empty()
	if not visible:
		return
	var before := _rooms
	_rooms = Texture2DArray.new()
	_rooms.create_from_images(_coming_pictures)
	# The shader fades from the last light to the new one.
	_faded = 0.0 if is_same_size and before != null else 1.0
	_look.set_shader_parameter(&"rooms_before", before if _faded < 1.0 else _rooms)
	_look.set_shader_parameter(&"rooms", _rooms)
	_look.set_shader_parameter(&"rooms_exact", _rooms)
	_look.set_shader_parameter(&"faded", _faded)
	if not is_same_size or before == null:
		_fit()


func _fit() -> void:
	var low := Vector2(daylight.corner) * BuildingGrid.CELL
	var extent := Vector2(daylight.cells) * BuildingGrid.CELL
	var floors: PackedFloat32Array = []
	var top := -INF
	for storey in daylight.storeys:
		floors.append(storey.level * BuildingGrid.STEP)
		for at in storey.tops:
			top = maxf(top, (storey.level + storey.rises[at]) * BuildingGrid.STEP + storey.tops[at])
	var foot := floors[0] - 0.3
	(mesh as BoxMesh).size = Vector3(extent.x, top - foot + 0.3, extent.y)
	position = Vector3(low.x + extent.x * 0.5, (top + 0.3 + foot) * 0.5, low.y + extent.y * 0.5)
	_look.set_shader_parameter(&"to_house", Projection(_building.frame.affine_inverse()))
	_look.set_shader_parameter(&"corner", low)
	_look.set_shader_parameter(&"extent", extent)
	_look.set_shader_parameter(&"storeys", mini(floors.size(), 8))
	floors.resize(8)
	_look.set_shader_parameter(&"floors", floors)


func _find_fires() -> void:
	var to_house := _building.frame.affine_inverse()
	var box := mesh.get_aabb()
	var found: Array[Vector4] = []
	for fire: FireView in get_tree().get_nodes_in_group(FireView.GROUP):
		if fire.shine() > 0.01 and found.size() < MOST_FIRES:
			var at := to_house * fire.flame_at()
			if box.has_point(at - position):
				found.append(Vector4(at.x, at.y, at.z, fire.shine()))
	_look.set_shader_parameter(&"fire_count", found.size())
	found.resize(MOST_FIRES)
	_look.set_shader_parameter(&"fires", found)
