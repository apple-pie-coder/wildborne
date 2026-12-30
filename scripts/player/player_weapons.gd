class_name PlayerWeapons
extends Node
## Bow, spear and every tool that can strike an animal. Holding the button takes aim,
## letting go shoots or throws, a tap with a spear thrusts.

signal shot(item: ItemDefinition)
signal thrown(item: ItemDefinition)
signal struck(animal: Animal, at: Vector3, has_killed: bool)
signal notified(text: String)
signal aim_changed

const DRAW_SECONDS := 0.85
## A shorter press is a thrust, not a throw.
const TAP_SECONDS := 0.2
const RAISE_SECONDS := 0.35
const THROW_SECONDS := 0.34
const LEAVES_HAND_AT := 0.62
const THRUST_SECONDS := 0.5
const DRAW_COST := 3.0
const HOLD_COST_PER_SECOND := 4.0
const THRUST_COST := 5.0
const THROW_COST := 7.0
const LEAST_DRAW := 0.3
## A shot straight ahead meets the crosshair at this distance.
const ZEROED_AT := 24.0
const AIMS_AT_MOST := 90.0

enum Step { READY, AIMING, THROWING, THRUSTING }

var missiles: MissileField
var wildlife: Wildlife
var step := Step.READY
## 0 is a slack string, 1 a full draw.
var draw: float = 0.0

var _player: Player
var _pressed: float = -1.0
var _progress: float = 0.0
var _has_acted: bool = false
var _was_held: bool = false
var _slot: int = 0


func setup(player: Player, p_missiles: MissileField, p_wildlife: Wildlife) -> void:
	_player = player
	missiles = p_missiles
	wildlife = p_wildlife


## Whether this kind of thing is used here and not swung like an axe.
static func handles(item: ItemDefinition) -> bool:
	return item.throw_speed > 0.0


func is_aiming() -> bool:
	return step == Step.AIMING


func is_busy() -> bool:
	return step == Step.THROWING or step == Step.THRUSTING


func cancel() -> void:
	step = Step.READY
	draw = 0.0
	_pressed = -1.0
	aim_changed.emit()


func tick(delta: float) -> void:
	var stack := _player.held_stack()
	var held := _player.input.use_held
	var is_new := held and not _was_held
	_was_held = held
	if stack == null or not handles(stack.item) or _player.mode == PlayerMovement.Mode.SWIMMING or _player.actions.is_busy():
		if step != Step.READY:
			cancel()
		return
	if step != Step.READY and _slot != _player.held_slot:
		cancel()
		return
	var is_bow := stack.item.shoots != &""
	match step:
		Step.READY:
			if is_new and _player.guard.is_up:
				# Out of the guard there is only the quick thrust, and the guard is back right after it.
				if not is_bow and _may_begin(stack.item):
					_slot = _player.held_slot
					_thrust()
			elif is_new and _player.mode == PlayerMovement.Mode.GROUND and _may_begin(stack.item):
				_pressed = 0.0
				_slot = _player.held_slot
				if is_bow:
					_begin_aim()
			elif _pressed >= 0.0:
				_pressed += delta
				if not held:
					_pressed = -1.0
					_thrust()
				elif _pressed >= TAP_SECONDS:
					_begin_aim()
		Step.AIMING:
			_aim(delta, held, stack.item, is_bow)
		Step.THROWING, Step.THRUSTING:
			_carry_on(delta, stack)


## Speed of the legs while the arms are busy, or INF.
func pace_limit() -> float:
	if step == Step.AIMING or step == Step.THROWING:
		return _player.movement.walk_speed * 0.8
	return 0.6 if step == Step.THRUSTING else INF


## The living animal that a blow with this reach would meet, or null.
func animal_ahead(reach: float) -> Animal:
	var best: Animal
	var best_gap := reach
	var ahead := Basis(Vector3.UP, _player.facing()) * Vector3.FORWARD
	for animal in wildlife.animals:
		var away := animal.global_position - _player.global_position
		if absf(away.y) > 1.6:
			continue
		away.y = 0.0
		var gap := away.length() - animal.kind.length_m * 0.3
		if gap < best_gap and (gap < 0.5 or away.normalized().dot(ahead) > 0.45):
			best_gap = gap
			best = animal
	return best


## A blow lands. Returns whether it met anything.
func strike(item: ItemDefinition, slot: int) -> bool:
	var animal := animal_ahead(item.reach_m)
	if animal == null:
		return false
	var at := animal.global_position + Vector3.UP * animal.kind.height_m * 0.65
	var has_killed := animal.hurt(item.damage, _player.global_position, true)
	struck.emit(animal, at, has_killed)
	if _player.inventory.wear_tool(slot, 1):
		_player.actions.tool_broke.emit(item)
		notified.emit("Your %s broke" % item.display_name.to_lower())
	return true


## Where the crosshair points: an animal, something solid, or far away.
func aim_point() -> Vector3:
	var eye := _player.camera_rig.camera.global_position
	var way := _player.camera_rig.forward()
	# Nothing between the camera and the shoulder is meant.
	var from := eye + way * maxf((_player.global_position + Vector3.UP * 1.4 - eye).dot(way) + 0.6, 0.0)
	var to := eye + way * AIMS_AT_MOST
	var best := to
	var query := PhysicsRayQueryParameters3D.create(from, to, GameLayers.SOLID)
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		best = hit["position"]
	var met := wildlife.met_by(from, best)
	return met["point"] if not met.is_empty() else best


func _may_begin(item: ItemDefinition) -> bool:
	if item.shoots != &"" and _player.inventory.count_of(item.shoots) == 0:
		notified.emit("You have no arrows")
		return false
	if not _player.survival.spend_stamina(DRAW_COST):
		notified.emit("You need to catch your breath")
		return false
	return true


func _begin_aim() -> void:
	step = Step.AIMING
	draw = 0.0
	_pressed = -1.0
	aim_changed.emit()


func _aim(delta: float, held: bool, item: ItemDefinition, is_bow: bool) -> void:
	draw = minf(draw + delta / (DRAW_SECONDS if is_bow else RAISE_SECONDS), 1.0)
	if draw >= 1.0 and not _player.survival.spend_stamina(HOLD_COST_PER_SECOND * delta):
		# The arms give out.
		notified.emit("Your arms are too tired")
		cancel()
		return
	if held:
		return
	if draw < LEAST_DRAW:
		cancel()
	elif is_bow:
		_shoot(item)
	elif Settings.read(&"switch_work") and animal_ahead(item.reach_m) != null:
		# Without holding there is no short press, so whatever stands close gets the tip.
		_thrust()
	else:
		step = Step.THROWING
		_progress = 0.0
		_has_acted = false
		_player.survival.spend_stamina(THROW_COST)
		aim_changed.emit()


func _shoot(item: ItemDefinition) -> void:
	var arrow := Session.catalogue.find(item.shoots)
	var pull := smoothstep(0.0, 1.0, draw)
	if _player.inventory.remove(item.shoots, 1):
		var from := _player.animator.missile_point()
		missiles.launch(arrow, -1, from, _velocity(from, item.throw_speed * lerpf(0.4, 1.0, pull)), item.throw_damage * lerpf(0.35, 1.0, pull))
		shot.emit(item)
		if _player.inventory.wear_tool(_slot, 1):
			_player.actions.tool_broke.emit(item)
			notified.emit("Your %s broke" % item.display_name.to_lower())
	cancel()


func _thrust() -> void:
	step = Step.THRUSTING
	_progress = 0.0
	_has_acted = false
	_player.survival.spend_stamina(THRUST_COST)
	var animal := animal_ahead(4.0)
	_player.face_towards(animal.global_position if animal != null else _player.global_position + _player.camera_rig.forward())
	aim_changed.emit()


func _carry_on(delta: float, stack: ItemStack) -> void:
	var is_throw := step == Step.THROWING
	_progress += delta / (THROW_SECONDS if is_throw else THRUST_SECONDS)
	draw = clampf(_progress, 0.0, 1.0)
	if not _has_acted and _progress >= (LEAVES_HAND_AT if is_throw else 0.45):
		_has_acted = true
		if is_throw:
			var from := _player.animator.missile_point()
			var item := stack.item
			missiles.launch(item, maxi(stack.durability - 2, 1), from, _velocity(from, item.throw_speed), item.throw_damage)
			_player.inventory.take(_slot, 1)
			thrown.emit(item)
			cancel()
			return
		_player.actions.swung.emit()
		strike(stack.item, _slot)
	if _progress >= 1.0:
		cancel()


## Towards the crosshair, a little higher because everything falls on its way.
func _velocity(from: Vector3, speed: float) -> Vector3:
	var to := aim_point()
	var gap := minf(from.distance_to(to), ZEROED_AT)
	var seconds := gap / speed
	return (to + Vector3.UP * 0.5 * MissileField.GRAVITY * seconds * seconds * maxf(from.distance_to(to) / maxf(gap, 0.1), 1.0) - from).normalized() * speed
