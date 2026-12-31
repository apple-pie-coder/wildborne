class_name Guide
extends Node
## Teaches the game while it is played. It watches what the player does, ticks off the
## steps of GuideBook and knows what is missing for the next one. It never blocks anything:
## steps count in any order, and each can be skipped.

signal changed
signal step_done(step: Dictionary)
signal chapter_done(chapter: Dictionary)

const LOOK_SECONDS := 0.4
const SEEK_SECONDS := 1.5
const SEEK_M := 130.0
const WATER_SEEK_M := 160.0
## The nearest land where a plant grows is looked for this far out, some spots at a time.
const LAND_SEEK_M := 2400.0
const LAND_STEP_M := 50.0
## The sea is further away and wider: it is looked for in steps this many times as long.
const SEA_STEPS := 2.0
const SPOTS_AT_ONCE := 160
const WALKED_M := 5.0
const TURNED := 0.8

## Steps that were done or skipped.
var finished: Dictionary[StringName, bool] = {}
## Index of the chapter that is followed, or -1 when all are done.
var chapter: int = 0
## Where the next thing is that the step needs. Null when it is unknown or needs no showing.
var target: Variant = null
var target_name: String = ""

var _game: Game
var _player: Player
var _deeds: Dictionary[StringName, bool] = {}
var _look_wait: float = 0.0
var _seek_wait: float = 0.0
var _last_place: Vector3
var _last_yaw: float
var _walked: float = 0.0
var _turned: float = 0.0
## Plant to the nearest place of the land it grows in, or null while it is looked for.
var _lands: Dictionary[StringName, Variant] = {}
var _land_ring: int = 0


## Call once the player stands in the world.
func setup(game: Game) -> void:
	_game = game
	_player = game.player
	_last_place = _player.global_position
	_last_yaw = _player.camera_rig.yaw
	_listen()
	if finished.is_empty() and Settings.read(&"knows_controls"):
		_finish_chapter(0)
	_choose_chapter()
	changed.emit()


func is_wanted() -> bool:
	return Settings.read(&"show_guide") and chapter >= 0


func current_chapter() -> Dictionary:
	return GuideBook.CHAPTERS[chapter] if chapter >= 0 else {}


## The first step of the chapter that is not done yet. Empty when none is left.
func current_step() -> Dictionary:
	if chapter < 0:
		return {}
	for step: Dictionary in GuideBook.CHAPTERS[chapter]["steps"]:
		if not finished.has(step["id"]):
			return step
	return {}


func done_in(index: int) -> int:
	var count := 0
	for step: Dictionary in GuideBook.CHAPTERS[index]["steps"]:
		count += int(finished.has(step["id"]))
	return count


func follow(index: int) -> void:
	chapter = clampi(index, 0, GuideBook.CHAPTERS.size() - 1)
	if not current_step().is_empty():
		Settings.write(&"show_guide", true)
	_choose_chapter()
	_seek_wait = 0.0
	target = null
	changed.emit()


func skip_step() -> void:
	var step := current_step()
	if not step.is_empty():
		_tick_off(step, true)


## Remembers that something was done, for this step or a later one.
func note(deed: StringName) -> void:
	if not _deeds.has(deed):
		_deeds[deed] = true
		_look_wait = 0.0


func see_screen(screen: GameUI.Screen) -> void:
	match screen:
		GameUI.Screen.INVENTORY:
			note(&"saw_pack")
		GameUI.Screen.CRAFTING:
			note(&"saw_crafting")
		GameUI.Screen.MAP:
			note(&"saw_map")
		GameUI.Screen.JOURNAL:
			note(&"saw_journal")


## What a step still asks for: item id to how many are needed. Crafting a stack too many is
## nobody's duty, so parts that stand already are not counted.
func needs(step: Dictionary) -> Dictionary[StringName, int]:
	var wanted: Dictionary[StringName, int] = {}
	if step.has("make"):
		var recipe := recipe_for(step["make"])
		if recipe != null:
			wanted.assign(recipe.ingredients)
	for id: StringName in step.get("need", {}):
		wanted[id] = step["need"][id]
	for id: StringName in step.get("parts", {}):
		var part := _game.buildings.find_part(id)
		var missing := maxi(int(step["parts"][id]) - _built(String(_group_of(id))), 0)
		if part != null:
			for item in part.cost:
				wanted[item] = wanted.get(item, 0) + part.cost[item] * missing
	return wanted


## What to do about the first thing that is missing: {"item", "missing", "recipe", "source"}.
## Follows recipes down to what lies around. Empty when nothing is missing.
func next_lack(step: Dictionary) -> Dictionary:
	var wanted := needs(step)
	for id in wanted:
		var lack := _lack_of(id, wanted[id], 0)
		if not lack.is_empty():
			return lack
	return {}


func recipe_for(item: StringName) -> RecipeDefinition:
	var best: RecipeDefinition
	for recipe in Session.recipes.all():
		if recipe.main_result() == item and (best == null or recipe.order < best.order):
			best = recipe
	return best


## The words of GuideBook: did:X has happened, has:ITEM[:N] in the pack, can:ITEM has all that
## it is made from, stands:STATION,
## built:KIND:N counts parts of all houses, lit a fire burns, sound_room the player is in one.
func is_true(word: String) -> bool:
	var parts := word.split(":", true, 1)
	var rest := parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"did":
			return _deeds.has(StringName(rest))
		"has":
			var item := rest.split(":")
			return _player.inventory.count_of(StringName(item[0])) >= (int(item[1]) if item.size() > 1 else 1)
		"can":
			var recipe := recipe_for(StringName(rest))
			return recipe != null and recipe.ingredients.keys().all(func(id: StringName) -> bool: return _player.inventory.count_of(id) >= recipe.ingredients[id])
		"stands":
			return _game.stations.all().any(func(station: Station) -> bool: return station.state.definition.id == StringName(rest) or station.state.definition.works_as == StringName(rest))
		"built":
			var kind := rest.split(":")
			return _built(kind[0]) >= int(kind[1])
		"lit":
			return _game.stations.all().any(func(station: Station) -> bool: return station.state.is_lit and station.state.definition.heats())
		"sound_room":
			return _game.buildings.room_at(_player.global_position).value() > 0.75
	push_error("The guide does not know '%s'" % word)
	return false


func has_done(deed: StringName) -> bool:
	return _deeds.has(deed)


func to_data() -> Dictionary:
	return {"finished": finished.keys().map(func(id: StringName) -> String: return String(id)), "deeds": _deeds.keys().map(func(id: StringName) -> String: return String(id)), "chapter": chapter}


func load_data(data: Variant) -> void:
	finished.clear()
	_deeds.clear()
	chapter = 0
	if not data is Dictionary:
		return
	for pair: Array in [["finished", finished], ["deeds", _deeds]]:
		if data.get(pair[0]) is Array:
			for id: Variant in data[pair[0]]:
				(pair[1] as Dictionary)[StringName(str(id))] = true
	var followed: Variant = data.get("chapter")
	if followed is float or followed is int:
		chapter = clampi(int(followed), -1, GuideBook.CHAPTERS.size() - 1)


func _process(delta: float) -> void:
	if _game == null or not _game.is_running:
		return
	_watch_body()
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = LOOK_SECONDS
		_look_closely()
		look()
	_seek_wait -= delta
	if _seek_wait <= 0.0:
		_seek_wait = SEEK_SECONDS
		_seek()


## Ticks off whatever is done by now, also in the chapters that are not followed.
func look() -> void:
	for one in GuideBook.CHAPTERS:
		for step: Dictionary in one["steps"]:
			if not finished.has(step["id"]) and (step["done"] as Array).any(is_true):
				_tick_off(step, false)


func _tick_off(step: Dictionary, is_skipped: bool) -> void:
	var is_current: bool = step["id"] == current_step().get("id", &"")
	finished[step["id"]] = true
	if is_current and not is_skipped:
		step_done.emit(step)
	if is_current and current_step().is_empty():
		chapter_done.emit(GuideBook.CHAPTERS[chapter])
		if chapter == 0:
			Settings.write(&"knows_controls", true)
		_choose_chapter()
	target = null
	_seek_wait = 0.0
	changed.emit()


func _finish_chapter(index: int) -> void:
	for step: Dictionary in GuideBook.CHAPTERS[index]["steps"]:
		finished[step["id"]] = true


## Goes on with the chapter that is open, else with the first one that is not done.
func _choose_chapter() -> void:
	if chapter >= 0 and not current_step().is_empty():
		return
	chapter = -1
	for i in GuideBook.CHAPTERS.size():
		if done_in(i) < (GuideBook.CHAPTERS[i]["steps"] as Array).size():
			chapter = i
			return


func _listen() -> void:
	var actions := _player.actions
	actions.drank.connect(note.bind(&"drank"))
	_game.buildings.mended.connect(func(_placed: PlacedPart, _at: Vector3) -> void: note(&"mended_house"))
	actions.collected.connect(func(item: ItemDefinition, _count: int) -> void:
		note(&"gathered")
		note(StringName("got:" + item.id)))
	actions.item_used.connect(func(item: ItemDefinition) -> void:
		if item.restores_hunger > 0.0:
			note(&"ate"))
	actions.station_placed.connect(func(station: Station) -> void: note(StringName("placed:" + station.state.definition.id)))
	actions.carcass_cut.connect(func(_carcass: Animal, is_done: bool) -> void:
		if is_done:
			note(&"butchered"))
	actions.gardened.connect(func(what: StringName, _crop: CropDefinition) -> void: note(what))
	_player.crafting.finished.connect(_note_made)
	_player.sites.finished.connect(func(recipe: RecipeDefinition, station: Station) -> void:
		_note_made(recipe)
		note(StringName("placed:" + station.state.definition.id)))
	_game.stations.work_finished.connect(func(station: Station, recipe: RecipeDefinition) -> void:
		_note_made(recipe)
		if station.state.definition.burns:
			note(&"cooked"))
	_game.buildings.taken_down.connect(func(_fallen: Array[PlacedPart], _at: Vector3) -> void: note(&"took_down"))
	_game.stations.packed_up.connect(func(_kind: StationDefinition) -> void: note(&"took_down"))
	actions.searched.connect(func(_placed: PlacedFind, _is_empty: bool) -> void: note(&"searched"))
	_game.places.place_found.connect(func(place: Place) -> void:
		note(&"found_place")
		note(StringName("found:" + place.definition.id)))
	_player.diver.dived.connect(func(_at: Vector3) -> void: note(&"dived"))
	actions.resource_finished.connect(func(_resource: PlacedResource) -> void:
		if _player.diver.is_under:
			note(&"dived_up_something"))
	actions.trap_emptied.connect(func(trap: Station) -> void:
		if trap.state.definition.spans_water:
			note(&"hauled_net"))
	actions.ice_hit.connect(func(_at: Vector3, is_through: bool) -> void:
		if is_through:
			note(&"cut_ice"))
	_game.places.page_read.connect(func(_page: JournalPage, _about: Place) -> void: note(&"read_page"))
	_player.guard.raised.connect(func() -> void: note(&"raised_guard"))
	_player.guard.dodged.connect(func(_way: Vector3) -> void: note(&"dodged"))
	_player.guard.met.connect(func(bite: Bite) -> void:
		if bite.answer == Bite.Answer.BLOCKED or bite.answer == Bite.Answer.TURNED:
			note(&"blocked"))
	_player.digger.dug.connect(func(_at: Vector3, _moved: Vector2) -> void: note(&"levelled"))
	actions.mended.connect(func(_item: ItemDefinition) -> void: note(&"mended"))
	_player.sailor.dipped.connect(func(_at: Vector3) -> void: note(&"paddled"))
	_player.climbed_out.connect(func(_at: Vector3) -> void: note(&"climbed_out"))
	_player.sailor.put_paddle_away.connect(func(raft: Raft) -> void:
		if _game.stations.tie_up(raft):
			note(&"moored"))
	actions.grass_cut.connect(func(_at: Vector3) -> void: note(&"cut_grass"))
	_game.livestock.gained.connect(func(_animal: KeptAnimal, is_born: bool) -> void:
		if not is_born:
			note(&"won_over"))
	_game.livestock.harvested.connect(func(_animal: KeptAnimal, _product: AnimalProduct) -> void: note(&"harvested"))
	_player.rider.mounted.connect(func(_animal: Animal) -> void: note(&"rode"))
	_player.angler.caught.connect(func(_kind: SpeciesDefinition) -> void: note(&"fished"))
	_game.wildlife.died.connect(func(_animal: Animal, by_person: bool) -> void:
		if by_person:
			note(&"killed"))
	_game.sleeper.ended.connect(func(_reason: String) -> void:
		if _game.sleeper.hours_slept() > 1.0:
			note(&"slept")
			if _game.buildings.room_at(_player.global_position).value() > 0.5:
				note(&"slept_inside"))


func _note_made(recipe: RecipeDefinition) -> void:
	for id in recipe.results:
		note(StringName("made:" + id))


func _watch_body() -> void:
	var moved := _player.global_position.distance_to(_last_place)
	_last_place = _player.global_position
	# A leap across the land is a journey, not a walk.
	if moved < 1.0:
		_walked += moved
	_turned += absf(angle_difference(_last_yaw, _player.camera_rig.yaw))
	_last_yaw = _player.camera_rig.yaw
	if _walked > WALKED_M:
		note(&"walked")
	if _turned > TURNED:
		note(&"looked")


## What takes longer to find out, so not in every frame.
func _look_closely() -> void:
	if not _deeds.has(&"in_cave"):
		var cave := _game.world.places.cave_at(_player.global_position)
		if cave != null and cave.daylight(_player.global_position + Vector3.UP) < 0.75:
			note(&"in_cave")
	if _player.is_crouching and not _deeds.has(&"read_tracks") and _game.wildlife.trails.near(_player.global_position, 9.0) > 0:
		note(&"read_tracks")
	if not _deeds.has(&"fenced") and _game.livestock.own().any(_game.livestock.is_safe):
		note(&"fenced")
	if not _deeds.has(&"named") and _game.stations.all().any(func(station: Station) -> bool: return not station.state.label.is_empty()):
		note(&"named")
	if not _deeds.has(&"lit") and is_true("lit"):
		note(&"lit")


## Kinds of parts that serve the same end count together.
static func _group_of(part: StringName) -> StringName:
	match part:
		&"foundation", &"stone_foundation":
			return &"ground"
		&"wall", &"window_wall", &"stone_wall", &"stone_window_wall":
			return &"walls"
		&"doorway", &"stone_doorway":
			return &"doorway"
		&"gable", &"stone_gable":
			return &"gable"
	return part


## The most parts of a kind that one house has.
func _built(kind: String) -> int:
	var most := 0
	for building in _game.buildings.buildings:
		var count := 0
		for placed in building.parts():
			count += int(String(_group_of(placed.part.id)) == kind)
		most = maxi(most, count)
	return most


func _lack_of(id: StringName, amount: int, depth: int) -> Dictionary:
	var missing := amount - _player.inventory.count_of(id)
	if missing <= 0:
		return {}
	if GuideBook.SOURCES.has(id) or depth > 3:
		return {"item": id, "missing": missing, "recipe": null, "source": GuideBook.SOURCES.get(id, [])}
	var recipe := recipe_for(id)
	if recipe == null:
		return {"item": id, "missing": missing, "recipe": null, "source": []}
	var times := ceili(float(missing) / recipe.results[id])
	for part in recipe.ingredients:
		var deeper := _lack_of(part, recipe.ingredients[part] * times, depth + 1)
		if not deeper.is_empty():
			return deeper
	return {"item": id, "missing": missing, "recipe": recipe, "source": []}


func _seek() -> void:
	var before: Variant = target
	target = null
	target_name = ""
	var step := current_step()
	if not step.is_empty() and is_wanted():
		var lack := next_lack(step)
		if not lack.is_empty():
			_seek_any(lack["source"])
		elif step.has("seek"):
			var what: String = step["seek"]
			if what.begins_with("station:"):
				_seek_station(StringName(what.trim_prefix("station:")))
			elif what.begins_with("place:"):
				_seek_place(what.trim_prefix("place:").split(","))
			elif what.begins_with("animal:"):
				_seek_animal(what.trim_prefix("animal:").split(","))
			elif what.begins_with("find:"):
				_seek_find(PlaceFind.Kind.PAGE if what == "find:page" else PlaceFind.Kind.CONTAINER)
			elif what == "resource":
				_seek_any([&"loose_stone", &"fallen_branch", &"berry_bush", &"nettles"])
			else:
				_seek_any([StringName(what)])
	if (target == null) != (before == null):
		changed.emit()


func _seek_any(kinds: Array) -> void:
	if kinds.has(&"water"):
		_seek_water()
		return
	var at := _player.global_position
	var nearest := INF
	if kinds.is_empty():
		return
	for reach: float in [35.0, SEEK_M]:
		for resource in _game.world.harvestable_near(at, reach):
			var gap := resource.transform.origin.distance_squared_to(at)
			if gap < nearest and resource.definition.id in kinds and not resource.definition.is_bare_in(_game.world.clock.season()):
				nearest = gap
				target = resource.focus_point()
				target_name = resource.definition.display_name
		if target != null:
			return
	for kind: StringName in kinds:
		if _seek_land(kind):
			return


## Points to the land where something grows when none of it is near. Looks in rings around
## the player, a few spots each time, so that nothing stutters. Returns whether it knows.
func _seek_land(kind: StringName) -> bool:
	var sampler := _game.world.sampler
	var plant := load("res://data/resources/%s.tres" % kind) as ResourceDefinition
	var lowland := plant.max_above_water
	var depth: float = -plant.min_height if plant.is_under_water() else 0.3
	var here := Vector2(_player.global_position.x, _player.global_position.z)
	if _lands.get(kind) is Vector3:
		target = _lands[kind]
		target_name = sampler.region_name(target.x, target.z)
		# Seen from there it was not enough. Look again from here.
		if here.distance_to(Vector2(target.x, target.z)) < LAND_STEP_M:
			_lands.erase(kind)
			target = null
		return target != null
	if not _lands.has(kind):
		_lands.clear()
		_lands[kind] = null
		_land_ring = 0
	var left := SPOTS_AT_ONCE
	var stride := LAND_STEP_M * (SEA_STEPS if plant.only_in_the_sea else 1.0)
	var furthest := LAND_SEEK_M * (SEA_STEPS if plant.only_in_the_sea else 1.0)
	while left > 0 and _land_ring * stride < furthest:
		_land_ring += 1
		var spots := ceili(TAU * _land_ring)
		left -= spots
		for i in spots:
			var at := here + Vector2.from_angle(i * TAU / spots) * _land_ring * stride
			if not sampler.is_inside(at.x, at.y):
				continue
			var land := sampler.sample(at.x, at.y)
			if land.x < land.y - depth or land.x - land.z > lowland or (plant.only_in_the_sea and not sampler.is_salt_water(at.x, at.y)) or (plant.only_in_fresh_water and sampler.is_salt_water(at.x, at.y)):
				continue
			var biome := sampler.biome_at(at.x, at.y)
			if biome != null and biome.resource_chances.get(kind, 0.0) >= 0.3:
				_lands[kind] = Vector3(at.x, land.x, at.y)
				return _seek_land(kind)
	if _land_ring * stride >= furthest:
		_land_ring = 0
	return false


## The nearest place of some kinds. One that was found already will do if there is no other.
func _seek_place(kinds: PackedStringArray) -> void:
	var at := Vector2(_player.global_position.x, _player.global_position.z)
	var nearest := INF
	for place in _game.world.places.places:
		var gap := place.at().distance_to(at) + (5000.0 if _game.places.discoveries.has_found(place) else 0.0)
		if kinds.has(String(place.definition.id)) and gap < nearest:
			nearest = gap
			target = place.frame.origin + Vector3.UP
			target_name = place.definition.display_name


## The nearest one that can be seen, or else the nearest land where many of them live.
func _seek_animal(kinds: PackedStringArray) -> void:
	var at := _player.global_position
	var nearest := INF
	for animal in _game.wildlife.animals:
		var gap := animal.global_position.distance_to(at)
		if kinds.has(String(animal.kind.id)) and not animal.is_dead() and (animal.kept == null or not animal.kept.is_own) and gap < minf(nearest, 90.0):
			nearest = gap
			target = animal.global_position + Vector3.UP
			target_name = animal.kind.display_name
	if target != null:
		return
	var habitat := _game.wildlife.habitat
	for kind in kinds:
		var index := habitat.index_of(StringName(kind))
		for square in _game.wildlife.population.numbers[index].size():
			var corner := habitat.corner_of(square) + Vector2.ONE * Habitat.SQUARE * 0.5
			var gap := corner.distance_to(Vector2(at.x, at.z)) + 1.0
			if gap > Habitat.SQUARE * 0.35 and _game.wildlife.population.numbers[index][square] > 4.0 and gap < nearest:
				nearest = gap
				target = Vector3(corner.x, _game.world.height_at(corner.x, corner.y) + 1.0, corner.y)
				target_name = "%s country" % habitat.species[index].display_name


func _seek_find(kind: PlaceFind.Kind) -> void:
	var at := _player.global_position
	var nearest := INF
	for place in _game.world.places.places:
		if place.definition.cave != null or place.frame.origin.distance_to(at) > nearest + 20.0:
			continue
		for placed in _game.places.finds_at(place):
			var gap := placed.focus_point().distance_to(at)
			if placed.find.kind == kind and gap < nearest and _game.places.is_there(placed):
				nearest = gap
				target = placed.focus_point()
				target_name = placed.find.title


func _seek_station(kind: StringName) -> void:
	var nearest := INF
	for station in _game.stations.all():
		var gap := station.global_position.distance_to(_player.global_position)
		if station.state.definition.work_kind() == kind and gap < nearest:
			nearest = gap
			target = station.focus_point()
			target_name = station.title()


func _seek_water() -> void:
	var at := _player.global_position
	var step := 3.0
	var reach := 1.5
	while reach < WATER_SEEK_M:
		for i in 14:
			var way := Vector2.from_angle(i * TAU / 14.0 + reach) * reach
			var x := at.x + way.x
			var z := at.z + way.y
			if _game.world.water_depth(x, z) > 0.12 and not _game.world.sampler.is_salt_water(x, z):
				target = Vector3(x, _game.world.water_level_at(x, z), z)
				target_name = "Water"
				return
		reach += step
		step *= 1.12
