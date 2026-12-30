class_name AnimalMind
extends RefCounted
## Decides what an animal does next. Pure rules over a handful of facts, so every
## decision can be tested without a world. How it is carried out is the body's business.

enum State { GRAZE, WANDER, REST, DRINK, WATCH, FLEE, STALK, ATTACK, FEED, DEAD, FOLLOW, COME, RIDDEN }

const NOTICES := 0.35
const SURE := 1.0
## An attack that gets nowhere is given up after this many seconds.
const PATIENCE := 26.0


## What the animal knows at this moment.
class Facts:
	## 0 is calm, 1 is certain that someone is there.
	var alarm: float = 0.0
	## Metres to the person, or to the prey while hunting it.
	var gap: float = INF
	var health: float = 1.0
	## Just hurt by someone.
	var is_hurt: bool = false
	## Not grown up yet. It fights nobody.
	var is_young: bool = false
	## How much farther than usual it goes for somebody, with young ones to look after.
	var nerve: float = 1.0
	## A fire or a torch close to where it wants to go.
	var fears_flame: bool = false
	var wakefulness: float = 1.0
	var hunger: float = 0.0
	var is_tired: bool = false
	## Half of the pack that began this is gone.
	var is_beaten: bool = false
	## Seconds in the present state, and seconds it was meant to last.
	var spent: float = 0.0
	var planned: float = 10.0
	## An animal it would eat is close enough.
	var sees_prey: bool = false
	## It would go for the person: hungry enough, dark enough, or enough of them.
	var is_bold: bool = false
	## Seconds without getting closer.
	var stuck: float = 0.0
	var has_meal: bool = false
	## A person holds out something that it likes, and keeps still.
	var is_tempted: bool = false
	## It belongs to the player, who asked it to come along, and it is time to move.
	var wants_along: bool = false
	var is_ridden: bool = false
	var knows_water: bool = false
	## Between 0 and 1, new for every decision.
	var dice: float = 0.5


## The next state. Returns the present one when nothing changes.
static func next(state: State, kind: SpeciesDefinition, facts: Facts) -> State:
	if state == State.DEAD:
		return State.DEAD
	if facts.is_ridden:
		return State.RIDDEN
	match state:
		State.RIDDEN:
			return State.GRAZE
		State.FLEE:
			return _after_flight(kind, facts)
		State.ATTACK:
			return _while_attacking(kind, facts)
		State.STALK:
			return _while_stalking(kind, facts)
	var answer := _answer_to_person(state, kind, facts)
	if answer != State.GRAZE:
		return answer
	if facts.is_tempted:
		return State.COME
	if facts.wants_along:
		return State.FOLLOW
	if state == State.COME or state == State.FOLLOW:
		return State.GRAZE
	if state == State.WATCH:
		return State.WATCH if facts.spent < facts.planned or facts.alarm >= NOTICES else State.GRAZE
	if facts.has_meal:
		return State.FEED
	if facts.sees_prey and facts.hunger > 0.4 and not facts.fears_flame:
		return State.STALK
	if facts.spent < facts.planned:
		return state if state != State.FEED else State.GRAZE
	return _pastime(state, facts)


## How long a state lasts when nothing interrupts it.
static func seconds_for(state: State, dice: float) -> float:
	match state:
		State.GRAZE:
			return lerpf(9.0, 30.0, dice)
		State.WANDER:
			return lerpf(6.0, 18.0, dice)
		State.REST:
			return lerpf(40.0, 120.0, dice)
		State.DRINK:
			return 22.0
		State.WATCH:
			return lerpf(2.0, 5.0, dice)
		State.FLEE:
			return lerpf(4.0, 7.0, dice)
		State.FEED:
			return lerpf(20.0, 40.0, dice)
	return PATIENCE


## GRAZE stands for "nothing to answer".
static func _answer_to_person(state: State, kind: SpeciesDefinition, facts: Facts) -> State:
	if facts.is_hurt:
		return State.ATTACK if _fights_back(kind, facts) else State.FLEE
	if facts.alarm < NOTICES or (facts.is_tempted and facts.alarm < SURE):
		return State.GRAZE
	match kind.temper:
		SpeciesDefinition.Temper.HUNTER:
			if facts.is_bold and not facts.fears_flame:
				return State.STALK
			# By day a pack keeps out of the way.
			return State.FLEE if facts.alarm >= SURE and facts.gap < kind.sight_m * 0.5 else State.WATCH
		SpeciesDefinition.Temper.DEFENSIVE:
			if facts.is_young:
				return State.FLEE if facts.alarm >= SURE else State.WATCH
			if facts.alarm >= SURE and facts.gap < kind.charge_distance_m * facts.nerve and not facts.fears_flame:
				# It warns before it charges.
				return State.ATTACK if state == State.WATCH and facts.spent > 1.1 else State.WATCH
			if facts.alarm >= SURE and facts.gap > kind.charge_distance_m * facts.nerve * 2.0:
				return State.WATCH if facts.gap > kind.charge_distance_m * facts.nerve * 4.0 else State.FLEE
			return State.WATCH
	return State.FLEE if facts.alarm >= SURE else State.WATCH


static func _fights_back(kind: SpeciesDefinition, facts: Facts) -> bool:
	if not kind.is_dangerous() or facts.is_young or facts.fears_flame or facts.health < 0.35:
		return false
	return facts.gap < (22.0 if kind.temper == SpeciesDefinition.Temper.DEFENSIVE else 14.0)


static func _after_flight(kind: SpeciesDefinition, facts: Facts) -> State:
	if facts.spent < facts.planned or facts.gap < kind.sight_m * 0.55:
		return State.FLEE
	# From a safe distance it looks back.
	return State.WATCH


static func _while_stalking(kind: SpeciesDefinition, facts: Facts) -> State:
	if facts.is_hurt:
		return State.ATTACK if _fights_back(kind, facts) else State.FLEE
	if facts.fears_flame:
		return State.FLEE
	if facts.gap == INF or facts.spent > PATIENCE * 2.0 or facts.gap > kind.sight_m * 1.4:
		return State.WANDER
	return State.ATTACK if facts.gap < 11.0 else State.STALK


static func _while_attacking(kind: SpeciesDefinition, facts: Facts) -> State:
	if facts.fears_flame or facts.health < 0.35 or facts.is_beaten:
		return State.FLEE
	if facts.gap == INF:
		return State.WANDER
	if kind.temper == SpeciesDefinition.Temper.DEFENSIVE:
		# It wants to be left alone, not to eat.
		return State.FLEE if facts.gap > 20.0 or facts.spent > 9.0 else State.ATTACK
	return State.FLEE if facts.stuck > 5.0 or facts.is_tired or facts.spent > PATIENCE else State.ATTACK


static func _pastime(state: State, facts: Facts) -> State:
	if facts.dice > facts.wakefulness + 0.12:
		return State.REST
	if facts.knows_water and facts.dice < 0.12:
		return State.DRINK
	if state == State.GRAZE or state == State.FEED:
		return State.WANDER if facts.dice < 0.62 else State.GRAZE
	return State.GRAZE
