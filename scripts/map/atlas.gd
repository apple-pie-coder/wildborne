class_name Atlas
extends Node
## Everything the player knows about the land: what was seen, what was marked, and the ways
## in between. The drawing is measured in the background.

var explored: ExploredLand
var markers: MapMarkers
var survey: MapSurvey

var _world: GameWorld
var _routes: RouteFinder


func setup(world: GameWorld) -> void:
	_world = world
	var size := world.sampler.half_size * 2.0
	explored = ExploredLand.new(size)
	markers = MapMarkers.new(size)
	survey = MapSurvey.new(world.sampler)


func _exit_tree() -> void:
	if survey != null:
		survey.wait()


func _process(_delta: float) -> void:
	if survey != null:
		survey.poll()


## Whoever stands somewhere sees the land around.
func look_from(at: Vector3, sight: float = 1.0) -> void:
	explored.look_from(Vector2(at.x, at.z), at.y, sight)


## The way over known land, or nothing.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	if not survey.is_done:
		return PackedVector2Array()
	if _routes == null:
		_routes = RouteFinder.new(_world.sampler.half_size * 2.0, survey.effort, explored)
	return _routes.find(from, to)


func effort_of(points: PackedVector2Array) -> float:
	return _routes.effort_of(points) if _routes != null else 0.0


func to_data() -> Dictionary:
	var data := markers.to_data()
	data["seen"] = explored.to_data()
	return data


## `places` are known even when the save does not say so: where the player has built.
func load_data(data: Variant, places: PackedVector3Array) -> void:
	var from: Dictionary = data if data is Dictionary else {}
	explored.load_data(from.get("seen"))
	markers.load_data(from)
	for at in places:
		look_from(at)
