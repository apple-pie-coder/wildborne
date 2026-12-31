class_name Player
extends CharacterBody3D
## Moves the player's body through the world and ties the parts together:
## survival, inventory, camera, animation and actions each live in their own class.

signal landed(impact_speed: float)
signal entered_water
signal died(cause: String)
## Out of the water, onto a jetty or a raft.
signal climbed_out(at: Vector3)

const STAND_HEIGHT := 1.76
const CROUCH_HEIGHT := 1.18
const QUICK_SLOTS := 8
const SLOTS := 32
## Share of the pace that knee-deep snow takes away.
const SNOW_SLOWS := 0.3
## Metres per second at which a landing goes into the knees even at a run.
const HARD_LANDING := 7.5
## Metres to the surface that a swing with both hands needs, and how fast one steps back.
const SWING_ROOM := 0.85
const STEP_BACK_SPEED := 1.5
## Going up to something, and the room that is left before what is in the way.
const WALKS_UP_SPEED := 2.4
const ELBOW_ROOM := 0.42
## How fast one is shoved aside by an animal.
const SHOVED_SPEED := 2.5
const FLY_SPEED := 9.0
## Share of the grip that is left on bare ice.
const ICE_GRIP := 0.22
## Above the ground, in metres.
const FLY_HEIGHT := 120.0
## Seen through their own eyes: how far head and shoulders turn before the feet come along.
const FEET_FOLLOW_AT := 0.85
const FEET_TURN_SPEED := 4.2

@export var movement: PlayerMovement
@export var body_shape: CollisionShape3D
@export var camera_rig: PlayerCamera
@export var animator: PlayerAnimator
@export var actions: PlayerActions
@export var builder: PlayerBuilder
@export var weapons: PlayerWeapons
@export var angler: PlayerAngler

var input := PlayerInput.new()
var sailor := PlayerSailor.new()
var diver := PlayerDiver.new()
var rider := PlayerRider.new()
var digger := PlayerDigger.new()
var sites := PlayerSites.new()
var guard := PlayerGuard.new()
var voice := Voice.new()
## Who this is.
var looks: Looks = Session.looks
## The edge one is pulling oneself up on right now, or null.
var ledge: Ledge
var inventory := Inventory.new(SLOTS)
var equipment := Equipment.new()
## Work done by hand. It goes on while walking.
var crafting: CraftingQueue
var skills := Skills.new()
var knowledge := Knowledge.new(Session.recipes, skills)
var survival: SurvivalState
var world: GameWorld
## Their bodies are in the way too.
var wildlife: Wildlife
## Off while a menu is open or a test drives the player.
var reads_devices: bool = true
var mode := PlayerMovement.Mode.GROUND
var is_crouching: bool = false
var is_asleep: bool = false
## Fresh snow around the legs, 0 to 1.
var snow_depth: float = 0.0
## The ice around, with what of it is under the feet. Null in tests without a game.
var ice_field: IceField
## The feet step round on the spot, after the shoulders.
var is_turning_feet: bool = false
var exertion := SurvivalState.Exertion.RESTING
var held_slot: int = 0:
	set = select_slot

## Moves through the air and through everything else.
var can_fly: bool = false:
	set(wanted):
		if can_fly and not wanted:
			_set_down()
		can_fly = wanted
var _facing: float = 0.0
var _jump_was_held: bool = false
## True only while a landing hurts.
var _has_fallen: bool = false
var _step_back: float = 0.0
var _back_way := Vector3.ZERO
var _back_speed: float = STEP_BACK_SPEED
var _light_used: float = 0.0


func setup(p_world: GameWorld, rules: SurvivalRules) -> void:
	world = p_world
	survival = SurvivalState.new(rules)
	take_rules(rules)
	survival.died.connect(_on_died)
	crafting = CraftingQueue.new(Session.recipes)
	crafting.knowledge = knowledge
	skills.changed.connect(_use_skills)
	_use_skills()
	inventory.changed.connect(_refresh_held_item)
	equipment.changed.connect(func() -> void: animator.show_worn(equipment))
	equipment.condition_changed.connect(func() -> void: animator.show_condition(equipment))
	diver.setup(self)
	sailor.setup(self)
	sailor.took_paddle.connect(func(_raft: Raft) -> void: _refresh_held_item())
	sailor.put_paddle_away.connect(func(_raft: Raft) -> void: _refresh_held_item())
	rider.setup(self)
	rider.mounted.connect(func(_animal: Animal) -> void: _refresh_held_item())
	rider.dismounted.connect(func(_animal: Animal) -> void: _refresh_held_item())
	actions.setup(self)
	guard.setup(self)
	add_child(voice)
	voice.setup(self)
	camera_rig.setup(self)
	_refresh_held_item()


func take_rules(rules: SurvivalRules) -> void:
	survival.rules = rules
	inventory.wear_factor = rules.wear_factor


func place_at(at: Vector3, yaw: float) -> void:
	diver.stop()
	sailor.stop()
	rider.stop(false)
	sites.leave()
	ledge = null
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


## Turns the body bit by bit.
func turn_to(yaw: float, pace: float, delta: float) -> void:
	_facing = lerp_angle(_facing, yaw, 1.0 - exp(-pace * delta))


## Moves the point that counts as the body's place up or down within it. Nothing is seen of that.
func shift_origin(up: float) -> void:
	global_position.y += up
	animator.shift_model(-up)
	camera_rig.shift_height(-up)
	reset_physics_interpolation()


## Below the surface the body takes the room of somebody who lies.
func lie_flat(flat: bool) -> void:
	_apply_height(PlayerDiver.BODY_HEIGHT if flat else STAND_HEIGHT)


## Turns the body at once, with what it stands on.
func face_along(yaw: float) -> void:
	animator.rotation.y += angle_difference(_facing, yaw) if sailor.is_steering() else 0.0
	_facing = yaw


func held_stack() -> ItemStack:
	return inventory.stack_at(held_slot)


## What the legs feel: everything carried and worn, less what the basket takes off.
func burden_kg() -> float:
	if Session.cheats.is_on(&"noweight"):
		return 0.0
	return inventory.total_weight() + equipment.total_weight() - equipment.carry_bonus_kg()


func can_work() -> bool:
	return not sites.is_working() and not survival.is_dead and mode == PlayerMovement.Mode.GROUND and not actions.is_busy() and not is_asleep and ledge == null and not sailor.is_steering() and not rider.is_riding() and weapons.step == PlayerWeapons.Step.READY and not angler.is_casting()


## A light burns down while it is held, faster in the rain. Returns what has just gone out, or null.
func burn_light(minutes: float, rain: float = 0.0) -> ItemDefinition:
	var stack := held_stack()
	if stack == null or stack.item.light_range <= 0.0 or mode == PlayerMovement.Mode.SWIMMING or sailor.is_steering() or rider.is_riding() or Session.cheats.is_on(&"nowear"):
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


## Lies down to sleep, right here or on a bed.
func lie_down(bed: Station = null) -> void:
	sailor.stop()
	rider.stop()
	sites.leave()
	is_asleep = true
	is_crouching = false
	_apply_height(STAND_HEIGHT)
	actions.cancel()
	weapons.cancel()
	angler.stop()
	if bed == null:
		animator.lie_down()
		return
	var way := bed.lying_way()
	# Along the bed, whichever way round is less of a turn.
	var yaw := atan2(-way.z, way.x)
	if absf(angle_difference(_facing, yaw)) > PI * 0.5:
		yaw = wrapf(yaw + PI, -PI, PI)
	_facing = yaw
	animator.lie_down(bed.lying_spot() - global_position, yaw, true)


func get_up() -> void:
	is_asleep = false
	animator.get_up()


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
		input.has_work = actions.has_more_work()
		var tool := held_stack().item if held_stack() != null else null
		input.holds_weapon = tool != null and PlayerWeapons.handles(tool)
		input.is_tapping = tool != null and (PlayerAngler.handles(tool) or tool.tool_tag == PlayerBuilder.TOOL)
		input.read_devices(delta)
	if survival.is_dead or is_asleep:
		input.clear()
		guard.drop()
		sites.leave()
	elif sailor.is_steering() or rider.is_riding() or ledge != null:
		sites.leave()
		actions.tick(delta)
	else:
		# First, because its presses are not meant for anything else.
		sites.tick(delta)
		actions.tick(delta)
		builder.tick(delta)
		digger.tick(delta)
		guard.tick(delta)
		weapons.tick(delta)
		angler.tick(delta)
	if can_fly and not survival.is_dead:
		diver.stop()
		sailor.stop()
		rider.stop()
		ledge = null
		_fly(delta)
		return
	if ledge != null:
		_pull_up(delta)
		return
	if sailor.is_steering():
		_sail(delta)
		return
	if rider.is_riding():
		_ride(delta)
		return
	if diver.is_under:
		_dive(delta)
		return
	var depth := maxf(world.water_level_around(global_position) - global_position.y, 0.0)
	_update_mode(depth)
	diver.breathe(delta)
	match mode:
		PlayerMovement.Mode.SWIMMING:
			_swim(delta)
		_:
			_move_on_land(delta, depth)
	var fall_speed := -velocity.y
	var was_airborne := mode == PlayerMovement.Mode.AIR
	_give_way(delta)
	_climb_step(delta)
	move_and_slide()
	_slide_off(delta)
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
	var speed := _pick_speed(wish) * Session.cheats.number(&"speed") * movement.speed_factor(depth, burden_kg()) * survival.foot_pace()
	if actions.is_busy() or angler.is_casting() or animator.is_rising():
		speed = 0.0
	speed = minf(minf(speed, weapons.pace_limit()), guard.pace_limit()) * (1.0 - SNOW_SLOWS * snow_depth * equipment.snow_share())
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var pace := movement.air_acceleration
	if is_on_floor():
		pace = movement.acceleration if speed > flat.length() else movement.braking
		if ice_field != null and ice_field.under_feet > 0.0:
			# Snow on it helps the feet.
			pace *= lerpf(ICE_GRIP, 1.0, smoothstep(0.1, 0.6, snow_depth))
	flat = flat.lerp(wish * speed, 1.0 - exp(-pace * delta))
	if _step_back > 0.0 and is_on_floor():
		flat = _back_way * minf(_back_speed, _step_back / delta)
		_step_back -= flat.length() * delta
		if _step_back < 0.001:
			# A rest too small to walk would hold the feet for ever.
			_step_back = 0.0
	velocity.x = flat.x
	velocity.z = flat.z
	animator.is_backing = false
	is_turning_feet = is_turning_feet and camera_rig.is_own_view()
	if weapons.is_aiming() or weapons.step == PlayerWeapons.Step.THROWING:
		_stand_for_aim(wish, delta)
	elif guard.is_up:
		_stand_by(guard.yaw, wish if speed > 0.0 else Vector3.ZERO, 14.0, delta)
	elif sites.is_choosing() and not actions.is_busy():
		# The place goes with the look, and so does the body.
		_stand_by(camera_rig.yaw, wish if speed > 0.0 else Vector3.ZERO, 10.0, delta)
	elif camera_rig.is_own_view():
		_stand_by_view(wish if speed > 0.0 else Vector3.ZERO, delta)
	elif wish.length() > 0.1 and speed > 0.0:
		_facing = lerp_angle(_facing, atan2(-wish.x, -wish.z), 1.0 - exp(-10.0 * delta))
	if is_on_floor():
		var wants_jump := input.jump and not _jump_was_held and not actions.is_busy()
		if wants_jump and guard.is_up:
			guard.dodge(wish)
		elif wants_jump and is_crouching:
			_try_stand()
		elif wants_jump and not movement.is_overloaded(burden_kg()) \
				and survival.spend_stamina(survival.rules.jump_cost):
			velocity.y = movement.jump_velocity * sqrt(Session.cheats.number(&"jump"))
			animator.play_jump(flat.length())
			voice.say(&"jump", Voice.NOW_AND_THEN)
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


## The body belongs to the view. Walking, it goes sideways and backwards without turning
## round. Standing, the head goes first and the feet follow when the shoulders cannot.
func _stand_by_view(wish: Vector3, delta: float) -> void:
	var look := camera_rig.yaw
	if wish.length() > 0.1:
		is_turning_feet = false
		_stand_by(look, wish, 10.0, delta)
		return
	if actions.is_busy() or animator.is_at_a_door():
		return
	var gap := angle_difference(_facing, look)
	if absf(gap) > FEET_FOLLOW_AT:
		is_turning_feet = true
	if is_turning_feet:
		_facing = wrapf(_facing + clampf(gap, -FEET_TURN_SPEED * delta, FEET_TURN_SPEED * delta), -PI, PI)
		is_turning_feet = absf(gap) > 0.1


## The chest towards `look`. The legs go sideways, ahead or back, without the body turning round.
func _stand_by(look: float, wish: Vector3, pace: float, delta: float) -> void:
	var turn := 0.0
	if wish.length() > 0.1:
		var ahead := angle_difference(look, atan2(-wish.x, -wish.z))
		var back := angle_difference(look, atan2(wish.x, wish.z))
		animator.is_backing = absf(back) < absf(ahead) - 0.05
		turn = clampf(back if animator.is_backing else ahead, -0.8, 0.8)
	_facing = lerp_angle(_facing, look + turn, 1.0 - exp(-pace * delta))


## A short way in a direction, for example out of the way of a door.
func step_aside(way: Vector3, length: float, speed: float = STEP_BACK_SPEED) -> void:
	_back_way = (way * Vector3(1, 0, 1)).normalized()
	_step_back = length
	_back_speed = speed


func is_stepping() -> bool:
	return _step_back > 0.0


func _dive(delta: float) -> void:
	mode = PlayerMovement.Mode.SWIMMING
	is_crouching = false
	input.crouch_pressed = false
	diver.advance(delta)
	move_and_slide()
	diver.look_for_air()
	_jump_was_held = input.jump
	survival.advance_stamina(delta, exertion)
	survival.soak(1.0)
	animator.rotation.y = lerp_angle(animator.rotation.y, _facing, 1.0 - exp(-8.0 * delta))
	animator.show_movement(self)


## Paddling: the raft moves, and the body goes along.
func _sail(delta: float) -> void:
	mode = PlayerMovement.Mode.GROUND
	is_crouching = false
	input.crouch_pressed = false
	_apply_height(STAND_HEIGHT)
	sailor.advance(delta)
	_jump_was_held = input.jump
	survival.advance_stamina(delta, exertion)
	survival.soak(0.0)
	animator.show_movement(self)


## The horse does the walking. See `PlayerRider.sit` for where that leaves the body.
func _ride(delta: float) -> void:
	mode = PlayerMovement.Mode.GROUND
	is_crouching = false
	_apply_height(STAND_HEIGHT)
	rider.advance(delta)
	_jump_was_held = input.jump
	survival.advance_stamina(delta, exertion)
	survival.soak(0.0)
	animator.show_movement(self)
	if input.crouch_pressed:
		input.crouch_pressed = false
		rider.stop()


## Begins to pull oneself up. Returns whether there is anything to get onto.
func climb(onto: Ledge) -> bool:
	if onto == null or ledge != null or survival.is_dead:
		return false
	actions.cancel()
	weapons.cancel()
	angler.stop()
	is_crouching = false
	_apply_height(STAND_HEIGHT)
	ledge = onto
	velocity = Vector3.ZERO
	face_towards(onto.edge)
	voice.say(&"effort", Voice.OFTEN)
	return true


func _pull_up(delta: float) -> void:
	ledge.progress += delta / Ledge.SECONDS
	global_position = ledge.at(minf(ledge.progress, 1.0))
	animator.rotation.y = lerp_angle(animator.rotation.y, _facing, 1.0 - exp(-12.0 * delta))
	exertion = SurvivalState.Exertion.RUNNING
	survival.advance_stamina(delta, exertion)
	if ledge.is_done() or survival.is_dead:
		var top := ledge.top
		ledge = null
		velocity = Vector3.ZERO
		mode = PlayerMovement.Mode.GROUND
		climbed_out.emit(top)
	animator.show_movement(self)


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


## Nobody balances on the outline above a chest or a fire, see Barrier.
func _slide_off(delta: float) -> void:
	if not is_on_floor():
		return
	var hit := move_and_collide(Vector3.DOWN * 0.05, true)
	var under := hit.get_collider() as StaticBody3D if hit != null else null
	# Posts of a well or a rack stick out beside the outline.
	var is_post := under is Station and (under as Station).state.definition.stands_in_the_way()
	if under == null or (under.collision_layer != GameLayers.BARRIER and not is_post):
		return
	var out := hit.get_normal() * Vector3(1, 0, 1)
	if is_post or out.length() < 0.1:
		out = (global_position - under.global_position) * Vector3(1, 0, 1)
	if out.length() < 0.02:
		out = under.global_basis.x
	var way := out.normalized() * SHOVED_SPEED * delta
	# Between the posts of a well the way out is to the side.
	if move_and_collide(way) != null:
		move_and_collide(way.rotated(Vector3.UP, PI * 0.5))


## Nobody walks through an animal. Whoever is in the way of one is pushed aside.
func _give_way(delta: float) -> void:
	if wildlife == null:
		return
	var out := wildlife.way_out(global_position + velocity * delta * Vector3(1, 0, 1))
	if out == Vector3.ZERO:
		return
	var way := out.normalized()
	velocity -= way * minf(velocity.dot(way), 0.0)
	velocity += way * minf(out.length() / delta, SHOVED_SPEED)


## Up with the key for jumping, down with the one for crouching. Hands work as on the ground.
func _fly(delta: float) -> void:
	mode = PlayerMovement.Mode.GROUND
	is_crouching = false
	input.crouch_pressed = false
	_apply_height(STAND_HEIGHT)
	var wish := _wished_direction() + Vector3.UP * (float(input.jump) - float(input.sinks))
	var speed := FLY_SPEED * (2.5 if input.sprint else 1.0) * (0.3 if input.walk else 1.0) * Session.cheats.number(&"speed")
	velocity = velocity.lerp(wish.limit_length() * speed, 1.0 - exp(-6.0 * delta))
	global_position += velocity * delta
	# Not into the ground, and not out of sight of it.
	var ground := maxf(world.ground_under(global_position), world.water_level_around(global_position) - movement.swim_depth)
	global_position.y = clampf(global_position.y, ground, ground + FLY_HEIGHT)
	exertion = SurvivalState.Exertion.RESTING
	if camera_rig.is_own_view():
		_facing = lerp_angle(_facing, camera_rig.yaw, 1.0 - exp(-10.0 * delta))
	elif _wished_direction() != Vector3.ZERO:
		_facing = lerp_angle(_facing, atan2(-wish.x, -wish.z), 1.0 - exp(-10.0 * delta))
	animator.rotation.y = lerp_angle(animator.rotation.y, _facing, 1.0 - exp(-12.0 * delta))
	survival.advance_stamina(delta, exertion)
	_jump_was_held = input.jump
	animator.show_movement(self)


## Onto whatever is below, without a fall.
func _set_down() -> void:
	velocity = Vector3.ZERO
	if world == null or not is_inside_tree():
		return
	# Over deep water that means to swim.
	var ground := maxf(world.ground_under(global_position), world.water_level_around(global_position) - movement.swim_depth - 0.1)
	var from := global_position + Vector3.UP * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, Vector3(from.x, ground - 1.0, from.z), GameLayers.SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	global_position.y = maxf(hit["position"].y + 0.03 if not hit.is_empty() else ground + 0.05, ground + 0.05)
	mode = PlayerMovement.Mode.AIR
	reset_physics_interpolation()


func _swim(delta: float) -> void:
	is_crouching = false
	_apply_height(STAND_HEIGHT)
	var wish := _wished_direction()
	var target := wish * movement.swim_speed * Session.cheats.number(&"speed") * minf(movement.speed_factor(0.0, burden_kg()), 1.0)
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
	if input.crouch_pressed:
		input.crouch_pressed = false
		diver.dive()
	if input.jump and not _jump_was_held:
		climb(Ledge.ahead_of(self))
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


## Goes a few steps straight ahead to get at something. Returns whether there is a way.
func walk_up(way: Vector3, length: float) -> bool:
	var from := global_position + Vector3.UP * 0.45
	var query := PhysicsRayQueryParameters3D.create(from, from + way * (length + ELBOW_ROOM), GameLayers.SOLID, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		length = from.distance_to(hit["position"]) - ELBOW_ROOM
	var to := global_position + way * length
	if length < 0.08 or absf(world.height_at(to.x, to.z) - world.height_at(global_position.x, global_position.z)) > length * 0.8:
		return false
	step_aside(way, length, WALKS_UP_SPEED)
	return true


## Steps back from something big, so that there is room for a swing.
func make_room(from: Vector3) -> void:
	var way := (from - global_position) * Vector3(1, 0, 1)
	var chest := global_position + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(chest, chest + way.normalized() * SWING_ROOM, GameLayers.SOLID)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		step_aside(-way, SWING_ROOM - chest.distance_to(hit["position"]))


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
	# Whoever runs on does not stop to land, except after a deep fall.
	var runs_on := input.move.length() > 0.5 and Vector2(velocity.x, velocity.z).length() > movement.walk_speed
	if impact_speed > (HARD_LANDING if runs_on else 4.0):
		animator.play_landing()
	else:
		animator.stop_jump()
	_has_fallen = true
	survival.fall(impact_speed)
	_has_fallen = false


func _stay_in_world() -> void:
	var limit := world.sampler.half_size - 4.0
	global_position.x = clampf(global_position.x, -limit, limit)
	global_position.z = clampf(global_position.z, -limit, limit)
	# Safety net: nobody falls out of the world, whatever goes wrong.
	var ground := world.ground_under(global_position)
	if global_position.y < ground - 2.0:
		global_position.y = ground + 0.1
		velocity = Vector3.ZERO


## Looks like somebody else from now on, with everything that is worn and held.
func become(whoever: Looks) -> void:
	looks = whoever.copy()
	Session.looks = looks
	animator.dress(looks)


func _use_skills() -> void:
	crafting.pace = skills.pace(&"crafting")
	survival.sprint_effort = skills.effort(&"exploring")


func _refresh_held_item() -> void:
	var stack := held_stack()
	var item := stack.item if stack != null else null
	# Both hands belong to the paddle or the reins, whatever else was in them.
	animator.show_held_item(Session.catalogue.find(PlayerSailor.TOOL) if sailor.is_steering() else (null if rider.is_riding() else item))


func _on_died(cause: String) -> void:
	diver.stop()
	sailor.stop()
	rider.stop()
	sites.leave()
	ledge = null
	actions.cancel()
	weapons.cancel()
	guard.drop()
	angler.stop()
	animator.play_death(_has_fallen)
	died.emit(cause)
