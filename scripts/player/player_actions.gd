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

const REACH := 2.5
const LOOK_INTERVAL := 0.08
const DRINK_AMOUNT := 18.0
## How much being off-centre counts against being close.
const AIM_WEIGHT := 2.2
const EMPTY_SWING_COST := 3.0

var target: ActionTarget
var pickups: PickupField

var _player: Player
var _look_wait: float = 0.0
var _current: ActionTarget
var _current_slot: int = Inventory.NO_SLOT
var _using: ItemDefinition
var _use_was_held: bool = false


func setup(player: Player) -> void:
	_player = player
	_player.animator.action_hit.connect(_on_action_hit)


func is_busy() -> bool:
	return _player.animator.is_playing_action()


func cancel() -> void:
	_current = null
	_using = null
	_player.animator.cancel_action()
	_set_target(null)


func tick(delta: float) -> void:
	if _player.survival.is_dead:
		return
	_look_wait -= delta
	if _look_wait <= 0.0:
		_look_wait = LOOK_INTERVAL
		_set_target(_find_target())
	var can_start := not is_busy() and _player.mode == PlayerMovement.Mode.GROUND
	if can_start and _player.input.interact_held and target != null:
		start(target)
	elif can_start and _player.input.use_held:
		_use_held_item(not _use_was_held)
	_use_was_held = _player.input.use_held


## Begins working on a target. The effect follows when the animation lands.
func start(on: ActionTarget) -> bool:
	if on == null or is_busy():
		return false
	if not on.allowed:
		if not _use_was_held:
			notified.emit(on.reason)
		return false
	_current = on
	_current_slot = Inventory.NO_SLOT
	var clip := &"gather"
	match on.kind:
		ActionTarget.Kind.WATER:
			clip = &"drink"
		ActionTarget.Kind.RESOURCE:
			var definition := on.resource.definition
			var check := HarvestRules.check(definition, _player.inventory, _player.held_slot)
			if not check["allowed"]:
				return false
			if not _player.survival.spend_stamina(definition.stamina_cost):
				notified.emit("You need to catch your breath")
				_current = null
				return false
			_current_slot = _take_in_hand(check["slot"])
			clip = definition.animation
	_player.face_towards(on.point)
	_player.animator.play_action(clip)
	return true


func use_slot(slot: int) -> bool:
	var stack := _player.inventory.stack_at(slot)
	if stack == null or not stack.item.is_consumable() or is_busy() or _player.mode != PlayerMovement.Mode.GROUND:
		return false
	if not _player.survival.would_benefit_from(stack.item):
		notified.emit("You do not need that right now")
		return false
	_using = stack.item
	_current = null
	_current_slot = slot
	_player.animator.play_action(&"eat")
	return true


func drop_slot(slot: int, amount: int = -1) -> void:
	var stack := _player.inventory.take(slot, amount)
	if stack != null:
		pickups.drop(stack, _player.global_position + Basis(Vector3.UP, _player.facing()) * Vector3(0.0, 0.0, -0.9), _player.facing())


func _use_held_item(is_new_press: bool) -> void:
	var stack := _player.held_stack()
	if stack == null:
		return
	if stack.item.is_consumable():
		if is_new_press:
			use_slot(_player.held_slot)
	elif stack.item.is_tool():
		if target != null and target.kind == ActionTarget.Kind.RESOURCE and target.resource.definition.required_tool == stack.item.tool_tag:
			start(target)
		elif is_new_press and _player.survival.spend_stamina(EMPTY_SWING_COST):
			_current = null
			_using = null
			_player.animator.play_action(&"chop")
			swung.emit()


## Moves a tool from the pack to the quick bar when it is needed.
func _take_in_hand(slot: int) -> int:
	if slot == Inventory.NO_SLOT:
		return slot
	if slot >= Player.QUICK_SLOTS:
		_player.inventory.move(slot, _player.held_slot)
		return _player.held_slot
	_player.select_slot(slot)
	return slot


func _on_action_hit() -> void:
	if _using != null:
		_finish_using()
	elif _current != null:
		match _current.kind:
			ActionTarget.Kind.WATER:
				_player.survival.drink(DRINK_AMOUNT)
				drank.emit()
			ActionTarget.Kind.PICKUP:
				_finish_pickup(_current.pickup)
			ActionTarget.Kind.RESOURCE:
				_work_on(_current.resource)
	_current = null
	_look_wait = 0.0


func _finish_using() -> void:
	var stack := _player.inventory.stack_at(_current_slot)
	# The slot may have been rearranged while the animation was running.
	if stack != null and stack.item == _using and _player.inventory.take(_current_slot, 1) != null:
		_player.survival.consume(_using)
		item_used.emit(_using)
	_using = null


func _finish_pickup(pickup: ItemPickup) -> void:
	if not is_instance_valid(pickup) or pickup.is_queued_for_deletion():
		return
	var before := pickup.stack.count
	var left := _player.inventory.add(pickup.stack.item, before, pickup.stack.durability)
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
	var check := HarvestRules.check(definition, _player.inventory, _current_slot)
	if not check["allowed"]:
		return
	resource_hit.emit(resource)
	var done: float = world.changes.progress.get(resource.id, 0.0) + float(check["power"])
	if definition.required_tool != &"":
		var tool_item := _player.inventory.stack_at(check["slot"]).item
		if _player.inventory.wear(check["slot"], definition.tool_wear):
			tool_broke.emit(tool_item)
			notified.emit("Your %s broke" % tool_item.display_name.to_lower())
	if done < definition.work:
		world.changes.progress[resource.id] = done
		return
	world.mark_harvested(resource)
	resource_finished.emit(resource)
	var given := HarvestRules.roll(definition, resource.id, world.sampler.world_seed, world.clock.day())
	for item in given:
		_give(item, given[item], resource.transform.origin)


func _give(item: ItemDefinition, amount: int, from: Vector3) -> void:
	var left := _player.inventory.add(item, amount)
	if left < amount:
		collected.emit(item, amount - left)
	if left > 0:
		notified.emit("Your pack is full")
	while left > 0:
		var piece := mini(left, item.max_stack)
		pickups.drop(ItemStack.new(item, piece), from.lerp(_player.global_position, 0.6) + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4)), randf() * TAU)
		left -= piece


func _set_target(found: ActionTarget) -> void:
	if (found == null and target == null) or (found != null and found.is_same_as(target)):
		return
	target = found
	target_changed.emit(target)


func _find_target() -> ActionTarget:
	if _player.mode != PlayerMovement.Mode.GROUND:
		return null
	var best: ActionTarget
	var best_score := INF
	for pickup in pickups.near(_player.global_position, REACH):
		var score := _score(pickup.global_position)
		if score < best_score:
			best_score = score
			best = ActionTarget.new()
			best.kind = ActionTarget.Kind.PICKUP
			best.pickup = pickup
			best.point = pickup.global_position
			best.verb = "Take"
			best.title = pickup.stack.item.display_name + (" ×%d" % pickup.stack.count if pickup.stack.count > 1 else "")
	for resource in _player.world.harvestable_near(_player.global_position, REACH):
		var score := _score(resource.focus_point())
		if score < best_score:
			best_score = score
			best = _describe(resource)
	return best if best != null else _find_water()


## Lower is better. INF when it is behind the player's view.
func _score(point: Vector3) -> float:
	var view := _player.camera_rig.forward()
	var from_body := point - _player.global_position
	var flat := Vector3(from_body.x, 0.0, from_body.z)
	if flat.length() > 0.9 and flat.normalized().dot(Vector3(view.x, 0.0, view.z).normalized()) < 0.35:
		return INF
	var from_eye := (point - _player.camera_rig.camera.global_position).normalized()
	return flat.length() + (1.0 - from_eye.dot(view)) * AIM_WEIGHT * 10.0


func _describe(resource: PlacedResource) -> ActionTarget:
	var definition := resource.definition
	var check := HarvestRules.check(definition, _player.inventory, _player.held_slot)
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


func _find_water() -> ActionTarget:
	var view := _player.camera_rig.forward()
	var ahead := _player.global_position + Vector3(view.x, 0.0, view.z).normalized() * 1.0
	var level := _player.world.water_level_at(ahead.x, ahead.z)
	if _player.world.water_depth(ahead.x, ahead.z) < 0.04 or _player.global_position.y > level + 0.9:
		return null
	var found := ActionTarget.new()
	found.kind = ActionTarget.Kind.WATER
	found.point = Vector3(ahead.x, level, ahead.z)
	found.title = "Fresh Water"
	found.verb = "Drink"
	if _player.world.sampler.is_salt_water(ahead.x, ahead.z):
		found.title = "Sea"
		found.allowed = false
		found.reason = "salt water only makes you thirstier"
	return found
