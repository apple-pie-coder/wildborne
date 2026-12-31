class_name SaveMigrator
extends RefCounted
## Brings saves from older schema versions up to date, one version at a time.

## Raise this whenever the shape of the payload changes, and add the step below.
const CURRENT_VERSION := 17

## Maps a version to the Callable(Dictionary) -> Dictionary that leads to the next.
var steps: Dictionary[int, Callable] = {}
var target_version: int = CURRENT_VERSION


func _init() -> void:
	steps[1] = _add_generator
	steps[2] = _add_crafting
	steps[3] = _add_buildings
	steps[4] = _add_wildlife
	steps[5] = _add_weather
	steps[6] = _add_body
	steps[7] = _add_places
	steps[8] = _add_tuning
	steps[9] = _add_home
	steps[10] = _add_shore
	steps[11] = _add_earthwork
	steps[12] = _add_sites
	steps[13] = _add_livestock
	steps[14] = _add_ice
	steps[15] = _add_wear
	steps[16] = _add_looks


## Returns {"payload"} or {"error"}. The input is never modified.
func migrate(payload: Dictionary, version: int) -> Dictionary:
	if version > target_version:
		return {"error": "this save was made by a newer version of the game"}
	if version < 1:
		return {"error": "this save has no valid version"}
	var data: Dictionary = payload.duplicate(true)
	for from in range(version, target_version):
		if not steps.has(from):
			return {"error": "saves from version %d can no longer be opened" % from}
		var result: Variant = steps[from].call(data)
		if not result is Dictionary:
			return {"error": "updating the save from version %d failed" % from}
		data = result
	return {"payload": data}


## Version 17 knows who the survivor is. Until then there was only one, who stays the same.
static func _add_looks(data: Dictionary) -> Dictionary:
	if data.get("player") is Dictionary:
		data["player"]["looks"] = {
			"body": "man", "face": "", "age": "young", "skin": "fair", "hair": "short02", "hair_colour": "brown", "beard": "", "eyes": "brown", "voice": "middle",
		}
	return data


## Version 16 knows how sound every part of a house is, and until which hour the weather has
## worked on them. What stood before is as good as new, and wears out from now on.
static func _add_wear(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		var minutes: Variant = data["world"].get("minutes")
		data["world"]["weathered"] = floori(minutes / WorldClock.MINUTES_PER_HOUR) if minutes is float or minutes is int else -1
	return data


## Version 15 knows holes in the ice. How thick it is follows from the weather that was. Things
## grow on the ground of the sea now, and there are islands and ships in it, which leave room
## around everything that was there before.
static func _add_ice(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["ice"] = []
		if data["world"].get("places") is Dictionary and data["world"]["places"].has("closed"):
			data["world"]["places"]["known"] = 14
	return _add_shore(data)


## Version 14 has animals that belong to the player, and grass that was cut.
static func _add_livestock(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["livestock"] = []
		data["world"]["meadow"] = []
	return data


## Version 13 knows things that are still being built where they will stand. An older save has
## none, and what was made for the pack before can still be set up out of it.
static func _add_sites(data: Dictionary) -> Dictionary:
	return data


## Version 12 knows ground that was dug.
static func _add_earthwork(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["earth"] = []
	return data


## Version 11 knows rafts and jetties, and there are new things on the shores. None of them
## may lie in what somebody has built, so the world leaves room around all of it.
static func _add_shore(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary and data["world"].get("places") is Dictionary and data["world"]["places"].has("closed"):
		var places: Dictionary = data["world"]["places"]
		var free: Array = places["free"] if places.get("free") is Array else []
		var known := Discoveries.spots_in(free)
		for spot in Discoveries.built_spots(data["world"]):
			if not known.has(spot):
				free.append([spot.x, spot.y])
		places["free"] = free
	return data


## Version 10 knows lights on walls, hearths, barred doors, shutters, filters and named
## chests. All of that is optional, so nothing in an older save has to change. The number
## keeps older games from opening these saves and dropping what they do not know.
static func _add_home(data: Dictionary) -> Dictionary:
	return data


## Version 9 knows fine adjustments of the difficulty. Older worlds have none.
static func _add_tuning(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["tuning"] = {}
	return data


## Version 8 knows places, skills and what one has to learn. Without a list of closed places
## the game works out which of them would stand in what was built, see Discoveries.make_room.
static func _add_places(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["places"] = {}
	if data.get("player") is Dictionary:
		data["player"]["skills"] = {}
		data["player"]["learned"] = []
	return data


## Version 7 knows the stomach, kinds of food and injuries. Food in older saves counts as fresh.
static func _add_body(data: Dictionary) -> Dictionary:
	if data.get("player") is Dictionary and data["player"].get("needs") is Dictionary:
		data["player"]["needs"].merge({"taint": 0.0, "ill": 0.0, "eaten": [0.5, 0.5, 0.0, 0.0], "injuries": []})
	return data


## Version 6 knows seasons and weather. Without records the past weather is worked out anew.
static func _add_weather(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["season_days"] = Calendar.USUAL_SEASON_DAYS
		data["world"]["weather"] = {}
	return data


## Version 5 knows the animals and the map. Without numbers the island starts out well
## filled, and of the land only the surroundings are known.
static func _add_wildlife(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["wildlife"] = {}
		data["world"]["map"] = {}
	return data


## Version 4 knows buildings, chests and sleep.
static func _add_buildings(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["buildings"] = []
	if data.get("player") is Dictionary and data["player"].get("needs") is Dictionary:
		data["player"]["needs"]["rest"] = 100.0
	return data


## Version 3 knows clothes, work in progress, campfires and body heat.
static func _add_crafting(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["stations"] = []
	if data.get("player") is Dictionary:
		data["player"]["worn"] = []
		data["player"]["crafting"] = []
		if data["player"].get("needs") is Dictionary:
			data["player"]["needs"]["warmth"] = 100.0
			data["player"]["needs"]["wetness"] = 0.0
	return data


## Version 2 remembers which world generator a game began with. Before, there was one.
static func _add_generator(data: Dictionary) -> Dictionary:
	if data.get("world") is Dictionary:
		data["world"]["generator"] = ValleySampler.VERSION
	return data
