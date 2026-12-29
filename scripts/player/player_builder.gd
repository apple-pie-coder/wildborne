class_name PlayerBuilder
extends Node
## Building with a mallet in the hand: plans where the chosen part goes, pays for it
## from the pack, and takes parts down again. Shown by BuildPreview and the HUD.

signal chosen_changed
## The plan, what is aimed at or what would fall has changed.
signal view_changed

const TOOL := &"mallet"
const PLAN_INTERVAL := 0.06
const CONFIRM_SECONDS := 4.0
const STAMINA_COST := 2.0
## How far away a part can still be taken down.
const TAKE_REACH := 5.0

var buildings: BuildingField
var stations: StationField
var pickups: PickupField
var chosen: BuildingPart
## Quarter turns asked for on top of what suits the place.
var turns: int = 0
## Null unless a mallet is in the hand.
var plan: BuildPlan
## The part in view as {"building", "placed", "at"}, or empty.
var aimed: Dictionary = {}
## What would come down, while the player is asked to confirm.
var doomed: Array[PlacedPart] = []
var doomed_building: Building

var _player: Player
var _planner: BuildPlanner
var _plan_wait: float = 0.0
var _confirm_left: float = 0.0
var _build_was_held: bool = false


func setup(player: Player, p_buildings: BuildingField, p_stations: StationField, p_pickups: PickupField) -> void:
	_player = player
	buildings = p_buildings
	stations = p_stations
	pickups = p_pickups
	_planner = BuildPlanner.new(buildings, stations)
	chosen = buildings.parts()[0]


func is_active() -> bool:
	var stack := _player.held_stack()
	return stack != null and stack.item.tool_tag == TOOL and not _player.survival.is_dead and _player.mode == PlayerMovement.Mode.GROUND


## Takes a mallet from the pack into the hand. False when there is none.
func take_mallet() -> bool:
	if _player.held_stack() != null and _player.held_stack().item.tool_tag == TOOL:
		return true
	return _player.actions.take_in_hand(_player.inventory.find_tool(TOOL)) != Inventory.NO_SLOT


func choose(part: BuildingPart) -> void:
	# Taken into its logs now, so that nothing stutters when it is built.
	if part != null and part.visual != null and DisplayServer.get_name() != "headless":
		Assembling.of(part.visual.get_matt_mesh())
	if part != chosen:
		turns = 0
	chosen = part
	_plan_wait = 0.0
	chosen_changed.emit()


## Item id to how many are missing for the chosen part.
func missing() -> Dictionary[StringName, int]:
	var lacking: Dictionary[StringName, int] = {}
	for id in chosen.cost:
		var gap := chosen.cost[id] - _player.inventory.count_of(id)
		if gap > 0:
			lacking[id] = gap
	return lacking


func tick(delta: float) -> void:
	if not is_active():
		_build_was_held = _player.input.use_held
		_forget()
		return
	_confirm_left -= delta
	if _confirm_left <= 0.0 and not doomed.is_empty():
		_clear_doomed()
	# The plan stays as it was agreed on while the arm swings.
	if _player.actions.is_busy():
		return
	_plan_wait -= delta
	if _plan_wait <= 0.0:
		_plan_wait = PLAN_INTERVAL
		_look()
	if _player.input.turn_pressed:
		_player.input.turn_pressed = false
		turns += 1
		_look()
	if _player.input.take_down_pressed:
		_player.input.take_down_pressed = false
		take_down()
	elif _player.input.use_held and not _build_was_held:
		build()
	_build_was_held = _player.input.use_held


## Begins to build what is planned. The effect follows with the swing.
func build() -> bool:
	_clear_doomed()
	_look()
	var problem := plan.problem
	if problem.is_empty():
		var lacking := missing()
		if not lacking.is_empty():
			var id: StringName = lacking.keys()[0]
			problem = "You need %d more %s" % [lacking[id], Session.catalogue.find(id).display_name.to_lower()]
	if not problem.is_empty():
		_player.actions.notified.emit(problem)
		return false
	return _swing(plan.place() * Vector3(0.0, 0.6, 0.0), _finish.bind(plan))


## Begins to take down what is aimed at. Asks first when more would come down with it.
func take_down() -> bool:
	if aimed.is_empty():
		_player.actions.notified.emit("Look at a part to take it down")
		return false
	var building: Building = aimed["building"]
	var placed: PlacedPart = aimed["placed"]
	var falling := building.falls_with(placed)
	for part in falling:
		var station := stations.standing_on(building, part)
		if station != null:
			_player.actions.notified.emit("Clear away the %s first" % station.state.definition.display_name.to_lower())
			return false
	if falling.size() > 1 and (doomed.is_empty() or doomed[0] != placed or doomed.size() != falling.size()):
		doomed = falling
		doomed_building = building
		_confirm_left = CONFIRM_SECONDS
		view_changed.emit()
		return false
	_clear_doomed()
	return _swing(aimed["at"], _finish_taking.bind(building, placed, falling.size()))


func _swing(at: Vector3, effect: Callable) -> bool:
	if not _player.survival.spend_stamina(STAMINA_COST * _player.skills.effort(&"building") * _player.equipment.effort_share()):
		_player.actions.notified.emit("You need to catch your breath")
		return false
	_player.face_towards(at)
	return _player.actions.perform(&"chop", effect)


func _finish(agreed: BuildPlan) -> void:
	var placed := agreed.placed
	if (agreed.building != null and (agreed.building not in buildings.buildings or not agreed.building.problem_with(placed).is_empty())) or not missing().is_empty():
		return
	for id in placed.paid:
		_player.inventory.remove(id, placed.paid[id])
	var old := buildings.place(agreed)
	if old != null:
		_hand_back([old])
	if placed.part.on_ground and placed.part.layer == BuildingPart.Layer.FLOOR:
		_lift_things(agreed.place().origin)
	_wear()


func _finish_taking(building: Building, placed: PlacedPart, expected: int) -> void:
	# Never more than was shown.
	if building not in buildings.buildings or building.falls_with(placed).size() > expected:
		return
	var at := building.frame * placed.centre()
	_hand_back(buildings.take_down(building, placed))
	pickups.settle_around(at, 14.0)
	_wear()


func _hand_back(parts: Array[PlacedPart]) -> void:
	var total: Dictionary[StringName, int] = {}
	for placed in parts:
		for id in placed.paid:
			total[id] = total.get(id, 0) + placed.paid[id]
	for id in total:
		if total[id] > 0 and Session.catalogue.has(id):
			_player.actions.give(Session.catalogue.find(id), total[id])


## Whoever stands where a foundation goes, and what lies there, ends up on top of it.
func _lift_things(at: Vector3) -> void:
	pickups.settle_around(at, 3.0, 2.0)
	var here := _player.global_position
	var up := buildings.ground_at(here + Vector3.UP * 2.0)
	if up > here.y and up < here.y + 2.0:
		_player.global_position.y = up + 0.03
		_player.reset_physics_interpolation()


func _wear() -> void:
	var stack := _player.held_stack()
	if stack != null and stack.item.tool_tag == TOOL and _player.inventory.wear(_player.held_slot, 1):
		_player.actions.tool_broke.emit(stack.item)
		_player.actions.notified.emit("Your %s broke" % stack.item.display_name.to_lower())


func _look() -> void:
	var eye := _player.camera_rig.camera.global_position
	var view := _player.camera_rig.forward()
	# From behind the player, walls between them and the camera do not count.
	var ahead := (_player.global_position + Vector3.UP * 1.4 - eye).dot(view)
	eye += view * maxf(ahead, 0.0)
	plan = _planner.plan(chosen, eye, view, _player.global_position, turns)
	aimed = buildings.aimed_at(eye, eye + view * (TAKE_REACH + 1.5))
	if not aimed.is_empty() and (aimed["at"] as Vector3).distance_to(_player.global_position + Vector3.UP) > TAKE_REACH:
		aimed = {}
	view_changed.emit()


func _clear_doomed() -> void:
	if not doomed.is_empty():
		doomed = []
		doomed_building = null
		view_changed.emit()


func _forget() -> void:
	_player.input.turn_pressed = false
	_player.input.take_down_pressed = false
	if plan != null or not doomed.is_empty():
		plan = null
		aimed = {}
		doomed = []
		doomed_building = null
		view_changed.emit()
