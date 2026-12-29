class_name Player
extends CharacterBody3D
## Moves the player's body through the world and ties the parts together:
## survival, inventory, camera, animation and actions each live in their own class.

signal landed(impact_speed: float)
signal entered_water
signal died(cause: String)

const STAND_HEIGHT := 1.76
const CROUCH_HEIGHT := 1.18
const QUICK_SLOTS := 8
const SLOTS := 32
## Share of the pace that knee-deep snow takes away.
const SNOW_SLOWS := 0.3

@export var movement: PlayerMovement
@export var body_shape: CollisionShape3D
@export var camera_rig: PlayerCamera
@export var animator: PlayerAnimator
@export var actions: PlayerActions
@export var builder: PlayerBuilder
@export var weapons: PlayerWeapons
@export var angler: PlayerAngler

var input := PlayerInput.new()
var inventory := Inventory.new(SLOTS)
var equipment := Equipment.new()
## Work done by hand. It goes on while walking.
var crafting: CraftingQueue
var skills := Skills.new()
var knowledge := Knowledge.new(Session.recipes, skills)
var survival: SurvivalState
var world: GameWorld
## Off while a menu is open or a test drives the player.
var reads_devices: bool = true
var mode := PlayerMovement.Mode.GROUND
var is_crouching: bool = false
var is_asleep: bool = false
## Fresh snow around the legs, 0 to 1.
var snow_depth: float = 0.0
var exertion := SurvivalState.Exertion.RESTING
var held_slot: int = 0:
	set = select_slot

var _facing: float = 0.0
var _jump_was_held: bool = false
var _light_used: float = 0.0


func setup(p_world: GameWorld, rules: SurvivalRules) -> void:
	world = p_world
	survival = SurvivalState.new(rules)
	survival.died.connect(_on_died)
	crafting = CraftingQueue.new(Session.recipes)
	crafting.knowledge = knowledge
	skills.changed.connect(_use_skills)
	_use_skills()
	inventory.changed.connect(_refresh_held_item)
	equipment.changed.connect(func() -> void: animator.show_worn(equipment))
	actions.setup(self)
	camera_rig.setup(self)
	_refresh_held_item()


func place_at(at: Vector3, yaw: float) -> void:
	global_position = at
	velocity = Vector3.ZERO
	# Not standing anywhere until the ground there was really touched.
	mode = PlayerMovement.Mode.AIR
	_facing = yaw
	animator.rotation.y = yaw
	reset_physics_interpolation()


func facing() -> float:
	return _facing


func face_towards(target: Vector3) -> void:
	var away := target - global_position
	if Vector2(away.x, away.z).length() > 0.1:
		_facing = atan2(-away.x, -away.z)


func held_stack() -> ItemStack:
	return inventory.stack_at(held_slot)


## What the legs feel: everything carried and worn, less what the basket takes off.
func burden_kg() -> float:
	return inventory.total_weight() + equipment.total_weight() - equipment.carry_bonus_kg()


func can_work() -> bool:
	return not survival.is_dead and mode == PlayerMovement.Mode.GROUND and not actions.is_busy() and not is_asleep and weapons.step == PlayerWeapons.Step.READY and not angler.is_casting()


## A light burns down while it is held, faster in the rain. Returns what has just gone out, or null.
func burn_light(minutes: float, rain: float = 0.0) -> ItemDefinition:
	var stack := held_stack()
	if stack == null or stack.item.light_range <= 0.0 or mode == PlayerMovement.Mode.SWIMMING:
		return null
	var light := stack.item
	_light_used += minutes * (1.0 if light.sheds_rain else 1.0 + rain)
	var whole := floori(_light_used)
	_light_used -= whole
	if whole <= 0 or not inventory.wear(held_slot, whole):
		return null
	if light.leaves_behind != &"":
		inventory.put(held_slot, ItemStack.new(Session.catalogue.find(light.leaves_behind), 1))
	return light


func select_slot(slot: int) -> void:
	held_slot = posmod(slot, QUICK_SLOTS)
	if survival != null:
		_refresh_held_item()


func _physics_process(delta: float) -> void:
	_stay_in_world()
	# Without ground underneath, wait for it instead of falling.
	if world == null or not world.is_solid_at(global_position.x, global_position.z):
		return
	if reads_devices:
		input.read_devices()
	if survival.is_dead or is_asleep:
		input.clear()
	else:
		actions.tick(delta)
		builder.tick(delta)
		weapons.tick(delta)
		angler.tick(delta)
	var depth := maxf(world.water_level_around(global_position) - global_position.y, 0.0)
	_update_mode(depth)
	match mode:
		PlayerMovement.Mode.SWIMMING:
			_swim(delta)
		_:
			_move_on_land(delta, depth)
	var fall_speed := -velocity.y
	var was_airborne := mode == PlayerMovement.Mode.AIR
	_climb_step(delta)
	move_and_slide()
	if mode != PlayerMovement.Mode.SWIMMING:
		mode = PlayerMovement.Mode.GROUND if is_on_floor() else PlayerMovement.Mode.AIR
		if was_airborne and mode == PlayerMovement.Mode.GROUND:
			_land(fall_speed)
	animator.rotation.y = lerp_angle(animator.rotation.y, _facing, 1.0 - exp(-12.0 * delta))
	survival.advance_stamina(delta, exertion)
	survival.soak(1.0 if mode == PlayerMovement.Mode.SWIMMING else depth / movement.swim_depth * 0.7)
	animator.show_movement(self)


func _move_on_land(delta: float, depth: float) -> void:
	_update_crouch()
	var wish := _wished_direction()
	var speed := _pick_speed(wish) * movement.speed_factor(depth, burden_kg()) * survival.foot_pace()
	if actions.is_busy() or angler.is_casting():
		speed = 0.0
	speed = minf(speed, weapons.pace_limit()) * (1.0 - SNOW_SLOWS * snow_depth * equipment.snow_share())
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var pace := movement.air_acceleration
	if is_on_floor():
		pace = movement.acceleration if speed > flat.length() else movement.braking
	flat = flat.lerp(wish * speed, 1.0 - exp(-pace * delta))
	velocity.x = flat.x
	velocity.z = flat.z
	animator.is_backing = false
	if weapons.is_aiming() or weapons.step == PlayerWeapons.Step.THROWING:
		_stand_for_aim(wish, delta)
	elif wish.length() > 0.1 and speed > 0.0:
		_facing = lerp_angle(_facing, atan2(-wish.x, -wish.z), 1.0 - exp(-10.0 * delta))
	if is_on_floor():
		var wants_jump := input.jump and not _jump_was_held and not actions.is_busy()
		if wants_jump and is_crouching:
			_try_stand()
		elif wants_jump and not movement.is_overloaded(burden_kg()) \
				and survival.spend_stamina(survival.rules.jump_cost):
			velocity.y = movement.jump_velocity
			animator.play_jump()
	else:
		velocity.y -= movement.gravity * delta
	_jump_was_held = input.jump


## Sideways to the target. The legs go forwards or backwards, whichever turns them less.
func _stand_for_aim(wish: Vector3, delta: float) -> void:
	var wanted := camera_rig.yaw - 0.55
	if wish.length() > 0.1:
		var ahead := angle_difference(wanted, atan2(-wish.x, -wish.z))
		var back := angle_difference(wanted, atan2(wish.x, wish.z))
		animator.is_backing = absf(back) < absf(ahead)
		wanted += clampf(back if animator.is_backing else ahead, -0.9, 0.9)
	_facing = lerp_angle(_facing, wanted, 1.0 - exp(-11.0 * delta))


## Lifts the body onto a low ledge in its way, such as a foundation, a threshold or a
## flat stone. A capsule alone would stop at them.
func _climb_step(delta: float) -> void:
	var ahead := Vector3(velocity.x, 0.0, velocity.z) * delta
	if not is_on_floor() or ahead.length() < 0.004:
		return
	# Far enough for the round end of the capsule to rest on the edge.
	ahead = ahead.normalized() * maxf(ahead.length(), 0.12)
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, ahead, hit) or hit.get_normal().y > cos(floor_max_angle):
		return
	var raised := global_transform.translated(Vector3.UP * movement.step_height)
	if test_move(global_transform, Vector3.UP * movement.step_height) or test_move(raised, ahead):
		return
	if test_move(raised.translated(ahead), Vector3.DOWN * movement.step_height, hit) and hit.get_normal().y > cos(floor_max_angle):
		var rise := movement.step_height + hit.get_travel().y
		if rise > 0.02:
			global_position += Vector3.UP * (rise + 0.005) + ahead


func _swim(delta: float) -> void:
	is_crouching = false
	_apply_height(STAND_HEIGHT)
	var wish := _wished_direction()
	var target := wish * movement.swim_speed * minf(movement.speed_factor(0.0, burden_kg()), 1.0)
	# Rivers carry a swimmer along.
	var stream := world.sampler.current(global_position.x, global_position.z)
	target += Vector3(stream.x, 0.0, stream.y)
	velocity.x = lerpf(velocity.x, target.x, 1.0 - exp(-3.0 * delta))
	velocity.z = lerpf(velocity.z, target.z, 1.0 - exp(-3.0 * delta))
	var float_at := world.water_level_around(global_position) - movement.float_depth
	velocity.y = lerpf(velocity.y, clampf((float_at - global_position.y) * 3.0, -2.0, 2.0), 1.0 - exp(-4.0 * delta))
	if wish.length() > 0.1:
		_facing = lerp_angle(_facing, atan2(-wish.x, -wish.z), 1.0 - exp(-5.0 * delta))
	exertion = SurvivalState.Exertion.SWIMMING
	_jump_was_held = input.jump


func _update_mode(depth: float) -> void:
	var water_here := world.water_depth_around(global_position)
	if mode != PlayerMovement.Mode.SWIMMING:
		if depth > movement.swim_depth and water_here > movement.swim_depth:
			mode = PlayerMovement.Mode.SWIMMING
			velocity.y *= 0.25
			entered_water.emit()
	elif water_here < movement.swim_depth - 0.12:
		mode = PlayerMovement.Mode.GROUND


func _pick_speed(wish: Vector3) -> float:
	if wish.length() < 0.1:
		exertion = SurvivalState.Exertion.RESTING
		return 0.0
	if is_crouching:
		exertion = SurvivalState.Exertion.WALKING
		return movement.crouch_speed
	if input.sprint and survival.can_sprint() and not movement.is_overloaded(burden_kg()):
		exertion = SurvivalState.Exertion.SPRINTING
		return movement.sprint_speed
	# A stick pushed only part of the way walks.
	if input.walk or input.move.length() < 0.55:
		exertion = SurvivalState.Exertion.WALKING
		return movement.walk_speed
	exertion = SurvivalState.Exertion.RUNNING
	return movement.run_speed


func _wished_direction() -> Vector3:
	if input.move.length() < 0.05:
		return Vector3.ZERO
	return (Basis(Vector3.UP, camera_rig.yaw) * Vector3(input.move.x, 0.0, input.move.y)).normalized()


func _update_crouch() -> void:
	if input.crouch_pressed:
		input.crouch_pressed = false
		if is_crouching:
			_try_stand()
		else:
			is_crouching = true
			_apply_height(CROUCH_HEIGHT)


func _try_stand() -> void:
	var room := PhysicsShapeQueryParameters3D.new()
	var head := SphereShape3D.new()
	head.radius = 0.24
	room.shape = head
	room.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * (STAND_HEIGHT - 0.26))
	room.collision_mask = GameLayers.SOLID
	if get_world_3d().direct_space_state.intersect_shape(room, 1).is_empty():
		is_crouching = false
		_apply_height(STAND_HEIGHT)


func _apply_height(height: float) -> void:
	var capsule := body_shape.shape as CapsuleShape3D
	if not is_equal_approx(capsule.height, height):
		capsule.height = height
		body_shape.position.y = height * 0.5


func _land(impact_speed: float) -> void:
	landed.emit(impact_speed)
	if impact_speed > 4.0:
		animator.play_landing()
	survival.fall(impact_speed)


func _stay_in_world() -> void:
	var limit := world.sampler.half_size - 4.0
	global_position.x = clampf(global_position.x, -limit, limit)
	global_position.z = clampf(global_position.z, -limit, limit)
	# Safety net: nobody falls out of the world, whatever goes wrong.
	var ground := world.ground_under(global_position)
	if global_position.y < ground - 2.0:
		global_position.y = ground + 0.1
		velocity = Vector3.ZERO


func _use_skills() -> void:
	crafting.pace = skills.pace(&"crafting")
	survival.sprint_effort = skills.effort(&"exploring")


func _refresh_held_item() -> void:
	var stack := held_stack()
	animator.show_held_item(stack.item if stack != null else null)


func _on_died(cause: String) -> void:
	actions.cancel()
	weapons.cancel()
	angler.stop()
	animator.play_death()
	died.emit(cause)
