class_name Difficulty
extends RefCounted
## Fine adjustments on top of a difficulty. Each dial multiplies some numbers of the rules,
## so 1 always means "as this difficulty has it".

class Dial:
	var id: StringName
	var title: String
	var about: String
	## Choices from gentle to hard, as pairs of a name and a factor.
	var choices: Array[Array]

	func _init(p_id: StringName, p_title: String, p_about: String, p_choices: Array[Array]) -> void:
		id = p_id
		title = p_title
		about = p_about
		choices = p_choices

	func position_of(factor: float) -> int:
		for i in choices.size():
			if is_equal_approx(choices[i][1], factor):
				return i
		return -1


const FULL: Array[Array] = [["Off", 0.0], ["Half", 0.5], ["Less", 0.75], ["Usual", 1.0], ["More", 1.35], ["Double", 2.0]]
const NO_END: Array[Array] = [["Half", 0.5], ["Less", 0.75], ["Usual", 1.0], ["More", 1.35], ["Double", 2.0]]

static var _dials: Array[Dial] = []


static func dials() -> Array[Dial]:
	if _dials.is_empty():
		_dials = [
			Dial.new(&"needs", "Hunger and thirst", "How fast they grow", FULL),
			Dial.new(&"sleep", "Need of sleep", "How fast you get tired", FULL),
			Dial.new(&"cold", "Cold and rain", "How much they take out of you", FULL),
			Dial.new(&"stamina", "Effort", "What sprinting, swimming and jumping cost", NO_END),
			Dial.new(&"harm", "Bites, burns and falls", "How hard they hit", FULL),
			Dial.new(&"healing", "Healing", "How fast wounds close", [["Double", 2.0], ["Faster", 1.35], ["Usual", 1.0], ["Slower", 0.75], ["Half", 0.5]]),
			Dial.new(&"illness", "Bad water and raw food", "How soon they make you ill", FULL),
			Dial.new(&"hunters", "Wolves and boars", "Whether they come for you", [["Never attack", 0.0], ["As usual", 1.0]]),
			Dial.new(&"spoiling", "Food going bad", "How fast it does", FULL),
			Dial.new(&"wear", "Tools wearing out", "How long a tool lasts", FULL),
			Dial.new(&"clothes", "Clothes wearing out", "How fast rain, work and bites wear them thin", FULL),
			Dial.new(&"weathering", "Houses wearing out", "What rain and storms do to them, and to your garden", FULL),
		]
	return _dials


static func find(id: StringName) -> Dial:
	for dial in dials():
		if dial.id == id:
			return dial
	return null


## A copy of the rules with all dials worked in.
static func applied(base: SurvivalRules, tuning: Dictionary[StringName, float]) -> SurvivalRules:
	var rules := base.duplicate() as SurvivalRules
	var of := func(id: StringName) -> float: return tuning.get(id, 1.0)
	rules.hunger_loss_per_hour *= of.call(&"needs")
	rules.thirst_loss_per_hour *= of.call(&"needs")
	rules.rest_loss_per_hour *= of.call(&"sleep")
	rules.cooling_per_degree *= of.call(&"cold")
	rules.freezing_damage_per_hour *= of.call(&"cold")
	rules.soaking_per_hour *= of.call(&"cold")
	rules.sprint_cost *= of.call(&"stamina")
	rules.swim_cost *= of.call(&"stamina")
	rules.jump_cost *= of.call(&"stamina")
	rules.bite_factor *= of.call(&"harm")
	rules.fall_damage_per_speed *= of.call(&"harm")
	rules.healing_per_hour *= of.call(&"healing")
	rules.taint_factor *= of.call(&"illness")
	rules.are_hunters_peaceful = is_zero_approx(of.call(&"hunters"))
	rules.spoiling_factor *= of.call(&"spoiling")
	rules.wear_factor *= of.call(&"wear")
	rules.clothes_factor *= of.call(&"clothes")
	rules.weathering_factor *= of.call(&"weathering")
	return rules


## Only what is known and differs from the usual, whatever a file says.
static func clean(data: Variant) -> Dictionary[StringName, float]:
	var tuning: Dictionary[StringName, float] = {}
	if not data is Dictionary:
		return tuning
	for dial in dials():
		var factor: Variant = data.get(String(dial.id), data.get(dial.id))
		if (factor is float or factor is int) and dial.position_of(float(factor)) >= 0 and not is_equal_approx(float(factor), 1.0):
			tuning[dial.id] = float(factor)
	return tuning


## "Food going bad: off · Healing: double", or nothing when all is as usual.
static func describe(tuning: Dictionary[StringName, float]) -> String:
	var words: PackedStringArray = []
	for dial in dials():
		if tuning.has(dial.id):
			words.append("%s: %s" % [dial.title, String(dial.choices[dial.position_of(tuning[dial.id])][0]).to_lower()])
	return " · ".join(words)
