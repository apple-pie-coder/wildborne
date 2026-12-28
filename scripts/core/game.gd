class_name Game
extends Node
## One running game: builds the world, puts the player in it, keeps time and
## decides when to save. Menus and HUD are told what happens through signals.

signal ready_to_play
signal saved(problem: String)
signal region_entered(title: String)
signal notified(text: String)

const AUTOSAVE_SECONDS := 300.0
## How long the player has to stay before a region counts as entered.
const REGION_SECONDS := 2.0
const START_ITEMS: Dictionary[StringName, int] = {&"worn_hatchet": 1, &"dried_meat": 3, &"bandage": 2}

@export var world: GameWorld
@export var player: Player
@export var pickups: PickupField
@export var stations: StationField
@export var buildings: BuildingField
@export var sleeper: Sleeper
@export var effects: WorldEffects
@export var ambience: Ambience
@export var day_night: DayNight
@export var grass: GrassField

var is_running: bool = false
var played_seconds: float = 0.0
## Air temperature where the player is, and what it feels like.
var air_c: float = 10.0
var felt_c: float = 10.0

var _autosave_wait: float = AUTOSAVE_SECONDS
var _focus_wait: float = 0.0
## How much of the player's room has a roof.
var _roofed: float = 0.0
var _region: String = ""
var _region_seconds: float = 0.0


func _ready() -> void:
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.visible = false
	GraphicsQuality.apply(Settings.read(&"quality"), world)
	await world.build(Session.world_seed, Session.generator, GameSnapshot.position_in(Session.pending))
	pickups.world = world
	pickups.buildings = buildings
	grass.world = world
	buildings.setup(world)
	stations.setup(world, Session.recipes, buildings)
	player.actions.pickups = pickups
	player.actions.stations = stations
	player.actions.buildings = buildings
	player.setup(world, Session.rules())
	player.builder.setup(player, buildings, stations, pickups)
	sleeper.setup(player.survival, world.clock)
	if Session.pending.is_empty():
		_start_fresh()
	else:
		_resume(Session.pending)
		Session.pending = {}
	ambience.world = world
	ambience.listener = player
	_connect_feedback()
	apply_settings()
	Settings.changed.connect(apply_settings)
	world.focus_on(player.global_position)
	buildings.focus_on(player.global_position)
	day_night.show_time(world.clock.hour())
	grass.update_around(player.global_position, true)
	world.cover.changed.connect(grass.replant)
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	_feel_climate()
	_region = world.sampler.region_name(player.global_position.x, player.global_position.z)
	is_running = true
	ready_to_play.emit()


func _process(delta: float) -> void:
	if not is_running:
		return
	played_seconds += delta
	var hours := 0.0
	if sleeper.is_asleep:
		hours = sleeper.hours(delta)
		world.clock.advance_minutes(hours * 60.0)
	else:
		hours = world.clock.advance(delta)
	stations.advance()
	player.survival.advance_needs(hours, SurvivalState.Exertion.SLEEPING if sleeper.is_asleep else player.exertion, felt_c)
	if sleeper.is_asleep:
		_feel_climate()
		sleeper.watch(hours)
	if player.can_work():
		player.crafting.advance(hours * 60.0, player.inventory, player.inventory)
	if player.burn_light(hours * 60.0):
		notified.emit("Your torch has burned out")
	day_night.indoors = move_toward(day_night.indoors, _roofed, delta * 0.7)
	day_night.show_time(world.clock.hour())
	grass.update_around(player.global_position)
	_focus_wait -= delta
	if _focus_wait <= 0.0:
		_focus_wait = 0.25
		world.focus_on(player.global_position, true)
		buildings.focus_on(player.global_position)
		_watch_region(0.25)
		_feel_climate()
	_autosave_wait -= delta
	if _autosave_wait <= 0.0 and is_safe_to_save():
		save_game()


func apply_settings() -> void:
	GraphicsQuality.apply(Settings.read(&"quality"), world)
	player.camera_rig.base_fov = Settings.read(&"field_of_view")
	player.camera_rig.sensitivity = Settings.read(&"sensitivity")
	player.camera_rig.invert_y = Settings.read(&"invert_y")


## Not while dying, falling or swimming: loading there would be unfair.
func is_safe_to_save() -> bool:
	return is_running and not player.survival.is_dead and player.mode == PlayerMovement.Mode.GROUND and not sleeper.is_asleep


## Lies down until morning, or until something is wrong.
func fall_asleep(station: Station) -> bool:
	return is_running and sleeper.begin(station.state.definition.comfort)


## Returns an empty string on success, otherwise what went wrong.
func save_game(slot: int = Session.slot) -> String:
	if not is_running or player.survival.is_dead:
		return "The game cannot be saved right now"
	var data := GameSnapshot.capture(world, player, pickups, stations, buildings, {
		"name": Session.world_name, "rules": Session.rules_id, "played_seconds": played_seconds})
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
	for problem in GameSnapshot.apply(data, world, player, pickups, stations, buildings, Session.catalogue):
		push_warning("Loading: " + problem)
	var summary: Variant = data.get("summary")
	if summary is Dictionary:
		played_seconds = float(summary.get("played_seconds", 0.0))


func _feel_climate() -> void:
	var at := player.global_position
	air_c = Climate.air_c(world.sampler, at, world.clock.hour())
	var room := buildings.room_at(at)
	# An open porch is as bright as the open air.
	_roofed = room.cover * smoothstep(0.35, 0.8, room.closed)
	felt_c = Climate.felt_c(air_c, player.equipment.insulation_c(), player.survival.wetness, stations.heat_at(at, room), room.value())


func _watch_region(passed: float) -> void:
	var here := world.sampler.region_name(player.global_position.x, player.global_position.z)
	_region_seconds = 0.0 if here == _region else _region_seconds + passed
	if _region_seconds >= REGION_SECONDS:
		_region = here
		_region_seconds = 0.0
		region_entered.emit(here)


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
	actions.station_placed.connect(func(station: Station) -> void: Sounds.play_at(&"place", station.global_position))
	actions.door_used.connect(func(door: PlacedPart, at: Vector3) -> void: Sounds.play_at(&"door_open" if door.is_open else &"door_close", at))
	buildings.built.connect(func(placed: PlacedPart, at: Vector3) -> void:
		Sounds.play_at(placed.part.sound, at)
		_feel_climate())
	buildings.taken_down.connect(func(fallen: Array[PlacedPart], at: Vector3) -> void:
		Sounds.play_at(&"take_down" if fallen.size() < 3 else &"collapse", at)
		_feel_climate())
	sleeper.began.connect(func() -> void: player.is_asleep = true)
	sleeper.ended.connect(func(_reason: String) -> void:
		player.is_asleep = false
		# A night is long. Losing it to a crash would hurt.
		if is_safe_to_save():
			save_game())
	player.equipment.changed.connect(func() -> void: Sounds.play_flat(&"cloth"))
	player.crafting.finished.connect(func(_recipe: RecipeDefinition) -> void: Sounds.play_flat(&"craft_done", -4.0))
	player.crafting.tool_broke.connect(func(item: ItemDefinition) -> void: actions.tool_broke.emit(item))
	stations.work_finished.connect(func(station: Station, recipe: RecipeDefinition) -> void:
		Sounds.play_at(&"craft_done", station.global_position)
		if station.global_position.distance_to(player.global_position) < 30.0:
			notified.emit("%s is ready" % Session.recipes.picture_item(recipe).display_name))
	stations.went_out.connect(func(station: Station) -> void:
		if station.global_position.distance_to(player.global_position) < 60.0:
			notified.emit("The fire has gone out"))
	player.animator.footstep.connect(_on_footstep)
	player.entered_water.connect(func() -> void: Sounds.play_at(&"splash", player.global_position))
	player.landed.connect(func(impact: float) -> void:
		if impact > 3.0:
			Sounds.play_at(&"land", player.global_position, clampf(impact - 9.0, -8.0, 3.0))
		if player.survival.rules.fall_damage(impact) > 0.0:
			Sounds.play_flat(&"hurt"))


func _on_footstep() -> void:
	var at := player.global_position
	var wading := at.y < world.water_level_at(at.x, at.z) - 0.06
	var base := buildings.part_below(at)
	var surface := base.part.step_sound if base != null else StringName("step_%s" % ("water" if wading else String(TerrainSampler.SURFACE_NAMES[world.sampler.surface(at.x, at.z)])))
	var loudness := -13.0 if player.is_crouching else (-3.0 if player.exertion == SurvivalState.Exertion.SPRINTING else -7.0)
	Sounds.play_at(surface, at, loudness)
