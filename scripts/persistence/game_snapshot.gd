class_name GameSnapshot
extends RefCounted
## Collects the state of a running game into one Dictionary and puts it back.
## Changing this shape means raising SaveMigrator.CURRENT_VERSION.


static func capture(world: GameWorld, player: Player, pickups: PickupField, stations: StationField, buildings: BuildingField, wildlife: Wildlife, atlas: Atlas, places: PlaceField, facts: Dictionary) -> Dictionary:
	var at := player.global_position
	return {
		"summary": {
			"name": facts["name"], "day": world.clock.day(), "time": world.clock.clock_text(),
			"played_seconds": facts["played_seconds"], "saved_at": Time.get_unix_time_from_system(),
			"rules": facts["rules"],
		},
		# As text, because JSON numbers cannot hold every 64-bit seed.
		"world": {
			"name": facts["name"], "seed": str(world.sampler.world_seed), "rules": facts["rules"], "tuning": facts.get("tuning", {}), "cheats": facts.get("cheats", {}),
			"generator": world.sampler.version, "minutes": world.clock.total_minutes, "ahead": world.clock.ahead_minutes, "season_days": world.clock.season_days, "weather": world.weather.to_data(), "changes": world.changes.to_data(), "pickups": pickups.to_data(),
			"stations": stations.to_data(), "buildings": buildings.to_data(), "wildlife": wildlife.to_data(), "map": atlas.to_data(), "places": places.discoveries.to_data(),
		},
		"player": {
			"at": [at.x, at.y, at.z], "facing": player.facing(),
			"look": [player.camera_rig.yaw, player.camera_rig.pitch], "crouching": player.is_crouching,
			"held_slot": player.held_slot, "needs": player.survival.to_data(), "inventory": player.inventory.to_data(),
			"worn": player.equipment.to_data(), "crafting": player.crafting.to_data(),
			"guide": facts.get("guide", {}), "notes": facts.get("notes", ""), "skills": player.skills.to_data(), "learned": player.knowledge.to_data(),
		},
	}


## Before the land is there: which places stay away because something was built there.
static func make_room(data: Dictionary, world: GameWorld) -> void:
	var world_data := _dictionary(data, "world")
	var places := _dictionary(world_data, "places")
	if not places.has("closed"):
		var spots := _built_spots(world_data)
		if position_in(data) is Vector3:
			spots.append(Vector2(position_in(data).x, position_in(data).z))
		places.merge(Discoveries.make_room(spots, world.places))
		world_data["places"] = places
	world.places.close(places["closed"] if places["closed"] is Array else [])
	world.kept_free = Discoveries.spots_in(places.get("free"))


static func _built_spots(world_data: Dictionary) -> PackedVector2Array:
	var spots := PackedVector2Array()
	for key: String in ["stations", "buildings"]:
		var list: Variant = world_data.get(key)
		for entry: Variant in list if list is Array else []:
			var at: Variant = entry.get("at") if entry is Dictionary else null
			if at is Array and (at as Array).size() == 3 and at.all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(part)):
				spots.append(Vector2(at[0], at[2]))
	return spots


## World time and changes must be in place before the player is.
static func apply(data: Dictionary, world: GameWorld, player: Player, pickups: PickupField, stations: StationField, buildings: BuildingField, wildlife: Wildlife, atlas: Atlas, places: PlaceField, catalogue: ItemCatalogue) -> PackedStringArray:
	var problems: PackedStringArray = []
	var world_data := _dictionary(data, "world")
	world.clock.total_minutes = maxf(_number(world_data.get("minutes"), WorldClock.FIRST_MORNING), 0.0)
	world.clock.ahead_minutes = maxf(_number(world_data.get("ahead"), 0.0), 0.0)
	world.weather.load_data(world_data.get("weather"))
	world.show_season()
	world.changes.load_data(_dictionary(world_data, "changes"))
	world.apply_changes()
	# Floors come first, because other things stand on them.
	var refunds := buildings.load_data(world_data.get("buildings"))
	pickups.load_data(world_data.get("pickups"), catalogue)
	for loose in stations.load_data(world_data.get("stations"), catalogue):
		pickups.drop(loose["stack"], loose["at"] + Vector3(0.0, 0.0, 0.9))
	for refund in refunds:
		for id: StringName in refund["paid"]:
			if catalogue.has(id) and refund["paid"][id] > 0:
				pickups.drop_all(catalogue.find(id), refund["paid"][id], refund["at"])
	var body := _dictionary(data, "player")
	wildlife.load_data(world_data.get("wildlife"))
	var homes := PackedVector3Array()
	for building in buildings.buildings:
		homes.append(building.frame.origin)
	atlas.load_data(world_data.get("map"), homes)
	places.discoveries.load_data(world_data.get("places"))
	player.skills.load_data(body.get("skills"))
	player.knowledge.load_data(body.get("learned"), places.discoveries.read)
	var at: Variant = position_in(data)
	if at is Vector3:
		player.place_at(Vector3(at.x, at.y if world.is_underground(at) else maxf(at.y, world.height_at(at.x, at.z)), at.z), _number(body.get("facing"), 0.0))
	else:
		problems.append("the player's position was missing")
	buildings.focus_on(player.global_position)
	var look: Variant = body.get("look")
	if look is Array and (look as Array).size() == 2:
		player.camera_rig.yaw = _number(look[0], 0.0)
		player.camera_rig.pitch = clampf(_number(look[1], 0.0), -PlayerCamera.PITCH_LIMIT, PlayerCamera.PITCH_LIMIT)
	player.survival.load_data(_dictionary(body, "needs"))
	var items: Variant = body.get("inventory")
	problems.append_array(player.inventory.load_data(items if items is Array else [], catalogue))
	problems.append_array(player.equipment.load_data(body.get("worn"), catalogue))
	for stack in player.crafting.load_data(body.get("crafting")):
		player.actions.give(stack.item, stack.count, stack.durability)
	player.select_slot(int(_number(body.get("held_slot"), 0.0)))
	player.input.crouch_pressed = bool(body.get("crouching", false))
	return problems


## Where the player stands in saved data, or null.
static func position_in(data: Dictionary) -> Variant:
	var at: Variant = _dictionary(data, "player").get("at")
	if at is Array and (at as Array).size() == 3 and at.all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(part)):
		return Vector3(at[0], at[1], at[2])
	return null


static func _dictionary(from: Dictionary, key: String) -> Dictionary:
	var value: Variant = from.get(key)
	return value if value is Dictionary else {}


static func _number(value: Variant, fallback: float) -> float:
	return float(value) if (value is float or value is int) and is_finite(value) else fallback
