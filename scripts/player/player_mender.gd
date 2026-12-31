class_name PlayerMender
extends RefCounted
## Makes worn parts of houses as good as new, one swing of the mallet each. Whoever keeps the
## key held goes on with the next worn part within reach. What it takes is in Wear.

## How far away a part may be, over the ground. Ladders are taken for granted, so the height
## does not count.
const REACH := 6.0
const RAY := 16.0

var _player: Player
var _builder: PlayerBuilder
## Where the last swing went, to go on from there.
var _building: Building
var _last := Vector3.INF


func _init(player: Player, builder: PlayerBuilder) -> void:
	_player = player
	_builder = builder


## What there is to mend from here, or null. A part in the middle of the view comes first, then
## while the key is held the one next to the last. `other` is what else the key would do.
func find(other: ActionTarget) -> ActionTarget:
	if not _builder.is_active() or _builder.is_removing:
		_building = null
		return null
	if not _player.input.interact_held and not _player.actions.is_busy():
		_building = null
	var seen := _in_view()
	if seen != null and seen.placed.part.swings() and Wear.state_of(seen.placed.sound) == Wear.State.SOUND:
		# One has to get through a door that is only a little worn.
		seen = null
	if seen != null:
		var found := describe(seen.building, seen.placed)
		return found if found.allowed or other == null else null
	var next := _next()
	return describe(_building, next) if next != null else null


## A part as something to do: its state and what it takes.
func describe(building: Building, placed: PlacedPart) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.MEND
	found.building = building
	found.placed = placed
	found.point = building.frame * placed.centre()
	found.verb = "Mend"
	found.title = "%s · %s" % [placed.part.display_name, Wear.words(placed.sound)]
	var cost := cost_of(placed)
	for id in cost:
		var item := Session.catalogue.find(id)
		found.title += " · %d %s" % [cost[id], item.display_name]
		var lacking := cost[id] - _player.inventory.count_of(id)
		if lacking > 0:
			found.allowed = false
			found.reason = "You need %d more" % lacking
	return found


static func cost_of(placed: PlacedPart) -> Dictionary[StringName, int]:
	var nothing: Dictionary[StringName, int] = {}
	return nothing if Session.cheats.is_on(&"freebuild") else Wear.mending_cost(placed)


func start(on: ActionTarget) -> bool:
	return _builder.swing(on.point, _finish.bind(on.building, on.placed))


func _finish(building: Building, placed: PlacedPart) -> void:
	if building not in _builder.buildings.buildings or building.find(placed.part.layer, placed.at) != placed or not describe(building, placed).allowed:
		return
	var cost := cost_of(placed)
	for id in cost:
		_player.inventory.remove(id, cost[id])
	_building = building
	_last = building.frame * placed.centre()
	_builder.buildings.mend(building, placed)
	_builder.wear_mallet()


func _in_view() -> Removal:
	var from := _builder.eye()
	var query := PhysicsRayQueryParameters3D.create(from, from + _player.camera_rig.forward() * RAY, GameLayers.SOLID)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit["collider"] is Station or hit["collider"] is BuildSite or not _is_in_reach(hit["position"]):
		return null
	var found := _builder.buildings.part_hit(hit)
	return found if found != null and Wear.is_worth_mending(found.placed) else null


## The worn part nearest to the last one, or null.
func _next() -> PlacedPart:
	if _building == null or _building not in _builder.buildings.buildings:
		return null
	var best: PlacedPart
	var best_gap := INF
	for placed in _building.parts():
		if not Wear.is_worth_mending(placed):
			continue
		var at := _building.frame * placed.centre()
		var gap := at.distance_to(_last)
		if gap < best_gap and _is_in_reach(at):
			best = placed
			best_gap = gap
	return best


func _is_in_reach(at: Vector3) -> bool:
	return Vector2(at.x - _player.global_position.x, at.z - _player.global_position.z).length() < REACH
