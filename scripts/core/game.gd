class_name Game
extends Node
## One running game: builds the world, puts the player in it, keeps time and
## decides when to save. Menus and HUD are told what happens through signals.

signal ready_to_play
signal saved(problem: String)
signal region_entered(title: String)
signal notified(text: String)
## The player stands somewhere else now. `reason` says why the journey ended.
signal journey_ended(reason: String)

## Closer to the edge of a fire than this burns. Standing beside it and leaning on it does not.
## Characters the player can write into the journal.
const NOTES_LENGTH := 12000
const BURN_REACH := 0.12
const BURN_HEIGHT := 1.6
const BURN_EVERY := 0.6
const BURN_DAMAGE := 6.0
## How well one sleeps without any bed.
const GROUND_COMFORT := 0.35
const TIRED := 28.0
const AUTOSAVE_SECONDS := 300.0
## How long the player has to stay before a region counts as entered.
const REGION_SECONDS := 2.0
## This close to a followed mark one has reached it.
const ARRIVED_M := 7.0
const START_ITEMS: Dictionary[StringName, int] = {&"worn_hatchet": 1, &"dried_meat": 3, &"bandage": 2}

@export var world: GameWorld
@export var player: Player
@export var pickups: PickupField
@export var stations: StationField
@export var buildings: BuildingField
@export var wildlife: Wildlife
@export var missiles: MissileField
@export var traps: TrapKeeper
@export var sleeper: Sleeper
@export var atlas: Atlas
@export var traveller: Traveller
@export var effects: WorldEffects
@export var ambience: Ambience
@export var day_night: DayNight
@export var grass: GrassField
@export var places: PlaceField

## The animals that belong to the player.
var livestock := Livestock.new()

## What the player wrote into the journal.
var notes: String = ""
var is_running: bool = false
## Teaches the game while it is played.
var guide := Guide.new()
var larder: Larder
var weather_view := WeatherView.new()
var storms := Storms.new()
var played_seconds: float = 0.0
## Air temperature where the player is, and what it feels like.
var air_c: float = 10.0
var felt_c: float = 10.0
## Rain that gets through roof, crowns and clothes, 0 to 1.
var rain_on_skin: float = 0.0

var _autosave_wait: float = AUTOSAVE_SECONDS
var _focus_wait: float = 0.0
var _burn_wait: float = 0.0
var _said_tired: bool = false
## What the player sleeps on, or nothing.
var _bed: Station
var music := Music.new()
var ice_field := IceField.new()
var under_water := UnderWater.new()
var water_lights := WaterLights.new()
## How much of the player's room has a roof.
var _roofed: float = 0.0
var _region: String = ""
var _region_seconds: float = 0.0


func _ready() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	guide.name = "Guide"
	add_child(guide)
	add_child(SmoothKeeper.new())
	weather_view.name = "WeatherView"
	add_child(weather_view)
	GraphicsQuality.apply(world)
	world.clock.season_days = Session.season_days
	await world.build(Session.world_seed, Session.generator, GameSnapshot.position_in(Session.pending), func(built: GameWorld) -> void: GameSnapshot.make_room(Session.pending, built))
	pickups.world = world
	pickups.buildings = buildings
	grass.world = world
	buildings.setup(world)
	places.setup(world)
	stations.setup(world, Session.recipes, buildings)
	await wildlife.setup(world, buildings, stations)
	wildlife.viewer = player.camera_rig.camera
	livestock.name = "Livestock"
	add_child(livestock)
	livestock.setup(world, wildlife, stations, buildings, pickups)
	world.meadow.setup(world)
	player.wildlife = wildlife
	missiles.world = world
	missiles.pickups = pickups
	missiles.wildlife = wildlife
	traps.setup(stations, wildlife)
	player.actions.pickups = pickups
	player.actions.stations = stations
	player.actions.buildings = buildings
	player.actions.wildlife = wildlife
	player.actions.places = places
	player.actions.livestock = livestock
	player.actions.meadow = world.meadow
	player.setup(world, Session.rules())
	ice_field.name = "IceField"
	add_child(ice_field)
	ice_field.setup(world, player)
	player.ice_field = ice_field
	under_water.name = "UnderWater"
	add_child(under_water)
	under_water.setup(world, player, day_night)
	water_lights.name = "WaterLights"
	water_lights.is_shut_in = buildings.hides_light_at
	add_child(water_lights)
	player.builder.setup(player, buildings, stations, pickups)
	player.digger.setup(player, buildings, stations)
	player.sites.setup(player, stations)
	player.weapons.setup(player, missiles, wildlife)
	player.angler.setup(player, wildlife)
	sleeper.setup(player.survival, world.clock)
	atlas.setup(world)
	traveller.setup(player, atlas, wildlife)
	larder = Larder.new(world, player, stations, pickups)
	if Session.pending.is_empty():
		_start_fresh()
	else:
		_resume(Session.pending)
		Session.pending = {}
	weather_view.setup(world, buildings, day_night)
	weather_view.thundered.connect(ambience.play_thunder)
	storms.name = "Storms"
	add_child(storms)
	storms.setup(self)
	storms.notified.connect(notified.emit)
	ambience.world = world
	ambience.listener = player
	add_child(music)
	_connect_feedback()
	apply_settings()
	Settings.changed.connect(apply_settings)
	_follow_cheats()
	Session.cheats.changed.connect(_follow_cheats)
	_set_the_stage(player.global_position)
	weather_view.show_weather(player.global_position, 0.0)
	day_night.show_sky(world.clock, world.weather.now)
	grass.update_around(player.global_position, true)
	world.cover.changed.connect(grass.replant)
	world.mown.changed.connect(grass.replant)
	world.ground_changed.connect(_on_ground_changed)
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	_feel_climate()
	_be_noticed()
	_region = world.sampler.region_name(player.global_position.x, player.global_position.z)
	atlas.look_from(player.global_position, player.skills.sight(&"exploring"))
	is_running = true
	guide.setup(self)
	guide.look()
	ready_to_play.emit()
	# Takes a few seconds in the background, once for every world.
	if DisplayServer.get_name() != "headless":
		atlas.survey.begin()


func _process(delta: float) -> void:
	if not is_running:
		return
	played_seconds += delta
	var hours := 0.0
	var lived := world.clock.lived_minutes()
	if sleeper.is_asleep:
		hours = sleeper.hours(delta)
		world.clock.advance_minutes(hours * 60.0)
	elif traveller.is_travelling:
		hours = traveller.hours(delta) * WorldClock.RATE
		_be_noticed()
		world.clock.advance_lived(hours / WorldClock.RATE * 60.0)
	else:
		hours = world.clock.advance(delta)
	lived = (world.clock.lived_minutes() - lived) / 60.0
	world.weather.advance()
	stations.advance()
	buildings.weathering.advance()
	larder.advance()
	player.survival.advance_needs(hours, _exertion(), felt_c, rain_on_skin, lived)
	player.equipment.pass_time(hours, _exertion(), world.weather.now.falling * (1.0 - _roofed), player.survival.rules.clothes_factor)
	if sleeper.is_asleep:
		_feel_climate()
		sleeper.watch(hours)
	elif traveller.is_travelling:
		_feel_climate()
		atlas.look_from(_whereabouts(), player.skills.sight(&"exploring"))
		traveller.watch(lived)
	player.sites.advance(lived * 60.0)
	if player.can_work():
		player.crafting.advance(lived * 60.0, player.inventory, player.inventory)
	var gone_out := player.burn_light(hours * 60.0, world.weather.now.falling * (1.0 - maxf(_roofed, 1.0 - day_night.sky_reach)))
	if gone_out != null:
		notified.emit("Your %s has burned out" % gone_out.display_name.to_lower())
	day_night.indoors = move_toward(day_night.indoors, _roofed, delta * 0.7)
	var eye := player.camera_rig.camera.global_position
	var cave := world.places.cave_at(eye)
	day_night.sky_reach = move_toward(day_night.sky_reach, cave.daylight(eye) if cave != null else 1.0, delta * 1.2)
	weather_view.is_under_water = under_water.is_lens_under
	weather_view.show_weather(player.camera_rig.global_position, delta)
	under_water.look(delta)
	ambience.is_under_water = player.diver.is_under
	ambience.roofed = _roofed
	ambience.depth = 1.0 - day_night.sky_reach
	ambience.danger = wildlife.danger_at(player.global_position)
	music.hour = world.clock.sun_hour()
	music.depth = ambience.depth
	music.is_by_water = ambience.is_by_water()
	music.threat = wildlife.threat()
	music.is_hushed = sleeper.is_asleep or traveller.is_travelling or player.survival.is_dead
	day_night.show_sky(world.clock, world.weather.now)
	grass.update_around(player.global_position)
	if not traveller.is_travelling:
		PlayerPresence.follow(player, wildlife.presence, delta)
		wildlife.advance(delta)
		livestock.advance(delta)
		player.rider.sit(delta)
	_focus_wait -= delta
	if _focus_wait <= 0.0 and not traveller.is_travelling:
		_focus_wait = 0.25
		world.focus_on(player.global_position, true)
		places.focus_on(player.global_position, true)
		buildings.focus_on(player.global_position)
		if not world.is_underground(player.global_position):
			_watch_region(0.25)
		music.biome = world.sampler.biome_id(player.global_position.x, player.global_position.z)
		_feel_climate()
		_be_noticed()
		atlas.look_from(player.global_position, player.skills.sight(&"exploring"))
		places.look_around(player.global_position)
		_watch_for_arrival()
	_watch_flames(delta)
	_watch_tiredness()
	_autosave_wait -= delta
	if _autosave_wait <= 0.0 and is_safe_to_save():
		save_game()


func apply_settings() -> void:
	GraphicsQuality.apply(world)
	player.camera_rig.base_fov = Settings.read(&"field_of_view")
	player.camera_rig.is_calm = Settings.read(&"calm_camera")
	player.camera_rig.goes_inside = Settings.read(&"own_eyes")
	player.camera_rig.sensitivity = Settings.read(&"sensitivity")
	player.camera_rig.invert_y = Settings.read(&"invert_y")


## Not while dying, falling or swimming: loading there would be unfair.
func is_safe_to_save() -> bool:
	return is_running and not player.survival.is_dead and player.mode == PlayerMovement.Mode.GROUND and not sleeper.is_asleep and not traveller.is_travelling


## Lies down until morning, or until something is wrong.
func fall_asleep(station: Station) -> bool:
	_bed = station
	return is_running and sleeper.begin(station.state.definition.comfort if station != null else GROUND_COMFORT)


## Why nobody can lie down on the ground here, or nothing.
func ground_problem() -> String:
	var at := player.global_position
	if not is_running or player.survival.is_dead or sleeper.is_asleep or traveller.is_travelling:
		return "Not now"
	if world.water_depth_around(at) > 0.05 and at.y < world.water_level_around(at) + 0.03:
		return "You cannot lie down in the water"
	if not player.is_on_floor():
		return "You need firm ground to lie down"
	return ""


## Another difficulty counts from now on, for everything that follows.
func change_rules(rules_id: String, tuning: Dictionary[StringName, float]) -> void:
	Session.rules_id = rules_id
	Session.tuning = tuning.duplicate()
	player.take_rules(Session.rules())
	_weather_the_houses()


func _weather_the_houses() -> void:
	buildings.weathering.factor = player.survival.rules.weathering_factor
	stations.storm_factor = player.survival.rules.weathering_factor


## What the player typed into the console, or switched off again.
func _follow_cheats() -> void:
	var cheats := Session.cheats
	player.take_rules(Session.rules())
	cheats.soothe(player.survival)
	_weather_the_houses()
	player.can_fly = cheats.is_on(&"fly")
	world.clock.is_stopped = cheats.is_on(&"stoptime")
	day_night.is_always_day = cheats.is_on(&"daylight")


## Returns an empty string on success, otherwise what went wrong.
func save_game(slot: int = Session.slot) -> String:
	if not is_running or player.survival.is_dead or traveller.is_travelling:
		return "The game cannot be saved right now"
	var data := GameSnapshot.capture(world, player, pickups, stations, buildings, wildlife, atlas, places, {
		"name": Session.world_name, "rules": Session.rules_id, "tuning": Session.tuning, "cheats": Session.cheats.to_data(), "played_seconds": played_seconds, "guide": guide.to_data(), "notes": notes, "looks": player.looks.to_data()})
	var problem := Session.store.write(slot, data)
	if problem.is_empty():
		Session.slot = slot
	_autosave_wait = AUTOSAVE_SECONDS if problem.is_empty() else 30.0
	saved.emit(problem)
	return problem


func _start_fresh() -> void:
	var at := world.sampler.spawn_point
	var to_lake := world.sampler.lake_centre - Vector2(at.x, at.z)
	# The first thing a new player sees is the lake.
	var yaw := atan2(-to_lake.x, -to_lake.y) + 0.35
	player.place_at(Vector3(at.x, world.height_at(at.x, at.z) + 0.05, at.z), yaw)
	player.camera_rig.yaw = yaw
	for id in START_ITEMS:
		player.inventory.add(Session.catalogue.find(id), START_ITEMS[id])


func _resume(data: Dictionary) -> void:
	for problem in GameSnapshot.apply(data, world, player, pickups, stations, buildings, wildlife, atlas, places, Session.catalogue):
		push_warning("Loading: " + problem)
	traps.show_catches()
	larder.remember_time()
	guide.load_data((data.get("player") as Dictionary).get("guide") if data.get("player") is Dictionary else null)
	var written: Variant = data["player"].get("notes") if data.get("player") is Dictionary else null
	notes = (written as String).left(NOTES_LENGTH) if written is String else ""
	var summary: Variant = data.get("summary")
	if summary is Dictionary:
		played_seconds = Saved.number(summary, "played_seconds", 0.0, 0.0)


## Everything solid around a point is there on return.
func _set_the_stage(at: Vector3) -> void:
	world.focus_on(at)
	buildings.focus_on(at)
	places.focus_on(at)
	ice_field.rebuild(at)


## Marks the place where the player stands.
func mark_here() -> void:
	var marker := atlas.markers.add(Vector2(player.global_position.x, player.global_position.z))
	notified.emit("There is no room for more markers" if marker == null else "%s is on your map" % marker.title)


func _exertion() -> SurvivalState.Exertion:
	if sleeper.is_asleep:
		return SurvivalState.Exertion.SLEEPING
	return SurvivalState.Exertion.WALKING if traveller.is_travelling else player.exertion


## The player, or the place on the way while travelling.
func _whereabouts() -> Vector3:
	if not traveller.is_travelling:
		return player.global_position
	var at := traveller.place()
	return Vector3(at.x, world.surface_height_at(at.x, at.y), at.y)


func _watch_for_arrival() -> void:
	var goal := atlas.markers.followed
	if goal != null and goal.at.distance_to(Vector2(player.global_position.x, player.global_position.z)) < ARRIVED_M:
		atlas.markers.followed = null
		notified.emit("You reach %s" % goal.title)


## The journey is over, at its goal or before. Only now does the body follow.
func _on_journey_ended(reason: String, _has_arrived: bool) -> void:
	var way := traveller.place()
	var yaw := player.facing()
	if traveller.route.size() > 1:
		var last := traveller.route[-1] - traveller.route[-2]
		yaw = atan2(-last.x, -last.y)
	_set_the_stage(Vector3(way.x, world.height_at(way.x, way.y), way.y))
	player.place_at(Traveller.standing_place(way, world, buildings) + Vector3.UP * 0.05, yaw)
	player.camera_rig.yaw = yaw
	grass.update_around(player.global_position, true)
	wildlife.presence.is_travelling = false
	PlayerPresence.follow(player, wildlife.presence, 0.0)
	wildlife.start_afresh()
	livestock.gather()
	_feel_climate()
	_be_noticed()
	_region = world.sampler.region_name(player.global_position.x, player.global_position.z)
	_watch_for_arrival()
	# Saved a moment later, once the feet stand on the ground.
	_autosave_wait = minf(_autosave_wait, 1.0)
	journey_ended.emit(reason)


func _feel_climate() -> void:
	var at := _whereabouts()
	air_c = world.weather.air_c(at)
	var is_bare := buildings.part_below(at) != null or stations.raft_under(at) != null
	player.snow_depth = 0.0 if is_bare else world.weather.ground.snow_at(world.weather.warmth_of(at))
	var room := buildings.room_at(at) if not traveller.is_travelling else Shelter.new()
	var cave := world.places.cave_at(at) if not traveller.is_travelling else null
	# An open porch is as bright as the open air.
	_roofed = room.cover * smoothstep(0.35, 0.8, room.closed) if cave == null else 0.0
	ambience.indoors = room.cover * smoothstep(0.6, 1.0, room.closed) if cave == null else 0.0
	if cave != null:
		air_c = lerpf(Climate.CAVE_C, air_c, cave.daylight(at))
		player.snow_depth *= float(not world.is_underground(at))
	felt_c = Climate.felt_c(air_c, player.equipment.insulation_c(), player.survival.wetness, stations.heat_at(at, room), room.value(), world.weather.now.wind * (1.0 - room.cover))
	# Crowns hold back some of it. Dry snow hardly wets.
	var falling := world.weather.now.rain_at(air_c) + world.weather.now.snow_at(air_c) * 0.25
	rain_on_skin = falling * (1.0 - room.cover) * player.equipment.rain_share() * (1.0 - 0.45 * world.sampler.cover(at.x, at.z, at.y).r) if falling > 0.0 else 0.0


func _be_noticed() -> void:
	PlayerPresence.follow(player, wildlife.presence, 0.0)
	PlayerPresence.judge(player, wildlife.presence, buildings.room_at(player.global_position), DayNight.daylight(world.clock.sun_hour()))
	if traveller.is_travelling:
		wildlife.presence.is_travelling = true
		wildlife.presence.is_sheltered = false
		wildlife.presence.at = _whereabouts()


func _watch_tiredness() -> void:
	if player.survival.rest > TIRED * 1.5:
		_said_tired = false
	elif player.survival.rest < TIRED and not _said_tired and not sleeper.is_asleep:
		_said_tired = true
		notified.emit("You are tired. Press %s to lie down and sleep" % InputActions.prompt(&"lie_down", false))


## A burning fire hurts whoever gets into it.
func _watch_flames(delta: float) -> void:
	_burn_wait -= delta
	if player.survival.is_dead or traveller.is_travelling:
		return
	var at := player.global_position
	for station in stations.near(at, BURN_HEIGHT):
		if not station.state.definition.burns or station.state.definition.hangs_on_wall:
			continue
		var away := Vector2(at.x - station.global_position.x, at.z - station.global_position.z)
		var gap := away.length()
		if _burn_wait <= 0.0 and station.state.is_lit and gap < station.state.definition.collider_radius + BURN_REACH:
			_burn_wait = BURN_EVERY
			player.survival.damage(BURN_DAMAGE * player.survival.rules.bite_factor, "You burned in your own fire")
			Sounds.play_flat(&"hurt", -2.0)
			player.voice.say(&"hurt")
			notified.emit("The fire burns you")
			return


func _watch_region(passed: float) -> void:
	var here := world.sampler.region_name(player.global_position.x, player.global_position.z)
	_region_seconds = 0.0 if here == _region else _region_seconds + passed
	if _region_seconds >= REGION_SECONDS:
		_region = here
		_region_seconds = 0.0
		region_entered.emit(here)


## Everything that lies or stands on dug ground goes up and down with it.
func _on_ground_changed(area: Rect2) -> void:
	grass.replant(area)
	var middle := area.get_center()
	pickups.settle_around(Vector3(middle.x, player.global_position.y, middle.y), area.size.length() * 0.5 + 4.0, Earthwork.MOST)
	var at := player.global_position
	var ground := world.height_at(at.x, at.z)
	if ground > at.y and ground < at.y + 1.0 and not world.is_underground(at):
		player.global_position.y = ground + 0.01


func _connect_feedback() -> void:
	var actions := player.actions
	actions.resource_hit.connect(func(resource: PlacedResource) -> void:
		Sounds.play_at(resource.definition.sound, resource.focus_point())
		effects.show_hit(resource, player.global_position))
	actions.resource_finished.connect(func(resource: PlacedResource) -> void:
		if resource.definition.finish_sound != &"":
			Sounds.play_at(resource.definition.finish_sound, resource.focus_point(), 3.0)
		if resource.definition.falls_over:
			effects.fell(resource, player.global_position))
	actions.picked_up.connect(func() -> void: Sounds.play_flat(&"pickup"))
	actions.drank.connect(func() -> void: Sounds.play_flat(&"drink"))
	actions.swung.connect(func() -> void: Sounds.play_flat(&"swing"))
	actions.tool_broke.connect(func(_item: ItemDefinition) -> void: Sounds.play_flat(&"tool_break"))
	actions.item_used.connect(func(item: ItemDefinition) -> void:
		if item.use_sound != &"":
			Sounds.play_flat(item.use_sound))
	actions.station_placed.connect(func(station: Station) -> void:
		station.assemble()
		Sounds.play_at(&"place", station.global_position))
	actions.door_used.connect(func(door: PlacedPart, at: Vector3, wait: float) -> void:
		var sound := &"shutter" if door.part.is_shutter else (&"door_open" if door.is_open else &"door_close")
		if door.is_barred:
			get_tree().create_timer(wait + DoorLeaf.REACH_SECONDS + DoorLeaf.SHUT_SECONDS + 0.16, false, true).timeout.connect(func() -> void: Sounds.play_at(&"door_bar", at))
		# With the door, not with the hand.
		get_tree().create_timer(wait + DoorLeaf.REACH_SECONDS, false, true).timeout.connect(func() -> void: Sounds.play_at(sound, at)))
	buildings.built.connect(func(placed: PlacedPart, at: Vector3) -> void:
		Sounds.play_at(placed.part.sound, at)
		_feel_climate())
	buildings.mended.connect(func(placed: PlacedPart, at: Vector3) -> void:
		Sounds.play_at(placed.part.sound, at)
		_feel_climate())
	buildings.taken_down.connect(func(fallen: Array[PlacedPart], at: Vector3) -> void:
		Sounds.play_at(&"take_down" if fallen.size() < 3 else &"collapse", at)
		_feel_climate())
	player.digger.dug.connect(func(at: Vector3, _moved: Vector2) -> void:
		Sounds.play_at(&"dig", at)
		effects.show_soil(at)
		wildlife.trails.wipe(at, Levelling.REACH))
	sleeper.began.connect(func() -> void:
		player.lie_down(_bed)
		wildlife.start_afresh())
	sleeper.ended.connect(func(_reason: String) -> void:
		player.get_up()
		# A night is long. Losing it to a crash would hurt.
		if is_safe_to_save():
			save_game())
	traveller.began.connect(func(_marker: MapMarker) -> void:
		player.sailor.stop()
		player.sites.leave()
		player.actions.cancel()
		player.weapons.cancel()
		player.angler.stop()
		wildlife.start_afresh())
	traveller.ended.connect(_on_journey_ended)
	places.page_read.connect(func(page: JournalPage, _about: Place) -> void:
		Sounds.play_flat(&"paper")
		player.knowledge.learn(page.teaches))
	places.viewed.connect(func(place: Place) -> void: atlas.explored.reveal(place.at(), place.definition.view * player.skills.sight(&"exploring")))
	actions.searched.connect(func(placed: PlacedFind, is_empty: bool) -> void:
		Sounds.play_at(&"search", placed.focus_point())
		if is_empty:
			notified.emit("There is nothing in it"))
	player.sites.knocked.connect(func(site: BuildSite, material: StringName) -> void:
		Sounds.play_at(BuildSite.SOUNDS.get(material, &"build"), site.nearest_to(player.global_position) + Vector3.UP * 0.4, -3.0))
	player.sites.finished.connect(func(_recipe: RecipeDefinition, station: Station) -> void:
		Sounds.play_at(&"craft_done", station.global_position)
		notified.emit("The %s is finished" % station.state.definition.display_name.to_lower())
		_feel_climate())
	Practice.follow(self)
	player.equipment.changed.connect(func() -> void: Sounds.play_flat(&"cloth"))
	player.actions.resource_hit.connect(func(resource: PlacedResource) -> void:
		if resource.definition.animation in Voice.HEAVY:
			player.equipment.wear_down(ItemDefinition.WearSlot.HANDS, Equipment.HOURS_PER_BLOW * player.survival.rules.clothes_factor))
	player.equipment.worn_thin.connect(func(item: ItemDefinition) -> void: notified.emit("Your %s wears thin and does less. Mend it in your pack" % item.display_name.to_lower()))
	player.equipment.worn_out.connect(func(item: ItemDefinition) -> void: notified.emit("Your %s: nothing but rags" % item.display_name.to_lower()))
	player.crafting.finished.connect(func(_recipe: RecipeDefinition) -> void: Sounds.play_flat(&"craft_done", -4.0))
	player.crafting.tool_broke.connect(func(item: ItemDefinition) -> void: actions.tool_broke.emit(item))
	stations.work_finished.connect(func(station: Station, recipe: RecipeDefinition) -> void:
		Sounds.play_at(&"craft_done", station.global_position)
		if station.global_position.distance_to(player.global_position) < 30.0:
			notified.emit("%s is ready" % Session.recipes.picture_item(recipe).display_name))
	stations.went_out.connect(func(station: Station) -> void:
		if station.global_position.distance_to(player.global_position) < 60.0:
			notified.emit("The %s has burned down" % station.state.definition.display_name.to_lower() if station.state.definition.hangs_on_wall else "The fire has gone out"))
	stations.food_at_risk.connect(func(station: Station) -> void:
		if station.global_position.distance_to(player.global_position) < 40.0:
			notified.emit("Something smells scorched. Take the food off the fire"))
	stations.food_burnt.connect(func(station: Station) -> void:
		Sounds.play_at(&"extinguish", station.global_position, -6.0)
		if station.global_position.distance_to(player.global_position) < 60.0:
			notified.emit("The food on the fire has burned"))
	wildlife.door_pushed.connect(func(at: Vector3, is_barred: bool, is_first: bool) -> void:
		Sounds.play_at(&"door_scratch", at)
		if is_first and not player.survival.is_dead:
			notified.emit("Something scratches at the door. The bar holds" if is_barred else "Something scratches at the door. It is not barred"))
	buildings.door_forced.connect(func(_door: PlacedPart, at: Vector3) -> void:
		Sounds.play_at(&"door_open", at)
		notified.emit("The door has been pushed open"))
	player.actions.light_tended.connect(func(station: Station, what: StringName) -> void:
		Sounds.play_at(&"extinguish" if what == &"out" else &"ignite", station.global_position, -4.0 if what == &"out" else 0.0))
	player.actions.mended.connect(func(item: ItemDefinition) -> void:
		Sounds.play_flat(&"mend")
		notified.emit("Your %s is mended" % item.display_name.to_lower()))
	stations.rained_out.connect(func(station: Station) -> void:
		Sounds.play_at(&"extinguish", station.global_position)
		if station.global_position.distance_to(player.global_position) < 60.0:
			notified.emit("The rain has put out the fire"))
	var stomach := {&"last": SurvivalState.Stomach.WELL}
	player.survival.stomach_changed.connect(func(feeling: SurvivalState.Stomach) -> void:
		if feeling == SurvivalState.Stomach.UNEASY:
			notified.emit("Your stomach turns. Boil the water, or drink from a well or a barrel")
		elif feeling == SurvivalState.Stomach.ILL:
			notified.emit("You are ill. Rest and drink clean water. Nettle tea helps")
		elif stomach[&"last"] == SurvivalState.Stomach.ILL:
			notified.emit("Your stomach is well again")
		stomach[&"last"] = feeling)
	player.survival.injury_changed.connect(_on_injury)
	larder.spoiled.connect(func(item: ItemDefinition, _count: int) -> void: notified.emit("Your %s has gone bad" % item.display_name.to_lower()))
	_connect_wildlife()
	_connect_livestock()
	player.animator.footstep.connect(_on_footstep)
	player.entered_water.connect(func() -> void: Sounds.play_at(&"splash", player.global_position))
	player.diver.dived.connect(func(at: Vector3) -> void:
		Sounds.play_at(&"dive", at)
		effects.show_splash(at + Vector3.UP * PlayerDiver.FLOATS_AT))
	player.diver.surfaced.connect(func(at: Vector3, is_gasping: bool) -> void:
		if not is_gasping:
			Sounds.play_at(&"surface", at)
		elif not player.voice.say(&"gasp"):
			Sounds.play_at(&"gasp", at)
		effects.show_splash(Vector3(at.x, world.water_level_around(at), at.z)))
	player.diver.runs_low.connect(func() -> void:
		notified.emit("You are running out of air. Press %s to go up" % InputActions.prompt(&"jump", false)))
	ice_field.cracked.connect(func(at: Vector3, strain: float) -> void:
		Sounds.play_at(&"ice_crack", at, lerpf(-8.0, 2.0, strain))
		if strain > 0.05:
			notified.emit("The ice is cracking under you. Get off it"))
	world.clock.hour_passed.connect(func(_day: int, _hour: int) -> void: pickups.settle_on_water())
	ice_field.broke.connect(func(at: Vector3) -> void:
		Sounds.play_at(&"ice_break", at)
		effects.show_splash(at)
		notified.emit("The ice breaks. Climb out at the edge, and get warm"))
	player.actions.ice_hit.connect(func(at: Vector3, is_through: bool) -> void:
		Sounds.play_at(&"ice_hit", at)
		effects.show_ice(at)
		if is_through:
			Sounds.play_at(&"ice_break", at, -9.0)
			effects.show_splash(at))
	player.actions.trap_emptied.connect(func(trap: Station) -> void:
		if trap.state.definition.spans_water:
			Sounds.play_at(&"net_haul", trap.global_position)
			effects.show_splash(trap.global_position))
	player.climbed_out.connect(func(at: Vector3) -> void: Sounds.play_at(&"climb_out", at, -4.0))
	player.sailor.dipped.connect(func(at: Vector3) -> void:
		Sounds.play_at(&"paddle", at, -5.0)
		effects.show_splash(at))
	player.sailor.bumped.connect(func(at: Vector3) -> void: Sounds.play_at(&"raft_bump", at))
	player.sailor.put_paddle_away.connect(func(raft: Raft) -> void:
		var is_tied := stations.tie_up(raft)
		Sounds.play_at(&"cloth" if is_tied else &"float_splash", raft.global_position)
		notified.emit("You tie the raft to the jetty" if is_tied else "You drop the anchor stone"))
	player.landed.connect(func(impact: float) -> void:
		if impact > 3.0:
			Sounds.play_at(&"land", player.global_position, clampf(impact - 9.0, -8.0, 3.0))
		if player.survival.rules.fall_damage(impact) > 0.0:
			Sounds.play_flat(&"hurt"))


func _connect_livestock() -> void:
	livestock.notified.connect(func(text: String) -> void: notified.emit(text.left(1).to_upper() + text.substr(1)))
	livestock.called.connect(func(sound: StringName, at: Vector3, volume_db: float) -> void: Sounds.play_at(sound, at, volume_db))
	livestock.fed.connect(func(animal: KeptAnimal, counts: bool) -> void:
		player.skills.practise(&"farming", 1.0)
		if counts and not animal.is_own:
			notified.emit("The %s trusts you a little more" % animal.title().to_lower()))
	livestock.gained.connect(func(animal: KeptAnimal, is_born: bool) -> void:
		if not is_born:
			Sounds.play_flat(&"craft_done", -4.0)
			notified.emit("%s trusts you now. This %s is yours" % [animal.display_name(), animal.title().to_lower()]))
	livestock.harvested.connect(func(animal: KeptAnimal, product: AnimalProduct) -> void: Sounds.play_at(product.sound, animal.at + Vector3.UP * 0.5))
	player.actions.grass_cut.connect(func(at: Vector3) -> void:
		Sounds.play_at(&"shears", at, -3.0)
		wildlife.trails.wipe(at, 1.0))
	player.rider.mounted.connect(func(animal: Animal) -> void: Sounds.play_at(&"horse_snort", animal.global_position + Vector3.UP * 1.4, -6.0))
	player.rider.is_blown.connect(func() -> void:
		Sounds.play_at(&"horse_snort", player.global_position)
		notified.emit("%s is out of breath" % player.rider.animal.kept.display_name()))
	traveller.began.connect(func(_marker: MapMarker) -> void: player.rider.stop())


func _connect_wildlife() -> void:
	var noise := func(reach: float) -> void: PlayerPresence.make_noise(wildlife.presence, reach)
	player.actions.ice_hit.connect(func(_at: Vector3, _is_through: bool) -> void: noise.call(45.0))
	player.actions.resource_hit.connect(func(resource: PlacedResource) -> void: noise.call(16.0 if resource.definition.required_tool == &"" else 55.0))
	player.actions.resource_finished.connect(func(resource: PlacedResource) -> void:
		if resource.definition.falls_over:
			noise.call(90.0))
	buildings.built.connect(func(_placed: PlacedPart, _at: Vector3) -> void: noise.call(45.0))
	buildings.mended.connect(func(_placed: PlacedPart, _at: Vector3) -> void: noise.call(45.0))
	wildlife.called.connect(func(sound: StringName, at: Vector3, volume_db: float) -> void: Sounds.play_at(sound, at, volume_db))
	wildlife.person_bitten.connect(_on_bitten)
	wildlife.sleeper_found.connect(func(kind: SpeciesDefinition) -> void: sleeper.end("Something moves in the dark: %s" % kind.display_name.to_lower()))
	wildlife.traveller_met.connect(func(kind: SpeciesDefinition) -> void:
		traveller.end("Something moves in the dark: %s" % kind.display_name.to_lower(), false)
		wildlife.meet_hunters(kind))
	missiles.hit_animal.connect(func(_animal: Animal, _zone: StringName, at: Vector3, _has_killed: bool) -> void: _on_wound(at))
	missiles.hit_something.connect(func(at: Vector3) -> void: Sounds.play_at(&"arrow_stick", at, -4.0))
	player.weapons.struck.connect(func(_animal: Animal, at: Vector3, _has_killed: bool) -> void: _on_wound(at))
	player.weapons.shot.connect(func(_item: ItemDefinition) -> void:
		Sounds.play_flat(&"bow_shot")
		noise.call(20.0))
	player.weapons.thrown.connect(func(_item: ItemDefinition) -> void: Sounds.play_flat(&"swing"))
	player.weapons.notified.connect(notified.emit)
	player.guard.notified.connect(notified.emit)
	player.guard.dodged.connect(func(_way: Vector3) -> void: Sounds.play_at(&"dodge", player.global_position))
	player.guard.raised.connect(func() -> void: Sounds.play_flat(&"cloth", -10.0))
	player.weapons.aim_changed.connect(func() -> void:
		if player.weapons.is_aiming() and player.held_stack() != null and player.held_stack().item.shoots != &"":
			Sounds.play_flat(&"bow_draw", -8.0))
	player.actions.carcass_cut.connect(func(_carcass: Animal, _is_done: bool) -> void: Sounds.play_flat(&"butcher", -4.0))
	player.angler.notified.connect(notified.emit)
	player.angler.cast_out.connect(func() -> void: Sounds.play_flat(&"cast", -4.0))
	player.angler.landed_in_water.connect(func(at: Vector3) -> void: Sounds.play_at(&"float_splash", at))
	player.angler.bitten.connect(func(at: Vector3) -> void: Sounds.play_at(&"fish_bite", at, 4.0))
	player.angler.caught.connect(func(kind: SpeciesDefinition) -> void: notified.emit("You caught a %s" % kind.display_name.to_lower()))
	traps.caught.connect(func(station: Station, _kind: SpeciesDefinition) -> void: Sounds.play_at(&"trap_snap", station.global_position))


func _on_wound(at: Vector3) -> void:
	Sounds.play_at(&"arrow_hit", at)
	effects.show_wound(at)


func _on_bitten(bite: Bite) -> void:
	if player.survival.is_dead:
		return
	player.guard.meet(bite)
	var cause := "You were killed by a %s" % bite.kind.display_name.to_lower()
	var chest := player.global_position + Vector3.UP * 1.1
	var is_met := bite.answer == Bite.Answer.MET or bite.answer == Bite.Answer.BROKEN
	player.animator.feel_blow(player.global_position - bite.from, 1.0 if is_met else 0.35)
	if bite.answer == Bite.Answer.TURNED:
		Sounds.play_at(&"guard_turn", chest)
		return
	Sounds.play_at(&"guard_hit", chest) if not is_met else Sounds.play_flat(&"hurt")
	if not is_met:
		# Teeth in wood or hide leave no wound.
		player.survival.damage(bite.harm, cause)
		return
	player.weapons.cancel()
	player.angler.stop()
	if sleeper.is_asleep:
		sleeper.end("Pain wakes you")
	player.equipment.take_blow(bite.harm, player.survival.rules.clothes_factor)
	player.survival.be_bitten(bite.harm, cause)
	player.voice.say(&"hurt")


func _on_injury(injury: Injury) -> void:
	if injury.is_healed():
		notified.emit("Your ankle is well again" if injury.kind == Injury.Kind.SPRAIN else "Your wound has healed")
	elif injury.is_treated:
		return
	elif injury.kind == Injury.Kind.WOUND:
		notified.emit("You are bleeding. Use a bandage")
	elif injury.kind == Injury.Kind.INFECTION:
		notified.emit("Your wound is infected. A nettle poultice helps")
	else:
		notified.emit("You sprained your ankle. Two sticks and a cord make a splint")


func _on_footstep() -> void:
	var at := player.global_position
	var wading := at.y < world.water_level_around(at) - 0.06
	var base := buildings.part_below(at)
	var surface := base.part.step_sound if base != null else StringName("step_%s" % ("water" if wading else String(TerrainSampler.SURFACE_NAMES[world.surface_at(at.x, at.z)])))
	if stations.raft_under(at) != null:
		surface = &"step_wood"
	elif base == null and not wading and world.places.cave_at(at) != null:
		surface = &"step_stone"
	elif base == null and not wading and player.snow_depth > 0.10:
		surface = &"step_snow"
	elif ice_field.under_feet > 0.0:
		surface = &"step_stone"
	var loudness := -13.0 if player.is_crouching else (-3.0 if player.exertion == SurvivalState.Exertion.SPRINTING else -7.0)
	Sounds.play_at(surface, at, loudness)
