class_name PlaceField
extends Node3D
## Shows the places near the player, makes them solid and knows what can be found there.
## Where they lie is decided by PlacePlan.

signal place_found(place: Place)
signal page_read(page: JournalPage, about: Place)
signal viewed(place: Place)

const DRAWN_WITHIN := 330.0
const SOLID_WITHIN := 95.0
## This much beyond its own size a place counts as found.
const SEEN_FROM := 9.0
## Owners in GroundCover from here on are places.
const OWNERS := 1 << 24

var world: GameWorld
var discoveries := Discoveries.new()

var _views: Dictionary[Place, PlaceView] = {}
var _finds: Dictionary[Place, Array] = {}


func setup(p_world: GameWorld) -> void:
	world = p_world
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for i in world.places.places.size():
		_clear_ground(i, world.places.places[i])
		_prepare_veins(world.places.places[i])
	world.resource_changed.connect(_on_resource_changed)
	PlaceView.prepare(world.places.definitions if not world.places.places.is_empty() else ([] as Array[PlaceDefinition]))
	discoveries.changed.connect(_refresh_views)


## Shows and hides places around a point. Gradually does one slow thing per call.
func focus_on(at: Vector3, gradually: bool = false) -> void:
	var here := Vector2(at.x, at.z)
	for place: Place in _views.keys():
		if place.at().distance_to(here) > DRAWN_WITHIN + 40.0:
			_views[place].queue_free()
			_views.erase(place)
	for place in world.places.near(here, DRAWN_WITHIN):
		var gap := place.at().distance_to(here)
		if not _views.has(place):
			var view := PlaceView.new()
			view.setup(place, self)
			add_child(view)
			_views[place] = view
			if gradually:
				return
		if _views[place].set_solid(gap < SOLID_WITHIN) and gradually:
			return


## Finds what is close to the player. Call now and then.
func look_around(at: Vector3) -> void:
	for place in world.places.near(Vector2(at.x, at.z), 40.0):
		var gap := place.at().distance_to(Vector2(at.x, at.z))
		if gap < place.definition.radius + SEEN_FROM and not discoveries.has_found(place):
			discoveries.find_place(place)
			place_found.emit(place)
		if place.definition.view > 0.0 and gap < place.definition.radius and at.y > place.frame.origin.y + place.definition.view_height and not discoveries.searched.has(_view_id(place)):
			discoveries.searched[_view_id(place)] = true
			viewed.emit(place)


func view_of(place: Place) -> PlaceView:
	return _views.get(place)


## Everything at a place, whether it was searched or not.
func finds_at(place: Place) -> Array[PlacedFind]:
	if not _finds.has(place):
		var all: Array[PlacedFind] = []
		for find in place.definition.finds:
			if find.spot == &"":
				all.append(_put(place, find, find.at, find.turn, all.size()))
				continue
			for spot: Vector4 in place.definition.cave.spots.get(find.spot, PackedVector4Array()):
				all.append(_put(place, find, Vector3(spot.x, spot.y, spot.z), spot.w, all.size()))
		_finds[place] = all
	var found: Array[PlacedFind] = []
	found.assign(_finds[place])
	return found


## Chests that are still closed and pages that are still there.
func finds_near(at: Vector3, reach: float) -> Array[PlacedFind]:
	var near: Array[PlacedFind] = []
	for place in world.places.near(Vector2(at.x, at.z), 48.0):
		for placed in finds_at(place):
			if placed.find.kind != PlaceFind.Kind.VEIN and placed.transform.origin.distance_to(at) < reach and is_there(placed):
				near.append(placed)
	return near


func is_there(placed: PlacedFind) -> bool:
	if discoveries.searched.has(placed.id):
		return false
	return placed.find.kind != PlaceFind.Kind.PAGE or discoveries.next_page(placed.place.definition.id) != null


## Empties a chest. Returns what was in it.
func search(placed: PlacedFind) -> Dictionary[StringName, int]:
	if discoveries.searched.has(placed.id) or placed.find.loot == null:
		return {}
	discoveries.searched[placed.id] = true
	discoveries.changed.emit()
	return placed.find.loot.roll(world.sampler.world_seed, placed.id)


## Takes a page. What it tells of comes onto the map.
func read_page(placed: PlacedFind) -> JournalPage:
	var page := discoveries.next_page(placed.place.definition.id) if is_there(placed) else null
	if page == null:
		return null
	discoveries.searched[placed.id] = true
	discoveries.read.append(page.id)
	var about := nearest_unknown(page.leads_to, placed.place.at()) if page.leads_to != &"" else null
	if about != null:
		discoveries.hear_of(about)
	discoveries.changed.emit()
	page_read.emit(page, about)
	return page


## The closest place of a kind that was neither found nor heard of.
func nearest_unknown(kind: StringName, from: Vector2) -> Place:
	var best: Place
	for place in world.places.places:
		if place.definition.id == kind and not discoveries.has_found(place) and not discoveries.rumours.has(place.id) \
				and (best == null or place.at().distance_to(from) < best.at().distance_to(from)):
			best = place
	return best


func _put(place: Place, find: PlaceFind, at: Vector3, turn: float, index: int) -> PlacedFind:
	var placed := PlacedFind.new()
	placed.id = StringName("%s/%d" % [place.id, index])
	placed.place = place
	placed.find = find
	placed.transform = Transform3D(Basis(Vector3.UP, place.yaw() + turn), place.on_ground(at, world, find.is_level))
	if find.resource != null:
		placed.resource = PlacedResource.new()
		placed.resource.id = StringName("%s:%s" % [find.resource.id, placed.id])
		placed.resource.definition = find.resource
		placed.resource.variant = 0
		placed.resource.scale = 1.0
		placed.resource.transform = placed.transform
	return placed


func _prepare_veins(place: Place) -> void:
	if place.definition.finds.any(func(find: PlaceFind) -> bool: return find.kind == PlaceFind.Kind.VEIN):
		for placed in finds_at(place):
			if placed.resource != null:
				world.add_extra(placed.resource)


func _on_resource_changed(resource: PlacedResource) -> void:
	if resource.batch_index < 0:
		_refresh_views()


func _refresh_views() -> void:
	for view: PlaceView in _views.values():
		view.show_finds()


static func _view_id(place: Place) -> StringName:
	return StringName(String(place.id) + "/view")


## No grass and no trees where something stands.
func _clear_ground(index: int, place: Place) -> void:
	var cells: Dictionary[Vector2i, bool] = {}
	var low := Vector2i(-6, -9) if place.definition.cave != null else -Vector2i.ONE * ceili(place.definition.clearing)
	var high := Vector2i(6, 6) if place.definition.cave != null else Vector2i.ONE * ceili(place.definition.clearing)
	for z in range(low.y, high.y):
		for x in range(low.x, high.x):
			if place.definition.cave != null or Vector2(x + 0.5, z + 0.5).length() < place.definition.clearing:
				cells[Vector2i(x, z)] = true
	world.cover.set_patch(OWNERS + index, Transform2D(-place.yaw(), place.at()), cells, 1.0)
