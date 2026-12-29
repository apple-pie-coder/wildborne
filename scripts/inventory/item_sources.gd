class_name ItemSources
extends RefCounted
## Says where a thing comes from and what it is good for. Read from the data of plants,
## animals and recipes, so it is right for new ones too.

## Item id to a way of getting it ("From", "Hunt") to the names it goes with.
static var _wild: Dictionary[StringName, Dictionary] = {}


## One short line, such as "From nettles" or "Hunt deer or hare".
static func line(id: StringName) -> String:
	var ways: PackedStringArray = []
	var wild := places(id)
	for way: String in wild:
		ways.append("%s %s" % [way, _listed(wild[way])])
	var recipe := best_recipe(id)
	if recipe != null:
		ways.append("Made from %s%s" % [_ingredients(recipe), at_station(recipe)])
	if ways.is_empty() and Session.catalogue.ids().any(func(other: StringName) -> bool: return Session.catalogue.find(other).spoils_into == Session.catalogue.find(id)):
		return "Food that has gone bad"
	if ways.is_empty() and Session.catalogue.ids().any(func(other: StringName) -> bool: return Session.catalogue.find(other).burns_into == Session.catalogue.find(id)):
		return "Food that lay over the fire for too long"
	if ways.is_empty():
		for other in Session.catalogue.ids():
			var vessel := Session.catalogue.find(other)
			if vessel.fills_into == id:
				return "Fill a %s at a lake or river" % vessel.display_name.to_lower()
			if vessel.fills_salt_into == id:
				return "Fill a %s at the sea" % vessel.display_name.to_lower()
			if vessel.fills_clean_into == id:
				return "Fill a %s at a well or rain barrel, or boil water" % vessel.display_name.to_lower()
	# Two ways are enough to know.
	return " · ".join(ways.slice(0, 2))


## Where it is found outdoors, by how one gets it.
static func places(id: StringName) -> Dictionary:
	if _wild.is_empty():
		# What bare hands can take comes first.
		var kinds := GameWorld.load_definitions()
		kinds.sort_custom(func(a: ResourceDefinition, b: ResourceDefinition) -> bool: return int(a.required_tool != &"") < int(b.required_tool != &""))
		for kind in kinds:
			for given in kind.yields:
				_note(given.item.id, "From", kind.display_name)
		for kind in Habitat.load_species():
			for given in kind.yields:
				_note(given.item.id, "Hunt" if kind.medium == SpeciesDefinition.Medium.LAND else "Catch", kind.display_name)
		for find: Array in Digging.FINDS:
			_note(find[0], "Found when", "digging a garden bed")
		for crop in CropDefinition.all():
			for given in crop.yields:
				_note(given.item.id, "Grow", crop.display_name)
	return _wild.get(id, {})


## The easiest way to make it: by hand before at a station.
static func best_recipe(id: StringName) -> RecipeDefinition:
	var by_hand := Session.recipes.by_hand(id)
	if by_hand != null:
		return by_hand
	for recipe in Session.recipes.all():
		if recipe.main_result() == id:
			return recipe
	return null


## Recipes that need it.
static func used_in(id: StringName) -> Array[RecipeDefinition]:
	var found: Array[RecipeDefinition] = []
	for recipe in Session.recipes.all():
		if recipe.ingredients.has(id):
			found.append(recipe)
	found.sort_custom(func(a: RecipeDefinition, b: RecipeDefinition) -> bool: return a.group * 100 + a.order < b.group * 100 + b.order)
	return found


static func at_station(recipe: RecipeDefinition) -> String:
	return "" if recipe.station == &"" else " at a %s" % station_name(recipe.station)


static func station_name(id: StringName) -> String:
	return String(id).replace("_", " ")


static func _ingredients(recipe: RecipeDefinition) -> String:
	var parts: PackedStringArray = []
	for id in recipe.ingredients:
		parts.append("%d %s" % [recipe.ingredients[id], Session.catalogue.find(id).display_name.to_lower()])
	return ", ".join(parts)


static func _listed(names: PackedStringArray) -> String:
	if names.size() == 1:
		return names[0]
	# The first few say enough.
	var some := names.slice(0, 3)
	return ", ".join(some.slice(0, -1)) + " or " + some[-1]


static func _note(id: StringName, way: String, place: String) -> void:
	var ways: Dictionary = _wild.get_or_add(id, {})
	var names: PackedStringArray = ways.get(way, PackedStringArray())
	if not names.has(place.to_lower()):
		names.append(place.to_lower())
	ways[way] = names
