class_name SurvivalState
extends RefCounted
## The player's body as plain numbers. Runs without a scene, so it can be tested
## directly and advanced in large steps.

signal died(cause: String)
## The stomach begins to complain, falls ill, or is well again.
signal stomach_changed(feeling: Stomach)
## Something was hurt, has turned bad, or was looked after.
signal injury_changed(injury: Injury)

enum Exertion { RESTING, WALKING, RUNNING, SPRINTING, SWIMMING, SLEEPING }
enum Stomach { WELL, UNEASY, ILL }
## How well the food of the last days goes together.
enum Diet { POOR, FAIR, RICH }

const MAXIMUM := 100.0
## Long jumps in time are cut into pieces this big so needs still interact.
const MAX_STEP_HOURS := 0.25
## Taint from which the stomach complains, and from which it falls ill.
const UNEASY_FROM := 35.0
const ILL_FROM := 60.0
## An ill body has less strength and does not heal.
const ILL_STAMINA := 0.65
## Food that is going bad leaves this in the stomach.
const STALE_TAINT := 16.0
## Kinds of food, see ItemDefinition.food_kinds. A kind is forgotten after some lived hours.
const FOOD_KINDS := 4
const FOOD_REMEMBERED_HOURS := 72.0
const MOST_INJURIES := 4
## A bite this hard tears a wound, and a fall this hard sprains an ankle.
const TEARS_FROM := 5.0
const SPRAINS_FROM := 9.0
## Taint that a remedy takes away for each hour it shortens an illness.
const SETTLED_PER_HOUR := 8.0

var rules: SurvivalRules
var health: float = MAXIMUM
var hunger: float = MAXIMUM
var thirst: float = MAXIMUM
var stamina: float = MAXIMUM
## Heat of the body, not of the air.
var warmth: float = MAXIMUM
## Falls while awake and comes back with sleep.
var rest: float = MAXIMUM
## How well the place to sleep suits, while sleeping.
var comfort: float = 1.0
## 0 is dry, 1 is soaked.
var wetness: float = 0.0
## What bad water and raw food have left behind, 0 to 100.
var taint: float = 0.0
## Lived hours of illness still ahead.
var ill_hours: float = 0.0
## How present each kind of food still is, 0 to 1.
var eaten: PackedFloat32Array = [0.5, 0.5, 0.0, 0.0]
var injuries: Array[Injury] = []
var is_exhausted: bool = false
## Share of the effort that sprinting takes. Practice makes it easier.
var sprint_effort: float = 1.0
var is_dead: bool = false
var cause_of_death: String = ""

var _recovery_wait: float = 0.0
var _last_stomach := Stomach.WELL


func _init(p_rules: SurvivalRules) -> void:
	rules = p_rules


## Hunger, thirst, warmth, damage and healing over in-game time. `felt_c` is the air
## around the body with fire and clothing counted in, `rain` what gets through to the skin.
## Hunger, thirst, healing and getting warm go by lived time. Tiredness, cold and rain go by
## the clock, because nights and showers do. See WorldClock.
func advance_needs(hours: float, exertion: Exertion = Exertion.RESTING, felt_c: float = 20.0, rain: float = 0.0, lived: float = -1.0) -> void:
	var haste := lived / hours if lived >= 0.0 and hours > 0.0 else 1.0
	var left := hours
	while left > 0.0 and not is_dead:
		var step := minf(left, MAX_STEP_HOURS)
		left -= step
		_advance_warmth(step, felt_c + _own_heat(exertion), rain, haste)
		_advance_step(step * haste, _need_factor(exertion))
		var change := rules.rest_gain_per_hour * comfort if exertion == Exertion.SLEEPING else -rules.rest_loss_per_hour
		rest = clampf(rest + change * step, 0.0, MAXIMUM)


func hunger_cost(hours: float, exertion: Exertion) -> float:
	return rules.hunger_loss_per_hour * _need_factor(exertion) * hours * (rules.ill_hunger_factor if is_ill() else 1.0)


func thirst_cost(hours: float, exertion: Exertion) -> float:
	return rules.thirst_loss_per_hour * _need_factor(exertion) * hours * (rules.ill_thirst_factor if is_ill() else 1.0)


## Stamina runs on real time because it follows the player's movements.
func advance_stamina(seconds: float, exertion: Exertion) -> void:
	if is_dead or seconds <= 0.0:
		return
	var cost := 0.0
	match exertion:
		Exertion.SPRINTING:
			cost = rules.sprint_cost * sprint_effort
		Exertion.SWIMMING:
			cost = rules.swim_cost
	if cost > 0.0 and not rules.has_endless_breath:
		if exertion == Exertion.SWIMMING and stamina <= 0.0:
			damage(rules.drowning_damage_per_second * seconds, "You drowned")
		_drain(cost * seconds)
		return
	var recovering := seconds
	if _recovery_wait > 0.0:
		recovering = maxf(seconds - _recovery_wait, 0.0)
		_recovery_wait = maxf(_recovery_wait - seconds, 0.0)
	var pace := rules.stamina_recovery * lerpf(0.35, 1.0, condition()) * (1.2 if diet() == Diet.RICH else 1.0)
	stamina = clampf(stamina + pace * recovering, 0.0, stamina_limit())
	if is_exhausted and stamina >= minf(rules.exhausted_until, stamina_limit()):
		is_exhausted = false


## Pays for a single effort such as a jump or an axe swing.
func spend_stamina(cost: float) -> bool:
	if rules.has_endless_breath:
		return not is_dead
	if is_dead or is_exhausted or stamina <= 0.0:
		return false
	_drain(cost)
	return true


func can_sprint() -> bool:
	return not is_dead and not is_exhausted and stamina > 0.0 and foot_pace() >= 1.0


## Share of the usual pace on foot. A sprain slows it down.
func foot_pace() -> float:
	var slowest := 1.0
	for injury in injuries:
		slowest = minf(slowest, injury.pace())
	return slowest


## Wounds that nobody looked after keep the body from healing.
func is_bleeding() -> bool:
	return injuries.any(func(injury: Injury) -> bool: return not injury.is_treated and Injury.HURTS[injury.kind] > 0.0)


func diet() -> Diet:
	var kinds := 0
	for amount in eaten:
		kinds += 1 if amount > 0.05 else 0
	return Diet.RICH if kinds >= 3 else (Diet.FAIR if kinds == 2 else Diet.POOR)


## The same hurt again starts over instead of doubling.
func hurt(kind: Injury.Kind) -> void:
	if is_dead or not rules.can_fall_ill:
		return
	for injury in injuries:
		if injury.kind == kind:
			injury.is_treated = false
			injury.hours_left = Injury.HEALS_IN[kind].x
			injury.open_hours = 0.0
			injury_changed.emit(injury)
			return
	if injuries.size() < MOST_INJURIES:
		var fresh := Injury.new(kind)
		injuries.append(fresh)
		injury_changed.emit(fresh)


## The bite of an animal: harm at once, and a wound when it goes deep.
func be_bitten(amount: float, cause: String) -> void:
	damage(amount, cause)
	if amount >= TEARS_FROM:
		hurt(Injury.Kind.WOUND)


func fall(impact_speed: float) -> void:
	var harm := rules.fall_damage(impact_speed)
	damage(harm, "You fell to your death")
	if harm >= SPRAINS_FROM:
		hurt(Injury.Kind.SPRAIN)


func _can_treat(item: ItemDefinition) -> bool:
	return injuries.any(func(injury: Injury) -> bool: return not injury.is_treated and item.treats & (1 << injury.kind) != 0)


func _advance_injuries(hours: float) -> void:
	for injury: Injury in injuries.duplicate():
		var kind := injury.kind
		damage(injury.advance(hours), "You died of your wounds")
		if injury.is_healed():
			injuries.erase(injury)
		if injury.is_healed() or injury.kind != kind:
			injury_changed.emit(injury)


## 0 when a need is empty, 1 when neither is low enough to matter.
func condition() -> float:
	var lowest := minf(minf(hunger, thirst), minf(warmth, rest))
	return clampf(lowest / maxf(rules.weakness_threshold, 0.001), 0.0, 1.0)


## Being starved, parched or worn out also lowers how much stamina there is to recover.
func stamina_limit() -> float:
	return MAXIMUM * lerpf(0.4, 1.0, condition()) * (ILL_STAMINA if is_ill() else 1.0)


func is_ill() -> bool:
	return ill_hours > 0.0


func stomach() -> Stomach:
	return Stomach.ILL if is_ill() else (Stomach.UNEASY if taint >= UNEASY_FROM else Stomach.WELL)


## Takes in something bad. Nobody falls ill twice at once.
func upset(amount: float) -> void:
	if is_dead or amount <= 0.0 or is_ill() or not rules.can_fall_ill:
		return
	taint = minf(taint + amount * rules.taint_factor, MAXIMUM)
	if taint >= ILL_FROM:
		taint = 0.0
		ill_hours = rules.illness_hours
		stamina = minf(stamina, stamina_limit())
	_tell_stomach()


## Something that does the stomach good. `hours` is how much sooner it is well again.
func settle(hours: float) -> void:
	if hours > 0.0 and not is_dead:
		_calm(hours, hours * SETTLED_PER_HOUR)


## Nothing is left of any wound or illness.
func cure() -> void:
	for injury: Injury in injuries.duplicate():
		injury.hours_left = 0.0
		injuries.erase(injury)
		injury_changed.emit(injury)
	_calm(ill_hours, taint)


func _calm(hours: float, less_taint: float) -> void:
	taint = maxf(taint - less_taint, 0.0)
	ill_hours = maxf(ill_hours - hours, 0.0)
	_tell_stomach()


func _tell_stomach() -> void:
	var feeling := stomach()
	if feeling != _last_stomach:
		_last_stomach = feeling
		stomach_changed.emit(feeling)


func damage(amount: float, cause: String) -> void:
	if is_dead or amount <= 0.0 or not rules.can_be_hurt:
		return
	health = maxf(health - amount, 0.0)
	if health <= 0.0:
		is_dead = true
		cause_of_death = cause
		died.emit(cause)


func consume(item: ItemDefinition, freshness: ItemStack.Freshness = ItemStack.Freshness.FRESH) -> void:
	if is_dead:
		return
	health = minf(health + item.restores_health, MAXIMUM)
	hunger = minf(hunger + item.restores_hunger, MAXIMUM)
	thirst = minf(thirst + item.restores_thirst, MAXIMUM)
	warmth = minf(warmth + item.restores_warmth, MAXIMUM)
	stamina = minf(stamina + item.restores_stamina, stamina_limit())
	damage(item.harms_health, "Something you ate poisoned you")
	upset(item.taints)
	settle(item.settles_hours)
	if freshness == ItemStack.Freshness.TURNING:
		upset(STALE_TAINT)
	for kind in FOOD_KINDS:
		if item.food_kinds & (1 << kind) != 0:
			eaten[kind] = minf(eaten[kind] + item.restores_hunger / 30.0, 1.0)
	for injury in injuries:
		if not injury.is_treated and item.treats & (1 << injury.kind) != 0:
			injury.treat()
			injury_changed.emit(injury)


## Water up to `depth`, from 0, dry feet, to 1, all the way in.
func soak(depth: float) -> void:
	wetness = maxf(wetness, clampf(depth, 0.0, 1.0))


func drink(amount: float, taints: float = 0.0) -> void:
	if not is_dead:
		thirst = minf(thirst + maxf(amount, 0.0), MAXIMUM)
		upset(taints)


## Whether using this item would change anything, so food is never wasted.
func would_benefit_from(item: ItemDefinition) -> bool:
	return not is_dead and (
		(item.restores_health > 0.0 and health < MAXIMUM - 0.5)
		or (item.restores_hunger > 0.0 and hunger < MAXIMUM - 0.5)
		or (item.restores_thirst > 0.0 and thirst < MAXIMUM - 0.5)
		or (item.restores_warmth > 0.0 and warmth < MAXIMUM - 0.5)
		or (item.restores_stamina > 0.0 and stamina < stamina_limit() - 0.5)
		or (item.settles_hours > 0.0 and stomach() != Stomach.WELL)
		or _can_treat(item))


func to_data() -> Dictionary:
	return {"health": health, "hunger": hunger, "thirst": thirst, "stamina": stamina,
		"warmth": warmth, "rest": rest, "wetness": wetness, "exhausted": is_exhausted,
		"taint": taint, "ill": ill_hours, "eaten": Array(eaten),
		"injuries": injuries.map(func(injury: Injury) -> Dictionary: return injury.to_data())}


func load_data(data: Dictionary) -> void:
	health = _read(data, "health")
	hunger = _read(data, "hunger")
	thirst = _read(data, "thirst")
	warmth = _read(data, "warmth")
	rest = _read(data, "rest")
	wetness = clampf(float(data.get("wetness", 0.0)), 0.0, 1.0) if data.get("wetness", 0.0) is float else 0.0
	taint = _read(data, "taint", 0.0)
	ill_hours = minf(_read(data, "ill", 0.0), rules.illness_hours)
	_last_stomach = stomach()
	var foods: Variant = data.get("eaten")
	for kind in FOOD_KINDS:
		eaten[kind] = clampf(float(str(foods[kind])), 0.0, 1.0) if foods is Array and (foods as Array).size() == FOOD_KINDS else 0.5 * float(kind < 2)
	injuries.clear()
	if data.get("injuries") is Array:
		for entry: Variant in (data["injuries"] as Array).slice(0, MOST_INJURIES):
			var injury := Injury.from_data(entry)
			if injury != null:
				injuries.append(injury)
	stamina = minf(_read(data, "stamina"), stamina_limit())
	is_exhausted = bool(data.get("exhausted", false))
	is_dead = health <= 0.0
	cause_of_death = ""


func _advance_step(hours: float, factor: float) -> void:
	hunger = maxf(hunger - rules.hunger_loss_per_hour * factor * hours * (rules.ill_hunger_factor if is_ill() else 1.0), 0.0)
	thirst = maxf(thirst - rules.thirst_loss_per_hour * factor * hours * (rules.ill_thirst_factor if is_ill() else 1.0), 0.0)
	_calm(hours, rules.taint_loss_per_hour * hours)
	for kind in FOOD_KINDS:
		eaten[kind] = maxf(eaten[kind] - hours / FOOD_REMEMBERED_HOURS, 0.0)
	_advance_injuries(hours)
	stamina = minf(stamina, stamina_limit())
	if thirst <= 0.0:
		damage(rules.dehydration_damage_per_hour * hours, "You died of thirst")
	if hunger <= 0.0:
		damage(rules.starvation_damage_per_hour * hours, "You starved")
	if not is_dead and not is_ill() and minf(hunger, thirst) > rules.healing_threshold and not is_bleeding():
		health = minf(health + rules.healing_per_hour * [0.6, 1.0, 1.4][diet()] * hours, MAXIMUM)


func _advance_warmth(hours: float, felt_c: float, rain: float, haste: float) -> void:
	var gap := felt_c - rules.wet_chill_c * wetness - rules.comfortable_c
	if gap < 0.0:
		warmth = maxf(warmth + gap * rules.cooling_per_degree * hours, 0.0)
	else:
		warmth = minf(warmth + (rules.warming_per_hour + gap * rules.warming_per_degree) * hours * haste, MAXIMUM)
	if warmth <= 0.0:
		damage(rules.freezing_damage_per_hour * hours, "You froze to death")
	# A fire dries clothes much faster than the wind does. Light rain never soaks to the skin.
	var most := maxf(wetness, minf(0.3 + rain, 1.0))
	wetness = clampf(wetness + rules.soaking_per_hour * rain * hours - rules.drying_per_hour * (1.0 + maxf(gap, 0.0) * 0.15) * (1.0 - minf(rain * 4.0, 1.0)) * hours * haste, 0.0, most)


## Degrees that moving adds.
func _own_heat(exertion: Exertion) -> float:
	match exertion:
		Exertion.WALKING:
			return 2.0
		Exertion.RUNNING:
			return 5.0
		Exertion.SPRINTING:
			return 7.0
	return 0.0


func _need_factor(exertion: Exertion) -> float:
	match exertion:
		Exertion.WALKING:
			return rules.walking_need_factor
		Exertion.RUNNING, Exertion.SWIMMING:
			return rules.running_need_factor
		Exertion.SPRINTING:
			return rules.sprinting_need_factor
		Exertion.SLEEPING:
			return rules.sleeping_need_factor
	return 1.0


func _drain(cost: float) -> void:
	stamina = maxf(stamina - cost, 0.0)
	_recovery_wait = rules.stamina_recovery_delay
	if stamina <= 0.0:
		is_exhausted = true


static func _read(data: Dictionary, key: String, usual: float = MAXIMUM) -> float:
	var value: Variant = data.get(key, usual)
	if not (value is float or value is int) or is_nan(value):
		return usual
	return clampf(value, 0.0, MAXIMUM)
