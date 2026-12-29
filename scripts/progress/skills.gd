class_name Skills
extends RefCounted
## How good the player is at things. Skills only grow, and none of them is needed to get on.

signal changed
signal grown(skill: SkillDefinition, level: int)

const MOST := 10
## Points of the first level are twice this. Every level takes a little more than the last.
const STEP := 12.0

var definitions: Array[SkillDefinition] = SkillDefinition.load_all()

var _points: Dictionary[StringName, float] = {}


## Points that it takes to reach a level from nothing.
static func points_for(level: int) -> float:
	return STEP * level * (level + 1)


func find(id: StringName) -> SkillDefinition:
	for skill in definitions:
		if skill.id == id:
			return skill
	return null


func points(id: StringName) -> float:
	return _points.get(id, 0.0)


func level(id: StringName) -> int:
	var reached := 0
	while reached < MOST and points(id) >= points_for(reached + 1):
		reached += 1
	return reached


## The way to the next level, 0 to 1.
func progress(id: StringName) -> float:
	var now := level(id)
	return 1.0 if now >= MOST else inverse_lerp(points_for(now), points_for(now + 1), points(id))


func practise(id: StringName, amount: float) -> void:
	var skill := find(id)
	if skill == null or amount <= 0.0 or not is_finite(amount):
		return
	var before := level(id)
	_points[id] = minf(points(id) + amount, points_for(MOST))
	changed.emit()
	for reached in range(before + 1, level(id) + 1):
		grown.emit(skill, reached)


## Puts a skill at a level right away.
func set_level(id: StringName, wanted: int) -> void:
	var skill := find(id)
	if skill == null:
		return
	var before := level(id)
	_points[id] = points_for(clampi(wanted, 0, MOST))
	changed.emit()
	if level(id) > before:
		grown.emit(skill, level(id))


## Share of the effort that is left, 1 for a beginner.
func effort(id: StringName) -> float:
	return 1.0 - find(id).effort * level(id)


func pace(id: StringName) -> float:
	return 1.0 + find(id).pace * level(id)


func stealth(id: StringName) -> float:
	return 1.0 - find(id).stealth * level(id)


func sight(id: StringName) -> float:
	return 1.0 + find(id).sight * level(id)


## One more of the first thing now and then. The same piece of work always gives the same.
func add_bounty(id: StringName, given: Dictionary[ItemDefinition, int], work: Variant) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash([work, "bounty"])
	if not given.is_empty() and random.randf() < find(id).bounty * level(id):
		given[given.keys()[0]] += 1


func to_data() -> Dictionary:
	var data := {}
	for id in _points:
		data[String(id)] = snappedf(_points[id], 0.01)
	return data


func load_data(data: Variant) -> void:
	_points.clear()
	if data is Dictionary:
		for skill in definitions:
			var value: Variant = data.get(String(skill.id))
			if (value is float or value is int) and is_finite(value):
				_points[skill.id] = clampf(value, 0.0, points_for(MOST))
	changed.emit()
