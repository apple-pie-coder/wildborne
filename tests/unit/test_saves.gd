extends TestCase

const FOLDER := "user://test_saves"
var store := SaveStore.new(FOLDER)


func before_each() -> void:
	after_each()


func after_each() -> void:
	if DirAccess.dir_exists_absolute(FOLDER):
		for file in DirAccess.get_files_at(FOLDER):
			DirAccess.remove_absolute(FOLDER.path_join(file))


func _put(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_round_trip_keeps_exact_numbers() -> void:
	var data := {"seed": "9007199254740993", "x": 0.1 + 0.2, "list": [1, 2.5, "ä"], "map": {"a": true}}
	equal(store.write(1, data), "", "write")
	var found := store.read(1)
	equal(found["source"], "save", "source")
	equal(found["payload"]["seed"], "9007199254740993", "seed")
	check(found["payload"]["x"] == 0.1 + 0.2, "full precision")
	equal(found["payload"]["list"][2], "ä", "text")
	check(not FileAccess.file_exists(store.slot_path(1) + ".tmp"), "no temporary file left")


func test_backups_rotate() -> void:
	for i in range(1, 7):
		equal(store.write(1, {"n": i}), "", "write %d" % i)
	equal(store.read(1)["payload"]["n"], 6.0, "newest")
	for number in range(1, SaveStore.BACKUP_COUNT + 1):
		var backup := SaveCodec.decode(FileAccess.get_file_as_string(store.backup_path(1, number)))
		equal(backup["payload"]["n"], 6.0 - number, "backup %d" % number)


func test_interrupted_write_leaves_the_old_save() -> void:
	store.write(1, {"n": 1})
	var next := SaveCodec.encode({"n": 2}, 1)
	# Every possible place the temporary file could have been cut off.
	for length in range(0, next.length(), 7):
		_put(store.slot_path(1) + ".tmp", next.left(length))
		equal(store.read(1)["payload"]["n"], 1.0, "cut at %d" % length)
	equal(store.write(1, {"n": 3}), "", "saving works again")
	equal(store.read(1)["payload"]["n"], 3.0, "new save")


func test_truncated_or_edited_saves_fall_back_to_a_backup() -> void:
	store.write(1, {"n": 1})
	store.write(1, {"n": 2})
	var good := FileAccess.get_file_as_string(store.slot_path(1))
	for bad: String in ["", good.left(good.length() / 2), good.replace("2}", "9}"), "[1,2]", "{}"]:
		_put(store.slot_path(1), bad)
		var found := store.read(1)
		equal(found.get("source"), "backup 1", "source for %s" % bad.left(12))
		equal(found["payload"]["n"], 1.0, "backup content")
		equal(found["warnings"].size(), 1, "the player is told")


func test_missing_main_file_uses_the_backup() -> void:
	store.write(1, {"n": 1})
	store.write(1, {"n": 2})
	DirAccess.remove_absolute(store.slot_path(1))
	check(store.exists(1), "slot still shown")
	equal(store.read(1)["payload"]["n"], 1.0, "backup")


func test_a_damaged_save_never_replaces_a_good_backup() -> void:
	store.write(1, {"n": 1})
	store.write(1, {"n": 2})
	_put(store.slot_path(1), "broken")
	store.write(1, {"n": 3})
	var backup := SaveCodec.decode(FileAccess.get_file_as_string(store.backup_path(1, 1)))
	equal(backup["payload"]["n"], 1.0, "good backup kept")


func test_unwritable_folder_is_reported() -> void:
	var broken := SaveStore.new("res://project.godot/nowhere")
	check(not broken.write(1, {"n": 1}).is_empty(), "error returned")
	check(not store.write(0, {}).is_empty(), "slot 0 does not exist")
	check(not store.write(SaveStore.SLOT_COUNT + 1, {}).is_empty(), "nor does one past the last")


func test_old_versions_are_migrated_in_order() -> void:
	store.migrator.steps.clear()
	store.migrator.target_version = 1
	store.write(1, {"hp": 40})
	store.migrator.target_version = 3
	check(store.read(1).has("error"), "no step known yet")
	store.migrator.steps[1] = func(data: Dictionary) -> Dictionary:
		data["health"] = data["hp"]
		data.erase("hp")
		return data
	store.migrator.steps[2] = func(data: Dictionary) -> Dictionary:
		return {"body": {"health": data["health"]}}
	equal(store.read(1)["payload"], {"body": {"health": 40.0}}, "migrated twice")
	store.write(1, {"body": {"health": 41}})
	store.migrator.target_version = 2
	check("newer version" in store.read(1)["warnings"][0], "newer saves are refused, not guessed")


func test_delete_removes_everything() -> void:
	store.write(2, {"n": 1})
	store.write(2, {"n": 2})
	check(store.delete(2), "deleted")
	check(not store.exists(2) and store.read(2).has("error"), "gone")
	equal(DirAccess.get_files_at(FOLDER).size(), 0, "no files left")
