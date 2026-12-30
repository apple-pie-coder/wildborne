class_name PlayerGuard
extends RefCounted
## Holding something up against an attack, and getting out of its way. Blocks only what comes
## from the front. Raised at the last moment it throws the attacker off balance.

signal met(bite: Bite)
signal dodged(way: Vector3)
signal raised
signal notified(text: String)

## Half the angle that is covered, in radians.
const COVERS := 1.25
## Raised this short a time before the attack arrives, it turns it.
const JUST_IN_TIME := 0.3
## Letting go and pressing again and again does not count as well timed.
const PAUSE_BEFORE := 0.45
## Bare arms stop next to nothing.
const BARE := 0.12
## Breath per point of damage that is stopped, and what a well timed one takes.
const COST_PER_DAMAGE := 0.75
const TURN_COST := 3.0
const DODGE_COST := 11.0
const DODGE_LENGTH := 2.3
const DODGE_SPEED := 6.4
const DODGE_PAUSE := 0.5
## Turns towards an animal this near, when it is no further than this from where one looks.
const MINDS_WITHIN := 10.0
const MINDS_ASIDE := 1.35
const NEEDED_WITHIN := 24.0

var is_up: bool = false
## Seconds since it was raised.
var held: float = 0.0
## Where the guard faces.
var yaw: float = 0.0
## Fades out after a blow was stopped, 1 to 0, for the arms and the screen.
var jolt: float = 0.0
var _player: Player
var _since: float = 10.0
var _is_fresh: bool = false
var _was_wanted: bool = false
var _dodge_wait: float = 0.0


func setup(player: Player) -> void:
	_player = player


func tick(delta: float) -> void:
	jolt = move_toward(jolt, 0.0, delta * 3.0)
	_dodge_wait -= delta
	var wants := _player.input.guard_held
	var is_press := wants and not _was_wanted
	_was_wanted = wants
	var can := wants and _can_guard()
	if is_press:
		_is_fresh = _since > PAUSE_BEFORE
	if can and not is_up:
		is_up = true
		held = 0.0
		yaw = _player.facing()
		_player.weapons.cancel()
		raised.emit()
	elif not can and is_up:
		is_up = false
		_is_fresh = false
	if not is_up:
		_since += delta
		return
	_since = 0.0
	held += delta
	yaw = lerp_angle(yaw, _wanted_yaw(), 1.0 - exp(-14.0 * delta))


func drop() -> void:
	is_up = false
	jolt = 0.0


func pace_limit() -> float:
	return _player.movement.walk_speed * 1.15 if is_up else INF


## The shield, or what is in the hand, or nothing.
func with() -> ItemStack:
	var shield := _player.equipment.worn_at(ItemDefinition.WearSlot.ARM)
	if shield != null:
		return shield
	var stack := _player.held_stack()
	return stack if stack != null and stack.item.guard > BARE else null


func has_shield() -> bool:
	return _player.equipment.worn_at(ItemDefinition.WearSlot.ARM) != null


## Something dangerous is close enough to think of it.
func is_needed() -> bool:
	return is_up or _player.wildlife != null and _player.wildlife.animals.any(func(animal: Animal) -> bool:
		return animal.kind.is_dangerous() and animal.global_position.distance_to(_player.global_position) < NEEDED_WITHIN)


func share() -> float:
	var stack := with()
	return stack.item.guard if stack != null else BARE


## What becomes of an attack from `from`. Pure rule.
static func answer_to(is_held: bool, seconds: float, is_well_timed: bool, angle: float, has_breath: bool) -> Bite.Answer:
	if not is_held or absf(angle) > COVERS:
		return Bite.Answer.MET
	if is_well_timed and seconds <= JUST_IN_TIME:
		return Bite.Answer.TURNED
	return Bite.Answer.BLOCKED if has_breath else Bite.Answer.BROKEN


## Takes an attack: writes into it what became of it and what it costs. Whoever called takes the health.
func meet(bite: Bite) -> void:
	var survival := _player.survival
	var damage := bite.kind.bite_damage * survival.rules.bite_factor
	var way := bite.from - _player.global_position
	var angle := angle_difference(yaw, atan2(-way.x, -way.z))
	bite.answer = answer_to(is_up, held, _is_fresh, angle, not survival.is_exhausted and survival.stamina > 1.0)
	var part := with()
	match bite.answer:
		Bite.Answer.TURNED:
			survival.spend_stamina(TURN_COST)
			bite.harm = 0.0
		Bite.Answer.BLOCKED:
			survival.spend_stamina(minf(damage * COST_PER_DAMAGE * (0.65 if has_shield() else 1.0) * _player.skills.effort(&"hunting"), survival.stamina))
			bite.harm = damage * (1.0 - share())
		Bite.Answer.BROKEN:
			bite.harm = damage * (1.0 - share() * 0.4)
			drop()
		_:
			bite.harm = damage
	bite.harm *= _player.equipment.harm_share()
	if bite.answer == Bite.Answer.BLOCKED or bite.answer == Bite.Answer.TURNED:
		jolt = 1.0
		if part != null:
			bite.backfires = part.item.damage * part.item.spikes * clampf(bite.kind.shoves_m, 0.0, 1.0)
			_wear(part)
	_shove(bite, -way)
	met.emit(bite)


## A quick step out of the way. Where to is up to the legs, backwards when they stand still.
func dodge(wish: Vector3) -> bool:
	if not is_up or _dodge_wait > 0.0 or not _player.is_on_floor():
		return false
	if not _player.survival.spend_stamina(DODGE_COST):
		notified.emit("You need to catch your breath")
		return false
	var way := wish if wish.length() > 0.1 else Basis(Vector3.UP, yaw) * Vector3.BACK
	_dodge_wait = DODGE_PAUSE
	_player.step_aside(way, DODGE_LENGTH * _player.survival.foot_pace(), DODGE_SPEED)
	_player.animator.play_dodge(way.rotated(Vector3.UP, -yaw))
	dodged.emit(way)
	return true


func _can_guard() -> bool:
	return not _player.survival.is_dead and not _player.is_asleep and _player.mode == PlayerMovement.Mode.GROUND and _player.ledge == null \
		and not _player.actions.is_busy() and not _player.weapons.is_busy() and not _player.sailor.is_steering() and not _player.rider.is_riding() and not _player.angler.is_casting()


func _wanted_yaw() -> float:
	var look := _player.camera_rig.yaw
	if _player.wildlife == null:
		return look
	var best := look
	var nearest := MINDS_WITHIN
	for animal in _player.wildlife.animals:
		if not animal.kind.is_dangerous() or not (animal.is_after_person() or animal.state == AnimalMind.State.WATCH):
			continue
		var away := animal.global_position - _player.global_position
		var towards := atan2(-away.x, -away.z)
		# Whatever rushes right now comes first.
		var gap := away.length() * (0.5 if animal.is_after_person() and animal.assault.is_at_it() else 1.0)
		if gap < nearest and absf(angle_difference(look, towards)) < MINDS_ASIDE:
			nearest = gap
			best = towards
	return best


func _shove(bite: Bite, way: Vector3) -> void:
	var length := bite.kind.shoves_m
	match bite.answer:
		Bite.Answer.TURNED:
			length *= 0.15
		Bite.Answer.BLOCKED:
			length *= 0.45
	if length > 0.1:
		_player.step_aside(way, length, 4.5)


func _wear(part: ItemStack) -> void:
	var item := part.item
	if item.max_durability <= 0 or Session.cheats.is_on(&"nowear"):
		return
	var broke := _player.equipment.wear(item.wear_slot, 1, _player.inventory.wear_factor) if item.is_clothing() else _player.inventory.wear_tool(_player.held_slot, 1)
	if broke:
		_player.actions.tool_broke.emit(item)
		notified.emit("Your %s broke" % item.display_name.to_lower())
