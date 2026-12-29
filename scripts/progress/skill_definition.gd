class_name SkillDefinition
extends Resource
## Something the player gets better at by doing it.

const FOLDER := "res://data/skills"

@export var id: StringName
@export var display_name: String = ""
## What to do to get better at it.
@export var practice: String = ""
@export var icon: Texture2D
@export var order: int = 0

@export_group("Each level")
## Share of the effort it saves.
@export var effort: float = 0.0
## Chance of getting one more than usual.
@export var bounty: float = 0.0
## How much quicker the work goes.
@export var pace: float = 0.0
## Share by which animals notice less.
@export var stealth: float = 0.0
## How much farther the land is seen and drawn on the map.
@export var sight: float = 0.0


## What one gets out of a level, in a few words.
func effects(level: int) -> String:
	var facts: PackedStringArray = []
	for effect: Array in [[effort, "%d %% less effort"], [bounty, "%d %% chance of one more"], [pace, "%d %% quicker"], [stealth, "%d %% harder to notice"], [sight, "see %d %% farther"]]:
		if effect[0] > 0.0:
			facts.append(effect[1] % roundi(effect[0] * level * 100.0))
	return ", ".join(facts)


static func load_all() -> Array[SkillDefinition]:
	var found: Array[SkillDefinition] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			found.append(load(FOLDER.path_join(file)) as SkillDefinition)
	found.sort_custom(func(a: SkillDefinition, b: SkillDefinition) -> bool: return a.order < b.order)
	return found
