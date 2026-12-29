class_name DebugCommands
extends RefCounted
## Development commands, one line of text in and one answer out. They only use
## the same public functions as the game itself.

const HELP := "time 18:30 · weather rain · season winter · day_length 120 · give log 5 · spawn log 5 · empty · set hunger 40 · hurt 20 · heal · go X Z · go lake · find fir · find wetland · fire · build hut · sleep · regrow · animals · bring wolf 3 · map · info"

var _game: Game


func _init(game: Game) -> void:
	_game = game


func run(line: String) -> String:
	var words := line.strip_edges().to_lower().split(" ", false)
	if words.is_empty():
		return HELP
	var rest := words.slice(1)
	match words[0]:
		"help": return HELP
		"time": return _time(rest)
		"weather": return _weather(rest)
		"season": return _season(rest)
		"day_length": return _day_length(rest)
		"give": return _give(rest)
		"spawn": return _spawn(rest)
		"empty": return _empty()
		"set": return _set_need(rest)
		"hurt": return _hurt(rest)
		"heal": return _heal()
		"go": return _go(rest)
		"find": return _find(rest)
		"fire": return _fire()
		"build": return _build(rest)
		"sleep": return _sleep()
		"regrow": return _regrow()
		"animals": return _animals()
		"bring": return _bring(rest)
		"map": return _map()
		"info": return _info()
	return "There is no command '%s'. Try help." % words[0]


## Time only moves forward, so everything that grows stays consistent.
func _time(words: PackedStringArray) -> String:
	var parts := words[0].split(":") if words.size() == 1 else PackedStringArray()
	if parts.is_empty() or not parts[0].is_valid_int() or (parts.size() > 1 and not parts[1].is_valid_int()):
		return "Use: time 18:30"
	var minutes := parts[0].to_int() * 60 + (parts[1].to_int() if parts.size() > 1 else 0)
	if minutes < 0 or minutes >= 1440:
		return "Use a time between 0:00 and 23:59"
	var clock := _game.world.clock
	clock.advance_minutes(fposmod(minutes - clock.hour() * 60.0, 1440.0))
	return "It is now %s on day %d" % [clock.clock_text(), clock.day()]


## Holds one kind of weather until "weather off".
func _weather(words: PackedStringArray) -> String:
	var kinds: Dictionary[String, Array] = {
		"clear": [0.05, 0.0, 0.0, 0.0, 0.15], "cloudy": [0.55, 0.0, 0.0, 0.0, 0.35], "drizzle": [0.8, 0.2, 0.0, 0.1, 0.2], "rain": [0.95, 0.5, 0.0, 0.0, 0.4],
		"storm": [1.0, 0.95, 0.9, 0.0, 0.9], "fog": [0.5, 0.0, 0.0, 0.8, 0.05], "wind": [0.5, 0.0, 0.0, 0.0, 0.95],
	}
	var weather := _game.world.weather
	if words.size() == 1 and words[0] == "off":
		weather.forced = null
	elif words.size() == 1 and kinds.has(words[0]):
		var sky := SkyState.new()
		var numbers := kinds[words[0]]
		sky.cloud = numbers[0]
		sky.falling = numbers[1]
		sky.storm = numbers[2]
		sky.fog = numbers[3]
		sky.wind = numbers[4]
		sky.wind_angle = weather.now.wind_angle
		weather.forced = sky
	else:
		return "Use: weather %s off" % " ".join(PackedStringArray(kinds.keys()))
	weather.advance()
	return "%s, %d °C" % [weather.now.describe(_game.air_c), roundi(_game.air_c)]


## Goes on to the middle of the next such season.
func _season(words: PackedStringArray) -> String:
	var wanted := -1
	for i in Calendar.NAMES.size():
		if words.size() == 1 and Calendar.NAMES[i].to_lower() == words[0]:
			wanted = i
	if wanted < 0:
		return "Use: season spring, summer, autumn or winter"
	var clock := _game.world.clock
	var days := fposmod((wanted + 0.5) / 4.0 - clock.year(), 1.0) * clock.season_days * 4.0
	clock.advance_minutes(roundf(days) * WorldClock.MINUTES_PER_DAY)
	_game.world.weather.advance()
	return "%s, day %d" % [Calendar.NAMES[clock.season()], clock.day()]


func _day_length(words: PackedStringArray) -> String:
	if words.size() != 1 or not words[0].is_valid_float() or words[0].to_float() < 0.1:
		return "Use: day_length 120 (real minutes)"
	_game.world.clock.day_length_minutes = words[0].to_float()
	return "A day now takes %s real minutes" % words[0]


func _give(words: PackedStringArray) -> String:
	var item := _item(words)
	if item == null:
		return _item_help("give")
	var amount := _amount(words)
	var left := _game.player.inventory.add(item, amount)
	return "%d × %s added, %d did not fit" % [amount - left, item.display_name, left]


func _spawn(words: PackedStringArray) -> String:
	var item := _item(words)
	if item == null:
		return _item_help("spawn")
	var amount := mini(_amount(words), item.max_stack)
	var player := _game.player
	var ahead := player.global_position + Vector3(sin(player.facing()), 0.0, cos(player.facing())) * -1.2
	ahead.y = _game.world.height_at(ahead.x, ahead.z)
	_game.pickups.drop(ItemStack.new(item, amount), ahead)
	return "%d × %s on the ground" % [amount, item.display_name]


func _empty() -> String:
	var inventory := _game.player.inventory
	for slot in inventory.size():
		if inventory.stack_at(slot) != null:
			inventory.take(slot)
	return "The backpack is empty"


func _set_need(words: PackedStringArray) -> String:
	if words.size() != 2 or words[0] not in ["health", "hunger", "thirst", "stamina", "warmth", "rest"] or not words[1].is_valid_float():
		return "Use: set hunger 40 (health, hunger, thirst, stamina, warmth or rest)"
	var value := clampf(words[1].to_float(), 1.0 if words[0] == "health" else 0.0, SurvivalState.MAXIMUM)
	_game.player.survival.set(words[0], value)
	return "%s is now %d" % [words[0].capitalize(), roundi(value)]


func _hurt(words: PackedStringArray) -> String:
	if words.size() != 1 or not words[0].is_valid_float() or words[0].to_float() <= 0.0:
		return "Use: hurt 20"
	_game.player.survival.damage(words[0].to_float(), "You were hurt by a debug command")
	return "Health is now %d" % roundi(_game.player.survival.health)


func _heal() -> String:
	var body := _game.player.survival
	if body.is_dead:
		return "Too late"
	for need: String in ["health", "hunger", "thirst", "warmth", "rest", "stamina"]:
		body.set(need, SurvivalState.MAXIMUM)
	return "All needs are full"


func _go(words: PackedStringArray) -> String:
	var sampler := _game.world.sampler
	if words.size() == 1 and words[0] == "lake":
		return _move_to(sampler.lake_centre)
	if words.size() == 1 and words[0] == "start":
		return _move_to(Vector2(sampler.spawn_point.x, sampler.spawn_point.z))
	if words.size() == 2 and words[0].is_valid_float() and words[1].is_valid_float():
		return _move_to(Vector2(words[0].to_float(), words[1].to_float()))
	return "Use: go X Z, go lake or go start"


func _find(words: PackedStringArray) -> String:
	if words.size() == 1 and _game.world.sampler is IslandSampler:
		var island := _game.world.sampler as IslandSampler
		for biome in island.biomes:
			if biome.id == StringName(words[0]):
				var spot: Variant = island.nearest_place(biome, Vector2(_game.player.global_position.x, _game.player.global_position.z))
				return _move_to(spot) if spot is Vector2 else "This island has no %s" % biome.display_name
	var here := _game.player.global_position
	var best: PlacedResource
	for resource in _game.world.all_resources():
		if words.size() == 1 and resource.definition.id == StringName(words[0]) and not _game.world.is_harvested(resource) \
				and (best == null or here.distance_squared_to(resource.transform.origin) < here.distance_squared_to(best.transform.origin)):
			best = resource
	if best == null:
		return "None nearby. Use: find forest, grassland, wetland, mountains or snow, or find fir, alder, boulder, reeds and so on"
	var at := best.transform.origin
	return _move_to(Vector2(at.x + 1.6, at.z))


func _move_to(at: Vector2) -> String:
	var edge := _game.world.sampler.half_size - 12.0
	var spot := at.clamp(Vector2(-edge, -edge), Vector2(edge, edge))
	var world := _game.world
	var height := maxf(world.height_at(spot.x, spot.y) + 0.1, world.water_level_at(spot.x, spot.y) - 1.2)
	_game.player.place_at(Vector3(spot.x, height, spot.y), _game.player.facing())
	world.focus_on(_game.player.global_position)
	return "You are at %d, %d" % [roundi(spot.x), roundi(spot.y)]


func _fire() -> String:
	var station := _game.stations.place(load("res://data/stations/campfire.tres") as StationDefinition, _game.player.actions.placement_spot(), 0.0)
	station.state.fuel_minutes = 360.0
	station.state.light()
	return "A fire burns in front of you"


func _build(words: PackedStringArray) -> String:
	var kind := words[0] if words.size() == 1 else ""
	if kind not in ["hut", "stone_hut", "hall"]:
		return "Use: build hut, build stone_hut or build hall"
	var player := _game.player
	var building := Building.new(Vector3.ZERO, player.facing())
	if kind == "hall":
		Huts.hall(building, 300)
	else:
		Huts.hut(building, "stone_" if kind == "stone_hut" else "")
	# In front of the player, with its door towards them.
	var ahead := Basis(Vector3.UP, player.facing())
	var middle := player.global_position + ahead * Vector3(0.0, 0.0, -4.5 - BuildingGrid.CELL)
	var origin := middle - ahead * Vector3(BuildingGrid.CELL, 0.0, BuildingGrid.CELL)
	origin.y = -INF
	for placed in building.parts():
		if placed.part.on_ground:
			for i in 9:
				var spot := building.frame.basis * (placed.transform().origin + Vector3(i % 3 - 1.0, 0.0, floorf(i / 3.0) - 1.0) * BuildingGrid.CELL * 0.5) + origin * Vector3(1, 0, 1)
				origin.y = maxf(origin.y, _game.world.height_at(spot.x, spot.z) + 0.12)
	building.frame.origin = origin
	_game.buildings.add(building)
	_game.buildings.focus_on(player.global_position)
	return "%d parts were put up" % building.size()


func _sleep() -> String:
	return "You lie down" if _game.sleeper.begin(1.0) else _game.sleeper.problem()


func _regrow() -> String:
	_game.world.clock.advance_minutes(30 * 1440.0)
	_game.world.regrow()
	return "Thirty days went by. It is day %d." % _game.world.clock.day()


func _animals() -> String:
	var life := _game.wildlife
	var square := life.habitat.square_at(_game.player.global_position.x, _game.player.global_position.z)
	var words: PackedStringArray = []
	for i in life.habitat.species.size():
		words.append("%s %d here, %d in all" % [life.habitat.species[i].display_name, life.population.count(i, square), roundi(life.population.total(i))])
	return "%s · %d shown" % [" · ".join(words), life.animals.size()]


func _bring(words: PackedStringArray) -> String:
	if words.is_empty() or _game.wildlife.habitat.index_of(StringName(words[0])) < 0:
		return "Use: bring deer 3 (%s)" % ", ".join(_game.wildlife.habitat.species.map(func(kind: SpeciesDefinition) -> String: return String(kind.id)))
	var player := _game.player
	var ahead := player.global_position + Basis(Vector3.UP, player.facing()) * Vector3(0.0, 0.0, -14.0)
	var amount := clampi(_amount(words), 1, 12)
	_game.wildlife.summon(StringName(words[0]), ahead, amount)
	return "%d of them stand ahead of you" % amount


func _map() -> String:
	_game.atlas.explored.reveal(Vector2.ZERO, _game.world.sampler.half_size * 2.0)
	return "You know the whole land"


func _info() -> String:
	var at := _game.player.global_position
	return "Seed %d · %s at %d, %d, %d · %d frames per second · %d draw calls · %d MB" % [Session.world_seed, _game.world.sampler.region_name(at.x, at.z), roundi(at.x), roundi(at.y), roundi(at.z),
		Engine.get_frames_per_second(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), OS.get_static_memory_usage() / 1048576]


func _item(words: PackedStringArray) -> ItemDefinition:
	return Session.catalogue.find(StringName(words[0])) if not words.is_empty() and Session.catalogue.has(StringName(words[0])) else null


func _amount(words: PackedStringArray) -> int:
	return clampi(words[1].to_int(), 1, 999) if words.size() > 1 else 1


func _item_help(command: String) -> String:
	return "Use: %s ITEM AMOUNT, with one of %s" % [command, ", ".join(Session.catalogue.ids())]
