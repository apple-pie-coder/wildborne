class_name SkillCard
extends PanelContainer
## One skill: how good the player is, what it brings and what comes next.

const WIDE := 440.0


func _init(skill: SkillDefinition, skills: Skills, knowledge: Knowledge) -> void:
	var level := skills.level(skill.id)
	add_theme_stylebox_override("panel", WildTheme.box(Color(1, 1, 1, 0.035), 5, WildTheme.LINE, 13, 16))
	custom_minimum_size.x = WIDE
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	var picture := TextureRect.new()
	RecipeRow.show_picture(picture, skill.icon, 42)
	picture.modulate = WildTheme.EMBER if level > 0 else WildTheme.MUTED
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var top := HBoxContainer.new()
	words.add_child(top)
	var title := WildTheme.label(skill.display_name, 23, WildTheme.TEXT, WildTheme.BOLD_FONT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(WildTheme.label("Level %d" % level, 20, WildTheme.EMBER if level > 0 else WildTheme.MUTED, WildTheme.BOLD_FONT))
	var bar := ProgressBar.new()
	bar.max_value = 1.0
	bar.value = skills.progress(skill.id)
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	words.add_child(bar)
	if level > 0:
		_add_line(words, skill.effects(level), WildTheme.MOSS)
	else:
		_add_line(words, skill.practice, WildTheme.MUTED)
		_add_line(words, "Each level: " + skill.effects(1), WildTheme.MUTED)
	var next := _next_recipes(skill, knowledge)
	if level >= Skills.MOST:
		_add_line(words, "There is nothing left to learn", WildTheme.MUTED)
	elif not next.is_empty():
		_add_line(words, next, WildTheme.MUTED)
	elif level > 0:
		_add_line(words, skill.practice, WildTheme.MUTED)


func _add_line(to: VBoxContainer, text: String, colour: Color) -> void:
	var line := WildTheme.label(text.left(1).to_upper() + text.substr(1), 18, colour)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = WIDE - 100.0
	to.add_child(line)


## The nearest level at which one learns to make something.
static func _next_recipes(skill: SkillDefinition, knowledge: Knowledge) -> String:
	var names: PackedStringArray = []
	var nearest := Skills.MOST + 1
	for recipe in Session.recipes.all():
		if recipe.must_learn and recipe.skill == skill.id and not knowledge.knows(recipe) and recipe.skill_level <= nearest:
			if recipe.skill_level < nearest:
				names.clear()
			nearest = recipe.skill_level
			names.append(Session.recipes.title(recipe))
	return "Level %d teaches: %s" % [nearest, ", ".join(names)] if not names.is_empty() else ""
