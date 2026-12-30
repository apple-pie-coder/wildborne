extends Node
## Runs the tests and quits with code 1 if any failed.
## godot --headless res://tests/test_runner.tscn -- [unit|integration] [name filter]
## A filter that begins with ! runs everything else, such as !test_places,test_building. A third word such as 2/3 runs the
## second third of the tests, so that a long file can be split over several processes.


func _ready() -> void:
	# Tests add scenes to the root, which is busy until the first frame.
	await get_tree().process_frame
	var arguments := OS.get_cmdline_user_args()
	var suites: PackedStringArray = ["unit", "integration"]
	if arguments.size() > 0 and arguments[0] in suites:
		suites = [arguments[0]]
	var filter := arguments[1] if arguments.size() > 1 else ""
	var part := arguments[2].split("/") if arguments.size() > 2 else PackedStringArray(["1", "1"])
	var number := 0
	var passed := 0
	var checks := 0
	var failed: PackedStringArray = []
	for suite in suites:
		var folder := "res://tests/%s" % suite
		var files := ResourceLoader.list_directory(folder)
		# A whole name means this one file, and not those whose names only begin like it.
		if filter + ".gd" in files:
			files = PackedStringArray([filter + ".gd"])
		for file in files:
			if not (file.begins_with("test_") and file.ends_with(".gd") and (filter.is_empty() or (filter in file if not filter.begins_with("!") else not Array(filter.substr(1).split(",")).any(func(name: String) -> bool: return name in file)))):
				continue
			var script := load(folder.path_join(file)) as GDScript
			if script == null or not script.can_instantiate():
				failed.append("%s does not compile" % file)
				continue
			for method in script.get_script_method_list():
				var title: String = method["name"]
				if not title.begins_with("test_"):
					continue
				number += 1
				if number % part[1].to_int() != part[0].to_int() % part[1].to_int():
					continue
				var test: TestCase = script.new()
				test.tree = get_tree()
				@warning_ignore("redundant_await")
				await test.before_each()
				await test.call(title)
				@warning_ignore("redundant_await")
				await test.after_each()
				checks += test.checks
				if test.checks == 0:
					test.failures.append("checked nothing")
				if test.failures.is_empty():
					passed += 1
				for failure in test.failures:
					failed.append("%s › %s: %s" % [file.get_basename(), title, failure])
	for line in failed:
		print("FAIL  ", line)
	print("%d tests passed, %d failures, %d checks" % [passed, failed.size(), checks])
	get_tree().quit(1 if not failed.is_empty() or passed == 0 else 0)
