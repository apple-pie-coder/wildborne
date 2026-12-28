class_name SurvivalState
extends RefCounted
## The player's body as plain numbers. Runs without a scene, so it can be tested
## directly and advanced in large steps.

signal died(cause: String)

enum Exertion { RESTING, WALKING, RUNNING, SPRINTING, SWIMMING }

const MAXIMUM := 100.0
## Long jumps in time are cut into pieces this big so needs still interact.
const MAX_STEP_HOURS := 0.25

var rules: SurvivalRules
var health: float = MAXIMUM
var hunger: float = MAXIMUM
var thirst: float = MAXIMUM
var stamina: float = MAXIMUM
var is_exhausted: bool = false
var is_dead: bool = false
var cause_of_death: String = ""

var _recovery_wait: float = 0.0


func _init(p_rules: SurvivalRules) -> void:
	rules = p_rules


## Hunger, thirst, damage and healing over in-game time.
func advance_needs(hours: float, exertion: Exertion = Exertion.RESTING) -> void:
	var left := hours
	while left > 0.0 and not is_dead:
		var step := minf(left, MAX_STEP_HOURS)
		left -= step
		_advance_step(step, _need_factor(exertion))


## Stamina runs on real time because it follows the player's movements.
func advance_stamina(seconds: float, exertion: Exertion) -> void:
	if is_dead or seconds <= 0.0:
		return
	var cost := 0.0
	match exertion:
		Exertion.SPRINTING:
			cost = rules.sprint_cost
		Exertion.SWIMMING:
			cost = rules.swim_cost
	if cost > 0.0:
		if exertion == Exertion.SWIMMING and stamina <= 0.0:
			damage(rules.drowning_damage_per_second * seconds, "You drowned")
		_drain(cost * seconds)
		return
	var recovering := seconds
	if _recovery_wait > 0.0:
		recovering = maxf(seconds - _recovery_wait, 0.0)
		_recovery_wait = maxf(_recovery_wait - seconds, 0.0)
	var pace := rules.stamina_recovery * lerpf(0.35, 1.0, condition())
	stamina = clampf(stamina + pace * recovering, 0.0, stamina_limit())
	if is_exhausted and stamina >= minf(rules.exhausted_until, stamina_limit()):
		is_exhausted = false


## Pays for a single effort such as a jump or an axe swing.
func spend_stamina(cost: float) -> bool:
	if is_dead or is_exhausted or stamina <= 0.0:
		return false
	_drain(cost)
	return true


func can_sprint() -> bool:
	return not is_dead and not is_exhausted and stamina > 0.0


## 0 when a need is empty, 1 when neither is low enough to matter.
func condition() -> float:
	var lowest := minf(hunger, thirst)
	return clampf(lowest / maxf(rules.weakness_threshold, 0.001), 0.0, 1.0)


## Being starved or parched also lowers how much stamina there is to recover.
func stamina_limit() -> float:
	return MAXIMUM * lerpf(0.4, 1.0, condition())


func damage(amount: float, cause: String) -> void:
	if is_dead or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	if health <= 0.0:
		is_dead = true
		cause_of_death = cause
		died.emit(cause)


func consume(item: ItemDefinition) -> void:
	if is_dead:
		return
	health = minf(health + item.restores_health, MAXIMUM)
	hunger = minf(hunger + item.restores_hunger, MAXIMUM)
	thirst = minf(thirst + item.restores_thirst, MAXIMUM)
	stamina = minf(stamina + item.restores_stamina, stamina_limit())


func drink(amount: float) -> void:
	if not is_dead:
		thirst = minf(thirst + maxf(amount, 0.0), MAXIMUM)


## Whether using this item would change anything, so food is never wasted.
func would_benefit_from(item: ItemDefinition) -> bool:
	return not is_dead and (
		(item.restores_health > 0.0 and health < MAXIMUM - 0.5)
		or (item.restores_hunger > 0.0 and hunger < MAXIMUM - 0.5)
		or (item.restores_thirst > 0.0 and thirst < MAXIMUM - 0.5)
		or (item.restores_stamina > 0.0 and stamina < stamina_limit() - 0.5))


func to_data() -> Dictionary:
	return {"health": health, "hunger": hunger, "thirst": thirst, "stamina": stamina, "exhausted": is_exhausted}


func load_data(data: Dictionary) -> void:
	health = _read(data, "health")
	hunger = _read(data, "hunger")
	thirst = _read(data, "thirst")
	stamina = minf(_read(data, "stamina"), stamina_limit())
	is_exhausted = bool(data.get("exhausted", false))
	is_dead = health <= 0.0
	cause_of_death = ""


func _advance_step(hours: float, factor: float) -> void:
	hunger = maxf(hunger - rules.hunger_loss_per_hour * factor * hours, 0.0)
	thirst = maxf(thirst - rules.thirst_loss_per_hour * factor * hours, 0.0)
	stamina = minf(stamina, stamina_limit())
	if thirst <= 0.0:
		damage(rules.dehydration_damage_per_hour * hours, "You died of thirst")
	if hunger <= 0.0:
		damage(rules.starvation_damage_per_hour * hours, "You starved")
	if not is_dead and minf(hunger, thirst) > rules.healing_threshold:
		health = minf(health + rules.healing_per_hour * hours, MAXIMUM)


func _need_factor(exertion: Exertion) -> float:
	match exertion:
		Exertion.WALKING:
			return rules.walking_need_factor
		Exertion.RUNNING, Exertion.SWIMMING:
			return rules.running_need_factor
		Exertion.SPRINTING:
			return rules.sprinting_need_factor
	return 1.0


func _drain(cost: float) -> void:
	stamina = maxf(stamina - cost, 0.0)
	_recovery_wait = rules.stamina_recovery_delay
	if stamina <= 0.0:
		is_exhausted = true


static func _read(data: Dictionary, key: String) -> float:
	var value: Variant = data.get(key, MAXIMUM)
	if not (value is float or value is int) or is_nan(value):
		return MAXIMUM
	return clampf(value, 0.0, MAXIMUM)
