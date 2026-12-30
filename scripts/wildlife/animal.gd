class_name Animal
extends Node3D
## One animal with a body: it senses, decides with AnimalMind, and carries that out with
## its own weight and speed. After its death it stays where it fell.

const THINK_SECONDS := 0.2
const CALMS_PER_SECOND := 0.10
## Share of its health that a wound costs per second, and for how long it bleeds.
const BLEED_SHARE := 0.012
const BLEED_SECONDS := 26.0
const FLIGHT_HEIGHT := 9.0
## Seconds between the start of the movement and the moment the teeth close.
const SNAPS_AT := 0.34
## Metres per second at which a blow throws it back, times its poise, and how soon that ends.
const RECOIL := 84.0
const RECOIL_FADES := 11.0
## Trust that a blow costs.
const LET_DOWN := 0.35
## Lived minutes after a meal from the hand in which somebody may stand beside it.
const STAYS_CALM := 70.0

var kind: SpeciesDefinition
var look: int
var herd: Herd
var field: Wildlife
var view: AnimalView
var state := AnimalMind.State.GRAZE
var facts := AnimalMind.Facts.new()
var around := Footing.Around.new()
var health: float
var velocity := Vector3.ZERO
## Seconds of bleeding left.
var bleeding: float = 0.0
## Whom it goes for: another animal, or null for the person.
var prey: Animal
var hunts_person: bool = false
var was_hit_by_person: bool = false
## How it goes for a person.
var assault := Assault.new()
## Arrows sticking in it. They come back with the meat.
var arrows: Array[StringName] = []
## Only for the dead: effort already spent on it, and the minute it died.
var work_done: float = 0.0
var died_at: float = 0.0
## What it is to the player. Null for all that are wild.
var kept: KeptAnimal
## Somebody sits on it. `rein` is where to, as long as the way is wanted, and `pace` how fast.
var is_ridden: bool = false
var rein := Vector2.ZERO
var pace: float = 0.0
## Something is in its way, and it will not go on.
var refuses: bool = false
## How far it has grown up, 0 to 1. The young are smaller, slower and weaker.
var grown: float = 1.0
## Share of its meat that other animals took.
var eaten: float = 0.0

## Size it has beside others of its age.
var _build: float = 1.0
var _yaw: float = 0.0
var _speed: float = 0.0
var _wanted_speed: float = 0.0
var _wanted_way := Vector2.ZERO
var _goal := Vector3.ZERO
var _think_wait: float = 0.0
var _steer_wait: float = 0.0
var _startle_wait: float = -1.0
var _startle_at := Vector3.ZERO
var _tired: float = 0.0
var _bite_wait: float = 0.0
var _bite_running: bool = false
var _best_gap: float = INF
var _sight := Assault.Sight.new()
## Metres of the last step, and whether something solid ended it.
var _moved: float = 0.0
var _was_stopped: bool = false
var _recoil: float = 0.0
var _height: float = 0.0
var _pitch: float = 0.0
var _walked: float = 0.0
var _left_foot: bool = false
var _shore := Vector2.ZERO
var _shore_wait: float = 0.0
## A shut door between it and the person it wants, see BuildingField.door_between.
var _door := {}
var _door_wait: float = 0.0
## Seconds in which it chews and minds nobody.
var _chews: float = 0.0
## On its way to a hand it stops again and again, the less it trusts, the longer.
var _hesitates: float = 0.0
var _sings: float = 0.0
var _keeps_up: bool = false
var _random := RandomNumberGenerator.new()


func setup(p_field: Wildlife, p_kind: SpeciesDefinition, p_look: int, at: Vector3, yaw: float, chance: int) -> void:
	field = p_field
	kind = p_kind
	look = p_look
	health = kind.health
	_random.seed = chance
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view = AnimalView.new()
	add_child(view)
	view.setup(kind, look)
	_build = 1.0 + _random.randf_range(-1.0, 1.0) * kind.size_variation
	view.ground = _floor_at
	grow_to(1.0)
	global_position = at
	_yaw = yaw
	_height = at.y
	rotation.y = yaw
	facts.hunger = _random.randf_range(0.2, 1.0)
	_think_wait = _random.randf() * THINK_SECONDS
	_enter(AnimalMind.State.GRAZE)
	facts.planned *= _random.randf()


## Metres of a grown one of its kind to metres of this one.
func size() -> float:
	return kind.size_at(grown)


func is_grown() -> bool:
	return grown >= 1.0


func grow_to(share: float) -> void:
	var before := size()
	grown = clampf(share, 0.0, 1.0)
	health *= size() / before
	view.grow(size() * _build, grown)


## Its health when nothing is wrong with it.
func full_health() -> float:
	return kind.health * size()


func is_dead() -> bool:
	return state == AnimalMind.State.DEAD


func is_after_person() -> bool:
	return hunts_person and state == AnimalMind.State.ATTACK


func ahead() -> Vector3:
	return Vector3(-sin(_yaw), 0.0, -cos(_yaw))


func yaw() -> float:
	return _yaw


func speed() -> float:
	return _speed


func is_flying() -> bool:
	return kind.medium == SpeciesDefinition.Medium.SURFACE and global_position.y > around.water_level + 0.6


## Reacts to a danger it did not notice itself.
func startle(danger: Vector3, delay: float) -> void:
	if not is_dead() and _startle_wait < 0.0 and state != AnimalMind.State.FLEE and state != AnimalMind.State.ATTACK:
		_startle_wait = delay
		_startle_at = danger


## Call every frame.
func tick(delta: float, distance: float, is_seen: bool) -> void:
	if is_dead():
		_drift(delta)
		view.update(delta, distance, is_seen)
		return
	_think_wait -= delta
	if _think_wait <= 0.0:
		_think_wait += THINK_SECONDS
		_think(THINK_SECONDS)
	if _startle_wait >= 0.0:
		_startle_wait -= delta
		if _startle_wait < 0.0:
			facts.alarm = 1.0
			herd.danger_at = _startle_at
			if not (kind.is_dangerous() and kind.temper == SpeciesDefinition.Temper.HUNTER):
				_enter(AnimalMind.State.FLEE)
	if bleeding > 0.0:
		bleeding -= delta
		health -= full_health() * BLEED_SHARE * delta
		if health <= 0.0:
			die(was_hit_by_person)
			return
	_act(delta)
	_move(delta, distance)
	_show(delta, distance, is_seen)


## Returns whether it died of it.
func hurt(amount: float, from: Vector3, by_person: bool) -> bool:
	if is_dead():
		return false
	health -= amount
	was_hit_by_person = was_hit_by_person or by_person
	if health <= 0.0:
		die(by_person)
		return true
	bleeding = BLEED_SECONDS * clampf(amount / full_health() * 2.0, 0.3, 1.0)
	facts.is_hurt = true
	facts.alarm = 1.0
	herd.danger_at = from
	hunts_person = by_person and kind.is_dangerous()
	if hunts_person:
		prey = null
		if amount >= kind.poise:
			_reel()
	field.call_out(self, kind.hurt_sound, 0.0)
	if kept != null and by_person:
		kept.be_let_down(LET_DOWN)
	herd.warn(self, from)
	_think_wait = 0.0
	return false


func die(by_person: bool) -> void:
	if is_dead():
		return
	health = 0.0
	bleeding = 0.0
	_enter(AnimalMind.State.DEAD)
	velocity = Vector3.ZERO
	view.show_clip(&"die")
	field.on_death(self, by_person)


## Takes something out of a hand, or out of a trough.
func eat_from_hand() -> void:
	_chews = 3.2
	facts.alarm = 0.0
	field.call_out(self, &"munch", -6.0)


## Shows something that only this one can do.
func sing(clip: StringName) -> void:
	if view.has_clip(clip):
		_sings = view.clip_seconds(clip)
		view.show_clip(clip)


func show_gear(halter: bool, bags: bool) -> void:
	view.wear(&"halter", halter)
	view.wear(&"reins", halter and not is_ridden)
	view.wear(&"bags", bags)


## Goes somewhere for a moment, if it has nothing better to do.
func go_to(place: Vector3) -> void:
	if state == AnimalMind.State.GRAZE or state == AnimalMind.State.REST or state == AnimalMind.State.WANDER:
		_enter(AnimalMind.State.WANDER)
		_goal = place
		facts.planned = 14.0


## Stands somewhere else from now on.
func be_at(place: Vector3) -> void:
	global_position = place
	_height = place.y
	_speed = 0.0
	around.centre = Vector3(INF, 0, INF)
	field.look_around(self)


## Where somebody sits on it.
func rein_rings() -> PackedVector3Array:
	return [view.worn_place(&"halter", "Head", kind.rein_ring), view.worn_place(&"halter", "Head", kind.rein_ring * Vector3(-1, 1, 1))]


func seat_place() -> Vector3:
	return view.bone_place(kind.seat_bone) + global_basis.orthonormalized() * Vector3(0.0, kind.seat.x, -kind.seat.y) * size() * _build


func gap_to(place: Vector3) -> float:
	return _flat_gap(place)


## Puts it down as it was found in a save.
func lie_dead(minute: float) -> void:
	state = AnimalMind.State.DEAD
	health = 0.0
	died_at = minute
	view.lie_down()


func to_data() -> Dictionary:
	var at := global_position
	return {
		"kind": String(kind.id), "look": look, "at": [at.x, at.y, at.z], "turn": _yaw, "died": died_at, "work": work_done, "eaten": eaten, "grown": grown,
		"arrows": arrows.map(func(id: StringName) -> String: return String(id)),
	}


## Where a line meets the body first: {"share", "zone", "point"}, or empty.
func met_by(from: Vector3, to: Vector3) -> Dictionary:
	var at := global_position
	var way := ahead()
	var tall := kind.height_m * size()
	var long := kind.length_m * size()
	var head_height := 0.35 if view_clip() == &"graze" else 1.08
	var best := {}
	var parts: Array[Array] = [
		[at + way * long * 0.28 + Vector3.UP * tall * 0.70, at - way * long * 0.02 + Vector3.UP * tall * 0.70, maxf(tall * 0.24, 0.11), &"chest"],
		[at - way * long * 0.02 + Vector3.UP * tall * 0.70, at - way * long * 0.34 + Vector3.UP * tall * 0.70, maxf(tall * 0.23, 0.11), &"belly"],
		[at + way * long * 0.42 + Vector3.UP * tall * head_height, at + way * long * 0.56 + Vector3.UP * tall * head_height, maxf(tall * 0.13, 0.08), &"head"],
		[at + way * long * 0.22 + Vector3.UP * tall * 0.24, at - way * long * 0.30 + Vector3.UP * tall * 0.24, maxf(tall * 0.17, 0.06), &"leg"],
	]
	for part in parts:
		var near := Geometry3D.get_closest_points_between_segments(from, to, part[0], part[1])
		if near[0].distance_to(near[1]) < part[2]:
			var share := from.distance_to(near[0]) / maxf(from.distance_to(to), 0.001)
			if best.is_empty() or share < best["share"]:
				best = {"share": share, "zone": part[3], "point": near[0]}
	return best


func view_clip() -> StringName:
	return view._clip


## Several times a second: senses, then decides.
func _think(passed: float) -> void:
	var person := field.presence
	var at := global_position
	facts.dice = _random.randf()
	facts.spent += passed
	facts.health = health / full_health()
	facts.is_young = not is_grown()
	facts.nerve = kind.guards_young if is_grown() and herd.has_young() else 1.0
	facts.wakefulness = kind.wakefulness(field.world.clock.sun_hour())
	facts.is_tired = _tired >= 1.0
	facts.hunger = minf(facts.hunger + passed * 0.0025, 1.0)
	facts.knows_water = herd.water is Vector3
	var is_own := kept != null and kept.is_own
	var felt := Vector3.ZERO if person.is_dead or is_own else person.noticed_by(kind, at, ahead())
	var total := felt.x * 1.5 + felt.y * 1.1 + felt.z * 0.55
	# Asleep on their feet, they notice less.
	total *= 0.55 if state == AnimalMind.State.REST else 1.0
	facts.is_tempted = field.livestock != null and kind.can_be_kept() and field.livestock.is_lured(self)
	facts.wants_along = is_own and kept.order == KeptAnimal.Order.FOLLOW
	facts.is_ridden = is_ridden
	if facts.is_tempted or (kept != null and field.world.clock.lived_minutes() - kept.fed_at < STAYS_CALM and person.velocity.length() < 3.0):
		total = 0.0
	elif kept != null:
		total = maxf(total - kept.trust * 1.2, 0.0)
	if total > 0.02:
		facts.alarm = minf(facts.alarm + total * passed * 1.1, 1.0)
		if facts.alarm >= AnimalMind.NOTICES:
			herd.danger_at = person.at
	else:
		facts.alarm = maxf(facts.alarm - CALMS_PER_SECOND * passed, 0.0)
	if _watch_for_hunters():
		facts.is_tempted = false
		facts.wants_along = false
	_look_for_prey()
	facts.gap = _gap_to_matter()
	facts.is_bold = kind.temper == SpeciesDefinition.Temper.HUNTER and field.is_person_tempting(self)
	facts.fears_flame = kind.fears_fire and field.has_flame_near(_target_place() if state == AnimalMind.State.STALK or state == AnimalMind.State.ATTACK else person.at, at)
	if state == AnimalMind.State.ATTACK or state == AnimalMind.State.STALK:
		facts.stuck = 0.0 if facts.gap < _best_gap - 0.3 or _bite_running else facts.stuck + passed
		# Waiting for its turn is no waste of time.
		if hunts_person and assault.step != Assault.Step.NEAR:
			facts.stuck = 0.0
		_best_gap = facts.gap if facts.stuck == 0.0 else _best_gap
		facts.is_beaten = herd.strength > 1 and herd.members.size() * 2 <= herd.strength
	var wanted := AnimalMind.next(state, kind, facts)
	if wanted == AnimalMind.State.STALK and state != wanted and state != AnimalMind.State.ATTACK:
		hunts_person = facts.is_bold and facts.alarm >= AnimalMind.NOTICES
		if not hunts_person and not is_instance_valid(prey):
			wanted = state
	elif wanted == AnimalMind.State.ATTACK and state != wanted and kind.temper == SpeciesDefinition.Temper.DEFENSIVE:
		hunts_person = true
	facts.is_hurt = false
	if facts.is_young and (state == AnimalMind.State.GRAZE or state == AnimalMind.State.REST or state == AnimalMind.State.WANDER) and wanted == state:
		_keep_to_mother()
		wanted = state
	if wanted != state:
		_enter(wanted)
	elif facts.spent >= facts.planned and state != AnimalMind.State.ATTACK and state != AnimalMind.State.STALK:
		_enter(state)


func _enter(new: AnimalMind.State) -> void:
	var before := state
	state = new
	facts.spent = 0.0
	facts.planned = AnimalMind.seconds_for(new, _random.randf())
	facts.stuck = 0.0
	_best_gap = INF
	_steer_wait = _random.randf() * 0.07
	if new == AnimalMind.State.ATTACK and before != new:
		assault.start_over()
		herd.strength = maxi(herd.strength, herd.members.size())
	elif before == AnimalMind.State.ATTACK and new != before:
		if assault.is_at_it():
			herd.is_through()
		if facts.is_beaten:
			herd.shyness = Herd.SHY_SECONDS
			facts.is_beaten = false
		if not herd.members.any(func(other: Animal) -> bool: return other.is_after_person()):
			herd.strength = 0
	match new:
		AnimalMind.State.FLEE:
			if before != AnimalMind.State.FLEE:
				if kind.alarm_sound != &"" and (before == AnimalMind.State.WATCH or kind.medium == SpeciesDefinition.Medium.SURFACE):
					field.call_out(self, kind.alarm_sound, -2.0)
				if herd != null and not herd.is_alarmed:
					herd.warn(self, herd.danger_at)
			hunts_person = false
			prey = null
		AnimalMind.State.WATCH:
			if before != AnimalMind.State.WATCH and kind.temper == SpeciesDefinition.Temper.DEFENSIVE and facts.gap < 16.0:
				field.call_out(self, kind.alarm_sound, 0.0)
		AnimalMind.State.ATTACK:
			if kind.alarm_sound != &"":
				field.call_out(self, kind.alarm_sound, 2.0)
		AnimalMind.State.WANDER:
			var spread := maxf(kind.length_m * 1.6, 1.2)
			_goal = herd.goal + Vector3(_random.randf_range(-spread, spread), 0.0, _random.randf_range(-spread, spread)) * 1.5
			if kept != null:
				_goal = kept.place_to_go(_random)
		AnimalMind.State.DRINK:
			if herd.water is Vector3:
				_goal = herd.water + Vector3(_random.randf_range(-3.0, 3.0), 0.0, _random.randf_range(-3.0, 3.0))
		AnimalMind.State.GRAZE, AnimalMind.State.REST:
			if herd != null:
				herd.is_alarmed = false
			_goal = global_position


## The young are never far from a grown one, and hurry after her when they are.
func _keep_to_mother() -> void:
	var mother := herd.mother_of(self)
	if mother == null:
		return
	var beside := mother.global_position + mother.ahead().cross(Vector3.UP) * kind.length_m * (0.8 if get_index() % 2 == 0 else -0.8)
	var gap := _flat_gap(beside)
	if gap > kind.length_m * (1.0 if state == AnimalMind.State.WANDER else 2.2):
		if state != AnimalMind.State.WANDER:
			_enter(AnimalMind.State.WANDER)
		_goal = beside
		facts.planned = facts.spent + 6.0


## Straight at the person, or straight on once they are passed. Reeling, it does not turn at all.
func _line_to_person(at: Vector3) -> Vector2:
	if assault.step == Assault.Step.REEL or (assault.step == Assault.Step.RUSH and _sight.along < 0.6):
		return Vector2(ahead().x, ahead().z)
	return Vector2(field.presence.at.x - at.x, field.presence.at.z - at.z).normalized()


## Turns the present state into a goal and a speed. Runs every frame, so it stays small.
func _act(delta: float) -> void:
	_bite_wait -= delta
	match state:
		AnimalMind.State.GRAZE, AnimalMind.State.REST, AnimalMind.State.WATCH:
			_wanted_speed = 0.0
			if kind.medium != SpeciesDefinition.Medium.LAND and state != AnimalMind.State.WATCH:
				_swim_about()
		AnimalMind.State.WANDER, AnimalMind.State.DRINK, AnimalMind.State.FEED:
			var place := field.meal_near(self) if state == AnimalMind.State.FEED else _goal
			var gap := _flat_gap(place)
			_goal = place
			_wanted_speed = 0.0 if gap < 0.7 + kind.length_m * 0.45 else (kind.trot_speed if gap > (6.0 if facts.is_young else 22.0) else kind.walk_speed)
			if _wanted_speed == 0.0 and state == AnimalMind.State.WANDER:
				facts.planned = 0.0
			if _wanted_speed == 0.0 and state == AnimalMind.State.FEED:
				facts.hunger = maxf(facts.hunger - delta * 0.04, 0.0)
				field.eat(self, delta * 0.012)
		AnimalMind.State.FLEE:
			var danger := herd.danger_at
			var away := global_position - danger
			var spread := (float(get_index() % 5) - 2.0) * 0.14
			_goal = global_position + Vector3(away.x, 0.0, away.z).normalized().rotated(Vector3.UP, spread) * 20.0
			_wanted_speed = kind.trot_speed * 1.1 if _tired >= 1.0 else kind.run_speed
		AnimalMind.State.STALK:
			var target := _target_place()
			var gap := _flat_gap(target)
			# The pack spreads out around what it follows.
			var side := (float(herd.members.find(self)) - (herd.members.size() - 1) * 0.5) * 0.7
			var back := (global_position - target) * Vector3(1, 0, 1)
			_goal = target + back.normalized().rotated(Vector3.UP, side) * maxf(gap - 8.0, 0.0)
			_wanted_speed = kind.trot_speed if gap > 24.0 else kind.walk_speed * 1.25
		AnimalMind.State.ATTACK:
			_attack(delta)
		AnimalMind.State.FOLLOW:
			_go_along()
		AnimalMind.State.COME:
			_come_for_food(delta)
	if _chews > 0.0:
		_chews -= delta
		_wanted_speed = 0.0
	if _bite_running:
		_wanted_speed = minf(_wanted_speed, kind.walk_speed)


## Behind the person and to the side, each at its own place, and only when they are away.
func _go_along() -> void:
	var person := field.presence
	var place := herd.members.find(self)
	var near := 1.4 + kind.length_m * 0.8 + place * 0.45
	var gap := _flat_gap(person.at)
	_keeps_up = gap > (near + 0.5 if _keeps_up else near + 2.0)
	var side := (0.7 + 0.5 * floorf(place * 0.5)) * (1.0 if place % 2 == 0 else -1.0)
	_goal = person.at - person.facing.rotated(Vector3.UP, side) * near
	var speed := Vector2(person.velocity.x, person.velocity.z).length()
	_wanted_speed = 0.0
	if _keeps_up:
		_wanted_speed = clampf(maxf(speed * 1.12, kind.walk_speed * 1.2) + maxf(gap - near - 3.0, 0.0) * 0.5, 0.0, kind.run_speed)


## Step by step towards the hand with food in it. Those that trust the person just come.
func _come_for_food(delta: float) -> void:
	var trust := kept.trust if kept != null else 0.0
	var gap := _flat_gap(field.presence.at)
	_goal = field.presence.at
	_hesitates -= delta
	if _hesitates < -lerpf(1.8, 7.0, trust):
		_hesitates = lerpf(2.4, 0.0, trust) * _random.randf_range(0.6, 1.2) if trust < 1.0 else 0.0
	if gap < kind.length_m * 0.45 + 0.62 or (_hesitates > 0.0 and gap > 2.2):
		_wanted_speed = 0.0
	else:
		_wanted_speed = kind.trot_speed if trust >= 1.0 and gap > 7.0 else kind.walk_speed


func _swim_about() -> void:
	if _flat_gap(_goal) < 1.0 or facts.spent > facts.planned * 0.8:
		var reach := 6.0 if kind.medium == SpeciesDefinition.Medium.UNDERWATER else 9.0
		_goal = global_position.lerp(herd.home, 0.25) + Vector3(_random.randf_range(-reach, reach), 0.0, _random.randf_range(-reach, reach))
		facts.planned = facts.spent + 6.0 + _random.randf() * 10.0
	_wanted_speed = kind.walk_speed if state != AnimalMind.State.REST else kind.walk_speed * 0.3


func _attack(delta: float) -> void:
	if hunts_person:
		if _go_for_door(delta):
			assault.start_over()
		else:
			_bite_running = false
			_go_for_person(delta)
		return
	var target := _target_place()
	var gap := _flat_gap(target)
	_goal = target
	_wanted_speed = kind.run_speed if gap > kind.bite_reach_m * 0.85 else 0.0
	if _bite_running:
		if view.clip_share() >= 0.5:
			_bite_running = false
			if gap < kind.bite_reach_m * 1.35 and absf(target.y - global_position.y) < 1.4 and not footing_blocks(target):
				if is_instance_valid(prey) and prey.hurt(kind.bite_damage * 1.6, global_position, false):
					facts.hunger = 0.5
					prey = null
	elif _bite_wait <= 0.0 and gap < kind.bite_reach_m and not footing_blocks(target):
		_bite_wait = kind.bite_seconds
		_bite_running = true
		view._clip = &""
		view.show_clip(&"attack")


## Step by step, see Assault.
func _go_for_person(delta: float) -> void:
	var person := field.presence
	var away := person.at - global_position
	var way := Vector2(ahead().x, ahead().z)
	var flat := Vector2(away.x, away.z)
	_sight.gap = flat.length()
	_sight.along = flat.dot(way)
	_sight.aside = flat.cross(way)
	_sight.above = away.y
	_sight.is_barred = footing_blocks(person.at)
	_sight.is_leaving = Vector2(person.velocity.x, person.velocity.z).dot(flat.normalized()) > 2.5
	_sight.has_turn = assault.is_at_it() or herd.may_begin(self, person)
	var before := assault.step
	var next := global_position + ahead() * 1.0
	if before == Assault.Step.RUSH and not field.footing.can_stand(around, Vector2(next.x, next.z), global_position.y, 1.0, kind, true):
		# Not over an edge, and not into deep water.
		assault.covered = INF
	var step := assault.advance(delta, kind, _sight, _moved, _was_stopped)
	if assault.has_met:
		var bite := field.bite_person(self)
		if is_dead():
			return
		assault.finish(kind, bite.answer == Bite.Answer.TURNED)
		_speed *= 0.3
		step = assault.step
	if step != before:
		_begin_step(step, before)
	var pack := kind.temper == SpeciesDefinition.Temper.HUNTER
	match step:
		Assault.Step.NEAR:
			_goal = person.at
			_wanted_speed = kind.run_speed if _sight.gap > kind.bite_reach_m * 0.85 else 0.0
		Assault.Step.CIRCLE:
			_goal = _round_about(Assault.WAITS_AT, 0.8)
			_wanted_speed = kind.trot_speed
		Assault.Step.WARN:
			# Whoever runs is not warned, only followed.
			_wanted_speed = kind.run_speed if pack and _sight.is_leaving else 0.0
		Assault.Step.RUSH:
			_wanted_speed = kind.run_speed * 1.12
		Assault.Step.REST:
			_goal = _round_about(Assault.WAITS_AT + 0.6, 0.5) if pack else person.at
			_wanted_speed = kind.trot_speed if pack else 0.0
		Assault.Step.REEL:
			_wanted_speed = 0.0


## A place around the person, further along the circle than now.
func _round_about(radius: float, turn: float) -> Vector3:
	var back := (global_position - field.presence.at) * Vector3(1, 0, 1)
	return field.presence.at + back.normalized().rotated(Vector3.UP, turn * (1.0 if herd.number % 2 == 0 else -1.0)) * radius


## Those that go for the same person do not run through each other: the closer, the faster they
## make room, so that nobody can trot through anybody. Whoever is charging has the way.
func _keep_apart(at: Vector3, delta: float) -> Vector3:
	if assault.step == Assault.Step.RUSH:
		return at
	var need := kind.length_m * 0.95
	for other in herd.members:
		if other == self:
			continue
		var away := (at - other.global_position) * Vector3(1, 0, 1)
		var gap := away.length()
		if gap >= need or gap < 0.01:
			continue
		var hurry := kind.run_speed * 1.3 if other.assault.step == Assault.Step.RUSH else kind.run_speed
		at += away / gap * minf(need - gap, lerpf(hurry, kind.trot_speed * 0.4, gap / need) * delta)
	return at


func _begin_step(step: Assault.Step, before: Assault.Step) -> void:
	if before == Assault.Step.WARN or before == Assault.Step.RUSH:
		if step != Assault.Step.RUSH:
			herd.is_through()
	match step:
		Assault.Step.WARN:
			herd.began(self)
			field.call_out(self, kind.alarm_sound, 3.0)
		Assault.Step.RUSH:
			field.call_out(self, kind.rush_sound, 3.0)
			_was_stopped = false
		Assault.Step.REEL:
			field.call_out(self, kind.hurt_sound, -3.0)


## Thrown off balance, whatever it was doing.
func _reel() -> void:
	var was_at_it := assault.is_at_it()
	if assault.reel(kind.reels_for):
		_recoil = RECOIL / kind.poise
		if was_at_it:
			herd.is_through()


## Somebody who sits in a closed room can only be reached through the door. It scratches there
## and throws itself against it, until the door gives way or it loses heart.
func _go_for_door(delta: float) -> bool:
	_door_wait -= delta
	if _door_wait <= 0.0:
		_door_wait = 0.6
		_door = field.buildings.door_between(global_position, field.presence.at) if field.presence.is_sheltered else {}
	if _door.is_empty() or (_door["door"] as PlacedPart).is_open:
		return false
	var gap := _flat_gap(_door["at"])
	_goal = _door["at"]
	_wanted_speed = kind.run_speed if gap > 2.5 else (kind.walk_speed if gap > 0.5 else 0.0)
	_bite_running = _bite_running and view.clip_share() < 0.5
	if gap > 1.3:
		return true
	if not (_door["door"] as PlacedPart).is_barred:
		facts.stuck = 0.0
	if _bite_wait <= 0.0:
		_bite_wait = kind.bite_seconds * 1.3
		_bite_running = true
		view._clip = &""
		view.show_clip(&"attack")
		field.push_door(_door["building"], _door["door"], global_position, _bite_wait)
	return true


func footing_blocks(target: Vector3) -> bool:
	return not around.walls.is_empty() and field.footing.is_walled(around, global_position, target, kind)


func _move(delta: float, distance: float) -> void:
	var at := global_position
	if state == AnimalMind.State.RIDDEN:
		_carry(delta, distance)
		return
	if is_flying() or (state == AnimalMind.State.FLEE and kind.medium == SpeciesDefinition.Medium.SURFACE):
		_fly(delta)
		return
	var is_rushing := state == AnimalMind.State.FLEE or state == AnimalMind.State.ATTACK
	var is_set := is_after_person() and assault.is_set()
	_moved = 0.0
	if is_set:
		_steer_wait = 0.0
		_wanted_way = _line_to_person(at)
	else:
		_was_stopped = false
	_steer_wait -= delta
	var only_looks := state == AnimalMind.State.WATCH or (state == AnimalMind.State.COME and _wanted_speed <= 0.0)
	if _steer_wait <= 0.0 and not is_set and (_wanted_speed > 0.0 or only_looks):
		# Never all in the same frame, even when a herd bolts.
		_steer_wait = (0.12 if is_rushing else 0.25) * _random.randf_range(0.75, 1.25)
		if field.footing.is_stale(around, at):
			field.look_around(self)
		var wanted := Vector2(_goal.x - at.x, _goal.z - at.z)
		if state == AnimalMind.State.WATCH:
			_wanted_way = Vector2(herd.danger_at.x - at.x, herd.danger_at.z - at.z).normalized()
		elif only_looks:
			_wanted_way = wanted.normalized()
		elif wanted.length() > 0.05:
			var reach := clampf(_wanted_speed * 0.55, 0.9, 4.2)
			if state == AnimalMind.State.ATTACK:
				reach = minf(reach, maxf(wanted.length() - 0.2, 0.4))
			_wanted_way = field.footing.find_way(around, at, wanted.normalized(), reach, kind, is_rushing)
			if _wanted_way == Vector2.ZERO:
				# Boxed in: turn on the spot and try again.
				_wanted_way = Vector2(ahead().x, ahead().z).rotated(1.2 * around.side)
				_speed *= 0.4
	var turning := 0.0
	if _wanted_way != Vector2.ZERO and (_wanted_speed > 0.0 or only_looks or state == AnimalMind.State.ATTACK):
		var wish := atan2(-_wanted_way.x, -_wanted_way.y)
		turning = angle_difference(_yaw, wish)
		var pace := kind.turn_speed * (1.6 if is_rushing else 1.0)
		if is_set and assault.step == Assault.Step.RUSH:
			pace = kind.rush_turn
			turning = clampf(turning, -0.2, 0.2)
		_yaw += clampf(turning, -pace * delta, pace * delta)
	# Nothing runs around a corner at full speed.
	var allowed := _wanted_speed * lerpf(1.0, 0.25, clampf(absf(turning) / 1.6, 0.0, 1.0)) * lerpf(0.78, 1.0, grown)
	if bleeding > 0.0 or facts.health < 0.4:
		allowed *= 0.82
	_speed = move_toward(_speed, allowed, (kind.run_speed * (3.0 if is_set else 1.6) if is_rushing else kind.walk_speed * 2.5) * delta)
	_tired = clampf(_tired + (delta / kind.stamina if _speed > kind.trot_speed * 1.2 else -delta / kind.stamina * 0.6), 0.0, 1.0)
	_recoil = move_toward(_recoil, 0.0, RECOIL_FADES * delta)
	if _speed > 0.01 or _recoil > 0.0 or (is_after_person() and herd.members.size() > 1):
		var next := at + ahead() * (_speed - _recoil) * delta
		if is_after_person():
			next = _keep_apart(next, delta)
		next = field.footing.push_out(around, next, kind)
		if footing_blocks(next) or not _may_stand(next):
			_was_stopped = _speed > kind.trot_speed
			_speed = 0.0
			_recoil = 0.0
			_steer_wait = minf(_steer_wait, 0.05)
			around.side = -around.side if _random.randf() < 0.05 else around.side
		else:
			_moved = Vector2(next.x - at.x, next.z - at.z).length()
			_walked += _moved
			# A tree pushes it out of the way, and that hurts too.
			_was_stopped = _was_stopped or (is_set and _speed > kind.trot_speed and _moved < _speed * delta * 0.5)
			at = next
	velocity = ahead() * _speed
	_settle_height(at, delta, distance)
	if _walked > kind.length_m * (1.5 if kind.track == SpeciesDefinition.Track.HARE else 0.36) and kind.medium == SpeciesDefinition.Medium.LAND:
		_walked = 0.0
		_left_foot = not _left_foot
		field.leave_mark(self, _left_foot, distance)


## Somebody sits on it and says where to. It still minds trees, walls, cliffs and deep water.
func _carry(delta: float, distance: float) -> void:
	var at := global_position
	if field.footing.is_stale(around, at):
		field.look_around(self)
	var turning := angle_difference(_yaw, atan2(-rein.x, -rein.y)) if rein.length() > 0.1 else 0.0
	var agile := lerpf(3.4, 1.7, clampf(_speed / kind.run_speed, 0.0, 1.0))
	_yaw += clampf(turning * 4.0, -agile, agile) * delta
	var allowed := pace * lerpf(1.0, 0.3, clampf(absf(turning) / 1.7, 0.0, 1.0))
	_speed = move_toward(_speed, allowed, (kind.run_speed * 0.45 if allowed > _speed else kind.run_speed * 0.9) * delta)
	refuses = false
	_moved = 0.0
	if _speed > 0.01:
		var next := field.footing.push_out(around, at + ahead() * _speed * delta, kind)
		var far := kind.length_m * 0.45 + _speed * 0.12
		var nose := at + ahead() * far
		if footing_blocks(next) or footing_blocks(nose) or not field.footing.can_stand(around, Vector2(nose.x, nose.z), at.y, far, kind, true):
			refuses = true
			_speed = 0.0
		else:
			_moved = Vector2(next.x - at.x, next.z - at.z).length()
			_walked += _moved
			at = next
	velocity = ahead() * _speed
	_settle_height(at, delta, distance)
	if _walked > kind.length_m * 0.36 * (1.0 + _speed / kind.run_speed):
		_walked = 0.0
		_left_foot = not _left_foot
		field.leave_mark(self, _left_foot, distance)
		field.call_out(self, &"hoof", lerpf(-13.0, -4.0, _speed / kind.run_speed))


## The same as a function of x and z, for its feet.
func _floor_at(x: float, z: float) -> float:
	return _open_ground_at(x, z) if around.walls.is_empty() else field.buildings.ground_at(Vector3(x, global_position.y + 0.3, z))


func _ground_at(at: Vector3) -> float:
	return _open_ground_at(at.x, at.z) if around.walls.is_empty() else field.buildings.ground_at(at + Vector3.UP * 0.3)


## In winter that may be ice.
func _open_ground_at(x: float, z: float) -> float:
	return field.world.footing_at(x, z, kind.weight_kg()) if around.has_water else field.world.height_at(x, z)


## Water dwellers may not leave the water, whatever else happens.
func _may_stand(next: Vector3) -> bool:
	return not kind.lives_in_water() or field.footing.can_stand(around, Vector2(next.x, next.z), next.y, 1.0, kind, false)


func _settle_height(at: Vector3, delta: float, distance: float) -> void:
	var world := field.world
	match kind.medium:
		SpeciesDefinition.Medium.LAND:
			var ground := _ground_at(at)
			_height = ground if absf(ground - _height) > 1.5 else lerpf(_height, ground, 1.0 - exp(-16.0 * delta))
			if distance < 45.0:
				var step := ahead() * kind.length_m * 0.3
				var slope := atan2(_open_ground_at(at.x + step.x, at.z + step.z) - _open_ground_at(at.x - step.x, at.z - step.z), kind.length_m * 0.6)
				_pitch = lerpf(_pitch, clampf(slope, -0.6, 0.6), 1.0 - exp(-8.0 * delta))
		SpeciesDefinition.Medium.SURFACE:
			_height = lerpf(_height, around.water_level - 0.05, 1.0 - exp(-5.0 * delta))
			_pitch = 0.0
		SpeciesDefinition.Medium.UNDERWATER:
			var floor_ := world.height_at(at.x, at.z)
			if kind.hugs_ground:
				_height = lerpf(_height, minf(floor_ + 0.07, around.water_level - 0.2), 1.0 - exp(-6.0 * delta))
				if distance < 30.0:
					var step := ahead() * kind.length_m * 0.5
					_pitch = lerpf(_pitch, clampf(atan2(world.height_at(at.x + step.x, at.z + step.z) - floor_, kind.length_m * 0.5), -0.7, 0.7), 1.0 - exp(-5.0 * delta))
			else:
				var depth := clampf(0.35 + 0.35 * sin(facts.spent * 0.3 + float(look)), 0.2, 0.75)
				_height = lerpf(_height, lerpf(around.water_level - 0.25, floor_ + 0.12, depth), 1.0 - exp(-0.8 * delta))
	global_position = Vector3(at.x, _height, at.z)
	rotation = Vector3(_pitch, _yaw, 0.0)


## Up and away, then down on the next water.
func _fly(delta: float) -> void:
	var at := global_position
	var way := Vector2(_goal.x - at.x, _goal.z - at.z).normalized()
	_yaw += clampf(angle_difference(_yaw, atan2(-way.x, -way.y)), -1.6 * delta, 1.6 * delta)
	_speed = move_toward(_speed, kind.run_speed, 7.0 * delta)
	at += ahead() * _speed * delta
	at.x = clampf(at.x, -field.world.sampler.half_size, field.world.sampler.half_size)
	at.z = clampf(at.z, -field.world.sampler.half_size, field.world.sampler.half_size)
	_steer_wait -= delta
	if _steer_wait <= 0.0:
		_steer_wait = 0.4
		var here := field.world.sample_at(at.x, at.z)
		around.water_level = here.y if here.y - here.x > 0.3 else here.x
		around.has_water = here.y - here.x > 0.3
	var lands := state != AnimalMind.State.FLEE and around.has_water
	var wanted := around.water_level - 0.05 if lands else around.water_level + FLIGHT_HEIGHT
	if lands:
		_speed = lerpf(_speed, 3.0, 1.0 - exp(-1.2 * delta))
	elif state != AnimalMind.State.FLEE:
		# Still over land: back towards the water it came from.
		_goal = herd.home
	_height = move_toward(_height, wanted, (3.6 if wanted > _height else 2.4) * delta)
	velocity = ahead() * _speed
	global_position = Vector3(at.x, _height, at.z)
	rotation = Vector3(clampf((wanted - _height) * 0.06, -0.25, 0.35), _yaw, 0.0)


func _show(delta: float, distance: float, is_seen: bool) -> void:
	var clip := &"idle"
	if _sings > 0.0:
		_sings -= delta
		if _speed < 0.2:
			view.update(delta, distance, is_seen)
			return
	if is_after_person() and assault.step == Assault.Step.REEL and view.has_clip(&"reel"):
		clip = &"reel"
	elif is_after_person() and assault.step == Assault.Step.WARN and _speed < 0.4 and view.has_clip(&"warn"):
		clip = &"warn"
	elif is_after_person() and assault.step == Assault.Step.RUSH and _sight.along > -0.3 and _sight.along - kind.bite_reach_m * 0.85 < _speed * SNAPS_AT:
		clip = &"attack"
	elif _bite_running or (view_clip() == &"attack" and view.clip_share() < 0.98 and state == AnimalMind.State.ATTACK):
		clip = &"attack"
	elif is_flying():
		clip = &"run"
	elif _speed > 0.12:
		if view.has_clip(&"trot"):
			clip = &"walk" if _speed < (kind.walk_speed + kind.trot_speed) * 0.55 else (&"trot" if _speed < (kind.trot_speed + kind.run_speed) * 0.45 else &"run")
		else:
			clip = &"walk" if _speed < kind.trot_speed or kind.medium == SpeciesDefinition.Medium.SURFACE else &"run"
	elif _chews > 0.0:
		clip = &"graze"
	elif state == AnimalMind.State.WATCH or state == AnimalMind.State.COME:
		clip = &"look"
	elif state == AnimalMind.State.FEED or state == AnimalMind.State.DRINK or (state == AnimalMind.State.GRAZE and kind.temper != SpeciesDefinition.Temper.HUNTER and kind.prey.is_empty()):
		clip = &"graze"
	view.show_clip(clip, _speed)
	view.update(delta, distance, is_seen)


## What lies on the ground stays on it when that is dug over. A bird shot on the water is
## carried to the shore.
func _drift(delta: float) -> void:
	var at := global_position
	if kind.medium == SpeciesDefinition.Medium.LAND:
		global_position.y = move_toward(at.y, _ground_at(at), 7.0 * delta)
		return
	if kind.medium != SpeciesDefinition.Medium.SURFACE:
		return
	if around.has_water and field.world.water_depth(at.x, at.z) > 0.12:
		_shore_wait -= delta
		if _shore_wait <= 0.0:
			_shore_wait = 1.5
			_shore = field.shore_way(self)
		at += Vector3(_shore.x, 0.0, _shore.y) * 0.45 * delta
		at.y = move_toward(at.y, around.water_level - 0.05, 7.0 * delta)
	else:
		at.y = move_toward(at.y, field.world.surface_height_at(at.x, at.z), 7.0 * delta)
	global_position = at


## Prey sees a hunter coming.
func _watch_for_hunters() -> bool:
	if not kind.prey.is_empty() or kind.medium == SpeciesDefinition.Medium.UNDERWATER:
		return false
	for other in field.animals:
		if other.kind.prey.has(kind.id) and not other.is_dead():
			var notices := 32.0 if other.state == AnimalMind.State.ATTACK else 13.0
			if other.global_position.distance_to(global_position) < notices:
				facts.alarm = 1.0
				herd.danger_at = other.global_position
				return true
	return false


func _look_for_prey() -> void:
	if kind.prey.is_empty():
		return
	if is_instance_valid(prey) and not prey.is_dead() and prey.global_position.distance_to(global_position) < kind.sight_m:
		facts.sees_prey = true
		return
	prey = null
	facts.has_meal = facts.hunger > 0.15 and field.meal_near(self) != Vector3.INF
	var best := kind.sight_m * 0.7
	for other in field.animals:
		if kind.prey.has(other.kind.id) and not other.is_dead() and not other.is_flying() and not other.is_ridden and (other.kept == null or not field.presence.is_spared):
			var gap := other.global_position.distance_to(global_position)
			if gap < best:
				best = gap
				prey = other
	facts.sees_prey = prey != null


func _gap_to_matter() -> float:
	match state:
		AnimalMind.State.STALK, AnimalMind.State.ATTACK:
			if hunts_person:
				return INF if field.presence.is_dead else _flat_gap(field.presence.at)
			return _flat_gap(prey.global_position) if is_instance_valid(prey) and not prey.is_dead() else INF
		AnimalMind.State.FLEE:
			return _flat_gap(herd.danger_at)
	return _flat_gap(field.presence.at)


func _target_place() -> Vector3:
	return field.presence.at if hunts_person or not is_instance_valid(prey) else prey.global_position


func _flat_gap(to: Vector3) -> float:
	return Vector2(to.x - global_position.x, to.z - global_position.z).length()
