class_name PlayerSites
extends RefCounted
## Building big things where they will stand. A recipe is chosen in the crafting list, then a
## place for it in the world, and from there on the hands work by themselves until it is done
## or the player walks away. Shown by PlacementPreview, SiteCard and the prompts.

## A place is looked for, was found or given up, or the work began or stopped.
signal view_changed
## One more blow or handful, with what it was that went in.
signal knocked(site: BuildSite, material: StringName)
signal finished(recipe: RecipeDefinition, station: Station)

const LOOK_INTERVAL := 0.08
## What needs a workbench is built with it close by, and not on top of it.
const BENCH_WITHIN := 14.0
const TURN := PI * 0.25
## Where somebody stands to work, from the outline of the thing.
const ARM := 0.68
## Over something low one can bend.
const ARM_OVER_LOW := 0.52
const LOW := 0.5
## A piece this far away is out of reach. One goes round to it, so many metres at a time.
const OUT_OF_REACH := 0.95
const GOES_ROUND := 0.9
## The work stays in view: so far round, in radians, from where it was begun.
const MOST_ROUND := 1.25
## What lies further out in the water cannot be reached from here.
const LAUNCH_REACH := 2.2
## A press while the hands finish something else counts for this many seconds.
const ASKS_FOR := 0.8
## Losing more than this at once is a bite, a fall or a burn.
const PAIN := 1.5
const HARD: Array[StringName] = [&"boards", &"log", &"stick"]
## Up to this height above the feet one kneels down to lay something.
const LAID_KNEELING := 0.42
const HAMMERS: Array[StringName] = [&"mallet", &"axe"]

## What a place is looked for, or null.
var recipe: RecipeDefinition
var definition: StationDefinition
var spot: StationSpot
## What the hands are building right now, or null.
var site: BuildSite

var _player: Player
var _stations: StationField
var _turns: int = 0
var _slot: int = 0
## What was in the hand before the tool for this work.
var _slot_before: int = 0
var _wait: float = 0.0
var _health: float = 0.0
var _asked: float = 0.0
## Whether the keys that began the work were let go since.
var _is_settled: bool = false
var _interact_was_held: bool = false
## Whether a way was gone since the last blow.
var _has_moved: bool = false
var _began_from := Vector3.BACK
## Presses that were meant for this, by the names of PlayerInput. Nothing else sees them until
## they are let go.
var _kept: Dictionary[StringName, bool] = {}


func setup(player: Player, stations: StationField) -> void:
	_player = player
	_stations = stations


func is_choosing() -> bool:
	return recipe != null


func is_working() -> bool:
	return site != null


## Why something big cannot be built from here, or nothing.
func problem_with(wanted: RecipeDefinition) -> String:
	if not _player.knowledge.knows(wanted):
		return "You do not know how to make that yet"
	if CraftingQueue.is_free:
		return ""
	if not has_bench_for(wanted):
		return "It needs a %s close by" % ItemSources.station_name(wanted.station)
	for id in wanted.ingredients:
		if _player.inventory.count_of(id) < wanted.ingredients[id]:
			return "You need more %s" % Session.catalogue.find(id).display_name.to_lower()
	if wanted.tool != &"" and _player.inventory.find_tool(wanted.tool) == Inventory.NO_SLOT:
		return "You need " + ItemDefinition.a_tool(wanted.tool)
	return ""


func has_bench_for(wanted: RecipeDefinition) -> bool:
	return wanted.station == &"" or CraftingQueue.is_free or _stations.near(_player.global_position, BENCH_WITHIN).any(func(station: Station) -> bool: return station.state.definition.work_kind() == wanted.station)


## Looks for a place from now on. Returns what is wrong, or nothing.
func choose(wanted: RecipeDefinition) -> String:
	var problem := problem_with(wanted)
	if not problem.is_empty():
		return problem
	stop()
	recipe = wanted
	definition = Session.recipes.raised_by(wanted)
	if DisplayServer.get_name() != "headless":
		# Taken into its pieces now, so that nothing stutters when the work begins.
		Assembling.of(definition.visual.get_matt_mesh())
	_turns = 0
	_asked = 0.0
	_slot = _player.held_slot
	_kept[&"use_held"] = true
	look()
	return ""


func cancel() -> void:
	if recipe == null:
		return
	recipe = null
	definition = null
	spot = null
	view_changed.emit()


## Neither looks for a place nor works any longer.
func leave() -> void:
	cancel()
	stop()


## A round thing looks the same from all sides, and a hearth turns to its wall.
func can_turn() -> bool:
	return definition != null and definition.collider_box != Vector3.ZERO and not definition.backs_to_wall


func turned() -> float:
	return _turns * TURN


## Looks again at the place that is in view.
func look() -> void:
	spot = _player.actions.spot_for(definition, turned())
	if spot.fits() and definition.floats and _gap_to(spot) > LAUNCH_REACH:
		spot.problem = "Go closer. Wade in if you have to"
	view_changed.emit()


func tick(delta: float) -> void:
	var input := _player.input
	if _stations == null:
		return
	if recipe != null:
		_choose(delta)
	elif site != null:
		_work()
	_interact_was_held = input.interact_held
	for key: StringName in _kept.keys():
		if input.get(key):
			input.set(key, false)
		else:
			_kept.erase(key)


func _choose(delta: float) -> void:
	var input := _player.input
	if _player.mode == PlayerMovement.Mode.SWIMMING or _player.sailor.is_steering() or _player.rider.is_riding() or _player.held_slot != _slot:
		cancel()
		return
	var wants_away := input.take_down_pressed or (input.guard_held and not _kept.has(&"guard_held"))
	input.take_down_pressed = false
	if input.guard_held:
		_kept[&"guard_held"] = true
	if wants_away:
		cancel()
		return
	if input.turn_pressed:
		input.turn_pressed = false
		if can_turn():
			_turns = posmod(_turns + 1, 8)
			_wait = 0.0
	_wait -= delta
	if _wait <= 0.0:
		_wait = LOOK_INTERVAL
		look()
	if input.use_held and not _kept.has(&"use_held"):
		_kept[&"use_held"] = true
		_asked = ASKS_FOR
	_asked -= delta
	if _asked > 0.0 and not _player.actions.is_busy() and _player.mode == PlayerMovement.Mode.GROUND:
		_asked = 0.0
		begin()


## Lays the material down at the place in view and starts to work.
func begin() -> bool:
	if recipe == null or _player.actions.is_busy() or _player.mode != PlayerMovement.Mode.GROUND:
		return false
	look()
	var problem := problem_with(recipe)
	if problem.is_empty():
		problem = spot.problem
	if not problem.is_empty():
		_player.actions.notified.emit(problem)
		return false
	var paid: Dictionary[StringName, int] = {}
	# What cost nothing gives nothing back.
	if not CraftingQueue.is_free:
		paid = recipe.ingredients.duplicate()
	for id in paid:
		_player.inventory.remove(id, paid[id])
	var begun := _stations.begin(recipe, definition, spot, paid, _heap_beside(spot, definition))
	cancel()
	return work_on(begun)


## Goes on where the work was left.
func work_on(wanted: BuildSite) -> bool:
	if not is_instance_valid(wanted) or wanted.is_queued_for_deletion() or _player.mode != PlayerMovement.Mode.GROUND or _player.actions.is_busy():
		return false
	var problem := work_problem(wanted)
	if not problem.is_empty():
		_player.actions.notified.emit(problem)
		return false
	_slot_before = _player.held_slot
	if wanted.recipe.tool != &"" and not CraftingQueue.is_free:
		_player.actions.take_in_hand(_player.inventory.find_tool(wanted.recipe.tool))
	elif wanted.recipe.ingredients.keys()[0] in HARD:
		# Bare hands do it too, but a mallet within reach is what one would take.
		var mallet := _player.inventory.find_tool(&"mallet")
		if mallet >= 0 and mallet < Player.QUICK_SLOTS:
			_player.select_slot(mallet)
	cancel()
	site = wanted
	_began_from = ((_player.global_position - site.global_position) * Vector3(1, 0, 1)).normalized()
	_slot = _player.held_slot
	_health = _player.survival.health
	_is_settled = false
	_interact_was_held = true
	_kept[&"use_held"] = true
	var to := wanted.nearest_to(_player.global_position) - _player.global_position
	var gap := Vector2(to.x, to.z).length()
	# Up to it, or back, so that the head stays out of it when they kneel down.
	var arm := _stands_off(wanted)
	if absf(gap - arm) > 0.1:
		var way := to if gap > 0.05 else wanted.global_position - _player.global_position
		_player.step_aside(way * signf(gap - arm), absf(gap - arm))
	view_changed.emit()
	return true


static func _stands_off(at: BuildSite) -> float:
	return ARM_OVER_LOW if at.definition.collider_height < LOW else ARM


## Why the work cannot go on, or nothing.
func work_problem(wanted: BuildSite) -> String:
	var tool := wanted.recipe.tool
	return "You need " + ItemDefinition.a_tool(tool) if tool != &"" and not CraftingQueue.is_free and _player.inventory.find_tool(tool) == Inventory.NO_SLOT else ""


## Leaves it as it is. Anybody can go on with it later.
func stop() -> void:
	if site == null:
		return
	site = null
	_player.actions.cancel()
	_put_tool_away()
	view_changed.emit()


## Back to what was in the hand, unless the player has chosen something else since.
func _put_tool_away() -> void:
	if _player.held_slot == _slot and _slot != _slot_before:
		_player.select_slot(_slot_before)


## Time passes for the work, as it does for that of the hands.
func advance(minutes: float) -> void:
	if site != null and (_player.actions.is_busy() or _player.is_stepping()):
		site.add_work(minutes * _player.crafting.pace)


func _work() -> void:
	var input := _player.input
	if not is_instance_valid(site) or site.is_queued_for_deletion():
		site = null
		view_changed.emit()
		return
	var health := _player.survival.health
	var is_hurt := health < _health - PAIN
	_health = health
	var is_pushed := input.move.length() > 0.1 or input.jump or input.guard_held
	if not is_pushed:
		_is_settled = true
	if is_hurt or _player.mode != PlayerMovement.Mode.GROUND or _player.held_slot != _slot or not work_problem(site).is_empty() \
			or (is_pushed and _is_settled) or (input.interact_held and not _interact_was_held) or (input.use_held and not _kept.has(&"use_held")):
		for key: StringName in [&"use_held", &"interact_held"]:
			if input.get(key):
				_kept[key] = true
		stop()
		return
	if not _player.actions.is_busy() and not _player.is_stepping():
		var piece := site.next_piece(_player.global_position + Vector3.UP)
		if not _has_moved and _go_round_to(piece):
			_has_moved = true
			return
		_has_moved = false
		_player.face_towards(piece.lerp(site.global_position, 0.3))
		_player.actions.perform(_clip(piece.y - _player.global_position.y), _knock.bind(site, material_of(site)), piece, false)


## Walks some way round to where a piece can be reached. Returns whether that is needed.
func _go_round_to(piece: Vector3) -> bool:
	var here := (_player.global_position - site.global_position) * Vector3(1, 0, 1)
	var there := (piece - site.global_position) * Vector3(1, 0, 1)
	var gap := Vector2(piece.x - _player.global_position.x, piece.z - _player.global_position.z).length()
	if site.definition.floats or _player.camera_rig.is_own_view() or gap < OUT_OF_REACH or there.length() < 0.15 or here.length() < 0.2:
		return false
	var gone := _began_from.signed_angle_to(here, Vector3.UP)
	var turn := clampf(gone + here.signed_angle_to(there, Vector3.UP), -MOST_ROUND, MOST_ROUND) - gone
	turn = clampf(turn, -GOES_ROUND / here.length(), GOES_ROUND / here.length())
	var out := here.normalized().rotated(Vector3.UP, turn)
	var to := out * (site.definition.reach_along(out, site.rotation.y) + _stands_off(site))
	var way := to - here
	return way.length() > 0.25 and _player.walk_up(way.normalized(), minf(way.length(), GOES_ROUND))


## Wood is knocked together, and everything else is laid by hand: kneeling, bent over or standing.
func _clip(height: float) -> StringName:
	var held := _player.held_stack()
	if material_of(site) in HARD and held != null and held.item.tool_tag in HAMMERS:
		return &"hammer"
	return &"gather" if height < LAID_KNEELING else &"pick"


## What goes in next.
static func material_of(on: BuildSite) -> StringName:
	var sum := 0
	for id in on.recipe.ingredients:
		sum += on.recipe.ingredients[id]
	var at := on.share() * sum
	for id in on.recipe.ingredients:
		at -= on.recipe.ingredients[id]
		if at < 0.0:
			return id
	return on.recipe.ingredients.keys()[-1]


func _knock(on: BuildSite, material: StringName) -> void:
	if site != on or not is_instance_valid(on):
		return
	knocked.emit(on, material)
	if not on.add_work(0.0):
		on.show_progress(_player.animator.fists()[0 if _player.held_stack() != null else 1])
		return
	site = null
	var made := on.recipe
	var tool_slot := _player.inventory.find_tool(made.tool) if made.tool != &"" and not CraftingQueue.is_free else Inventory.NO_SLOT
	if tool_slot != Inventory.NO_SLOT:
		var tool_item := _player.inventory.stack_at(tool_slot).item
		if _player.inventory.wear_tool(tool_slot, made.tool_wear):
			_player.actions.tool_broke.emit(tool_item)
			_player.actions.notified.emit("Your %s broke" % tool_item.display_name.to_lower())
	_put_tool_away()
	var station := _stations.complete(on)
	view_changed.emit()
	finished.emit(made, station)


## Metres from the player to the outline of what would stand there.
func _gap_to(where: StationSpot) -> float:
	var local := Transform3D(Basis(Vector3.UP, where.turn), where.at).affine_inverse() * _player.global_position
	var half := definition.footprint() * 0.5
	return Vector2(maxf(absf(local.x) - half.x, 0.0), maxf(absf(local.z) - half.y, 0.0)).length()


## Where the material is laid down: beside the thing, clear of the player, on dry and free ground.
func _heap_beside(where: StationSpot, wanted: StationDefinition) -> Vector3:
	var body := _player.global_position
	var way := ((where.at - body) * Vector3(1, 0, 1)).normalized()
	var side := way.cross(Vector3.UP)
	var tries: Array[Vector3] = []
	if wanted.floats:
		for back in 10:
			tries.append(body - way * (0.3 + back * 0.4) + side * 0.9)
	else:
		for out: Vector3 in [side, -side, (side + way).normalized(), (way - side).normalized(), way]:
			tries.append(where.at + out * (wanted.reach_along(out, where.turn) + 0.42))
	for at in tries:
		var ground := _stations.buildings.ground_at(at + Vector3.UP * 0.6)
		if absf(ground - body.y) < 1.0 and _player.world.water_level_around(Vector3(at.x, ground, at.z)) < ground - 0.02 and _stations.is_free(Vector3(at.x, ground, at.z), 0.24):
			return Vector3(at.x, ground, at.z)
	return tries[0]
