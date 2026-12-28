extends TestCase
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
