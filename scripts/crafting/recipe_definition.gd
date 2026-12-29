class_name RecipeDefinition
extends Resource
## How something is made. Item ids are looked up in the catalogue.

enum Group { TOOLS, FIRE, CLOTHING, MATERIALS, FOOD, FURNITURE }

@export var id: StringName
## Only if the name of what it makes would not say enough.
@export var title: String = ""
@export var group: Group = Group.MATERIALS
@export var ingredients: Dictionary[StringName, int] = {}
@export var results: Dictionary[StringName, int] = {}
## Lived minutes, one real second each.
@export_range(0.5, 1440.0, 0.5) var minutes: float = 10.0
## Kind of station that is needed. Empty means bare hands are enough.
@export var station: StringName = &""
## Tool tag that is needed in the pack.
@export var tool: StringName = &""
@export_range(0, 50) var tool_wear: int = 1
## Order in the list.
@export var order: int = 10

@export_group("Knowledge")
## Unknown until it was read about or the skill is good enough.
@export var must_learn: bool = false
@export var skill: StringName = &""
@export_range(0, 10) var skill_level: int = 0


## The item it is all about, shown as its picture and name.
func main_result() -> StringName:
	return results.keys()[0] if not results.is_empty() else &""


func validation_errors(catalogue: ItemCatalogue) -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"" or ingredients.is_empty() or results.is_empty() or minutes <= 0.0:
		errors.append("recipe '%s' is incomplete" % id)
	if must_learn and (skill == &"" or skill_level < 1):
		errors.append("recipe %s can be missed for good" % id)
	for part: Dictionary[StringName, int] in [ingredients, results]:
		for item in part:
			if not catalogue.has(item):
				errors.append("recipe %s names an unknown item '%s'" % [id, item])
			if part[item] < 1:
				errors.append("recipe %s has an impossible amount of %s" % [id, item])
	return errors
