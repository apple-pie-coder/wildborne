extends TestCase


## Two actions on one key would mean that one of them never happens.
func test_no_two_actions_share_a_key() -> void:
	InputActions.register()
	var owner: Dictionary[int, StringName] = {}
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action):
			var key := event as InputEventKey
			if key != null:
				var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
				check(not owner.has(code) or owner[code] == action, "%s: %s and %s" % [OS.get_keycode_string(code), action, owner.get(code, &"")])
				owner[code] = action
## Every script must compile and every scene and resource must load.


func test_all_scripts_scenes_and_resources_load() -> void:
	var files: PackedStringArray = []
	for folder: String in ["scripts", "scenes", "data", "materials", "shaders", "tests"]:
		_collect("res://" + folder, files)
	check(files.size() > 10, "files were found")
	for path in files:
		var resource := load(path)
		check(resource != null, "%s loads" % path)
		if resource is GDScript:
			check((resource as GDScript).can_instantiate() or (resource as GDScript).is_abstract(), "%s compiles" % path)


func _collect(folder: String, into: PackedStringArray) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for entry in ResourceLoader.list_directory(folder):
		if entry.ends_with("/"):
			_collect(folder.path_join(entry.trim_suffix("/")), into)
		elif entry.get_extension() in ["gd", "tscn", "tres", "gdshader"]:
			into.append(folder.path_join(entry))
