class_name Voice
extends AudioStreamPlayer3D
## The voice of the survivor: effort, pain, breath and what comes with cold, illness and
## tiredness. It moves the mouth as well. Nothing in the game hears it but the player.

## The later ones cut the earlier ones short.
const RANKS: Dictionary[StringName, int] = {
	&"sigh": 0, &"pant": 0, &"enjoy": 1, &"effort": 1, &"jump": 1, &"yawn": 1, &"sneeze": 1, &"cough": 1, &"gasp": 2, &"hurt": 3, &"die": 4,
}
## How far each one opens the mouth, and how much it strains the face.
const FACES: Dictionary[StringName, Vector2] = {
	&"sigh": Vector2(0.25, 0.0), &"pant": Vector2(0.5, 0.1), &"enjoy": Vector2(0.0, 0.0), &"effort": Vector2(0.2, 0.7), &"jump": Vector2(0.25, 0.4), &"yawn": Vector2(1.0, 0.35),
	&"sneeze": Vector2(0.6, 0.9), &"cough": Vector2(0.5, 0.5), &"gasp": Vector2(0.9, 0.25), &"hurt": Vector2(0.75, 1.0), &"die": Vector2(0.55, 0.6),
}
const PITCHES: Dictionary[StringName, float] = {&"low": 0.90, &"middle": 1.0, &"high": 1.11}
const SPREAD := 0.03
## Share of the blows, jumps and throws that can be heard.
const OFTEN := 0.55
const NOW_AND_THEN := 0.3
## Hard work makes itself heard.
const HEAVY: Array[StringName] = [&"chop", &"mine", &"dig"]
## A meal that fills this much is worth a word.
const GOOD_MEAL := 25.0
## A landing at this speed hurts nobody, but one feels it.
const FELT_LANDING := 7.0
## Out of breath below this stamina, sneezing below this warmth, yawning below this rest.
const BREATHLESS := 26.0
const COLD := 38.0
const TIRED := 24.0
## Seconds between two of the same, at least and at most.
const EVERY: Dictionary[StringName, Vector2] = {&"pant": Vector2(1.9, 2.7), &"cough": Vector2(18.0, 45.0), &"sneeze": Vector2(40.0, 90.0), &"yawn": Vector2(50.0, 120.0)}

var _player: Player
var _kind: StringName = &""
var _gone: float = 0.0
var _waits: Dictionary[StringName, float] = {}


func setup(p_player: Player) -> void:
	_player = p_player
	bus = &"Voice"
	unit_size = 6.0
	max_distance = 40.0
	for kind in EVERY:
		_waits[kind] = randf_range(0.2, 0.6) * EVERY[kind].y if kind != &"pant" else 0.0
	_player.actions.resource_hit.connect(func(resource: PlacedResource) -> void:
		if resource.definition.animation in HEAVY:
			say(&"effort", NOW_AND_THEN))
	_player.digger.dug.connect(func(_at: Vector3, _moved: Vector2) -> void: say(&"effort", NOW_AND_THEN))
	_player.weapons.struck.connect(func(_animal: Animal, _at: Vector3, _has_killed: bool) -> void: say(&"effort", OFTEN))
	_player.weapons.thrown.connect(func(_item: ItemDefinition) -> void: say(&"effort", OFTEN))
	_player.guard.dodged.connect(func(_way: Vector3) -> void: say(&"jump", NOW_AND_THEN))
	_player.landed.connect(_on_landed)
	_player.died.connect(func(_cause: String) -> void: say(&"die"))
	_player.actions.item_used.connect(func(item: ItemDefinition) -> void:
		if item.restores_hunger >= GOOD_MEAL:
			say(&"enjoy", OFTEN))


## Says it, unless something more important is being said or the survivor was made silent.
func say(kind: StringName, chance: float = 1.0) -> bool:
	if _player.looks.voice == &"" or randf() > chance or (_player.survival.is_dead and kind != &"die") or (_player.diver.is_under and kind != &"die"):
		return false
	if playing and _kind != &"" and RANKS[kind] < RANKS[_kind]:
		return false
	var sounds := Sounds.variants(StringName("%s_%s" % [_player.looks.body, kind]))
	if sounds.is_empty():
		return false
	stream = sounds.pick_random()
	pitch_scale = PITCHES[_player.looks.voice] * randf_range(1.0 - SPREAD, 1.0 + SPREAD)
	_kind = kind
	_gone = 0.0
	play()
	Sounds.heard.emit(StringName("voice_" + kind), global_position, false)
	return true


func speaks_of() -> StringName:
	return _kind if playing else &""


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	position = _player.animator.eyes()
	_move_face(delta)
	if _player.survival.is_dead or _player.is_asleep:
		return
	_wait_for(&"pant", _player.survival.stamina < BREATHLESS, delta)
	_wait_for(&"cough", _player.survival.is_ill(), delta)
	_wait_for(&"sneeze", _player.survival.warmth < COLD, delta)
	_wait_for(&"yawn", _player.survival.rest < TIRED, delta)


func _wait_for(kind: StringName, has_reason: bool, delta: float) -> void:
	_waits[kind] = maxf(_waits[kind] - delta, 0.0)
	if has_reason and _waits[kind] <= 0.0 and not playing:
		_waits[kind] = randf_range(EVERY[kind].x, EVERY[kind].y)
		say(kind)


func _move_face(delta: float) -> void:
	var figure := _player.animator.figure
	var face := Vector2.ZERO
	if playing and stream != null:
		_gone += delta * pitch_scale
		face = FACES[_kind] * sqrt(maxf(sin(PI * clampf(_gone / stream.get_length(), 0.0, 1.0)), 0.0))
	figure.mouth_open = face.x
	figure.strain = face.y


func _on_landed(impact: float) -> void:
	if _player.survival.is_dead:
		return
	if _player.survival.rules.fall_damage(impact) > 0.0:
		say(&"hurt")
	elif impact > FELT_LANDING:
		say(&"effort", OFTEN)
