class_name SmokeTest
extends Node
## Plays an exported build for a moment and reports whether it works:
##   Wildborne -- --smoke-test [picture.png]
## Uses its own save folder, so real saves are never touched.

const FLAG := "--smoke-test"
const FOLDER := "user://smoke_test"
const HUT_PARTS := 21
## Without a graphics card the first start spends minutes on shaders, more so on an emulated phone.
## Only this limit ends the check. Everything in it waits as long as it takes.
const TOO_LONG := 1800.0

var _failures: int = 0
var _is_over: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().create_timer(TOO_LONG, true, false, true).timeout.connect(func() -> void:
		if _is_over:
			return
		_is_over = true
		print("smoke: FAIL took too long")
		get_tree().quit(1))
	Session.store = SaveStore.new(FOLDER)
	print("smoke: %s, %s, %s" % [OS.get_name(), RenderingServer.get_video_adapter_name(), "debug" if OS.is_debug_build() else "release"])
	await get_tree().create_timer(0.5).timeout
	_check(get_tree().current_scene is MainMenu, "the main menu opened")
	var sums := Definitions.checksums()
	for path in sums:
		print("definition ", path, " ", sums[path])
	# Without a graphics card a frame takes most of a second, so the world is drawn where it proves something.
	get_viewport().disable_3d = true
	Session.start_new(1, "Smoke Test", 1234, Session.DEFAULT_RULES)
	var game := await _wait_for_game()
	if game != null:
		await _play(game)
	_is_over = true
	Session.store.delete(1)
	print("smoke: %s" % ("PASS" if _failures == 0 else "FAIL"))
	Farewell.quit(get_tree(), mini(_failures, 1))


func _play(game: Game) -> void:
	var player := game.player
	player.reads_devices = false
	await _live(1.0)
	_check(player.is_on_floor(), "the player stands on the ground")
	var began_at := player.global_position
	player.input.move = Vector2(0, -1)
	await _live(1.5)
	player.input.clear()
	_check(player.global_position.distance_to(began_at) > 1.0, "the player walked")
	player.inventory.add(Session.catalogue.find(&"stick"), 5)
	player.inventory.add(Session.catalogue.find(&"plant_fibre"), 6)
	_check(player.crafting.add(Session.recipes.find(&"cord"), 2, player.inventory).is_empty(), "work on cord began")
	var fire := game.stations.place(load("res://data/stations/campfire.tres") as StationDefinition, player.actions.placement_spot(), 0.0)
	fire.state.fuel_minutes = 300.0
	_check(fire.state.light(), "a fire was lit")
	var bench := await _begin_a_workbench(game)
	CheatCommands.new(game).run("build hut")
	_check(game.buildings.buildings.size() == 1 and game.buildings.buildings[0].size() == HUT_PARTS, "a hut was built")
	if _failures > 0:
		return
	var hut := game.buildings.buildings[0]
	var chest := game.stations.place(load("res://data/stations/chest.tres") as StationDefinition, hut.frame * Vector3(1.0, 0.0, 1.0), 0.0)
	chest.state.storage.add(Session.catalogue.find(&"boards"), 7)
	_check(game.buildings.room_at(hut.frame * Vector3(2.4, 0.1, 2.4)).value() > 0.7, "the hut keeps the weather out")
	await _try_the_house(game, hut)
	var deer := game.wildlife.summon(&"deer", player.global_position + Vector3(14.0, 0.0, 0.0), 3)
	_check(deer != null and deer.members.size() == 3 and deer.members[0].kind != null, "deer came by")
	var mark := game.atlas.markers.add(Vector2(player.global_position.x, player.global_position.z), "Smoke", &"home", 2)
	game.atlas.markers.followed = null
	game.atlas.survey.begin()
	await _live(4.0)
	await _draw_world(6)
	while not game.atlas.survey.is_done and not _is_over:
		await get_tree().process_frame
	_check(game.atlas.survey.is_done, "the map was drawn")
	_check(mark != null, "a place was marked")
	_check(player.inventory.count_of(&"cord") >= 1, "a cord was made")
	var picture := OS.get_cmdline_user_args()[-1]
	if picture.ends_with(".png"):
		_check(get_viewport().get_texture().get_image().save_png(picture) == OK, "a picture was saved")
	_check(game.save_game().is_empty(), "the game was saved")
	# Every system has its own idea of replacing a file.
	_check(game.save_game().is_empty() and game.save_game().is_empty(), "and saved again over it, twice")
	var saved_at := player.global_position
	_check(Session.start_saved(1).is_empty(), "the save was read")
	await get_tree().process_frame
	await get_tree().process_frame
	game = await _wait_for_game()
	if game != null:
		await _draw_world(2)
		_check(game.player.global_position.distance_to(saved_at) < 1.0, "the player is where they were")
		_check(game.player.inventory.count_of(&"stick") == 5, "the backpack was kept")
		_check(game.atlas.markers.all.size() == 1 and game.atlas.markers.all[0].title == "Smoke", "the map kept the mark")
		_check(game.stations.all().any(func(station: Station) -> bool: return station.state.is_lit), "the fire still burns")
		_check(game.stations.sites().size() == 1 and absf(game.stations.sites()[0].share() - bench) < 0.01, "the workbench is as far as it was")
		_check(game.buildings.buildings.size() == 1 and game.buildings.buildings[0].size() == HUT_PARTS, "the hut still stands")
		var kinds := game.world.places.definitions
		_check(kinds.size() > 10 and game.world.places.places.size() > 50 and game.places.discoveries.pages.size() > 15 and game.player.skills.definitions.size() == 6, "places, pages and skills are there")
		_check(kinds.filter(func(kind: PlaceDefinition) -> bool: return kind.cave != null).all(func(kind: PlaceDefinition) -> bool:
			return PlaceView.model_in(PlaceView.CAVES, kind.cave.id) != null), "the caves have their models")
		_check(game.stations.all().any(func(station: Station) -> bool:
			return station.state.storage != null and station.state.storage.count_of(&"boards") == 7), "the chest kept what was in it")


## Works on something big for a moment and leaves it. Returns how far it is.
func _begin_a_workbench(game: Game) -> float:
	var player := game.player
	var recipe := Session.recipes.find(&"workbench")
	player.inventory.add(Session.catalogue.find(&"mallet"), 1)
	var at := player.global_position + Basis(Vector3.UP, player.facing()) * Vector3(1.5, 0.0, 0.0)
	at.y = game.world.height_at(at.x, at.z)
	var site := game.stations.begin(recipe, Session.recipes.raised_by(recipe), StationSpot.new(at, player.facing() + PI * 0.5), recipe.ingredients.duplicate(), at + Vector3(0.0, 0.0, 1.4))
	_check(player.sites.work_on(site), "work on a workbench began")
	await _live(4.0)
	_check(site.share() > 0.0 and site.share() < 1.0, "it grows")
	player.sites.stop()
	await _live(0.5)
	return site.share()


## Runs at the shut door from both sides and stands on the floor, then goes back to where it was.
func _try_the_house(game: Game, hut: Building) -> void:
	var player := game.player
	var back := player.global_position
	var look := player.camera_rig.yaw
	player.place_at(hut.frame * Vector3(3.4, 0.05, 1.2), 0.0)
	await _live(0.7)
	_check(absf(player.global_position.y - hut.frame.origin.y) < 0.03, "the floor of the hut carries")
	var is_held := true
	for side: float in [-1.4, 1.4]:
		var from := hut.frame * Vector3(1.2, 0.05, 4.8 + side)
		from.y = maxf(from.y if side < 0.0 else -INF, game.world.height_at(from.x, from.z) + 0.05)
		var way := hut.frame.basis * Vector3(0.0, 0.0, -signf(side))
		player.place_at(from, 0.0)
		player.camera_rig.yaw = atan2(-way.x, -way.z)
		player.input.move = Vector2(0, -1)
		await _live(1.2)
		player.input.clear()
		is_held = is_held and ((hut.frame.affine_inverse() * player.global_position).z - 4.8) * side > 0.0
	_check(is_held, "a shut door holds")
	player.place_at(back, player.facing())
	player.camera_rig.yaw = look
	await get_tree().create_timer(0.5).timeout


## Really draws the wilderness, fire and all, and counts what was on the screen.
func _draw_world(frames: int) -> void:
	if DisplayServer.get_name() == "headless":
		print("smoke: nothing is drawn without a screen")
		return
	get_viewport().disable_3d = false
	for i in frames:
		await RenderingServer.frame_post_draw
	_check(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME) > 200, "the world was drawn")
	get_viewport().disable_3d = true


## Lets the game go on for so many of its own seconds. When a picture takes a second, a walk of one
## second by the clock would be a single step.
func _live(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _wait_for_game() -> Game:
	while not _is_over:
		await get_tree().process_frame
		var game := get_tree().current_scene as Game
		if game != null and game.is_running:
			_check(true, "the world was built")
			return game
	_check(false, "the world was built")
	return null


func _check(passed: bool, what: String) -> void:
	print("smoke: %s %s (%.0f s)" % ["ok  " if passed else "FAIL", what, Time.get_ticks_msec() / 1000.0])
	_failures += int(not passed)
