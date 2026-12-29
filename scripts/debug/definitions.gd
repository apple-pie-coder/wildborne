class_name Definitions
extends RefCounted
## A checksum over the numbers of every file in data/. A packed game once came without
## the outlines of its walls, and nothing in the project could show it. So every export
## compares its own checksums with those of the project.

const FOLDERS: PackedStringArray = ["res://data"]
const NOT_COUNTED: PackedStringArray = ["script", "resource_local_to_scene", "resource_name", "resource_path", "resource_scene_unique_id"]


## Checksums by file.
static func checksums() -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for folder in FOLDERS:
		_collect(folder, found)
	return found


static func _collect(folder: String, into: Dictionary[String, String]) -> void:
	for title in ResourceLoader.list_directory(folder):
		if title.ends_with("/"):
			_collect(folder.path_join(title.trim_suffix("/")), into)
		elif title.ends_with(".tres"):
			into[folder.path_join(title)] = "\n".join(_words(load(folder.path_join(title)) as Resource)).md5_text()


static func _words(thing: Resource) -> PackedStringArray:
	var words: PackedStringArray = []
	if thing == null:
		return ["nothing"]
	for property in thing.get_property_list():
		if property["usage"] & PROPERTY_USAGE_STORAGE and property["name"] not in NOT_COUNTED:
			words.append("%s=%s" % [property["name"], _value(thing.get(property["name"]))])
	return words


static func _value(value: Variant) -> String:
	if value is Resource:
		var path := (value as Resource).resource_path
		# Parts of a file are read through, other files count by themselves.
		return "(%s)" % ";".join(_words(value)) if path.is_empty() or path.contains("::") else path
	if value is Array:
		return "[%s]" % ",".join((value as Array).map(_value))
	if value is Dictionary:
		var pairs: Array = (value as Dictionary).keys().map(func(key: Variant) -> String: return "%s:%s" % [_value(key), _value(value[key])])
		return "{%s}" % ",".join(pairs)
	return var_to_str(value)
