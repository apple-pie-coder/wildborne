class_name Discoveries
extends RefCounted
## What the player found, searched and read. The places themselves follow from the seed.

signal changed

## No place lies closer than this to what was built before.
const BUILT_ROOM := 26.0

var found: Dictionary[StringName, bool] = {}
## Chests that were emptied and pages that were taken.
var searched: Dictionary[StringName, bool] = {}
var read: Array[StringName] = []
## Places a page told of that were not seen yet.
var rumours: Dictionary[StringName, bool] = {}
## Places that would stand in the way of what was built before there were any.
var closed: Array = []
## Where something stood already when clay and ore came into the world. None of it lies there.
var free: Array = []

var pages: Array[JournalPage] = JournalPage.load_all()


func has_found(place: Place) -> bool:
	return found.has(place.id)


## The page that lies at this kind of place, or null when all of them were read.
func next_page(kind: StringName) -> JournalPage:
	for page in pages:
		if page.found_in.has(kind) and not read.has(page.id):
			return page
	return null


func page(id: StringName) -> JournalPage:
	for one in pages:
		if one.id == id:
			return one
	return null


func find_place(place: Place) -> void:
	found[place.id] = true
	rumours.erase(place.id)
	changed.emit()


func hear_of(place: Place) -> void:
	if not found.has(place.id):
		rumours[place.id] = true
		changed.emit()


func to_data() -> Dictionary:
	return {"found": found.keys().map(func(id: StringName) -> String: return String(id)), "searched": searched.keys().map(func(id: StringName) -> String: return String(id)),
		"read": read.map(func(id: StringName) -> String: return String(id)), "rumours": rumours.keys().map(func(id: StringName) -> String: return String(id)), "closed": closed, "free": free}


func load_data(data: Variant) -> void:
	found.clear()
	searched.clear()
	read.clear()
	rumours.clear()
	closed = []
	free = []
	if not data is Dictionary:
		return
	for id in _names(data, "found"):
		found[id] = true
	for id in _names(data, "searched"):
		searched[id] = true
	for id in _names(data, "rumours"):
		rumours[id] = true
	for id in _names(data, "read"):
		if page(id) != null and not read.has(id):
			read.append(id)
	for id in _names(data, "closed"):
		closed.append(String(id))
	for spot in spots_in(data.get("free")):
		free.append([spot.x, spot.y])
	changed.emit()


## For games from before there were places: which of them would stand in the way of something
## that was built. `spots` are houses and stations.
## Only kinds that saves know from a later version than `known` on.
static func make_room(spots: PackedVector2Array, plan: PlacePlan, known: int = 0) -> Dictionary:
	var in_the_way := {}
	var kept: Array = []
	for spot in spots:
		kept.append([spot.x, spot.y])
		# Houses are wide, and nobody wants a ruin right at the door.
		for place in plan.near(spot, BUILT_ROOM).filter(func(there: Place) -> bool: return known == 0 or there.definition.since > known):
			in_the_way[String(place.id)] = true
	return {"closed": in_the_way.keys(), "free": kept}


## Where houses and stations stand in saved data.
static func built_spots(world_data: Dictionary) -> PackedVector2Array:
	var spots := PackedVector2Array()
	for key: String in ["stations", "buildings"]:
		var list: Variant = world_data.get(key)
		for entry: Variant in list if list is Array else []:
			var at: Variant = entry.get("at") if entry is Dictionary else null
			if at is Array and (at as Array).size() == 3 and at.all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(part)):
				spots.append(Vector2(at[0], at[2]))
	return spots


static func spots_in(data: Variant) -> PackedVector2Array:
	var spots := PackedVector2Array()
	for entry: Variant in data if data is Array else []:
		if entry is Array and (entry as Array).size() == 2 and entry.all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(part)):
			spots.append(Vector2(entry[0], entry[1]))
	return spots


static func _names(data: Dictionary, key: String) -> Array[StringName]:
	var names: Array[StringName] = []
	if data.get(key) is Array:
		for entry: Variant in data[key]:
			if entry is String:
				names.append(StringName(entry))
	return names
