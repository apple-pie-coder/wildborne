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


## A game file as Godot packs it: some files behind each other, and a list of them at the end.
func _packed(files: Dictionary) -> PackedByteArray:
	var from := _folder.path_join("one_file")
	var path := _folder.path_join("packed.pck")
	var packer := PCKPacker.new()
	packer.pck_start(path)
	var sources: PackedStringArray = []
	for name_: String in files:
		sources.append(from + str(sources.size()))
		_write(sources[-1], files[name_])
		packer.add_file("res://" + name_, sources[-1])
	packer.flush()
	var content := _content(path)
	for left_over in sources + PackedStringArray([path]):
		DirAccess.remove_absolute(left_over)
	return content


func _noise(size: int) -> PackedByteArray:
	return Crypto.new().generate_random_bytes(size)


## A game of four files of which the second grew by some bytes and the last is new.
func _release_in_pieces() -> void:
	var files := {"a": _noise(900000), "b": _noise(300000), "c": _noise(1200000)}
	_write(_pack, _packed(files))
	files["b"] = (files["b"] as PackedByteArray).slice(0, 200000) + _noise(100017)
	files["d"] = _noise(150000)
	_new = _packed(files)
	_write(_folder.path_join("list"), _new)
	var list := PackPieces.of_file(_folder.path_join("list")).to_bytes()
	DirAccess.remove_absolute(_folder.path_join("list"))
	_release("0.6.0", {"pieces": {"name": "wildborne-linux.pieces", "size": list.size(), "sha256": _sum(list)}})
	_hub.files["/download/v0.6.0/wildborne-linux.pieces"] = {"moved": _hub.address() + "/store/list"}
	_hub.files["/store/list"] = {"body": list}


func _loaded_ranges() -> PackedStringArray:
	var found: PackedStringArray = []
	for words in _hub.asked:
		if words.begins_with("/store/pack"):
			found.append(words)
	return found


func test_only_missing_pieces_are_downloaded() -> void:
	for hangs_up: bool in [false, true]:
		_release_in_pieces()
		_hub.hangs_up = hangs_up
		_hub.asked.clear()
		_hub.lines = 0
		var update := _update()
		equal(update.prepare(), GameUpdate.Outcome.READY, "ready: " + update.problem)
		check(_content(_pack + ".new") == _new, "the new game is whole")
		check(update._loaded < 600000, "%d bytes of %d were loaded" % [update._loaded, _new.size()])
		check(_loaded_ranges().size() in [2, 3], "in few questions: %s" % ", ".join(_hub.asked))
		check(not _loaded_ranges().has("/store/pack"), "never the whole file")
		if hangs_up:
			check(_hub.lines > 5, "over a new line each time")
		else:
			equal(_hub.lines, 1, "over one line")
		equal(update.apply(), "", "applied")
		check(_content(_pack) == _new, "and in place")


func test_pieces_go_on_after_a_cut() -> void:
	_release_in_pieces()
	_hub.files["/store/pack"]["cut"] = 20000
	var update := _update()
	equal(update.prepare(), GameUpdate.Outcome.READY, "one cut is mended at once: " + update.problem)
	check(_content(_pack + ".new") == _new, "whole and right")
	# This time the game is closed in the middle, and somebody damaged what was there.
	DirAccess.remove_absolute(_pack + ".new")
	var half := _new.slice(0, 1500000)
	half[1400000] ^= 1
	_write(_pack + ".part", half)
	_hub.asked.clear()
	update = _update()
	equal(update.prepare(), GameUpdate.Outcome.READY, "ready: " + update.problem)
	check(_content(_pack + ".new") == _new, "whole and right again")
	equal(_loaded_ranges().size(), 1, "only the end was missing: %s" % ", ".join(_loaded_ranges()))


func test_without_usable_pieces_the_whole_game_comes() -> void:
	_release_in_pieces()
	var list: PackedByteArray = _hub.files["/store/list"]["body"]
	var wrong := list.duplicate()
	wrong[40] ^= 1
	var ways: Dictionary[String, Callable] = {
		"no list there": func() -> void: _hub.files["/store/list"] = {"code": 404},
		"a damaged list": func() -> void: _hub.files["/store/list"] = {"body": wrong},
		"a server without ranges": func() -> void:
			_hub.files["/store/list"] = {"body": list}
			_hub.files["/store/pack"]["knows_no_range"] = true,
		"another game altogether": func() -> void:
			_hub.files["/store/pack"].erase("knows_no_range")
			_write(_pack, _noise(5000)),
	}
	for way in ways:
		ways[way].call()
		_hub.asked.clear()
		var update := _update()
		equal(update.prepare(), GameUpdate.Outcome.READY, "%s: %s" % [way, update.problem])
		check(_content(_pack + ".new") == _new, way + ": whole and right")
		DirAccess.remove_absolute(_pack + ".new")
	for odd: Variant in [5, "x", {}, {"name": "../x", "size": 5, "sha256": _sum(list)}, {"name": "x", "size": 1e12, "sha256": _sum(list)}]:
		_release("0.6.0", {"pieces": odd})
		equal(_update().prepare(), GameUpdate.Outcome.READY, "%s does no harm" % str(odd))
		DirAccess.remove_absolute(_pack + ".new")


func test_a_list_of_pieces_survives_writing_and_reading() -> void:
	_release_in_pieces()
	var pieces := PackPieces.of_file(_pack)
	equal(pieces.total(), _content(_pack).size(), "nothing is left out")
	var again := PackPieces.from_bytes(pieces.to_bytes())
	check(again.sizes == pieces.sizes and again.sums == pieces.sums, "the same after reading")
	equal(again.runs_from(pieces).size(), 1, "the same file is one run")
	equal(again.runs_from(PackPieces.new())[0][1], -1, "nothing to start from means all is missing")
	for odd: PackedByteArray in [PackedByteArray(), "WBP1".to_ascii_buffer(), pieces.to_bytes().slice(0, -1), _noise(500)]:
		equal(PackPieces.from_bytes(odd), null, "%d odd bytes are no list" % odd.size())


func test_a_phone_is_only_told_about_a_new_version() -> void:
	var update := DownloadUpdate.new("", "0.5.0", _hub.address(), "linux", "another Godot")
	check(not update.is_possible(), "without a file of its own nothing can be replaced")
	update.only_tells = true
	check(update.is_possible(), "but it can look")
	equal(update.prepare(), GameUpdate.Outcome.BLOCKED, "it cannot install it")
	equal([update.version, update.headline, update.page], ["0.6.0", "Maps and markers", _hub.address() + "/latest"], "it knows what is new and where")
	check(update.commit.is_empty(), "nothing waits for a reload")
	check(not _hub.asked.has("/store/pack"), "nothing was loaded")
	var current := DownloadUpdate.new("", "0.6.0", _hub.address(), "linux", "4.8")
	current.only_tells = true
	equal(current.prepare(), GameUpdate.Outcome.CURRENT, "up to date")
	equal([current.page, current.problem], ["", ""], "and quiet")


func test_the_card_offers_the_page_where_the_game_cannot_install() -> void:
	var opened := Updates.installs
	Updates.installs = false
	Updates.version = "9.9.9"
	Updates.headline = "Maps and markers"
	Updates.problem = "Install it over this one and your worlds stay."
	Updates.page = "https://example.invalid/latest"
	var card := UpdateCard.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(card)
	check(card.visible and card._title.text.contains("9.9.9"), "it says which version")
	check(card._get.is_visible_in_tree() and not card._reload.visible, "a button for the page, none to reload")
	Updates.put_off()
	equal([Updates.page, Updates.problem], ["", ""], "Later closes it")
	card.queue_free()
	Updates.installs = opened
	Updates.version = ""
	Updates.headline = ""
	Updates.changed.emit()
