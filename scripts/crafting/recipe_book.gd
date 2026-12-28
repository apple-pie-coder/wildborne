class_name RecipeBook
extends RefCounted
## All recipes. Adding one means adding a .tres file.

const FOLDER := "res://data/recipes"

var catalogue: ItemCatalogue

var _recipes: Dictionary[StringName, RecipeDefinition] = {}


static func load_default(p_catalogue: ItemCatalogue) -> RecipeBook:
	var book := RecipeBook.new(p_catalogue)
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			book.register(load(FOLDER.path_join(file)) as RecipeDefinition)
	return book


func _init(p_catalogue: ItemCatalogue) -> void:
	catalogue = p_catalogue


func register(recipe: RecipeDefinition) -> bool:
	var errors: PackedStringArray = ["not a recipe"] if recipe == null else recipe.validation_errors(catalogue)
	if recipe != null and _recipes.has(recipe.id):
		errors.append("two recipes share the id %s" % recipe.id)
	for error in errors:
		push_error("Recipe book: " + error)
	if not errors.is_empty():
		return false
	_recipes[recipe.id] = recipe
	return true


func find(id: StringName) -> RecipeDefinition:
	return _recipes.get(id)


## What can be made at a kind of station, or by hand for an empty name.
func for_station(station: StringName) -> Array[RecipeDefinition]:
	var found: Array[RecipeDefinition] = []
	for recipe: RecipeDefinition in _recipes.values():
		if recipe.station == station:
			found.append(recipe)
	found.sort_custom(func(a: RecipeDefinition, b: RecipeDefinition) -> bool:
		return a.group < b.group if a.group != b.group else (a.order < b.order if a.order != b.order else String(a.id) < String(b.id)))
	return found


func all() -> Array[RecipeDefinition]:
	return _recipes.values()


func picture_item(recipe: RecipeDefinition) -> ItemDefinition:
	return catalogue.find(recipe.main_result())


## Item definitions instead of ids, times a number.
func resolve(parts: Dictionary[StringName, int], times: int = 1) -> Dictionary[ItemDefinition, int]:
	var items: Dictionary[ItemDefinition, int] = {}
	for id in parts:
		if catalogue.has(id):
			items[catalogue.find(id)] = parts[id] * times
	return items
