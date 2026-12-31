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
			"generator": world.sampler.version, "minutes": world.clock.total_minutes, "ahead": world.clock.ahead_minutes, "season_days": world.clock.season_days, "weather": world.weather.to_data(), "changes": world.changes.to_data(), "earth": world.earth.to_data(), "pickups": pickups.to_data(),
			"stations": stations.to_data(), "buildings": buildings.to_data(), "weathered": buildings.weathering.hour, "wildlife": wildlife.to_data(), "map": atlas.to_data(), "places": places.discoveries.to_data(),
			"livestock": wildlife.livestock.to_data() if wildlife.livestock != null else [], "meadow": world.meadow.to_data(), "ice": world.ice.to_data(),
		},
		"player": {
			"at": [at.x, at.y, at.z], "facing": player.facing(),
			"look": [player.camera_rig.yaw, player.camera_rig.pitch], "crouching": player.is_crouching,
			"held_slot": player.held_slot, "needs": player.survival.to_data(), "inventory": player.inventory.to_data(),
			"worn": player.equipment.to_data(), "crafting": player.crafting.to_data(),
			"guide": facts.get("guide", {}), "notes": facts.get("notes", ""), "skills": player.skills.to_data(), "learned": player.knowledge.to_data(),
			"looks": facts.get("looks", {}),
		},
	}


## Before the land is there: where it was dug, and which places stay away because something was
## built there.
static func make_room(data: Dictionary, world: GameWorld) -> void:
	var world_data := Saved.table(data, "world")
	world.earth.load_data(world_data.get("earth"))
	world.earth.now = Saved.number(world_data, "minutes", 0.0, 0.0, WorldClock.LATEST) + Saved.number(world_data, "ahead", 0.0, 0.0, WorldClock.LATEST)
	var places := Saved.table(world_data, "places")
	if not places.has("closed"):
		var spots := Discoveries.built_spots(world_data)
		if position_in(data) is Vector3:
			spots.append(Vector2(position_in(data).x, position_in(data).z))
		places.merge(Discoveries.make_room(spots, world.places))
		world_data["places"] = places
	elif places.has("known"):
		var spots := Discoveries.built_spots(world_data)
		if position_in(data) is Vector3:
			spots.append(Vector2(position_in(data).x, position_in(data).z))
		var closed: Array = places["closed"] if places["closed"] is Array else []
		closed.append_array(Discoveries.make_room(spots, world.places, Saved.whole(places, "known"))["closed"])
		places["closed"] = closed
	world.places.close(places["closed"] if places["closed"] is Array else [])
	world.kept_free = Discoveries.spots_in(places.get("free"))


## World time and changes must be in place before the player is.
static func apply(data: Dictionary, world: GameWorld, player: Player, pickups: PickupField, stations: StationField, buildings: BuildingField, wildlife: Wildlife, atlas: Atlas, places: PlaceField, catalogue: ItemCatalogue) -> PackedStringArray:
	var problems: PackedStringArray = []
	var world_data := Saved.table(data, "world")
	world.clock.total_minutes = Saved.number(world_data, "minutes", WorldClock.FIRST_MORNING, 0.0, WorldClock.LATEST)
	world.clock.ahead_minutes = Saved.number(world_data, "ahead", 0.0, 0.0, WorldClock.LATEST)
	world.weather.load_data(world_data.get("weather"))
	world.ice.load_data(world_data.get("ice"))
	world.show_season()
	world.changes.load_data(Saved.table(world_data, "changes"))
	world.apply_changes()
	# Floors come first, because other things stand on them.
	var refunds := buildings.load_data(world_data.get("buildings"))
	buildings.weathering.load_data(world_data.get("weathered"))
	pickups.load_data(world_data.get("pickups"), catalogue)
	for loose in stations.load_data(world_data.get("stations"), catalogue):
		pickups.drop(loose["stack"], loose["at"] + Vector3(0.0, 0.0, 0.9))
	for refund in refunds:
		for id: StringName in refund["paid"]:
			if catalogue.has(id) and refund["paid"][id] > 0:
				pickups.drop_all(catalogue.find(id), refund["paid"][id], refund["at"])
	var body := Saved.table(data, "player")
	wildlife.load_data(world_data.get("wildlife"))
	if wildlife.livestock != null:
		problems.append_array(wildlife.livestock.load_data(world_data.get("livestock"), catalogue))
	world.meadow.load_data(world_data.get("meadow"))
	var homes := PackedVector3Array()
	for building in buildings.buildings:
		homes.append(building.frame.origin)
	atlas.load_data(world_data.get("map"), homes)
	places.discoveries.load_data(world_data.get("places"))
	player.skills.load_data(body.get("skills"))
	player.knowledge.load_data(body.get("learned"), places.discoveries.read)
	var at: Variant = position_in(data)
	if at is Vector3:
		at = _aboard(at, world_data, stations)
		player.place_at(Vector3(at.x, at.y if world.is_underground(at) else maxf(at.y, world.height_at(at.x, at.z)), at.z), Saved.number(body, "facing"))
	else:
		problems.append("the player's position was missing")
	buildings.focus_on(player.global_position)
	var look := Saved.numbers(body.get("look"), 2)
	if not look.is_empty():
		player.camera_rig.yaw = wrapf(look[0], -PI, PI)
		player.camera_rig.pitch = clampf(look[1], -PlayerCamera.PITCH_LIMIT, PlayerCamera.PITCH_LIMIT)
	player.survival.load_data(Saved.table(body, "needs"))
	var items: Variant = body.get("inventory")
	problems.append_array(player.inventory.load_data(items if items is Array else [], catalogue))
	problems.append_array(player.equipment.load_data(body.get("worn"), catalogue))
	for stack in player.crafting.load_data(body.get("crafting")):
		player.actions.give(stack.item, stack.count, stack.durability)
	player.select_slot(Saved.whole(body, "held_slot"))
	player.input.crouch_pressed = Saved.flag(body, "crouching")
	return problems


## Whoever stood on a raft that had to be moved stands on it again.
static func _aboard(at: Vector3, world_data: Dictionary, stations: StationField) -> Vector3:
	var saved: Variant = world_data.get("stations")
	for entry: Variant in saved if saved is Array else []:
		var was: Variant = Saved.point(entry.get("at")) if entry is Dictionary else null
		if was == null or Vector2(was.x - at.x, was.z - at.z).length() > Raft.SIZE.y * 0.6 or absf(was.y - at.y) > 1.0:
			continue
		var nearest: Raft = null
		for raft in stations.rafts():
			if raft.state.definition.id == Saved.name(entry, "kind") and (nearest == null or raft.global_position.distance_to(was) < nearest.global_position.distance_to(was)):
				nearest = raft
		if nearest != null and nearest.global_position.distance_to(was) > 1.0:
			return at + nearest.global_position - (was as Vector3)
	return at


## Where the player stands in saved data, or null.
static func position_in(data: Dictionary) -> Variant:
	return Saved.point(Saved.table(data, "player").get("at"))
