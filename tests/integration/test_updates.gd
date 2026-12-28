extends TestCase
## The updater against real Git folders: one plays GitHub, one the developer, one the player.

const PROJECT := "[application]\nconfig/version=\"%s\"\n"

var _root: String
var _player: String
var _source: SourceUpdate
var _installs: int = 0
var _install_answer: String = ""


func before_each() -> void:
	_root = OS.get_user_data_dir().path_join("updates_%d" % Time.get_ticks_usec())
	_player = _root.path_join("player")
	DirAccess.make_dir_recursive_absolute(_root)
	_git(_root, ["init", "--quiet", "--bare", "-b", "main", "hub"])
	_git(_root, ["clone", "--quiet", "hub", "maker"])
	_push("First", {"project.godot": PROJECT % "1.0", ".gitignore": ".godot/\n.cache/\n", "a.txt": "one", "b.txt": "one", "tree.png.import": _note("s3tc", 1)})
	_git(_root, ["clone", "--quiet", "hub", "player"])
	_write(_player, ".godot/imported/old.ctex", "old picture")
	_source = SourceUpdate.new(_player)
	_source.install = func(side: String) -> String:
		_installs += 1
		_write(side, ".godot/imported/new.ctex", "new picture")
		_write(side, ".godot/uid_cache.bin", "new list")
		return _install_answer


func after_each() -> void:
	OS.execute("rm", ["-rf", _root])


func test_nothing_new_changes_nothing() -> void:
	check(_source.is_possible(), "a Git folder can update itself")
	equal(_source.prepare(), SourceUpdate.Outcome.CURRENT, "up to date")
	equal(_installs, 0, "nothing was installed")
	check(not SourceUpdate.new(_root).is_possible(), "a folder without Git cannot")


func test_a_push_is_prepared_beside_the_game_and_then_put_in_place() -> void:
	_push("Wolves and deer", {"project.godot": PROJECT % "1.1", "a.txt": "two", "new.txt": "hello"})
	equal(_source.prepare(), SourceUpdate.Outcome.READY, "ready")
	equal(_source.version, "1.1", "version")
	equal(_source.headline, "Wolves and deer", "headline")
	equal(_read("a.txt"), "one", "the running game is untouched")
	check(not FileAccess.file_exists(_player.path_join(".godot/uid_cache.bin")), "so are Godot's files")
	equal(_source.prepare(), SourceUpdate.Outcome.READY, "still ready")
	equal(_installs, 1, "it is installed only once")
	equal(_source.apply(), "", "applied")
	equal(_read("a.txt"), "two", "changed file")
	equal(_read("new.txt"), "hello", "new file")
	equal(_read(".godot/imported/new.ctex"), "new picture", "imported file")
	equal(_read(".godot/imported/old.ctex"), "old picture", "older ones stay")
	equal(_read(".godot/uid_cache.bin"), "new list", "list of files")
	equal(_source.prepare(), SourceUpdate.Outcome.CURRENT, "up to date afterwards")


func test_the_newest_push_wins() -> void:
	_push("Two", {"a.txt": "two"})
	equal(_source.prepare(), SourceUpdate.Outcome.READY, "first one ready")
	_push("Three", {"a.txt": "three"})
	equal(_source.prepare(), SourceUpdate.Outcome.READY, "second one ready")
	equal(_source.headline, "Three", "headline")
	equal(_source.apply(), "", "applied")
	equal(_read("a.txt"), "three", "content")


func test_work_done_by_hand_is_never_lost() -> void:
	_write(_player, "a.txt", "mine")
	_push("Two", {"a.txt": "two"})
	equal(_source.prepare(), SourceUpdate.Outcome.BLOCKED, "blocked")
	check("a.txt" in _source.problem, "it says which file")
	equal(_read("a.txt"), "mine", "own change")
	_write(_player, "a.txt", "one")
	_write(_player, "b.txt", "mine too")
	equal(_source.prepare(), SourceUpdate.Outcome.READY, "other files do not matter")
	_write(_player, "a.txt", "mine again")
	check(not _source.apply().is_empty(), "a change made in between stops it")
	equal(_read("a.txt"), "mine again", "still there")
	_write(_player, "a.txt", "one")
	equal(_source.apply(), "", "applied")
	equal(_read("b.txt"), "mine too", "kept through the update")


func test_a_new_file_of_the_same_name_is_not_overwritten() -> void:
	_write(_player, "new.txt", "mine")
	_push("Two", {"new.txt": "theirs"})
	equal(_source.prepare(), SourceUpdate.Outcome.BLOCKED, "blocked")
	equal(_read("new.txt"), "mine", "own file")


func test_notes_by_godot_do_not_block_but_options_do() -> void:
	_write(_player, "tree.png.import", _note("astc", 1))
	_push("Two", {"tree.png.import": _note("s3tc", 2)})
	equal(_source.prepare(), SourceUpdate.Outcome.READY, "a note about this computer")
	equal(_source.apply(), "", "applied")
	check("size=2" in _read("tree.png.import"), "new options")
	_write(_player, "tree.png.import", _note("astc", 7))
	_push("Three", {"tree.png.import": _note("s3tc", 3)})
	equal(_source.prepare(), SourceUpdate.Outcome.BLOCKED, "an option somebody chose")
	check("size=7" in _read("tree.png.import"), "it is kept")


func test_a_version_that_does_not_run_is_left_out() -> void:
	_install_answer = "SCRIPT ERROR: oops"
	_push("Broken", {"a.txt": "broken"})
	equal(_source.prepare(), SourceUpdate.Outcome.BROKEN, "broken")
	equal(_source.prepare(), SourceUpdate.Outcome.BROKEN, "still broken")
	equal(_installs, 1, "it is not tried again and again")
	check(not _source.apply().is_empty(), "nothing to apply")
	equal(_read("a.txt"), "one", "old version")
	_install_answer = ""
	_push("Fixed", {"a.txt": "fixed"})
	equal(_source.prepare(), SourceUpdate.Outcome.READY, "the next push works")


func test_own_commits_and_no_connection() -> void:
	_write(_player, "mine.txt", "x")
	_commit(_player, "Mine")
	equal(_source.prepare(), SourceUpdate.Outcome.CURRENT, "ahead of the others")
	_push("Two", {"a.txt": "two"})
	equal(_source.prepare(), SourceUpdate.Outcome.BLOCKED, "both went on")
	equal(_read("a.txt"), "one", "untouched")
	DirAccess.rename_absolute(_root.path_join("hub"), _root.path_join("gone"))
	equal(_source.prepare(), SourceUpdate.Outcome.OFFLINE, "offline")


func test_only_a_real_start_looks_for_updates() -> void:
	equal(Updates.state, Updates.State.OFF, "off while testing")
	Updates.begin()
	equal(Updates.state, Updates.State.OFF, "and without a screen")
	check(not Updates.has_news(), "nothing to tell")


func _push(title: String, files: Dictionary) -> void:
	for path: String in files:
		_write(_root.path_join("maker"), path, files[path])
	_commit(_root.path_join("maker"), title)
	_git(_root.path_join("maker"), ["push", "--quiet", "origin", "HEAD:main"])


func _commit(place: String, title: String) -> void:
	_git(place, ["add", "--all"])
	_git(place, ["-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "--quiet", "-m", title])


func _git(place: String, words: PackedStringArray) -> void:
	var said: Array = []
	var code := OS.execute("git", PackedStringArray(["-C", place]) + words, said, true)
	check(code == 0, "git %s: %s" % [" ".join(words), "".join(said)])


func _write(place: String, path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(place.path_join(path).get_base_dir())
	FileAccess.open(place.path_join(path), FileAccess.WRITE).store_string(text)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(_player.path_join(path))


## What Godot keeps about a picture: where it is for this computer, and the options.
static func _note(kind: String, size: int) -> String:
	return "[remap]\n\npath.%s=\"res://.godot/imported/tree.ctex\"\n\n[params]\n\nsize=%d\n" % [kind, size]
