class_name PlayerActions
extends Node
## Finds what is in reach and carries out gathering, drinking, picking up and
## using items. Results are announced with signals, so sound and UI stay separate.

signal target_changed(target: ActionTarget)
signal collected(item: ItemDefinition, count: int)
signal notified(text: String)
signal resource_hit(resource: PlacedResource)
signal resource_finished(resource: PlacedResource)
signal item_used(item: ItemDefinition)
signal drank
signal picked_up
signal swung
signal tool_broke(item: ItemDefinition)
signal station_opened(station: Station)
signal station_placed(station: Station)
## A bed was dug, sown, watered, fed or harvested.
signal gardened(what: StringName, crop: CropDefinition)
## The door moves after `wait` seconds and the time that a hand takes to its handle.
signal door_used(door: PlacedPart, at: Vector3, wait: float)
signal searched(placed: PlacedFind, is_empty: bool)
## Somebody wants to know how an animal is.
signal animal_opened(animal: KeptAnimal)
signal grass_cut(at: Vector3)
## A blow into the ice. Once it is through there is water.
## Something was taken out of a trap or a net.
signal trap_emptied(trap: Station)
signal ice_hit(at: Vector3, is_through: bool)
signal carcass_cut(carcass: Animal, is_done: bool)
signal mended(item: ItemDefinition)
## A light on a wall was lit, put out, or given something to burn.
signal light_tended(station: Station, what: StringName)
## Somebody pulls at a door that is barred from the other side.
signal door_refused(at: Vector3)

## Above this nobody needs a drink, and the water is offered for the bowl.
const QUENCHED := 92.0
## Who looks down this far from a raft means the water beside it.
const LOOKS_DOWN := -0.5
const REACH := 2.5
## How far somebody in the water reaches, in any direction.
const REACH_IN_WATER := 2.1
## Tools that get through ice, metres of it that one blow takes, and the hole they leave.
const ICE_TOOLS: Array[StringName] = [&"pickaxe", &"axe"]
const ICE_A_BLOW: Dictionary[StringName, float] = {&"pickaxe": 0.075, &"axe": 0.045}
const ICE_HOLE := 0.5
## Metres of ice for each block that is worth taking.
const ICE_A_BLOCK := 0.05
## Room that a door needs to swing past somebody.
const DOOR_SWEEP := 1.2
## The same for a gate, which is wider.
const GATE_SWEEP := 2.3
const LOOK_INTERVAL := 0.08
const DRINK_AMOUNT := 18.0
## What a drink leaves in the stomach, see SurvivalState. Moving water is cleaner.
const RIVER_TAINT := 5.0
const LAKE_TAINT := 14.0
## How much being off-centre counts against being close.
const AIM_WEIGHT := 2.2
const EMPTY_SWING_COST := 3.0
## How far ahead something is put down.
const PLACE_DISTANCE := 1.35
## Room between somebody's middle and something big that they are going to build.
const STANDS_OFF := 0.85
## How much further out one may point while looking for a place. The feet follow by themselves.
const POINTS_FURTHER := 1.5
## How near a workbench is for tools to be mended at it, and how much of the wear goes away
## there and by hand.
const BENCH_REACH := 3.0
const BENCH := &"workbench"
const MENDS_AT_BENCH := 1.0
const MENDS_BY_HAND := 0.5
## How far before the middle of the body the hands are in a clip, in metres. Whoever stands
## further away walks up to a thing first.
const HANDS_AHEAD: Dictionary[StringName, float] = {&"gather": 0.60, &"pick": 0.76}
const NEAR_ENOUGH := 0.16
## Before the handle of a door, and the most steps to it.
const AT_HANDLE := 0.50
const BESIDE_HANDLE := 0.18
const MOST_TO_HANDLE := 1.6
## Whoever is closer to the middle of a doorway than this stands in it.
const THRESHOLD := 0.38
## Slots from here on are places on the body.
const WORN := 100

var target: ActionTarget
var pickups: PickupField
var stations: StationField
var buildings: BuildingField
var wildlife: Wildlife
var livestock: Livestock
var meadow: Meadow
var places: PlaceField

var _player: Player
var _look_wait: float = 0.0
var _current: ActionTarget
var _current_slot: int = Inventory.NO_SLOT
var _using: ItemDefinition
var _use_was_held: bool = false
var _interact_was_held: bool = false
var _placing: StationDefinition
## Where it goes. Kneeling moves the eyes, so this is kept from the start.
var _placing_at: StationSpot
## Something else that happens when the animation lands, for example building.
var _effect := Callable()
## What follows once the feet are where they should be.
var _after_steps := Callable()
## Where a hole is being cut, and how much of the ice is gone there.
var _ice_at := Vector2.INF
var _ice_done: float = 0.0


func setup(player: Player) -> void:
	_player = player
	_player.animator.action_hit.connect(_on_action_hit)
	_player.inventory.nearly_broken.connect(func(item: ItemDefinition) -> void:
		notified.emit("Your %s will not last much longer. Mend it in your pack" % item.display_name.to_lower()))


func is_busy() -> bool:
	return _after_steps.is_valid() or _player.animator.is_playing_action()


## Whether holding on would do any good: for players who press once instead. Opening and
## picking up are done with one press anyway.
func has_more_work() -> bool:
	return _is_long_work(_current) or (target != null and target.allowed and _is_long_work(target))


static func _is_long_work(on: ActionTarget) -> bool:
	return on != null and on.kind in [ActionTarget.Kind.RESOURCE, ActionTarget.Kind.CARCASS, ActionTarget.Kind.WATER, ActionTarget.Kind.GRASS, ActionTarget.Kind.ICE, ActionTarget.Kind.MEND]


func cancel() -> void:
	_current = null
	_using = null
	_placing = null
	_effect = Callable()
	_after_steps = Callable()
	_player.animator.cancel_action()
	_set_target(null)


func tick(delta: float) -> void:
	if _player.survival.is_dead:
		return
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = LOOK_INTERVAL
		var found := _find_target()
		var worn := _player.builder.mender.find(found)
		_set_target(worn if worn != null else found)
	if _player.ledge != null:
		return
	if _after_steps.is_valid() and (not _player.is_stepping() or _player.mode != PlayerMovement.Mode.GROUND):
		var next := _after_steps
		_after_steps = Callable()
		next.call()
	var can_start := not is_busy() and _player.mode == PlayerMovement.Mode.GROUND
	if (can_start or (target != null and _player.mode == PlayerMovement.Mode.SWIMMING and not is_busy())) and _player.input.interact_held and target != null:
		start(target)
	elif can_start and _player.input.use_held and not _player.sailor.is_steering() and not _player.rider.is_riding():
		_use_held_item(not _use_was_held)
	_use_was_held = _player.input.use_held
	_interact_was_held = _player.input.interact_held


## Goes to a thing if it is out of reach, and then plays a clip with the hands on it. `broad` is
## how far it comes towards whoever stands before it.
func _begin(clip: StringName, at: Vector3, broad: float = 0.0) -> void:
	if _player.mode == PlayerMovement.Mode.GROUND and at.is_finite() and HANDS_AHEAD.has(clip):
		var way := (at - _player.global_position) * Vector3(1, 0, 1)
		var missing := way.length() - broad - HANDS_AHEAD[clip]
		if missing > NEAR_ENOUGH and _player.walk_up(way.normalized(), missing):
			_after_steps = _player.animator.play_action.bind(clip, at)
			return
	_player.animator.play_action(clip, at)


## Plays an animation and calls `effect` when it lands. The hands go to `at`, and the feet too if
## it is far and they may.
func perform(clip: StringName, effect: Callable, at: Vector3 = Vector3.INF, may_walk: bool = true) -> bool:
	if is_busy() or _player.mode == PlayerMovement.Mode.AIR:
		return false
	if _player.mode == PlayerMovement.Mode.SWIMMING:
		clip = &"reach_under" if _player.diver.is_under else &"reach_in_water"
	_current = null
	_using = null
	_placing = null
	_effect = effect
	if may_walk:
		_begin(clip, at)
	else:
		_player.animator.play_action(clip, at)
	return true


## Begins working on a target. The effect follows when the animation lands.
func start(on: ActionTarget) -> bool:
	if on == null or is_busy():
		return false
	if not on.allowed:
		if not _use_was_held:
			notified.emit(on.reason)
		return false
	if on.kind == ActionTarget.Kind.LEDGE:
		return not _interact_was_held and _player.climb(Ledge.ahead_of(_player))
	if on.station is Raft and on.task != &"":
		return not _interact_was_held and _use_raft(on)
	if on.kind == ActionTarget.Kind.ANIMAL:
		return not _interact_was_held and _tend_animal(on)
	if on.kind == ActionTarget.Kind.SITE:
		return not _interact_was_held and not _player.sites.is_working() and _player.sites.work_on(on.site)
	if on.kind == ActionTarget.Kind.STATION:
		# Coming past with the button held down does not open anything.
		if not _interact_was_held:
			_player.face_towards(on.point)
			if on.task == &"pour":
				perform(&"gather", _pour_out.bind(on.station), on.point + Vector3.UP * on.station.state.definition.collider_height)
			elif on.station.has_catch():
				_empty_trap(on.station)
			elif on.station.is_ripe():
				perform(&"gather", _harvest.bind(on.station), on.point + Vector3.UP * 0.25)
			elif on.station.state.definition.hangs_on_wall:
				_tend_light(on.station)
			else:
				station_opened.emit(on.station)
		return not _interact_was_held
	if on.kind == ActionTarget.Kind.DOOR:
		return not _interact_was_held and _use_door(on)
	if on.kind == ActionTarget.Kind.GRASS:
		if not _player.survival.spend_stamina(1.5):
			return false
		return perform(&"gather", _cut_grass.bind(on.point), on.point)
	if on.kind == ActionTarget.Kind.ICE:
		return _cut_ice(on)
	if on.kind == ActionTarget.Kind.MEND:
		return _player.builder.mender.start(on)
	_effect = Callable()
	_using = null
	_placing = null
	_current = on
	_current_slot = Inventory.NO_SLOT
	var clip := &"gather"
	match on.kind:
		ActionTarget.Kind.WATER:
			clip = &"drink" if on.fills == null else &"gather"
		ActionTarget.Kind.RESOURCE:
			var definition := on.resource.definition
			var check := HarvestRules.check(definition, _player.inventory, _player.held_slot, _player.world.clock.season())
			if not check["allowed"]:
				return false
			if not _player.survival.spend_stamina(definition.stamina_cost * _player.skills.effort(&"gathering") * _player.equipment.effort_share()):
				notified.emit("You need to catch your breath")
				_current = null
				return false
			_current_slot = take_in_hand(check["slot"])
			clip = definition.animation
		ActionTarget.Kind.CARCASS:
			_current_slot = take_in_hand(ButcherRules.check(on.carcass.kind, _player.inventory, _player.held_slot)["slot"])
	_player.face_towards(on.point)
	if _player.mode == PlayerMovement.Mode.SWIMMING:
		clip = &"reach_under" if _player.diver.is_under else &"reach_in_water"
	elif clip in PlayerAnimator.TWO_HANDED:
		_player.make_room(on.point)
	_begin(clip, _touching(on), on.resource.bulk() if on.resource != null else 0.0)
	return true


## Where the hands take hold. A bush is picked from the side that is near.
func _touching(on: ActionTarget) -> Vector3:
	if on.kind == ActionTarget.Kind.RESOURCE and on.resource.definition.animation == &"pick":
		var way := (_player.global_position - on.point) * Vector3(1, 0, 1)
		return on.point + way.limit_length(on.resource.definition.footprint * on.resource.scale * 0.5)
	return on.point


## One blow. The hole comes with the last one.
func _cut_ice(on: ActionTarget) -> bool:
	var slot := _ice_slot()
	if slot == Inventory.NO_SLOT or not _player.survival.spend_stamina(4.0 * _player.equipment.effort_share()):
		notified.emit("You need to catch your breath")
		return false
	slot = take_in_hand(slot)
	var tool := _player.inventory.stack_at(slot).item
	var at := on.point
	_player.face_towards(at)
	return perform(_blow(tool), func() -> void: _hit_ice(at, slot))


func _hit_ice(at: Vector3, slot: int) -> void:
	var stack := _player.inventory.stack_at(slot)
	if stack == null or not ICE_A_BLOW.has(stack.item.tool_tag):
		return
	var spot := Vector2(at.x, at.z)
	var ice := _player.world.ice
	var thick := ice.thickness_at(at.x, at.z)
	if _ice_at.distance_to(spot) > 0.6:
		_ice_at = spot
		_ice_done = 0.0
	_ice_done += ICE_A_BLOW[stack.item.tool_tag]
	var tool := stack.item
	if _player.inventory.wear_tool(slot, 1):
		tool_broke.emit(tool)
		notified.emit("Your %s broke" % tool.display_name.to_lower())
	var is_through := _ice_done >= thick or CraftingQueue.is_instant
	ice_hit.emit(at, is_through)
	if is_through:
		_ice_at = Vector2.INF
		ice.open(spot, ICE_HOLE)
		give(Session.catalogue.find(&"ice"), clampi(roundi(thick / ICE_A_BLOCK), 1, 5))


## The best tool for ice: what is in the hand, or the first pickaxe or axe.
func _ice_slot() -> int:
	var held := _player.held_stack()
	if held != null and held.item.tool_tag in ICE_TOOLS:
		return _player.held_slot
	for tag in ICE_TOOLS:
		for slot in _player.inventory.size():
			var stack := _player.inventory.stack_at(slot)
			if stack != null and stack.item.tool_tag == tag:
				return slot
	return Inventory.NO_SLOT


## Feeding, milking, putting on what it wears, riding, or just having a look at it.
func _tend_animal(on: ActionTarget) -> bool:
	var animal := on.animal
	if on.task == &"get_off":
		_player.rider.stop()
		return true
	if not is_instance_valid(animal) or animal.is_dead():
		return false
	_player.face_towards(animal.global_position)
	match on.task:
		&"look_after":
			animal_opened.emit(animal.kept)
			return true
		&"ride":
			return _player.rider.mount(animal)
	return perform(&"gather", _finish_tending.bind(animal, on.task), on.point, false)


## The moment the hand is there. Until then either of them may have gone.
func _finish_tending(animal: Animal, task: StringName) -> void:
	if not is_instance_valid(animal) or animal.is_dead() or animal.gap_to(_player.global_position) > REACH + animal.kind.length_m * 0.5:
		return
	var held := _player.held_stack()
	match task:
		&"feed":
			if held != null and livestock.feeding_problem(animal, held.item.id).is_empty():
				var id := held.item.id
				_player.inventory.take(_player.held_slot, 1)
				livestock.feed(animal, id)
		&"halter", &"bags":
			dress(animal.kept, task)
		&"harvest":
			var product := livestock.product_for(animal.kept, held.item if held != null else null)
			if product != null:
				harvest(animal.kept, product)


## Milk, hair or dung. The panel does it as well, with what is in the pack.
func harvest(knows: KeptAnimal, product: AnimalProduct) -> String:
	if not knows.gives(product) or not knows.is_ready(product):
		return "Not yet"
	if product.vessel != &"" and not _player.inventory.remove(product.vessel, 1):
		return "You need %s" % Session.catalogue.find(product.vessel).display_name.to_lower()
	if product.tool != &"":
		var tool := _player.inventory.find_tool(product.tool)
		if tool == Inventory.NO_SLOT:
			return "You need a %s" % String(product.tool)
		var item := _player.inventory.stack_at(tool).item
		if _player.inventory.wear_tool(tool, 1):
			tool_broke.emit(item)
	livestock.harvest(knows, product)
	var amount := product.amount + (1 if product.amount > 1 and randf() < _player.skills.level(&"farming") * 0.06 else 0)
	_player.skills.practise(&"farming", 1.0)
	_give(product.item, amount, knows.at + Vector3.UP * 0.5)
	return ""


## Puts a halter or bags on an animal, out of the pack.
func dress(knows: KeptAnimal, what: StringName) -> String:
	var id := &"halter" if what == &"halter" else &"saddlebags"
	if not _player.inventory.remove(id, 1):
		return "You need %s" % Session.catalogue.find(id).display_name.to_lower()
	if what == &"halter":
		knows.has_halter = true
	else:
		knows.bags = Inventory.new(knows.kind.bag_slots)
	if knows.body != null:
		knows.body.show_gear(knows.has_halter, knows.bags != null)
	knows.changed.emit()
	return ""


## Takes them off again. Bags have to be empty.
func undress(knows: KeptAnimal, what: StringName) -> String:
	if what == &"bags" and knows.bags != null and not knows.bags.is_empty():
		return "Empty the bags first"
	if (what == &"halter" and not knows.has_halter) or (what == &"bags" and knows.bags == null):
		return ""
	if what == &"halter":
		knows.has_halter = false
	else:
		knows.bags = null
	if knows.body != null:
		knows.body.show_gear(knows.has_halter, knows.bags != null)
	give(Session.catalogue.find(&"halter" if what == &"halter" else &"saddlebags"), 1)
	knows.changed.emit()
	return ""


## Cuts the grass ahead. It takes a while to grow again.
func _cut_grass(at: Vector3) -> void:
	var amount := meadow.cut(at)
	if amount <= 0:
		return
	var knife := _player.inventory.find_tool(&"knife")
	var item := _player.inventory.stack_at(knife).item if knife != Inventory.NO_SLOT else null
	if item != null and _player.inventory.wear_tool(knife, 1):
		tool_broke.emit(item)
	_player.skills.practise(&"gathering", 0.5)
	grass_cut.emit(at)
	give(Session.catalogue.find(Meadow.GIVES), amount)


## Goes aboard, takes the paddle or puts it away again.
func _use_raft(on: ActionTarget) -> bool:
	var raft := on.station as Raft
	if not is_instance_valid(raft):
		return false
	match on.task:
		&"put_away":
			_player.sailor.stop()
		&"paddle":
			_player.sailor.take_paddle(raft)
		&"board":
			var goal := raft.boarding_spot(_player.global_position)
			var onto := Ledge.onto(_player, raft.nearest_to(_player.global_position), goal)
			if onto == null:
				notified.emit("There is no room to stand on it")
				return false
			_player.climb(onto)
	_look_wait = 0.0
	return true


func use_slot(slot: int) -> bool:
	var stack := _player.inventory.stack_at(slot)
	if _player.sailor.is_steering():
		notified.emit("Put the paddle away first")
		return false
	if _player.rider.is_riding():
		notified.emit("Get off the horse first")
		return false
	if stack != null and stack.item.places != null:
		return place_slot(slot)
	if stack != null and stack.item.is_clothing():
		return _player.equipment.put_on(_player.inventory, slot)
	if stack == null or not stack.item.is_consumable() or is_busy() or _player.mode != PlayerMovement.Mode.GROUND:
		return false
	if not _player.survival.would_benefit_from(stack.item):
		notified.emit("You do not need that right now")
		return false
	_using = stack.item
	_effect = Callable()
	_current = null
	_placing = null
	_current_slot = slot
	_player.animator.consume(_using)
	return true


## Sets something up on the ground ahead. The effect follows with the animation.
func place_slot(slot: int) -> bool:
	var stack := _player.inventory.stack_at(slot)
	if stack == null or stack.item.places == null or is_busy() or _player.mode != PlayerMovement.Mode.GROUND or _player.sailor.is_steering() or _player.rider.is_riding():
		return false
	var spot := spot_for(stack.item.places)
	if not spot.fits():
		notified.emit(spot.problem)
		return false
	_placing = stack.item.places
	_placing_at = spot
	_effect = Callable()
	_using = null
	_current = null
	_current_slot = slot
	_player.animator.play_action(&"gather")
	return true


## Where something would go now, and what is wrong with that. `turned` is how far it was
## turned by hand.
func spot_for(definition: StationDefinition, turned: float = 0.0) -> StationSpot:
	var eye := _player.camera_rig.camera.global_position
	var view := _player.camera_rig.forward()
	# From behind the player, walls between them and the camera do not count.
	eye += view * maxf((_player.global_position + Vector3.UP * 1.4 - eye).dot(view), 0.0)
	return stations.spot_for(definition, _player.global_position, eye, view, placement_spot(definition, turned), facing_for_placing() + turned, turned)


## Which way things are set down. A place for something big is looked for with the eyes.
func facing_for_placing() -> float:
	return _player.camera_rig.yaw if _player.sites.is_choosing() else _player.facing()


## Where the middle of the view meets the ground, seen from the feet. Flat, and never behind.
func _pointed_at() -> Vector3:
	var eye := _player.camera_rig.camera.global_position
	var view := _player.camera_rig.forward()
	var far := (eye.y - _player.global_position.y) / maxf(-view.y, 0.05)
	var to := (eye + view * far - _player.global_position) * Vector3(1, 0, 1)
	var ahead := -Vector3(sin(_player.camera_rig.yaw), 0.0, cos(_player.camera_rig.yaw))
	return to if to.dot(ahead) > 0.0 else Vector3.ZERO


## The ground ahead. Something big needs more room between its middle and the feet.
func placement_spot(definition: StationDefinition = null, turned: float = 0.0) -> Vector3:
	var way := -Vector3(sin(facing_for_placing()), 0.0, cos(facing_for_placing()))
	var out := PLACE_DISTANCE
	if definition != null and definition.is_built_in_place:
		out = maxf(out, definition.reach_along(way, facing_for_placing() + turned) + STANDS_OFF)
	if _player.sites.is_choosing():
		var pointed := _pointed_at()
		if pointed.length() > 0.8:
			way = pointed.normalized()
			out = maxf(PLACE_DISTANCE, definition.reach_along(way, facing_for_placing() + turned) + STANDS_OFF)
		out = clampf(pointed.length(), out, out + POINTS_FURTHER)
	var spot := _player.global_position + way * out
	return Vector3(spot.x, buildings.ground_at(spot + Vector3.UP * 0.3), spot.z)


func drop_slot(slot: int, amount: int = -1) -> void:
	var stack := _player.inventory.take(slot, amount)
	if stack != null:
		var ahead := _player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(0.0, 0.0, -0.9)
		var lying := pickups.drop(stack, _overboard(ahead), _player.facing())
		var down := _player.world.water_level_around(lying.global_position) - lying.global_position.y
		if stack.item.sinks and down > 1.4:
			notified.emit("It sinks to the bottom, %.0f m down" % maxf(down, 2.0))


## What falls onto a raft would stay behind when it moves on, so it goes into the water beside it.
func _overboard(at: Vector3) -> Vector3:
	var raft := stations.raft_under(_player.global_position)
	return raft.beside(at) if raft != null else at


func _use_held_item(is_new_press: bool) -> void:
	var stack := _player.held_stack()
	if stack == null:
		return
	if stack.item.is_consumable():
		if is_new_press:
			use_slot(_player.held_slot)
	elif stack.item.fills_into != &"":
		if target != null and target.kind == ActionTarget.Kind.WATER:
			start(target)
		elif is_new_press:
			notified.emit("Fill it at a lake, a river, a well or a rain barrel")
	elif stack.item.places != null or stack.item.is_clothing():
		if is_new_press:
			use_slot(_player.held_slot)
	elif stack.item.tool_tag == PlayerSailor.TOOL:
		var raft := stations.raft_under(_player.global_position)
		if is_new_press and (raft == null or not _player.sailor.take_paddle(raft)):
			notified.emit("Stand on a raft to paddle")
	elif stack.item.tool_tag == PlayerBuilder.TOOL:
		# Building has its own rules.
		return
	elif PlayerWeapons.handles(stack.item) or PlayerAngler.handles(stack.item):
		# So have aiming and fishing.
		return
	elif stack.item.is_tool() and stack.item.light_range <= 0.0:
		if stack.item.damage > 0.0 and is_new_press and _player.weapons.animal_ahead(stack.item.reach_m) != null and _player.survival.spend_stamina(EMPTY_SWING_COST):
			_swing_at_animal(stack.item)
		elif target != null and target.kind == ActionTarget.Kind.RESOURCE and target.resource.definition.required_tool == stack.item.tool_tag:
			start(target)
		elif is_new_press and _player.survival.spend_stamina(EMPTY_SWING_COST):
			_current = null
			_using = null
			_placing = null
			_effect = Callable()
			_player.animator.play_action(_blow(stack.item))
			swung.emit()


## The blow lands with the animation, on whatever stands there then.
func _swing_at_animal(item: ItemDefinition) -> void:
	_current = null
	_using = null
	_placing = null
	var slot := _player.held_slot
	_effect = func() -> void: _player.weapons.strike(item, slot)
	_player.face_towards(_player.weapons.animal_ahead(item.reach_m).global_position)
	_player.animator.play_action(_blow(item))
	swung.emit()


## Long handles take both hands.
func _blow(tool: ItemDefinition) -> StringName:
	if tool.visual == null or tool.visual.get_mesh().get_aabb().end.y < 0.45:
		return &"hammer"
	return &"mine" if tool.tool_tag == &"pickaxe" else &"chop"


## Moves a tool from the pack to the quick bar when it is needed.
func take_in_hand(slot: int) -> int:
	if slot == Inventory.NO_SLOT:
		return slot
	if slot >= Player.QUICK_SLOTS:
		_player.inventory.move(slot, _player.held_slot)
		return _player.held_slot
	_player.select_slot(slot)
	return slot


func _on_action_hit() -> void:
	if _effect.is_valid():
		var effect := _effect
		_effect = Callable()
		effect.call()
	elif _using != null:
		_finish_using()
	elif _placing != null:
		_finish_placing()
	elif _current != null:
		match _current.kind:
			ActionTarget.Kind.WATER:
				if _current.fills != null:
					_fill(_current)
				else:
					drink_from(_current.station if _current.is_clean else null, _current.taints)
			ActionTarget.Kind.PICKUP:
				_finish_pickup(_current.pickup)
			ActionTarget.Kind.RESOURCE:
				_work_on(_current.resource)
			ActionTarget.Kind.CARCASS:
				_cut_up(_current.carcass)
			ActionTarget.Kind.FIND:
				_look_into(_current.find)
	_current = null
	_look_wait = 0.0


## Takes the handle. Whoever stands too far away or in the way of a closing door goes where the
## handle is before them, and the door waits for the hand.
func _use_door(on: ActionTarget) -> bool:
	var frame := on.building.frame * on.door.transform()
	var doorway := frame.origin
	if on.door.is_open and not on.door.part.is_shutter and Vector2(doorway.x - _player.global_position.x, doorway.z - _player.global_position.z).length() < THRESHOLD:
		notified.emit("You are standing in the doorway")
		return false
	var view := buildings.view_of(on.building)
	var leaf := view.leaf_of(on.door) if view != null else null
	var wait := 0.0
	if leaf != null:
		wait = _go_to_handle(on.door, frame, leaf)
		leaf.waits = wait
	_player.face_towards(on.point)
	buildings.toggle_door(on.building, on.door, _player.global_position)
	if leaf != null and is_instance_valid(leaf):
		_player.animator.reach_for(leaf, wait)
	door_used.emit(on.door, doorway, wait)
	_look_wait = 0.0
	return true


## Steps to where a handle can be taken. Returns for how long the door has to wait.
func _go_to_handle(door: PlacedPart, frame: Transform3D, leaf: DoorLeaf) -> float:
	var here := frame.affine_inverse() * _player.global_position
	var side := signf(here.z) if here.z != 0.0 else 1.0
	# When it stands open on the other side, the hand takes it as it comes round.
	var is_near := door.is_open and not door.part.is_shutter and BuildingField.leaf_side(door) == side
	var chest := _player.global_position + Vector3.UP
	var handle := frame.affine_inverse() * (leaf.handle_from(chest) if is_near else leaf.shut_handle_from(chest))
	var to := Vector3(clampf(here.x, handle.x - BESIDE_HANDLE, handle.x + BESIDE_HANDLE), here.y, handle.z + AT_HANDLE * side)
	if is_near:
		var sweep := GATE_SWEEP if door.part.is_gate else DOOR_SWEEP
		to.z = maxf(absf(to.z), sweep) * side
	var way := (to - here) * Vector3(1, 0, 1)
	if way.length() < NEAR_ENOUGH:
		return 0.0
	var length := minf(way.length(), MOST_TO_HANDLE)
	_player.step_aside(frame.basis.orthonormalized() * way, length, Player.WALKS_UP_SPEED)
	return maxf(length / Player.WALKS_UP_SPEED - DoorLeaf.REACH_SECONDS, 0.0)


## One press for a light on the wall: puts in what it burns, lights it, or puts it out.
func _tend_light(station: Station) -> void:
	var state := station.state
	var slot := _light_slot(station)
	var what := &""
	if slot != Inventory.NO_SLOT and (state.fuel_minutes <= 0.0 or slot == _player.held_slot) and state.takes_more(_player.inventory.stack_at(slot).item):
		var problem := state.feed(_player.inventory, slot)
		if not problem.is_empty():
			notified.emit(problem)
			return
		what = &"fed"
	elif state.is_lit:
		state.put_out()
		what = &"out"
	elif state.light():
		what = &"lit"
	else:
		return
	_player.animator.reach_for(station)
	light_tended.emit(station, what)
	_look_wait = 0.0


## The slot with what a light burns, the one in the hand first.
func _light_slot(station: Station) -> int:
	var wanted := station.state.light_fuel()
	for slot: int in [_player.held_slot] + range(_player.inventory.size()):
		var stack := _player.inventory.stack_at(slot)
		if stack != null and stack.item.id == wanted:
			return slot
	return Inventory.NO_SLOT


## Whether a workbench is close enough to do it well.
func is_at_bench() -> bool:
	return stations.near(_player.global_position, BENCH_REACH).any(func(station: Station) -> bool: return station.state.definition.id == BENCH)


## What lies in a slot of the pack, or is worn.
func stack_in(slot: int) -> ItemStack:
	return _player.equipment.worn_at(slot - WORN) if slot >= WORN else _player.inventory.stack_at(slot)


## Why a tool or a garment cannot be mended now, or nothing.
func mending_problem(slot: int) -> String:
	var stack := stack_in(slot)
	if stack == null or stack.item.mends_with.is_empty():
		return "That cannot be mended"
	if stack.durability >= stack.item.max_durability:
		return "It is as good as new"
	for id in stack.item.mends_with:
		if _player.inventory.count_of(id) < stack.item.mends_with[id]:
			return "You need %d %s" % [stack.item.mends_with[id], Session.catalogue.find(id).display_name.to_lower()]
	return ""


## Uses that a tool has after it was mended here and now.
func uses_after_mending(stack: ItemStack) -> int:
	return stack.durability + ceili((stack.item.max_durability - stack.durability) * (MENDS_AT_BENCH if is_at_bench() else MENDS_BY_HAND))


## New binding and a fresh edge. The effect follows with the animation.
func mend_slot(slot: int) -> bool:
	var problem := mending_problem(slot)
	if not problem.is_empty():
		notified.emit(problem)
		return false
	var item := stack_in(slot).item
	return perform(&"gather", func() -> void:
		var stack := stack_in(slot)
		# The slot may have been rearranged meanwhile.
		if stack == null or stack.item != item or not mending_problem(slot).is_empty():
			return
		for id in item.mends_with:
			_player.inventory.remove(id, item.mends_with[id])
		if slot >= WORN:
			_player.equipment.mend(slot - WORN, uses_after_mending(stack))
		else:
			_player.inventory.mend(slot, uses_after_mending(stack))
		mended.emit(item))


## Pours what raw water there is in the pack into a filter or a trough. Returns what is wrong, or nothing.
func pour_into(filter: Station) -> String:
	if filter.state.room_for_raw() < 1:
		return "It is full to the brim" if filter.state.definition.is_for_animals else "It is full to the brim. Give it time"
	var slot := raw_water_slot()
	if slot == Inventory.NO_SLOT:
		return "Bring water from a lake or a river"
	var stack := _player.inventory.stack_at(slot)
	var item := stack.item
	var poured := filter.state.pour_raw(maxi(stack.durability, 1))
	var empty := Session.catalogue.find(item.leaves_behind)
	if item.max_durability > 0:
		if _player.inventory.wear(slot, poured) and empty != null:
			_player.inventory.put(slot, ItemStack.new(empty))
	elif _player.inventory.take(slot, 1) != null and empty != null:
		give(empty, 1)
	return ""


func _pour_out(trough: Station) -> void:
	if is_instance_valid(trough) and pour_into(trough).is_empty():
		Sounds.play_at(&"splash", trough.global_position, -6.0)


func raw_water_slot() -> int:
	for slot: int in [_player.held_slot] + range(_player.inventory.size()):
		var stack := _player.inventory.stack_at(slot)
		if stack != null and stack.item.is_raw_water:
			return slot
	return Inventory.NO_SLOT


func _finish_using() -> void:
	var stack := _player.inventory.stack_at(_current_slot)
	# The slot may have been rearranged while the animation was running.
	if stack != null and stack.item == _using:
		_player.survival.consume(_using, stack.freshness())
		item_used.emit(_using)
		var left := Session.catalogue.find(_using.leaves_behind) if _using.leaves_behind != &"" else null
		if _using.max_durability > 0:
			# A skin holds several drinks and stays where it is when it is empty.
			if _player.inventory.wear(_current_slot, 1) and left != null:
				_player.inventory.put(_current_slot, ItemStack.new(left))
		elif _player.inventory.take(_current_slot, 1) != null and left != null:
			give(left, 1)
	_using = null


func _finish_placing() -> void:
	var stack := _player.inventory.stack_at(_current_slot)
	var spot := _placing_at
	if stack != null and stack.item.places == _placing and (_placing.hangs_on_wall or stations.problem_at(_placing, spot.at, spot.turn).is_empty()):
		if not stack.item.is_tool():
			_player.inventory.take(_current_slot, 1)
		elif _player.inventory.wear(_current_slot, 1):
			tool_broke.emit(stack.item)
			notified.emit("Your %s broke" % stack.item.display_name.to_lower())
		var station := stations.place(_placing, spot.at, spot.turn)
		station_placed.emit(station)
		if station.state.garden != null:
			_search_soil()
	_placing = null


## One drink. Without a station it comes straight from the lake or the river.
func drink_from(station: Station, taints: float = 0.0) -> bool:
	if station != null and (not is_instance_valid(station) or station.state.draw_water(1) == 0):
		return false
	_player.survival.drink(DRINK_AMOUNT, taints)
	drank.emit()
	return true


func _fill(at: ActionTarget) -> void:
	fill_vessel(at.fills, at.station if at.is_clean else null)


## Fills the vessel in the hand, or the first in the pack that becomes `result`.
func fill_vessel(result: ItemDefinition, station: Station) -> bool:
	for slot: int in [_player.held_slot] + range(_player.inventory.size()):
		var is_salt := _is_salt_vessel(slot) and _player.inventory.stack_at(slot).item.fills_salt_into == result.id
		if not is_salt and (not _is_vessel(slot, station != null) or _player.inventory.stack_at(slot).item.filled(station != null) != result.id):
			continue
		var stack := _player.inventory.stack_at(slot)
		var inside := maxi(stack.durability, 0)
		var drinks := maxi(result.max_durability, 1) - inside
		if station != null:
			if not is_instance_valid(station) or station.state.drinks() == 0:
				return false
			drinks = mini(drinks, station.state.drinks())
		if result.max_durability > 0:
			_player.inventory.take(slot, 1)
			_player.inventory.put(slot, ItemStack.new(result, 1, inside + drinks))
		elif not _player.inventory.exchange({stack.item: 1}, {result: 1}):
			notified.emit("Your pack is full")
			return false
		if station != null:
			station.state.draw_water(drinks)
		collected.emit(result, 1)
		drank.emit()
		return true
	return false


## Fresh ground is full of roots and wild seeds.
func _search_soil() -> void:
	var changes := _player.world.changes
	var found := Digging.finds(_player.world.sampler.world_seed, changes.beds_dug)
	changes.beds_dug += 1
	gardened.emit(&"dug", null)
	for id in found:
		give(Session.catalogue.find(id), found[id])


func _harvest(bed: Station) -> void:
	if not is_instance_valid(bed) or not bed.is_ripe():
		return
	var crop := bed.state.garden.crop
	var at := bed.global_position
	var given := bed.state.garden.harvest(hash([_player.world.sampler.world_seed, roundi(at.x * 10.0), roundi(at.z * 10.0)]))
	_player.skills.add_bounty(&"farming", given, [_player.world.sampler.world_seed, roundi(at.x * 10.0), roundi(at.z * 10.0), _player.world.clock.lived_day()])
	for item in given:
		_give(item, given[item], at)
	picked_up.emit()
	gardened.emit(&"harvested", crop)


## Returns what is wrong, or nothing.
func sow(bed: Station, crop: CropDefinition) -> String:
	var problem := bed.state.garden.sow(crop, _player.inventory)
	if problem.is_empty():
		gardened.emit(&"sowed", crop)
	return problem


## Empties one bowl of water over the bed.
func water(bed: Station) -> String:
	for slot in _player.inventory.size():
		var stack := _player.inventory.stack_at(slot)
		if stack != null and stack.item.waters > 0.0:
			var item := stack.item
			if not bed.state.garden.water(item.waters):
				return "The soil is wet enough"
			var empty := Session.catalogue.find(item.leaves_behind) if item.leaves_behind != &"" else null
			if item.max_durability > 0:
				# A bucket waters several beds.
				if _player.inventory.wear(slot, 1) and empty != null:
					_player.inventory.put(slot, ItemStack.new(empty))
			elif _player.inventory.take(slot, 1) != null and empty != null:
				give(empty, 1)
			gardened.emit(&"watered", bed.state.garden.crop)
			return ""
	return "You need a bowl or a bucket of water"


func feed(bed: Station) -> String:
	for slot in _player.inventory.size():
		var stack := _player.inventory.stack_at(slot)
		if stack != null and stack.item.is_compost:
			if not bed.state.garden.feed():
				return "The soil is rich enough"
			_player.inventory.take(slot, 1)
			gardened.emit(&"fed", bed.state.garden.crop)
			return ""
	return "You have no compost"


func _empty_trap(trap: Station) -> void:
	var taken := trap.state.collect(_player.inventory)
	for item in taken:
		collected.emit(item, taken[item])
	if not taken.is_empty():
		picked_up.emit()
		trap_emptied.emit(trap)
	if trap.has_catch():
		notified.emit("Your pack is full")


func _finish_pickup(pickup: ItemPickup) -> void:
	if not is_instance_valid(pickup) or pickup.is_queued_for_deletion():
		return
	var before := pickup.stack.count
	var left := _player.inventory.add(pickup.stack.item, before, pickup.stack.durability, pickup.stack.staleness)
	if left < before:
		collected.emit(pickup.stack.item, before - left)
		picked_up.emit()
	if left == 0:
		pickup.queue_free()
	else:
		pickup.stack.count = left
		notified.emit("Your pack is full")


func _work_on(resource: PlacedResource) -> void:
	var world := _player.world
	if world.is_harvested(resource):
		return
	var definition := resource.definition
	var check := HarvestRules.check(definition, _player.inventory, _current_slot, world.clock.season())
	if not check["allowed"]:
		return
	resource_hit.emit(resource)
	var done: float = world.changes.progress.get(resource.id, 0.0) + float(check["power"])
	if definition.required_tool != &"":
		var tool_item := _player.inventory.stack_at(check["slot"]).item
		if _player.inventory.wear_tool(check["slot"], definition.tool_wear):
			tool_broke.emit(tool_item)
			notified.emit("Your %s broke" % tool_item.display_name.to_lower())
	if done < definition.work and not CraftingQueue.is_instant:
		world.changes.progress[resource.id] = done
		return
	world.mark_harvested(resource)
	resource_finished.emit(resource)
	var given := HarvestRules.roll(definition, resource.id, world.sampler.world_seed, world.clock.lived_day(), world.clock.season())
	_player.skills.add_bounty(&"gathering", given, [world.sampler.world_seed, resource.id, world.clock.lived_day()])
	for item in given:
		_give(item, given[item], resource.transform.origin)


func _look_into(placed: PlacedFind) -> void:
	if not places.is_there(placed):
		return
	if placed.find.kind == PlaceFind.Kind.PAGE:
		places.read_page(placed)
		return
	var given := places.search(placed)
	searched.emit(placed, given.is_empty())
	for id in given:
		var item := Session.catalogue.find(id)
		if item != null:
			_give(item, given[id], placed.transform.origin)


func _cut_up(carcass: Animal) -> void:
	if not is_instance_valid(carcass) or carcass.is_queued_for_deletion():
		return
	var check := ButcherRules.check(carcass.kind, _player.inventory, _current_slot)
	if not check["allowed"]:
		return
	if check["slot"] != Inventory.NO_SLOT:
		var tool_item := _player.inventory.stack_at(check["slot"]).item
		if _player.inventory.wear_tool(check["slot"], 1):
			tool_broke.emit(tool_item)
			notified.emit("Your %s broke" % tool_item.display_name.to_lower())
	var at := carcass.global_position
	var given := wildlife.butcher(carcass, INF if CraftingQueue.is_instant else float(check["power"]))
	_player.skills.add_bounty(&"hunting", given, [_player.world.sampler.world_seed, String(carcass.kind.id), roundi(carcass.died_at * 10.0)])
	carcass_cut.emit(carcass, carcass.is_queued_for_deletion())
	for item in given:
		_give(item, given[item], at)


## Into the pack, or onto the ground when there is no room. Nothing gets lost.
func give(item: ItemDefinition, amount: int, durability: int = -1) -> void:
	_give(item, amount, _player.global_position + Vector3(0.0, 0.0, 0.7).rotated(Vector3.UP, _player.facing()), durability)


func _give(item: ItemDefinition, amount: int, from: Vector3, durability: int = -1) -> void:
	var left := _player.inventory.add(item, amount, durability)
	if left < amount:
		collected.emit(item, amount - left)
	if left > 0:
		notified.emit("Your pack is full")
		pickups.drop_all(item, left, _overboard(from.lerp(_player.global_position, 0.6) + Vector3.UP * 0.3), durability)


func _set_target(found: ActionTarget) -> void:
	if (found == null and target == null) or (found != null and found.is_same_as(target)):
		return
	target = found
	target_changed.emit(target)


func _find_target() -> ActionTarget:
	if _player.sites.is_working():
		return _describe_site(_player.sites.site)
	if _player.sailor.is_steering():
		return _describe_raft(_player.sailor.raft, _player.sailor.raft.focus_point())
	if _player.rider.is_riding():
		return _describe_mount(_player.rider.animal)
	if _player.mode == PlayerMovement.Mode.SWIMMING:
		return _find_in_water()
	if _player.mode != PlayerMovement.Mode.GROUND:
		return null
	var best: ActionTarget
	var best_score := INF
	for pickup in pickups.near(_player.global_position, REACH):
		var score := _score(pickup.global_position)
		if score < best_score:
			best_score = score
			best = _describe_pickup(pickup)
	for carcass in wildlife.carcasses_near(_player.global_position, REACH):
		var point := carcass.global_position + Vector3.UP * carcass.kind.height_m * 0.25
		var score := _score(point)
		if score < best_score:
			best_score = score
			best = _describe_carcass(carcass, point)
	for animal in livestock.at_hand(_player.global_position, REACH):
		var point := animal.global_position + Vector3.UP * animal.kind.height_m * animal.size() * 0.6
		# Whoever stands right beside a horse need not look at the middle of it.
		var score := _score(point, animal.kind.radius_m)
		if score < best_score:
			best_score = score
			best = _describe_animal(animal, point)
	for station in stations.near(_player.global_position, REACH):
		var point := station.focus_point()
		if station is Raft and (station as Raft).carries(_player.global_position) and not _is_meant(point):
			continue
		if station.state.definition.needs_water:
			if stations.is_iced_over(station):
				continue
			if station.state.definition.spans_water:
				# It is long: any part of it will do.
				point = station.nearest_to(_player.global_position)
		var score := _score(point)
		if score < best_score:
			best_score = score
			best = _describe_station(station, point)
		if station is Raft and not (station as Raft).carries(_player.global_position):
			# It is long, so it counts by its nearest side as well as by its crate.
			var side := (station as Raft).nearest_to(_player.global_position)
			score = _score(side) + 0.15
			if score < best_score:
				best_score = score
				best = _describe_raft(station as Raft, side)
	for site in stations.sites():
		if site.outline_gap(_player.global_position) > REACH - 0.5:
			continue
		var point := site.nearest_to(_player.global_position).lerp(site.global_position, 0.3) + Vector3.UP * 0.35
		var score := _score(point)
		if score < best_score:
			best_score = score
			best = _describe_site(site)
			best.point = point
	for found in buildings.doors_near(_player.global_position, REACH):
		var score := _score(found["at"])
		if score < best_score:
			best_score = score
			best = ActionTarget.new()
			best.kind = ActionTarget.Kind.DOOR
			best.building = found["building"]
			best.door = found["door"]
			best.point = found["at"]
			best.verb = "Close" if best.door.is_open else "Open"
			best.title = best.door.part.display_name
			if best.door.is_barred:
				if found["is_inside"]:
					best.verb = "Unbar"
				else:
					best.allowed = false
					best.reason = "barred from inside"
			elif best.door.is_open and best.door.part.bar != null and found["is_inside"]:
				best.verb = "Close and bar"
	for placed in places.finds_near(_player.global_position, REACH):
		var score := _score(placed.focus_point())
		if score < best_score:
			best_score = score
			best = _describe_find(placed)
	for resource in _player.world.harvestable_near(_player.global_position, REACH):
		var score := _score(resource.focus_point())
		if score < best_score:
			best_score = score
			best = _describe(resource)
	if best == null:
		best = _find_way_out()
	var raft := stations.raft_under(_player.global_position) if best == null else null
	if raft != null and _player.camera_rig.pitch > LOOKS_DOWN:
		return _describe_raft(raft, raft.to_global(Raft.PLACE + Vector3.UP * 0.4))
	if best == null:
		best = _find_water()
	if best == null and raft == null:
		best = _find_grass()
	return best if best != null or raft == null else _describe_raft(raft, raft.to_global(Raft.PLACE + Vector3.UP * 0.4))


## What a swimmer or a diver gets hold of: things that float, grow or lie there, nets and
## traps, and otherwise a way out.
func _find_in_water() -> ActionTarget:
	var middle := _player.global_position + Vector3.UP * (0.25 if _player.diver.is_under else _player.movement.float_depth - 0.2)
	var best: ActionTarget
	var best_score := INF
	for pickup in pickups.near(middle, REACH_IN_WATER):
		var score := _score_in_water(middle, pickup.global_position)
		if score < best_score:
			best_score = score
			best = _describe_pickup(pickup)
	for station in stations.near(middle, REACH_IN_WATER + 1.5):
		if not station.state.definition.needs_water or stations.is_iced_over(station):
			continue
		var point := station.nearest_to(middle)
		var score := _score_in_water(middle, point)
		if score < best_score:
			best_score = score
			best = _describe_station(station, point)
	if _player.diver.is_under:
		for placed in places.finds_near(middle, REACH_IN_WATER):
			var score := _score_in_water(middle, placed.focus_point())
			if score < best_score:
				best_score = score
				best = _describe_find(placed)
		for resource in _player.world.harvestable_near(middle, REACH_IN_WATER):
			var score := _score_in_water(middle, resource.focus_point())
			if score < best_score:
				best_score = score
				best = _describe(resource)
		return best
	return best if best != null else _find_way_out()


## Lower is better, INF when it is out of reach or behind the view.
func _score_in_water(middle: Vector3, point: Vector3) -> float:
	var gap := middle.distance_to(point)
	if gap > REACH_IN_WATER + 0.4:
		return INF
	var from_eye := (point - _player.camera_rig.camera.global_position).normalized()
	var aim := from_eye.dot(_player.camera_rig.forward())
	return INF if aim < 0.2 and gap > 0.9 else gap + (1.0 - aim) * AIM_WEIGHT * 3.0


func _describe_pickup(pickup: ItemPickup) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.PICKUP
	found.pickup = pickup
	found.point = pickup.global_position
	found.verb = "Take"
	found.title = pickup.stack.item.display_name + (" ×%d" % pickup.stack.count if pickup.stack.count > 1 else "")
	return found


func _describe_find(placed: PlacedFind) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.FIND
	found.find = placed
	found.point = placed.focus_point()
	found.verb = "Read" if placed.find.kind == PlaceFind.Kind.PAGE else "Search"
	found.title = placed.find.title
	return found


## A raft or a ledge that somebody in the water gets out at.
func _find_way_out() -> ActionTarget:
	if _player.mode == PlayerMovement.Mode.SWIMMING:
		for raft in stations.rafts():
			var side := raft.nearest_to(_player.global_position)
			if raft.gap_to(_player.global_position + Vector3.UP * _player.movement.float_depth) < REACH - 0.8 and _score(side) < INF:
				return _describe_raft(raft, side)
	var ledge := Ledge.ahead_of(_player)
	if ledge == null:
		return null
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.LEDGE
	found.ledge = ledge
	found.point = ledge.edge
	found.verb = "Climb out"
	var part := buildings.part_below(ledge.top + Vector3.UP * 0.05)
	found.title = part.part.display_name if part != null else "Out of the water"
	return found


func _describe_raft(raft: Raft, point: Vector3) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.STATION
	found.station = raft
	found.point = point
	found.title = raft.title()
	if _player.sailor.raft == raft:
		found.task = &"put_away"
		found.verb = "Put the paddle away"
		found.title = "Steer with {steer}"
	elif raft.carries(_player.global_position):
		found.task = &"paddle"
		found.verb = "Paddle"
		found.reason = "it is frozen in" if Raft.is_iced_in(_player.world, raft.global_position) else _player.sailor.problem()
		found.allowed = found.reason.is_empty()
	else:
		found.task = &"board"
		found.verb = "Climb aboard"
	return found


## Lower is better. INF when it is behind the player's view.
func _score(point: Vector3, broad: float = 0.0) -> float:
	var view := _player.camera_rig.forward()
	var from_body := point - _player.global_position
	var flat := Vector3(from_body.x, 0.0, from_body.z)
	if flat.length() > 0.9 + broad and flat.normalized().dot(Vector3(view.x, 0.0, view.z).normalized()) < 0.35:
		return INF
	var from_eye := (point - _player.camera_rig.camera.global_position).normalized()
	return flat.length() + (1.0 - from_eye.dot(view)) * AIM_WEIGHT * 10.0


## Whether somebody turns to a thing, and does not just have it in view.
func _is_meant(point: Vector3) -> bool:
	var view := _player.camera_rig.forward()
	var way := Vector2(point.x - _player.global_position.x, point.z - _player.global_position.z)
	return way.length() < 0.7 or absf(way.angle_to(Vector2(view.x, view.z))) < 0.3


func _describe(resource: PlacedResource) -> ActionTarget:
	var definition := resource.definition
	var check := HarvestRules.check(definition, _player.inventory, _player.held_slot, _player.world.clock.season())
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.RESOURCE
	found.resource = resource
	found.point = resource.focus_point()
	found.title = definition.display_name
	found.verb = definition.action_name
	found.allowed = check["allowed"]
	found.reason = check["reason"]
	found.progress = _player.world.changes.progress.get(resource.id, 0.0) / definition.work
	return found


func _describe_carcass(carcass: Animal, point: Vector3) -> ActionTarget:
	var check := ButcherRules.check(carcass.kind, _player.inventory, _player.held_slot)
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.CARCASS
	found.carcass = carcass
	found.point = point
	found.title = carcass.kind.display_name
	found.verb = "Cut up" if carcass.kind.butcher_work > 0.0 else "Take"
	found.allowed = check["allowed"]
	found.reason = check["reason"]
	found.progress = clampf(carcass.work_done / maxf(carcass.kind.butcher_work, 0.01), 0.0, 1.0)
	return found


func _describe_mount(animal: Animal) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.ANIMAL
	found.animal = animal
	found.point = animal.global_position + Vector3.UP * animal.kind.height_m
	found.task = &"get_off"
	found.verb = "Get off"
	found.title = "%s  ·  steer with {steer}" % animal.kept.display_name()
	return found


## What there is to do with a living animal depends on what is in the hand.
func _describe_animal(animal: Animal, point: Vector3) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.ANIMAL
	found.animal = animal
	found.point = point
	var knows := animal.kept
	var held := _player.held_stack()
	var item := held.item if held != null else null
	var kind_name := animal.kind.title(animal.look, animal.is_grown())
	var is_own := knows != null and knows.is_own
	found.title = knows.display_name() if is_own else kind_name
	if item != null and animal.kind.likes.has(item.id):
		found.task = &"feed"
		found.verb = "Feed"
		found.reason = livestock.feeding_problem(animal, item.id)
		found.allowed = found.reason.is_empty()
		if not is_own:
			found.title = "%s  ·  trust %d of %d" % [kind_name, roundi((knows.trust if knows != null else 0.0) * animal.kind.feedings), animal.kind.feedings]
		return found
	if not is_own:
		found.verb = "Win over"
		found.allowed = false
		found.reason = "hold out something it likes: %s" % livestock.favourites(animal.kind)
		return found
	var product := livestock.product_for(knows, item)
	if item != null and item.id == &"halter" and animal.kind.can_be_ridden() and not knows.has_halter and animal.is_grown():
		found.task = &"halter"
		found.verb = "Put the halter on"
	elif item != null and item.id == &"saddlebags" and animal.kind.bag_slots > 0 and knows.bags == null and animal.is_grown():
		found.task = &"bags"
		found.verb = "Put the bags on"
	elif product != null and (product.tool != &"" or product.vessel != &""):
		found.task = &"harvest"
		found.verb = product.verb
	elif knows.has_halter and not _player.is_crouching:
		found.task = &"ride"
		found.verb = "Ride"
		found.reason = _player.rider.problem(animal)
		found.allowed = found.reason.is_empty()
		found.title += "  ·  crouch to look after it"
	else:
		found.task = &"look_after"
		found.verb = "Look after"
	return found


## Grass can be cut with a knife in the hand, where it grows high enough.
func _find_grass() -> ActionTarget:
	var held := _player.held_stack()
	if held == null or held.item.tool_tag != &"knife":
		return null
	var view := _player.camera_rig.forward()
	var ahead := _player.global_position + Vector3(view.x, 0.0, view.z).normalized() * 1.1
	if view.y > -0.12 or not meadow.is_high(ahead):
		return null
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.GRASS
	found.point = Vector3(ahead.x, _player.world.height_at(ahead.x, ahead.z), ahead.z)
	found.verb = "Cut"
	found.title = "Grass  ·  feed for goats and horses"
	return found


func _describe_site(site: BuildSite) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.SITE
	found.site = site
	found.point = site.focus_point()
	found.title = site.title() if not _player.sites.is_working() else "%s  ·  %s left" % [site.definition.display_name, WorkStrip.time_text(site.minutes_left() / (WorldClock.LIVED_PER_SECOND * _player.crafting.pace))]
	found.verb = "Stop" if _player.sites.is_working() else "Go on building"
	found.reason = _player.sites.work_problem(site).to_lower()
	found.allowed = found.reason.is_empty()
	return found


func _describe_station(station: Station, point: Vector3) -> ActionTarget:
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.STATION
	found.station = station
	found.point = point
	found.verb = station.verb()
	found.title = station.title()
	if station.state.definition.hangs_on_wall:
		_describe_light(found, station)
		return found
	if station.state.definition.is_nest:
		found.allowed = station.has_catch()
		found.reason = "empty"
		return found
	if station.state.definition.is_for_animals:
		var held := _player.held_stack()
		if held != null and held.item.is_raw_water and station.state.room_for_raw() > 0:
			found.verb = "Pour water into"
			found.task = &"pour"
		return found
	if station.state.definition.drips_minutes > 0.0:
		var held := _player.held_stack()
		if held != null and held.item.is_raw_water and station.state.room_for_raw() > 0:
			found.verb = "Pour water into"
			return found
	if station.state.drinks() > 0:
		var hint := _offer_filling(found, true)
		if found.fills != null or _player.survival.thirst <= QUENCHED:
			found.kind = ActionTarget.Kind.WATER
			found.is_clean = true
			if found.fills == null:
				found.verb = "Drink"
				found.title += hint
	return found


func _describe_light(found: ActionTarget, station: Station) -> void:
	var state := station.state
	var fuel := Session.catalogue.find(state.light_fuel())
	var slot := _light_slot(station)
	var name := fuel.display_name.to_lower()
	if slot != Inventory.NO_SLOT and state.takes_more(fuel) and (state.fuel_minutes <= 0.0 or slot == _player.held_slot):
		found.verb = "Put %s in" % (name if fuel.max_stack > 1 else ItemDefinition.a_tool(StringName(name)))
	elif state.is_lit:
		found.verb = "Put out"
	elif state.fuel_minutes <= 0.0:
		found.verb = "Light"
		found.allowed = false
		found.reason = "it needs %s" % (name if fuel.max_stack > 1 else ItemDefinition.a_tool(StringName(name)))
	else:
		found.verb = "Light"
		if state.is_too_damp():
			found.allowed = false
			found.reason = "it is too wet to light"


## Whether there is room for water in it.
func _is_vessel(slot: int, for_clean: bool) -> bool:
	var stack := _player.inventory.stack_at(slot)
	return stack != null and stack.item.filled(for_clean) != &"" and (stack.durability < 0 or stack.durability < stack.item.max_durability)


func _is_salt_vessel(slot: int) -> bool:
	var stack := _player.inventory.stack_at(slot)
	return stack != null and stack.item.fills_salt_into != &""


func vessel_for(clean: bool) -> int:
	if _is_vessel(_player.held_slot, clean):
		return _player.held_slot
	for slot in _player.inventory.size():
		if _is_vessel(slot, clean):
			return slot
	return Inventory.NO_SLOT


## Whoever holds a vessel wants to fill it, and so does whoever is not thirsty. Returns
## what to tell the others about it.
func _offer_filling(found: ActionTarget, clean: bool) -> String:
	var slot := vessel_for(clean)
	if slot == Inventory.NO_SLOT:
		return ""
	var vessel := _player.inventory.stack_at(slot).item
	if slot == _player.held_slot or _player.survival.thirst > QUENCHED:
		found.fills = Session.catalogue.find(vessel.filled(clean))
		found.verb = "Fill %s" % vessel.display_name.to_lower()
		return ""
	if slot < Player.QUICK_SLOTS:
		return "  ·  take %d in your hand to fill it" % (slot + 1)
	return "  ·  hold your %s to fill it" % vessel.display_name.to_lower()


func _describe_ice(found: ActionTarget, at: Vector3) -> ActionTarget:
	var thick := _player.world.ice.thickness_at(at.x, at.z)
	found.kind = ActionTarget.Kind.ICE
	found.point = at
	found.verb = "Cut a hole"
	var weight := Ice.PERSON_KG + _player.burden_kg()
	found.title = "Ice, %d cm  ·  %s" % [maxi(roundi(thick * 100.0), 1), "it carries you" if thick >= Ice.needed(weight) * 1.4 else ("it barely carries you" if thick >= Ice.needed(weight) else "too thin to walk on")]
	for station in stations.near(at, 3.0):
		if station.state.definition.needs_water and station.outline_gap(at) < ICE_HOLE + 0.5:
			found.title = "Ice over your %s, %d cm" % [station.state.definition.display_name.to_lower(), maxi(roundi(thick * 100.0), 1)]
	found.allowed = _ice_slot() != Inventory.NO_SLOT
	found.reason = "you need a pickaxe or an axe"
	if _ice_at.distance_to(Vector2(at.x, at.z)) < 0.6:
		found.progress = clampf(_ice_done / maxf(thick, 0.001), 0.0, 1.0)
	return found


func _find_water() -> ActionTarget:
	var view := _player.camera_rig.forward()
	var ahead := _player.global_position + Vector3(view.x, 0.0, view.z).normalized() * 1.0
	var level := _player.world.water_level_around(ahead)
	if _player.world.water_depth_around(ahead) < 0.04 or _player.global_position.y > level + 0.9:
		return null
	# Boards lie between who walks along a jetty and the water.
	if buildings.part_below(Vector3(ahead.x, _player.global_position.y + 0.3, ahead.z)) != null or stations.raft_under(Vector3(ahead.x, _player.global_position.y, ahead.z)) != null:
		return null
	var found := ActionTarget.new()
	var ice := _player.world.ice
	if ice.is_about() and not _player.world.is_underground(ahead):
		var hole := ice.hole_at(ahead.x, ahead.z, 0.75)
		if hole != null:
			ahead = Vector3(hole.at.x, ahead.y, hole.at.y)
		elif ice.thickness_at(ahead.x, ahead.z) >= Ice.SKIN * 0.5:
			return _describe_ice(found, Vector3(ahead.x, level + Ice.TOP, ahead.z))
	found.kind = ActionTarget.Kind.WATER
	found.point = Vector3(ahead.x, level, ahead.z)
	var is_flowing := _player.world.sampler.current(ahead.x, ahead.z) != Vector2.ZERO
	found.taints = RIVER_TAINT if is_flowing else LAKE_TAINT
	found.verb = "Drink"
	var hint := _offer_filling(found, false)
	found.title = "River water" if is_flowing else "Still water"
	if found.fills == null:
		if _player.survival.stomach() != SurvivalState.Stomach.WELL:
			hint = "  ·  your stomach needs boiled water"
		found.title += hint if not hint.is_empty() else ("  ·  safe in small amounts" if is_flowing else "  ·  much of it makes you ill")
	if _player.world.sampler.is_salt_water(ahead.x, ahead.z):
		found.title = "Sea"
		found.allowed = false
		found.fills = null
		found.verb = "Drink"
		found.reason = "salt water only makes you thirstier"
		for slot: int in [_player.held_slot] + range(_player.inventory.size()):
			if _is_salt_vessel(slot):
				var pot := _player.inventory.stack_at(slot).item
				found.allowed = true
				found.fills = Session.catalogue.find(pot.fills_salt_into)
				found.verb = "Fill %s" % pot.display_name.to_lower()
				found.title = "Sea  ·  boil it for salt"
				break
	return found
