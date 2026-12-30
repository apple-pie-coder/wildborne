class_name GameTest
extends TestCase
## Base for tests that play the real game scene without a screen.

const FOLDER := "user://test_games"
const WORLD_SEED := 1234

var game: Game
var player: Player


func before_each() -> void:
	Session.store = SaveStore.new(FOLDER)
	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		Session.store.delete(slot)
	Session.pending = {}
	Session.slot = 1
	Session.world_seed = WORLD_SEED
	Session.generator = LandGenerators.CURRENT
	Session.world_name = "Test Valley"
	Session.rules_id = Session.DEFAULT_RULES
	Session.tuning = {}
	Session.cheats.load_data(null)
	await start_game()


func after_each() -> void:
	await end_game()


func start_game() -> void:
	game = (load(Session.GAME_SCENE) as PackedScene).instantiate() as Game
	tree.root.add_child(game)
	# Only against waiting for ever: a busy test computer takes its time.
	var give_up := Time.get_ticks_msec() + 120000
	while not game.is_running and Time.get_ticks_msec() < give_up:
		await tree.process_frame
	check(game.is_running, "the game started")
	player = game.player
	player.reads_devices = false
	await seconds(0.3)


func end_game() -> void:
	tree.paused = false
	if is_instance_valid(game):
		game.queue_free()
		await tree.process_frame
		await tree.process_frame


func seconds(amount: float) -> void:
	for i in int(amount * Engine.physics_ticks_per_second):
		await tree.physics_frame


func wait_until(condition: Callable, limit: float) -> bool:
	for i in int(limit * Engine.physics_ticks_per_second):
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()


## The closest resource of a kind that still stands, with its position.
func nearest(kind: StringName) -> PlacedResource:
	var best: PlacedResource
	for resource in game.world.all_resources():
		if resource.definition.id == kind and not game.world.is_harvested(resource) and (best == null \
				or resource.transform.origin.distance_to(player.global_position) < best.transform.origin.distance_to(player.global_position)):
			best = resource
	return best


## Stands next to a point, looking at it.
func stand_by(point: Vector3, gap: float = 1.2) -> void:
	for step in 16:
		var side := Vector3.FORWARD.rotated(Vector3.UP, step * TAU / 16.0) * gap
		var at := point + side
		if game.world.sampler.normal(at.x, at.z).y > 0.8 and game.world.water_depth(at.x, at.z) < 0.01:
			player.place_at(Vector3(at.x, game.world.height_at(at.x, at.z) + 0.05, at.z), 0.0)
			break
	look_at_point(point)
	game.world.focus_on(player.global_position)
	await seconds(0.4)


func look_at_point(point: Vector3) -> void:
	var away := point - player.global_position
	player.camera_rig.yaw = atan2(-away.x, -away.z)
	player.camera_rig.pitch = -0.35


## Holds the interact button until the condition is met.
func interact_until(condition: Callable, limit: float) -> bool:
	player.input.interact_held = true
	var done: bool = await wait_until(condition, limit)
	player.input.interact_held = false
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
	return done


## Chooses something big and builds it right ahead, with one press, the way a player does.
## Everything it takes has to be in the pack.
func build_ahead(id: StringName) -> Station:
	var recipe := Session.recipes.find(id)
	equal(player.sites.choose(recipe), "", "%s can be chosen" % id)
	if not player.sites.is_choosing():
		return null
	await seconds(0.2)
	equal(player.sites.spot.problem, "", "%s fits here" % id)
	player.input.use_held = true
	await seconds(0.1)
	player.input.use_held = false
	var done: Array[Station] = []
	var take := func(_recipe: RecipeDefinition, station: Station) -> void: done.append(station)
	player.sites.finished.connect(take)
	check(await wait_until(func() -> bool: return not done.is_empty(), recipe.minutes / WorldClock.LIVED_PER_SECOND + 6.0), "%s is built" % id)
	player.sites.finished.disconnect(take)
	return done[0] if not done.is_empty() else null
