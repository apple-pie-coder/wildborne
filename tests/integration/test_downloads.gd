extends TestCase
## The updater of the downloaded game against a small server that plays GitHub.

var _folder: String
var _pack: String
var _hub: SmallServer
var _new := PackedByteArray()


func before_each() -> void:
	_folder = OS.get_user_data_dir().path_join("download_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_folder)
	_pack = _folder.path_join("Wildborne.pck")
	_write(_pack, "the old game".to_utf8_buffer())
	_hub = SmallServer.new()
	check(_hub.start(), "the server listens")
	_new = Crypto.new().generate_random_bytes(700000)
	_release("0.6.0")


func after_each() -> void:
	_hub.stop()
	for name_ in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(name_))
	DirAccess.remove_absolute(_folder)


func _write(path: String, content: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(content)
	file.close()


func _sum(content: PackedByteArray) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(content)
	return hashing.finish().hex_encode()


## Laid out like GitHub: both addresses only point to where the files really lie.
func _release(version: String, changes: Dictionary = {}) -> void:
	var file := {"name": "wildborne-linux.pck", "size": _new.size(), "sha256": _sum(_new)}
	file.merge(changes, true)
	var note := {"version": version, "headline": "Maps and markers", "engine": "4.8", "packs": {"linux": file}}
	note.merge(changes, true)
	_hub.files["/latest/download/update.json"] = {"moved": _hub.address() + "/store/note"}
	_hub.files["/store/note"] = {"body": JSON.stringify(note).to_utf8_buffer()}
	_hub.files["/download/v%s/wildborne-linux.pck" % version] = {"moved": _hub.address() + "/store/pack"}
	_hub.files["/store/pack"] = {"body": _new}


func _update(own_version: String = "0.5.0", engine: String = "4.8") -> DownloadUpdate:
	return DownloadUpdate.new(_pack, own_version, _hub.address(), "linux", engine)


func _content(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)


func test_a_new_release_is_downloaded_beside_the_game_and_then_takes_its_place() -> void:
	var update := _update()
	check(update.is_possible(), "there is a game to update")
	equal(update.prepare(), GameUpdate.Outcome.READY, "ready: " + update.problem)
	equal([update.version, update.headline], ["0.6.0", "Maps and markers"], "what is new")
	equal(_content(_pack).get_string_from_utf8(), "the old game", "the running game is untouched")
	_hub.asked.clear()
	equal(update.prepare(), GameUpdate.Outcome.READY, "still ready")
	check(not _hub.asked.has("/store/pack"), "without loading it again")
	equal(update.apply(), "", "applied")
	check(_content(_pack) == _new, "the new game is in place")
	equal(DirAccess.get_files_at(_folder), PackedStringArray(["Wildborne.pck"]), "and nothing else is left")
	check(not update.apply().is_empty(), "there is nothing more to apply")


func test_the_same_and_older_releases_are_left_alone() -> void:
	for own: String in ["0.6.0", "0.6.1", "0.10.0", "1.0"]:
		equal(_update(own).prepare(), GameUpdate.Outcome.CURRENT, "%s is new enough" % own)
	check(not _hub.asked.has("/store/pack"), "nothing was loaded")
	equal(_update("0.5.9").prepare(), GameUpdate.Outcome.READY, "0.5.9 is not")


func test_versions_are_compared_as_numbers() -> void:
	for three: Array in [["0.10.0", "0.9.9", 1], ["1.0", "1.0.0", 0], ["0.4.1", "0.5.0", -1], ["2", "1.9.9", 1]]:
		equal(DownloadUpdate.compare(three[0], three[1]), three[2], "%s and %s" % [three[0], three[1]])


func test_a_download_that_was_cut_off_goes_on_later() -> void:
	_hub.files["/store/pack"]["cut"] = 300000
	var update := _update()
	equal(update.prepare(), GameUpdate.Outcome.OFFLINE, "cut off")
	equal(_content(_pack).get_string_from_utf8(), "the old game", "the old game still stands")
	check(not update.apply().is_empty(), "half a game is never put in place")
	_hub.asked.clear()
	# The game was closed in between.
	update = _update()
	equal(update.prepare(), GameUpdate.Outcome.READY, "ready: " + update.problem)
	check(_hub.asked.has("/store/pack from 300000"), "only the rest was loaded: %s" % ", ".join(_hub.asked))
	equal(update.apply(), "", "applied")
	check(_content(_pack) == _new, "whole and right")


func test_a_server_that_cannot_go_on_starts_again() -> void:
	_write(_pack + ".part", _new.slice(0, 1000))
	_hub.files["/store/pack"]["knows_no_range"] = true
	var update := _update()
	equal(update.prepare(), GameUpdate.Outcome.READY, "ready: " + update.problem)
	equal(update.apply(), "", "applied")
	check(_content(_pack) == _new, "whole and right")


func test_a_damaged_download_is_never_used() -> void:
	var wrong := _new.duplicate()
	wrong[5000] ^= 1
	_hub.files["/store/pack"]["body"] = wrong
	var update := _update()
	equal(update.prepare(), GameUpdate.Outcome.OFFLINE, "refused")
	check(update.problem.contains("checksum"), update.problem)
	check(not update.apply().is_empty(), "nothing to apply")
	_hub.files["/store/pack"]["body"] = _new
	equal(update.prepare(), GameUpdate.Outcome.READY, "the next try starts from nothing")
	# Rests of an older version are not mixed in.
	_write(_pack + ".new", wrong)
	equal(_update().prepare(), GameUpdate.Outcome.READY, "a wrong file beside the game is replaced")
	check(_content(_pack + ".new") == _new, "by the right one")
	_hub.files["/store/pack"]["body"] = _new + _new
	DirAccess.remove_absolute(_pack + ".new")
	equal(_update().prepare(), GameUpdate.Outcome.OFFLINE, "more than announced is refused")


func test_a_ready_version_is_found_again_after_a_restart() -> void:
	equal(_update().prepare(), GameUpdate.Outcome.READY, "ready")
	_hub.asked.clear()
	var update := _update()
	equal(update.prepare(), GameUpdate.Outcome.READY, "ready again")
	check(not _hub.asked.has("/store/pack"), "without loading it again")
	equal(update.apply(), "", "applied")
	check(_content(_pack) == _new, "the new game")


func test_a_newer_program_is_asked_for_in_words() -> void:
	var update := _update("0.5.0", "4.7")
	equal(update.prepare(), GameUpdate.Outcome.BLOCKED, "another Godot")
	check(update.notice.contains("fresh download"), update.notice)
	check(not _hub.asked.has("/store/pack"), "nothing was loaded")


func test_nonsense_and_silence_change_nothing() -> void:
	for body: String in ["", "<html>", "[]", "{}", "{\"packs\": 5}", "{\"version\": \"9.0.0\", \"packs\": {\"windows\": {}}}"]:
		_hub.files["/store/note"]["body"] = body.to_utf8_buffer()
		check(_update().prepare() in [GameUpdate.Outcome.BROKEN, GameUpdate.Outcome.OFFLINE], "'%s'" % body)
	for change: Dictionary in [{"version": "../../9"}, {"name": "../../evil"}, {"name": "a/b"}, {"sha256": "abc"}, {"size": 0}, {"size": "many"}, {"size": -5}]:
		_release("0.6.0", change)
		check(_update().prepare() != GameUpdate.Outcome.READY, "%s is refused" % change)
	_hub.files["/latest/download/update.json"] = {"code": 404}
	equal(_update().prepare(), GameUpdate.Outcome.OFFLINE, "no release yet")
	_hub.files["/latest/download/update.json"] = {"moved": _hub.address() + "/latest/download/update.json"}
	equal(_update().prepare(), GameUpdate.Outcome.OFFLINE, "sent round in circles")
	_hub.stop()
	equal(_update().prepare(), GameUpdate.Outcome.OFFLINE, "nobody there")
	equal(_content(_pack).get_string_from_utf8(), "the old game", "the game is as it was")


func test_the_real_address_is_safe() -> void:
	check(DownloadUpdate.RELEASES.begins_with("https://github.com/"), "over a safe line")
	check(not DownloadUpdate.engine_name().is_empty(), "the program knows its Godot")
	check(DownloadUpdate.own_pack().ends_with(".pck"), "and its game file")
