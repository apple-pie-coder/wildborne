class_name SaveStore
extends RefCounted
## Reads and writes save slots on disk.
##
## Writing order matters: the new data goes to a temporary file, is read back and
## checked, the old save is copied to the backups, and only then is the temporary
## file renamed over it. Whatever moment the game stops at, a complete save is left.

const SLOT_COUNT := 5
const BACKUP_COUNT := 3

var migrator := SaveMigrator.new()
var _folder: String


func _init(folder: String = "user://saves") -> void:
	_folder = folder


func slot_path(slot: int) -> String:
	return _folder.path_join("slot_%d.save" % slot)


func backup_path(slot: int, number: int) -> String:
	return slot_path(slot) + ".bak%d" % number


func exists(slot: int) -> bool:
	for path in _candidates(slot):
		if FileAccess.file_exists(path):
			return true
	return false


## Returns an empty string on success, otherwise what went wrong.
func write(slot: int, payload: Dictionary) -> String:
	if not _is_valid(slot):
		return "there is no slot %d" % slot
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		return "the save folder could not be created"
	var temporary := slot_path(slot) + ".tmp"
	var problem := _write_checked(temporary, SaveCodec.encode(payload, migrator.target_version))
	if not problem.is_empty():
		DirAccess.remove_absolute(temporary)
		return problem
	# A damaged file must never push a good backup out.
	if not _read_file(slot_path(slot)).has("error"):
		problem = _rotate_backups(slot)
		if not problem.is_empty():
			return problem
	if DirAccess.rename_absolute(temporary, slot_path(slot)) != OK:
		return "the new save could not be put in place"
	return ""


## Loads the newest readable copy. Returns {"payload", "source", "warnings"} or
## {"error", "warnings"}. "source" is "save", "backup 1" and so on.
func read(slot: int) -> Dictionary:
	var warnings: PackedStringArray = []
	var paths := _candidates(slot)
	for i in paths.size():
		if not FileAccess.file_exists(paths[i]):
			continue
		var label := "save" if i == 0 else "backup %d" % i
		var found := _read_file(paths[i])
		if not found.has("error"):
			found = migrator.migrate(found["payload"], found["version"])
		if not found.has("error"):
			return {"payload": found["payload"], "source": label, "warnings": warnings}
		warnings.append("%s: %s" % [label, found["error"]])
	return {"error": "Nothing is saved in this slot" if warnings.is_empty() else warnings[0], "warnings": warnings}


## Removes the slot with its backups. Returns whether everything is gone.
func delete(slot: int) -> bool:
	for path in _candidates(slot) + PackedStringArray([slot_path(slot) + ".tmp"]):
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	return not exists(slot)


func _candidates(slot: int) -> PackedStringArray:
	if not _is_valid(slot):
		return []
	var paths: PackedStringArray = [slot_path(slot)]
	for number in range(1, BACKUP_COUNT + 1):
		paths.append(backup_path(slot, number))
	return paths


func _write_checked(path: String, text: String) -> String:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "the save could not be written (%s)" % error_string(FileAccess.get_open_error())
	file.store_string(text)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return "the save could not be written (%s)" % error_string(error)
	if FileAccess.get_file_as_string(path) != text:
		return "the save did not read back correctly, the disk may be full"
	return ""


func _rotate_backups(slot: int) -> String:
	for number in range(BACKUP_COUNT, 1, -1):
		var newer := backup_path(slot, number - 1)
		if FileAccess.file_exists(newer) and DirAccess.rename_absolute(newer, backup_path(slot, number)) != OK:
			return "an older backup could not be moved"
	if DirAccess.copy_absolute(slot_path(slot), backup_path(slot, 1)) != OK:
		return "the previous save could not be backed up"
	return ""


func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"error": "missing"}
	return SaveCodec.decode(FileAccess.get_file_as_string(path))


static func _is_valid(slot: int) -> bool:
	return slot >= 1 and slot <= SLOT_COUNT
