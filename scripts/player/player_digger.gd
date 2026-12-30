class_name PlayerDigger
extends RefCounted
## Levelling the ground with a spade: everything around the spot in view comes to one height,
## that of the ground where the first stroke was made. Shown by DigPreview and the HUD.

## What is planned has changed.
signal view_changed
## Soil was moved at a spot: cubic metres cut away and filled up.
signal dug(at: Vector3, moved: Vector2)

const TOOL := &"spade"
const PLAN_INTERVAL := 0.08
const STAMINA_COST := 5.0
## The middle of a stroke is at most this far away.
const REACH := 2.8
## The height is kept until the player has gone this far.
const FORGETS_AFTER := 24.0
## Whoever stands on a floor means ground for another one of the same height.
const UNDER_FLOOR := 0.1

var plan: Levelling
## The height to work to. Kept from the first stroke until the player asks for a new one.
var level: float = 0.0
var has_level: bool = false

var _player: Player
var _buildings: BuildingField
var _stations: StationField
var _wait: float = 0.0
var _began := Vector3.ZERO
var _was_held: bool = false


func setup(player: Player, buildings: BuildingField, stations: StationField) -> void:
	_player = player
	_buildings = buildings
	_stations = stations


func is_active() -> bool:
	var stack := _player.held_stack()
	return stack != null and stack.item.tool_tag == TOOL and not _player.survival.is_dead and _player.mode == PlayerMovement.Mode.GROUND and not _player.sites.is_choosing() and not _player.sites.is_working()


## How much higher (or lower) the ground will be than where the player stands.
func rise() -> float:
	return level - _own_level()


func tick(delta: float) -> void:
	if _buildings == null:
		return
	if not is_active():
		var stack := _player.held_stack()
		if stack == null or stack.item.tool_tag != TOOL:
			has_level = false
		_was_held = _player.input.use_held
		if plan != null:
			plan = null
			view_changed.emit()
		return
	if _player.actions.is_busy():
		return
	if has_level and _player.global_position.distance_to(_began) > FORGETS_AFTER:
		has_level = false
	if _player.input.turn_pressed:
		_player.input.turn_pressed = false
		has_level = false
		_wait = 0.0
	_wait -= delta
	if _wait <= 0.0:
		_wait = PLAN_INTERVAL
		look()
	if _player.input.use_held:
		dig(not _was_held)
	_was_held = _player.input.use_held


## Looks again at what a stroke would do from here.
func look() -> void:
	if not has_level:
		level = _own_level()
	var at := _spot()
	_player.world.prepare_to_dig(at)
	if _is_floor(at):
		plan = Levelling.new()
		plan.problem = "There is a floor in the way"
	else:
		plan = Levelling.plan(_player.world, _buildings, _stations, at, level)
	view_changed.emit()


## Begins a stroke. The ground moves when the blade is in it. Goes on while the button is held,
## so only the first one says why nothing happens.
func dig(says_why: bool = true) -> bool:
	look()
	if not plan.problem.is_empty():
		if says_why:
			_player.actions.notified.emit(plan.problem)
		return false
	if not _player.survival.spend_stamina(STAMINA_COST * _player.skills.effort(&"building") * _player.equipment.effort_share()):
		if says_why:
			_player.actions.notified.emit("You need to catch your breath")
		return false
	if not has_level:
		has_level = true
		_began = _player.global_position
	_player.face_towards(Vector3(plan.centre.x, 0.0, plan.centre.y))
	return _player.actions.perform(&"dig", _finish.bind(plan))


func _finish(agreed: Levelling) -> void:
	# Worked out anew, because somebody may have built there in the meantime.
	var at := Vector3(agreed.centre.x, _player.global_position.y, agreed.centre.y)
	var stroke := Levelling.plan(_player.world, _buildings, _stations, at, agreed.level)
	if stroke.points.is_empty():
		return
	_player.world.dig(stroke.points)
	at.y = stroke.now.get(stroke.centre, at.y)
	dug.emit(at, stroke.moved())
	var stack := _player.held_stack()
	if stack != null and stack.item.tool_tag == TOOL and _player.inventory.wear_tool(_player.held_slot, 1):
		_player.actions.tool_broke.emit(stack.item)
		_player.actions.notified.emit("Your %s broke" % stack.item.display_name.to_lower())


## The ground the player stands on, or what would fit under the floor they stand on.
func _own_level() -> float:
	var at := _player.global_position
	var under := _buildings.part_below(at)
	return at.y - UNDER_FLOOR if under != null else _player.world.height_at(at.x, at.z)


## Whether that is the floor the player stands on, and not the ground beside it.
func _is_floor(at: Vector3) -> bool:
	var body := _player.global_position + Vector3.UP * 0.2
	return _buildings.part_below(body) != null and _buildings.part_below(Vector3(at.x, body.y, at.z)) != null


## The ground in the middle of the view, or as far as the spade reaches in that direction.
func _spot() -> Vector3:
	var eye := _player.camera_rig.camera.global_position
	var view := _player.camera_rig.forward()
	eye += view * maxf((_player.global_position + Vector3.UP * 1.4 - eye).dot(view), 0.0)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + view * 9.0, GameLayers.SOLID))
	var body := _player.global_position
	var out := ((hit["position"] as Vector3) - body if not hit.is_empty() else view * REACH) * Vector3(1, 0, 1)
	return body + out.limit_length(REACH)
