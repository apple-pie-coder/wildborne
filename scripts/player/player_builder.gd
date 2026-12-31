class_name PlayerBuilder
extends Node
## Building with a mallet in the hand: plans where the chosen part goes and pays for it from
## the pack. Takes down again whatever the player made, furniture with bare hands. Shown by
## BuildPreview and the HUD.

signal chosen_changed
## The plan, what is aimed at or what would fall has changed.
signal view_changed
## What the take-down button would do from here has changed.
signal removal_changed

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
## Null unless a mallet is in the hand, and while taking down.
var plan: BuildPlan
## Chosen in the build menu: a click takes down instead of building.
var is_removing: bool = false
## What the take-down button would take away, or null.
var removal: Removal
## What would come down, while the player is asked to confirm.
var doomed: Array[PlacedPart] = []
var doomed_building: Building

## Makes worn parts new again, with the same mallet.
var mender: PlayerMender

var _player: Player
var _planner: BuildPlanner
var _plan_wait: float = 0.0
var _confirm_left: float = 0.0
var _build_was_held: bool = false
var _was_active: bool = false


func setup(player: Player, p_buildings: BuildingField, p_stations: StationField, p_pickups: PickupField) -> void:
	_player = player
	buildings = p_buildings
	stations = p_stations
	pickups = p_pickups
	_planner = BuildPlanner.new(buildings, stations)
	mender = PlayerMender.new(player, self)
	chosen = buildings.parts()[0]


func is_active() -> bool:
	var stack := _player.held_stack()
	return stack != null and stack.item.tool_tag == TOOL and not _player.survival.is_dead and _player.mode == PlayerMovement.Mode.GROUND and not _is_elsewhere()


## The hands are at something big, or a place for it is looked for.
func _is_elsewhere() -> bool:
	return _player.sites.is_choosing() or _player.sites.is_working()


## Takes a mallet from the pack into the hand. False when there is none.
func take_mallet() -> bool:
	if _player.held_stack() != null and _player.held_stack().item.tool_tag == TOOL:
		return true
	return _player.actions.take_in_hand(_player.inventory.find_tool(TOOL)) != Inventory.NO_SLOT


## From now on a click takes down what is in view, until a part is chosen again.
func start_removing() -> void:
	is_removing = true
	plan = null
	_plan_wait = 0.0
	_clear_doomed()
	chosen_changed.emit()
	view_changed.emit()


func choose(part: BuildingPart) -> void:
	is_removing = false
	# Taken into its logs now, so that nothing stutters when it is built.
	if part != null and part.visual != null and DisplayServer.get_name() != "headless":
		Assembling.of(part.visual.get_matt_mesh())
	if part != chosen:
		turns = 0
	chosen = part
	_plan_wait = 0.0
	chosen_changed.emit()


## What a part takes.
static func cost_of(part: BuildingPart) -> Dictionary[StringName, int]:
	var nothing: Dictionary[StringName, int] = {}
	return nothing if Session.cheats.is_on(&"freebuild") else part.cost


## Item id to how many are missing for the chosen part.
func missing() -> Dictionary[StringName, int]:
	var lacking: Dictionary[StringName, int] = {}
	var cost := cost_of(chosen)
	for id in cost:
		var gap := cost[id] - _player.inventory.count_of(id)
		if gap > 0:
			lacking[id] = gap
	return lacking


func tick(delta: float) -> void:
	var is_free := not _player.survival.is_dead and _player.mode == PlayerMovement.Mode.GROUND
	_plan_wait -= delta
	var is_time := _plan_wait <= 0.0
	if is_time:
		_plan_wait = PLAN_INTERVAL
	if not is_active():
		_build_was_held = _player.input.use_held
		# The spade has a use for that button as well.
		if not _player.digger.is_active():
			_player.input.turn_pressed = false
		_forget()
		if not is_free or _is_elsewhere():
			_player.input.take_down_pressed = false
			_set_removal(null)
		elif not _player.actions.is_busy():
			if is_time:
				_set_removal(_removal_by_hand())
			if _take_down_wanted():
				_take_down_by_hand()
		return
	_confirm_left -= delta
	if _confirm_left <= 0.0 and not doomed.is_empty():
		_clear_doomed()
	# The plan stays as it was agreed on while the arm swings.
	if _player.actions.is_busy():
		return
	if is_time:
		_was_active = true
		_look()
	if _player.input.turn_pressed:
		_player.input.turn_pressed = false
		if not is_removing:
			turns += 1
			_look()
	var clicks := _player.input.use_held and not _build_was_held
	if _take_down_wanted() or (is_removing and clicks):
		take_down()
	elif clicks:
		build()
	_build_was_held = _player.input.use_held


func _take_down_wanted() -> bool:
	var wanted := _player.input.take_down_pressed
	_player.input.take_down_pressed = false
	return wanted


## Begins to build what is planned. The effect follows with the swing.
func build() -> bool:
	_clear_doomed()
	is_removing = false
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
	return swing(_nearest_on(plan.place(), plan.placed.part), _finish.bind(plan))


## Begins to take down what is aimed at. Asks first when more would come down with it.
func take_down() -> bool:
	if removal == null or not removal.is_there(buildings):
		_player.actions.notified.emit("Look at something you made, from close by")
		return false
	if removal.site != null:
		return _give_up(removal.site)
	if removal.station != null:
		return _take_away(removal.station)
	var building := removal.building
	var placed := removal.placed
	var problem := removal.problem(stations)
	if not problem.is_empty():
		_player.actions.notified.emit(problem)
		return false
	var falling := building.falls_with(placed)
	if falling.size() > 1 and (doomed.is_empty() or doomed[0] != placed or doomed.size() != falling.size()):
		doomed = falling
		doomed_building = building
		_confirm_left = CONFIRM_SECONDS
		view_changed.emit()
		removal_changed.emit()
		return false
	_clear_doomed()
	return swing(removal.at, _finish_taking.bind(building, placed, falling.size()))


## Furniture, fires, traps and beds of soil. That needs no tool.
func _take_away(station: Station) -> bool:
	var problem := Removal.of_station(station, _player.global_position).kept_by
	if not problem.is_empty():
		_player.actions.notified.emit(problem)
		return false
	_player.face_towards(station.focus_point())
	return _player.actions.perform(&"gather", func() -> void: stations.pack_up(station, _player), station.nearest_to(_player.global_position) + Vector3.UP * 0.2)


## Something that is not finished. All of its material comes back.
func _give_up(site: BuildSite) -> bool:
	_player.face_towards(site.focus_point())
	return _player.actions.perform(&"gather", func() -> void: stations.give_up(site, _player), site.nearest_to(_player.global_position) + Vector3.UP * 0.2)


## Without a mallet in the hand. The one in the pack comes out when it is needed.
func _take_down_by_hand() -> void:
	if removal != null:
		take_down()
		return
	var found := _removal_in_view()
	if found == null:
		_player.actions.notified.emit("Look at something you made, from close by")
	elif found.site != null:
		_give_up(found.site)
	elif found.station != null:
		_take_away(found.station)
	elif not take_mallet():
		_player.actions.notified.emit("You need a mallet to take a house apart")
	else:
		_look()
		take_down()


## The spot on a part that is nearest to the chest.
func _nearest_on(place: Transform3D, part: BuildingPart) -> Vector3:
	var box := PartShapes.bounds(part)
	return place * (place.affine_inverse() * (_player.global_position + Vector3.UP * 1.1)).clamp(box.position, box.end)


## One blow with the mallet towards a place. The effect comes with it.
func swing(at: Vector3, effect: Callable) -> bool:
	if not _player.survival.spend_stamina(STAMINA_COST * _player.skills.effort(&"building") * _player.equipment.effort_share()):
		_player.actions.notified.emit("You need to catch your breath")
		return false
	_player.face_towards(at)
	return _player.actions.perform(&"hammer", effect, at)


func _finish(agreed: BuildPlan) -> void:
	var placed := agreed.placed
	if (agreed.building != null and (agreed.building not in buildings.buildings or not agreed.building.problem_with(placed).is_empty())) or not missing().is_empty():
		return
	# What cost nothing gives nothing back.
	placed.paid = cost_of(placed.part).duplicate()
	for id in placed.paid:
		_player.inventory.remove(id, placed.paid[id])
	_hand_back(buildings.place(agreed))
	if placed.part.layer == BuildingPart.Layer.ROOF:
		# From now on the house itself knows what kind of roof it has.
		turns = 0
	if placed.part.on_ground and placed.part.layer == BuildingPart.Layer.FLOOR:
		_lift_things(agreed.place().origin)
	wear_mallet()


func _finish_taking(building: Building, placed: PlacedPart, expected: int) -> void:
	# Never more than was shown.
	if building not in buildings.buildings or building.falls_with(placed).size() > expected:
		return
	var at := building.frame * placed.centre()
	_hand_back(buildings.take_down(building, placed))
	pickups.settle_around(at, 14.0)
	wear_mallet()


func _hand_back(parts: Array[PlacedPart]) -> void:
	var total: Dictionary[StringName, int] = {}
	for placed in parts:
		var back := Wear.given_back(placed)
		for id in back:
			total[id] = total.get(id, 0) + back[id]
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


## Every piece of work takes a little of the mallet.
func wear_mallet() -> void:
	var stack := _player.held_stack()
	if stack != null and stack.item.tool_tag == TOOL and _player.inventory.wear_tool(_player.held_slot, 1):
		_player.actions.tool_broke.emit(stack.item)
		_player.actions.notified.emit("Your %s broke" % stack.item.display_name.to_lower())


func _look() -> void:
	if is_removing:
		plan = null
	else:
		plan = _planner.plan(chosen, eye(), _player.camera_rig.forward(), _player.global_position, turns)
	var found := _removal_in_view()
	if found == null:
		found = _removal_by_hand()
	if is_removing and found != null and found.placed != null:
		found.falling = found.building.falls_with(found.placed)
	_set_removal(found)
	view_changed.emit()


## From behind the player, walls between them and the camera do not count.
func eye() -> Vector3:
	var eye := _player.camera_rig.camera.global_position
	var view := _player.camera_rig.forward()
	return eye + view * maxf((_player.global_position + Vector3.UP * 1.4 - eye).dot(view), 0.0)


## What the middle of the view rests on.
func _removal_in_view() -> Removal:
	var from := eye()
	var query := PhysicsRayQueryParameters3D.create(from, from + _player.camera_rig.forward() * (TAKE_REACH + 1.5), GameLayers.SOLID)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit["position"] as Vector3).distance_to(_player.global_position + Vector3.UP) > TAKE_REACH:
		return null
	if hit["collider"] is Station:
		return Removal.of_station(hit["collider"], _player.global_position)
	if hit["collider"] is BuildSite:
		return Removal.of_site(hit["collider"])
	return buildings.part_hit(hit)


## The station that the player would open, even when it is not quite in the middle.
func _removal_by_hand() -> Removal:
	var near := _player.actions.target
	if near != null and is_instance_valid(near.site):
		return Removal.of_site(near.site)
	return Removal.of_station(near.station, _player.global_position) if near != null and is_instance_valid(near.station) else null


func _set_removal(found: Removal) -> void:
	if (found == null and removal == null) or (found != null and found.is_same_as(removal)):
		# The spot moves along with the view.
		if found != null:
			removal.at = found.at
		return
	removal = found
	removal_changed.emit()


func _clear_doomed() -> void:
	if not doomed.is_empty():
		doomed = []
		doomed_building = null
		view_changed.emit()
		removal_changed.emit()


## The mallet is not in use. Whoever jumps still holds it and goes on afterwards.
func _forget() -> void:
	var stack := _player.held_stack()
	if stack == null or stack.item.tool_tag != TOOL:
		is_removing = false
	if plan != null or not doomed.is_empty() or _was_active:
		_was_active = false
		plan = null
		doomed = []
		doomed_building = null
		view_changed.emit()
		removal_changed.emit()
