class_name SourceUpdate
extends RefCounted
## Brings a game that runs from a Git folder to the newest push, in two steps. `prepare`
## downloads it, installs it in a side folder and makes sure that it starts. `apply` puts
## it in place. Nothing in the game's own folder changes before `apply`.
##
## Both block for a while, so they belong on a thread. Git uses the access the player
## already has; the game holds no key and asks for none.

enum Outcome { CURRENT, READY, OFFLINE, BLOCKED, BROKEN, IMPOSSIBLE }

## Ignored by Git, and by Godot because of the dot.
const SIDE := ".cache/update"
const IMPORTED := ".godot/imported"
const CACHES: PackedStringArray = [".godot/uid_cache.bin", ".godot/global_script_class_cache.cfg"]
## Any of these in Godot's output means that a version cannot be trusted.
const BAD_SIGNS: PackedStringArray = ["SCRIPT ERROR", "Parse Error", "Failed loading", "Failed to load"]

## The game's own folder, as a full path.
var folder: String
## What is ready: its commit, its version number and what its last push was called.
var commit: String = ""
var version: String = ""
var headline: String = ""
## Why the last step went wrong, for the log.
var problem: String = ""
## Makes a folder ready to run and returns what is wrong with it. Tests replace it.
var install: Callable = _install_with_godot

## Set from another thread to give up.
var is_cancelled: bool = false
var _git: String = "git"
var _broken: String = ""
## Files that Godot made for this machine, as paths inside the folder.
var _made: PackedStringArray = []


func _init(p_folder: String) -> void:
	folder = p_folder.trim_suffix("/")


## Quick look, without asking Git.
func is_git_folder() -> bool:
	return DirAccess.dir_exists_absolute(folder.path_join(".git")) or FileAccess.file_exists(folder.path_join(".git"))


## Whether the folder can update itself at all: a Git folder that follows a branch elsewhere.
func is_possible() -> bool:
	if not is_git_folder():
		return false
	if OS.get_name() == "macOS":
		for place: String in ["/opt/homebrew/bin/git", "/usr/local/bin/git"]:
			if FileAccess.file_exists(place):
				_git = place
				break
		# Without the developer tools the built-in git only opens a window asking for them.
		if _git == "git" and _run("/usr/bin/xcode-select", ["-p"])["code"] != 0:
			return false
	if _ask(["--version"]).is_empty() or _ask(["rev-parse", "--abbrev-ref", "@{u}"]).is_empty():
		return false
	# Nobody sits in front of a terminal, so nothing may wait for a password.
	OS.set_environment("GIT_TERMINAL_PROMPT", "0")
	OS.set_environment("GCM_INTERACTIVE", "never")
	if not OS.has_environment("GIT_SSH_COMMAND") and _ask(["config", "core.sshCommand"]).is_empty():
		OS.set_environment("GIT_SSH_COMMAND", "ssh -o BatchMode=yes -o ConnectTimeout=15")
	return true


## Downloads and installs the newest push beside the game.
func prepare() -> Outcome:
	problem = ""
	if _do(["fetch", "--quiet"])["code"] != 0:
		return Outcome.OFFLINE
	var here := _ask(["rev-parse", "HEAD"])
	var newest := _ask(["rev-parse", "@{u}"])
	if here.is_empty() or newest.is_empty():
		return Outcome.IMPOSSIBLE
	# Own commits that were not pushed yet are newer, not older.
	if here == newest or _do(["merge-base", "--is-ancestor", newest, here])["code"] == 0:
		return Outcome.CURRENT
	if newest == commit:
		return Outcome.READY
	if newest == _broken:
		return Outcome.BROKEN
	if _do(["merge-base", "--is-ancestor", here, newest])["code"] != 0:
		problem = "this folder has commits of its own"
		return Outcome.BLOCKED
	var changed := _changed_by_hand(newest)
	if not changed.is_empty():
		problem = "changed here as well: " + ", ".join(changed.slice(0, 5))
		return Outcome.BLOCKED
	# From here on the side folder belongs to the newer one.
	commit = ""
	problem = _fill_side_folder(newest)
	if problem.is_empty():
		problem = install.call(folder.path_join(SIDE))
	if is_cancelled:
		return Outcome.OFFLINE
	if not problem.is_empty():
		_broken = newest
		return Outcome.BROKEN
	_made = _find_made_files()
	version = _version_in(folder.path_join(SIDE))
	headline = _ask(["log", "-1", "--format=%s", newest])
	commit = newest
	return Outcome.READY


## Puts the prepared version in place. Returns what went wrong, or nothing. Git refuses as
## a whole, so after a refusal the old version is still complete.
func apply() -> String:
	if commit.is_empty():
		return "nothing was prepared"
	var changed := _changed_by_hand(commit)
	if not changed.is_empty():
		return "changed here as well: " + ", ".join(changed.slice(0, 5))
	for path in _changed_here(commit):
		# Only Godot's own notes are left here. They are made again.
		_do(["checkout", "--quiet", "HEAD", "--", path])
	var merged := _do(["merge", "--ff-only", "--quiet", commit])
	if merged["code"] != 0:
		return String(merged["text"]).strip_edges()
	for path in _made:
		var trouble := _copy(folder.path_join(SIDE).path_join(path), folder.path_join(path))
		if trouble != OK:
			return "%s could not be written: %s" % [path, error_string(trouble)]
	commit = ""
	return ""


## Files the push would change that somebody changed here by hand.
func _changed_by_hand(newest: String) -> PackedStringArray:
	var found: PackedStringArray = []
	for path in _changed_here(newest):
		if not _is_only_a_note(path):
			found.append(path)
	return found


func _changed_here(newest: String) -> PackedStringArray:
	var coming := _lines(["diff", "--name-only", "--no-renames", "HEAD", newest])
	var own := _lines(["diff", "--name-only", "--no-renames", "HEAD"])
	own.append_array(_lines(["ls-files", "--others", "--exclude-standard"]))
	var both: PackedStringArray = []
	for path in own:
		if path in coming:
			both.append(path)
	return both


## Godot writes into .import files where it keeps the picture for this kind of computer.
## That is not a change anybody made. Import options are, so those are compared.
func _is_only_a_note(path: String) -> bool:
	if not path.ends_with(".import") or not FileAccess.file_exists(folder.path_join(path)):
		return false
	var before := _do(["show", "HEAD:" + path])
	return before["code"] == 0 and _options_in(before["text"]) == _options_in(FileAccess.get_file_as_string(folder.path_join(path)))


static func _options_in(text: String) -> String:
	var start := text.find("[params]")
	return text.substr(start).strip_edges() if start >= 0 else text


func _fill_side_folder(newest: String) -> String:
	var side := folder.path_join(SIDE)
	if not FileAccess.file_exists(side.path_join(".git")):
		DirAccess.make_dir_recursive_absolute(side.get_base_dir())
		_do(["worktree", "prune"])
		var made := _do(["worktree", "add", "--force", "--detach", "--quiet", side, newest])
		if made["code"] != 0:
			return String(made["text"]).strip_edges()
	else:
		var moved := _run(_git, ["-C", side, "checkout", "--force", "--detach", "--quiet", newest])
		if moved["code"] != 0:
			return String(moved["text"]).strip_edges()
		_run(_git, ["-C", side, "clean", "-fdq"])
	# With what is imported already, only the new things have to be done.
	var known := folder.path_join(IMPORTED)
	for file in DirAccess.get_files_at(known) if DirAccess.dir_exists_absolute(known) else PackedStringArray():
		if is_cancelled:
			return "cancelled"
		var there := side.path_join(IMPORTED).path_join(file)
		if not FileAccess.file_exists(there):
			_copy(known.path_join(file), there)
	return ""


func _install_with_godot(side: String) -> String:
	var godot := OS.get_executable_path()
	var trouble := ""
	# The first round may stumble over things it is only about to make.
	for round_ in 2:
		trouble = _trouble_in(_run(godot, ["--headless", "--path", side, "--import"]))
		if trouble.is_empty() or is_cancelled:
			break
	if trouble.is_empty() and not is_cancelled:
		trouble = _trouble_in(_run(godot, ["--headless", "--path", side, "--quit-after", "10"]))
	return trouble


static func _trouble_in(result: Dictionary) -> String:
	for line in String(result["text"]).split("\n"):
		for sign_ in BAD_SIGNS:
			if sign_ in line:
				return line.strip_edges()
	return "" if result["code"] == 0 else "Godot stopped with code %d" % result["code"]


## Everything Godot made for the new version that the game's folder does not have yet.
func _find_made_files() -> PackedStringArray:
	var side := folder.path_join(SIDE)
	var found: PackedStringArray = []
	var paths: PackedStringArray = []
	if DirAccess.dir_exists_absolute(side.path_join(IMPORTED)):
		for file in DirAccess.get_files_at(side.path_join(IMPORTED)):
			paths.append(IMPORTED.path_join(file))
	paths.append_array(_lines_from(_run(_git, ["-C", side, "ls-files", "--modified", "*.import"])))
	# The lists of what exists come last, when everything on them is there.
	paths.append_array(CACHES)
	for path in paths:
		if FileAccess.file_exists(side.path_join(path)) and not _is_same(side.path_join(path), folder.path_join(path)):
			found.append(path)
	return found


static func _is_same(one: String, other: String) -> bool:
	return FileAccess.file_exists(other) and FileAccess.get_size(one) == FileAccess.get_size(other) and FileAccess.get_md5(one) == FileAccess.get_md5(other)


## Whole or not at all: written beside its place and then moved there.
static func _copy(from: String, to: String) -> Error:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	var error := DirAccess.copy_absolute(from, to + ".new")
	return error if error != OK else DirAccess.rename_absolute(to + ".new", to)


static func _version_in(place: String) -> String:
	var project := ConfigFile.new()
	return str(project.get_value("application", "config/version", "")) if project.load(place.path_join("project.godot")) == OK else ""


func _do(words: PackedStringArray) -> Dictionary:
	return _run(_git, PackedStringArray(["-c", "core.quotePath=false", "-C", folder]) + words)


## The answer of a Git command, or nothing when it failed.
func _ask(words: PackedStringArray) -> String:
	var result := _do(words)
	return String(result["text"]).strip_edges() if result["code"] == 0 else ""


func _lines(words: PackedStringArray) -> PackedStringArray:
	return _lines_from(_do(words))


static func _lines_from(result: Dictionary) -> PackedStringArray:
	return String(result["text"]).split("\n", false) if result["code"] == 0 else PackedStringArray()


## Runs a program and returns {"code", "text"}. Ends it early when cancelled, so that
## leaving the game never waits for a download.
func _run(program: String, words: PackedStringArray) -> Dictionary:
	var process := OS.execute_with_pipe(program, words, false)
	if process.is_empty():
		return {"code": -1, "text": "%s could not be started" % program}
	var pid: int = process["pid"]
	var pipes: Array[FileAccess] = [process["stdio"], process["stderr"]]
	var text: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
	while true:
		var is_running := OS.is_process_running(pid)
		# Read once more after the end: the last words may still be in the pipe.
		for i in 2:
			while true:
				var piece := pipes[i].get_buffer(65536)
				if piece.is_empty():
					break
				text[i].append_array(piece)
		if not is_running:
			break
		if is_cancelled:
			OS.kill(pid)
			return {"code": -1, "text": "cancelled"}
		OS.delay_msec(15)
	var code := OS.get_process_exit_code(pid)
	var words_out := text[0].get_string_from_utf8()
	# Git's answers must stay clean, so complaints only count when something went wrong.
	return {"code": code, "text": words_out if code == 0 and program == _git else words_out + text[1].get_string_from_utf8()}
