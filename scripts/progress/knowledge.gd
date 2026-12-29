class_name Knowledge
extends RefCounted
## Which recipes the player knows. Most are known from the start. The others are read about
## on pages or come with practice, so there is always more than one way to them.

signal learned(recipes: Array[RecipeDefinition])

var _book: RecipeBook
var _skills: Skills
var _learned: Dictionary[StringName, bool] = {}
static var _teachers: Dictionary[StringName, String] = {}


func _init(book: RecipeBook, skills: Skills) -> void:
	_book = book
	_skills = skills
	_skills.grown.connect(func(_skill: SkillDefinition, _level: int) -> void: _remember(_within_skill()))


func knows(recipe: RecipeDefinition) -> bool:
	return CraftingQueue.is_free or not recipe.must_learn or _learned.has(recipe.id)


func learn(ids: Array[StringName]) -> void:
	var found: Array[RecipeDefinition] = []
	for id in ids:
		if _book.find(id) != null:
			found.append(_book.find(id))
	_remember(found)


## The two ways to a recipe, as one sentence.
func how_to_learn(recipe: RecipeDefinition) -> String:
	var ways: PackedStringArray = []
	var where := teacher(recipe.id)
	if not where.is_empty():
		ways.append("read about it %s" % where)
	var skill := _skills.find(recipe.skill)
	if skill != null:
		ways.append("reach %s %d (you are at %d)" % [skill.display_name, recipe.skill_level, _skills.level(skill.id)])
	var line := ", or ".join(ways)
	return line.left(1).to_upper() + line.substr(1)


## Where the page about it lies, such as "at a mine".
static func teacher(recipe: StringName) -> String:
	if _teachers.is_empty():
		var titles: Dictionary[StringName, String] = {}
		for definition in PlacePlan.load_definitions():
			titles[definition.id] = definition.where
		for page in JournalPage.load_all():
			for id in page.teaches:
				if not page.found_in.is_empty():
					_teachers[id] = titles.get(page.found_in[0], "")
	return _teachers.get(recipe, "")


func to_data() -> Array:
	return _learned.keys().map(func(id: StringName) -> String: return String(id))


## Quietly: nobody is told again what was learned before.
func load_data(data: Variant, read: Array[StringName] = []) -> void:
	_learned.clear()
	if data is Array:
		for id: Variant in data:
			if id is String and _book.find(StringName(id)) != null:
				_learned[StringName(id)] = true
	for recipe in _within_skill():
		_learned[recipe.id] = true
	for page in JournalPage.load_all():
		if read.has(page.id):
			for id in page.teaches:
				_learned[id] = true


func _within_skill() -> Array[RecipeDefinition]:
	return _book.all().filter(func(recipe: RecipeDefinition) -> bool: return recipe.must_learn and recipe.skill != &"" and _skills.level(recipe.skill) >= recipe.skill_level)


func _remember(recipes: Array[RecipeDefinition]) -> void:
	var news: Array[RecipeDefinition] = []
	for recipe in recipes:
		if not knows(recipe):
			_learned[recipe.id] = true
			news.append(recipe)
	if not news.is_empty():
		learned.emit(news)
