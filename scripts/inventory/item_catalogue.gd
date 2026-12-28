class_name ItemCatalogue
extends RefCounted
## Looks item definitions up by id. Adding an item means adding a .tres file.

const ITEM_FOLDER := "res://data/items"

var _items: Dictionary[StringName, ItemDefinition] = {}


static func load_default() -> ItemCatalogue:
	var catalogue := ItemCatalogue.new()
	for file in ResourceLoader.list_directory(ITEM_FOLDER):
		if file.ends_with(".tres"):
			catalogue.register(load(ITEM_FOLDER.path_join(file)) as ItemDefinition)
	return catalogue


func register(item: ItemDefinition) -> bool:
	if item == null:
		push_error("Tried to register something that is not an item")
		return false
	var errors := item.validation_errors()
	if _items.has(item.id):
		errors.append("two items share the id %s" % item.id)
	for error in errors:
		push_error("Item catalogue: " + error)
	if not errors.is_empty():
		return false
	_items[item.id] = item
	return true


func find(id: StringName) -> ItemDefinition:
	return _items.get(id)


func has(id: StringName) -> bool:
	return _items.has(id)


func ids() -> Array[StringName]:
	return _items.keys()
