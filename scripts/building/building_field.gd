class_name BuildingField
extends Node3D
## Everything the player built. All buildings are known all the time; only those near the
## player are drawn and solid.

signal built(placed: PlacedPart, at: Vector3)
signal taken_down(fallen: Array[PlacedPart], at: Vector3)
signal door_moved(door: PlacedPart, at: Vector3)
## An animal pushed a door open that was not barred.
signal door_forced(door: PlacedPart, at: Vector3)
## Parts of a house let in more or less rain and wind than before.
signal weakened(building: Building)
## A worn part is as good as new.
signal mended(placed: PlacedPart, at: Vector3)

const FOLDER := "res://data/building"
const DRAWN_WITHIN := 320.0
const SOLID_WITHIN := 60.0
## A fire warms its whole room, but less than whoever sits beside it.
const ROOM_FIRE_C := 13.0
## Grass grows under a platform that is higher than this.
const GRASS_UNDER := 1.1

var world: GameWorld
var buildings: Array[Building] = []
var weathering: Weathering

var _book: Dictionary[StringName, BuildingPart] = {}
var _views: Dictionary[Building, BuildingView] = {}
var _next_id: int = 1
var _ids: Dictionary[Building, int] = {}
## The last room that was asked for, until someone builds or opens a door.
var _room: Shelter
var _room_building: Building
var _room_cell := Vector3i.MAX


static func load_parts() -> Array[BuildingPart]:
	var found: Array[BuildingPart] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			found.append(load(FOLDER.path_join(file)) as BuildingPart)
	found.sort_custom(func(a: BuildingPart, b: BuildingPart) -> bool: return a.group * 100 + a.order < b.group * 100 + b.order)
	return found


func setup(p_world: GameWorld) -> void:
	world = p_world
	weathering = Weathering.new(world, self)
	for part in load_parts():
		_book[part.id] = part


func parts() -> Array[BuildingPart]:
	return _book.values()


func find_part(id: StringName) -> BuildingPart:
	return _book.get(id)


func view_of(building: Building) -> BuildingView:
	return _views.get(building)


## Shows and hides buildings around a point.
func focus_on(at: Vector3) -> void:
	for building in buildings:
		var gap := _gap(building, at)
		if gap < DRAWN_WITHIN and not _views.has(building):
			_show(building)
		elif gap > DRAWN_WITHIN + 30.0 and _views.has(building):
			_views[building].queue_free()
			_views.erase(building)
		if _views.has(building):
			_views[building].set_solid(gap < SOLID_WITHIN)


func near(at: Vector3, reach: float) -> Array[Building]:
	return buildings.filter(func(building: Building) -> bool: return _gap(building, at) < reach)


## Height of what one would stand on here: the highest floor below, or the ground.
func ground_at(at: Vector3) -> float:
	var best := world.ground_under(at)
	for building in near(at, 0.5):
		var height := building.surface_below(building.frame.affine_inverse() * at)
		if height > -INF:
			best = maxf(best, building.frame.origin.y + height)
	return best


## The floor or bridge right under a point, or null where there is only ground.
func part_below(at: Vector3) -> PlacedPart:
	for building in near(at, 0.5):
		var local := building.frame.affine_inverse() * at
		var height := building.surface_below(local)
		if height > -INF and local.y - height < 0.35:
			var bridge := building.bridge_below(local)
			return bridge if bridge != null else building.floor_below(local)
	return null


## Puts a planned part in place. Returns what had to make way for it.
func place(plan: BuildPlan) -> Array[PlacedPart]:
	var building := plan.building
	if building == null:
		building = Building.new(plan.frame.origin, plan.frame.basis.get_euler().y)
		_adopt(building)
	var gone: Array[PlacedPart] = []
	if plan.placed.part.layer == BuildingPart.Layer.ROOF:
		for other in building.roofs_across(plan.placed):
			gone.append_array(building.take(other))
	var sunk := building.sunk_under(plan.placed)
	if sunk != null:
		gone.append_array(building.take(sunk))
	var old := building.put(plan.placed)
	if old != null:
		gone.append(old)
	if not _views.has(building):
		_show(building)
		_views[building].set_solid(true)
	_views[building].assemble(plan.placed)
	built.emit(plan.placed, building.frame * plan.placed.centre())
	return gone


## Takes a part down with everything that rested on it.
func take_down(building: Building, placed: PlacedPart) -> Array[PlacedPart]:
	if not _ids.has(building):
		return []
	var at := building.frame * placed.centre()
	var fallen := building.take(placed)
	if building.size() == 0:
		_forget(building)
	if not fallen.is_empty():
		taken_down.emit(fallen, at)
	return fallen


## Makes a worn part as good as new.
func mend(building: Building, placed: PlacedPart) -> void:
	placed.sound = 1.0
	building.show_wear(true)
	mended.emit(placed, building.frame * placed.centre())


## Opens a door away from whoever stands at `from`, or closes it.
func toggle_door(building: Building, door: PlacedPart, from: Vector3) -> void:
	var side := ((building.frame * door.transform()).affine_inverse() * from).z
	# Shutters open outwards, wherever one stands.
	building.toggle_door(door, -1 if side < 0.0 and not door.part.is_shutter else 1, side < 0.0)
	door_moved.emit(door, building.frame * door.centre())


## Something heavy throws itself against a door from outside. Returns whether it gave way.
func force_door(building: Building, door: PlacedPart, from: Vector3) -> bool:
	if door.is_open or door.is_barred or door.part.is_shutter:
		return false
	var at := building.frame * door.centre()
	building.toggle_door(door, -1 if ((building.frame * door.transform()).affine_inverse() * from).z < 0.0 else 1)
	door_forced.emit(door, at)
	return true


## The shut door by which something at `from` would get to somebody at `to`: its building,
## the door, and a place right in front of it. Empty when there is none.
func door_between(from: Vector3, to: Vector3) -> Dictionary:
	var best := {}
	for building in near(to, 0.5):
		if building.surface_below(building.frame.affine_inverse() * to) == -INF:
			continue
		for placed in building.parts():
			if placed.part.layer != BuildingPart.Layer.DOOR or placed.part.is_shutter:
				continue
			if placed.is_open:
				# No need to break in.
				return {}
			var frame := building.frame * placed.transform()
			if absf(frame.origin.y - to.y) > 1.6:
				continue
			var side := signf((frame.affine_inverse() * from).z)
			var spot := frame * Vector3(0.0, 0.0, side * 0.75)
			var gap := from.distance_to(spot) + spot.distance_to(to) * 0.5
			if best.is_empty() or gap < best["gap"]:
				best = {"building": building, "door": placed, "at": spot, "gap": gap}
	return best


## The side of its frame on which an open door stands, 1 or -1. 0 when it is shut.
static func leaf_side(door: PlacedPart) -> float:
	return -float(door.swing)


## Doors within reach, each with its building and where its handle is.
func doors_near(at: Vector3, reach: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for building in near(at, reach):
		for placed in building.parts():
			if placed.part.swings():
				var frame := building.frame * placed.transform()
				var handle := frame * (Vector3(0.0, 1.4, 0.0) if placed.part.is_shutter else Vector3(0.45 if placed.part.is_gate else 0.25, 1.0, 0.0))
				if handle.distance_to(at + Vector3.UP) < reach:
					found.append({"building": building, "door": placed, "at": handle, "is_inside": (frame.affine_inverse() * at).z < 0.0})
	return found


## Where a rope would go around the nearest post of a jetty, or null without one.
func mooring_near(at: Vector3, reach: float) -> Variant:
	const POSTS: Array[Vector3] = [Vector3(-0.96, -0.12, 0.0), Vector3(0.96, -0.12, 0.0)]
	var best: Variant = null
	for building in near(at, reach):
		for placed in building.parts():
			if not placed.part.over_water:
				continue
			for post in POSTS:
				var spot := building.frame * placed.transform() * post
				if spot.distance_to(at) < reach and (best == null or spot.distance_to(at) < (best as Vector3).distance_to(at)):
					best = spot
	return best


## The part that a ray met, or null when it was something else.
func part_hit(hit: Dictionary) -> Removal:
	for building: Building in _views:
		var placed := _views[building].part_of(hit["collider"], hit["shape"])
		if placed != null:
			return Removal.of_part(building, placed, hit["position"])
	return null


## The room around a point. In the open it is worth nothing.
func room_at(at: Vector3) -> Shelter:
	for building in near(at, 0.5):
		var point := building.frame.affine_inverse() * at
		var cell := Shelter.cell_of(building, point)
		if cell == Vector3i.MAX:
			continue
		if building != _room_building or cell != _room_cell or _room == null:
			_room = Shelter.measure(building, point)
			_room_building = building
			_room_cell = cell
		return _room
	return Shelter.cave() if world.is_underground(at) else Shelter.new()


## Whether a fire burns behind walls and a roof, where nobody outside sees it.
func hides_light_at(at: Vector3) -> bool:
	for building in near(at, 0.5):
		var room := Shelter.measure(building, building.frame.affine_inverse() * at)
		if room.cover > 0.5 and room.closed > 0.7:
			return true
	return world.is_underground(at)


## Whether two points are in the same room.
func share_room(room: Shelter, at: Vector3) -> bool:
	if room.cells.is_empty() or room != _room:
		return false
	return room.holds(Shelter.cell_of(_room_building, _room_building.frame.affine_inverse() * at))


func to_data() -> Array:
	return buildings.map(func(building: Building) -> Dictionary: return building.to_data())


## Returns what was paid for parts that cannot stand any more, with where they belong.
func load_data(data: Variant) -> Array[Dictionary]:
	var loose: Array[Dictionary] = []
	for building: Building in buildings.duplicate():
		_forget(building)
	if data is Array:
		for entry: Variant in data:
			var place: Variant = Saved.point(entry.get("at")) if entry is Dictionary else null
			if place == null:
				continue
			var building := Building.new(place, Saved.number(entry, "turn"))
			for paid: Dictionary in building.load_data(entry.get("parts"), _book):
				loose.append({"paid": paid, "at": building.frame.origin})
			if building.size() > 0:
				_adopt(building)
	return loose


## Takes in a building that was put together elsewhere.
func add(building: Building) -> void:
	_adopt(building)


func _adopt(building: Building) -> void:
	buildings.append(building)
	_ids[building] = _next_id
	_next_id += 1
	building.changed.connect(_on_changed.bind(building))
	building.worn.connect(_on_worn.bind(building))
	_on_changed(building)


func _forget(building: Building) -> void:
	buildings.erase(building)
	# The connection holds the building itself, which would never be let go of.
	for link in building.changed.get_connections() + building.worn.get_connections():
		if (link["callable"] as Callable).get_object() == self:
			(link["signal"] as Signal).disconnect(link["callable"])
	if _views.has(building):
		_views[building].queue_free()
		_views.erase(building)
	world.cover.set_patch(_ids[building], Transform2D.IDENTITY, {}, 1.0)
	_ids.erase(building)
	_room = null
	_room_building = null


func _show(building: Building) -> void:
	var view := BuildingView.new()
	add_child(view)
	view.setup(building)
	_views[building] = view


func _on_worn(matters: bool, building: Building) -> void:
	if matters:
		_room = null
		weakened.emit(building)


func _on_changed(building: Building) -> void:
	_room = null
	var cells: Dictionary[Vector2i, bool] = {}
	for placed in building.parts():
		if placed.part.on_ground and placed.part.layer == BuildingPart.Layer.FLOOR:
			# High above the ground the grass goes on growing.
			var middle := building.frame * placed.transform().origin
			if not placed.part.on_posts or world.height_at(middle.x, middle.z) > middle.y - GRASS_UNDER:
				cells[Vector2i(placed.at.x, placed.at.z)] = true
	var x := building.frame.basis.x
	var z := building.frame.basis.z
	var place := Transform2D(Vector2(x.x, x.z), Vector2(z.x, z.z), Vector2(building.frame.origin.x, building.frame.origin.z))
	world.cover.set_patch(_ids[building], place, cells, BuildingGrid.CELL)


func _gap(building: Building, at: Vector3) -> float:
	return maxf(Vector2(building.frame.origin.x - at.x, building.frame.origin.z - at.z).length() - building.radius(), 0.0)
