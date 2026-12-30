class_name RecipeBook
extends RefCounted
## All recipes. Adding one means adding a .tres file.

const FOLDER := "res://data/recipes"

var catalogue: ItemCatalogue

var _recipes: Dictionary[StringName, RecipeDefinition] = {}
## Item id to the recipe that makes it with bare hands, or null.
var _by_hand: Dictionary[StringName, RecipeDefinition] = {}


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
	_by_hand.clear()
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


## The easiest way to make an item without a station, or null.
func by_hand(item: StringName) -> RecipeDefinition:
	if not _by_hand.has(item):
		var best: RecipeDefinition
		for recipe: RecipeDefinition in _recipes.values():
			if recipe.station == &"" and recipe.main_result() == item and (best == null or recipe.order < best.order):
				best = recipe
		_by_hand[item] = best
	return _by_hand[item]


func all() -> Array[RecipeDefinition]:
	return _recipes.values()


func title(recipe: RecipeDefinition) -> String:
	return recipe.title if not recipe.title.is_empty() else picture_item(recipe).display_name


func picture_item(recipe: RecipeDefinition) -> ItemDefinition:
	return catalogue.find(recipe.main_result())


## Item definitions instead of ids, times a number.
func resolve(parts: Dictionary[StringName, int], times: int = 1) -> Dictionary[ItemDefinition, int]:
	var items: Dictionary[ItemDefinition, int] = {}
	for id in parts:
		if catalogue.has(id):
			items[catalogue.find(id)] = parts[id] * times
	return items


## Parts as they lie in a pack, no more in one place than fit there.
func stacks_of(parts: Dictionary[StringName, int], times: int = 1) -> Array[ItemStack]:
	var stacks: Array[ItemStack] = []
	var items := resolve(parts, times)
	for item in items:
		var left := items[item]
		while left > 0:
			stacks.append(ItemStack.new(item, mini(left, item.max_stack)))
			left -= item.max_stack
	return stacks


## What a recipe raises where it will stand, or null when it is made in the hands.
func raised_by(recipe: RecipeDefinition) -> StationDefinition:
	var item := catalogue.find(recipe.main_result()) if recipe != null and catalogue.has(recipe.main_result()) else null
	return item.places if item != null and item.places != null and item.places.is_built_in_place else null
