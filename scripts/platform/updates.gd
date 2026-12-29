extends Node
## Autoload "Updates". Looks for a newer version while the game runs, gets it ready quietly
## beside the running game, and says when a reload would bring it in. A game that runs from
## its Git folder follows the pushes, a downloaded one the releases.

signal changed

enum State { OFF, WAITING, WORKING, READY, RELOADING }

const FIRST_LOOK_SECONDS := 2.0
const UPDATED_FLAG := "--updated"
const CONTINUE_FLAG := "--continue="
## Engine options that a reload keeps. What the editor adds for its own window is not among them.
const KEPT_OPTIONS: PackedStringArray = ["--rendering-method", "--rendering-driver", "--audio-driver", "--display-driver", "--gpu-index"]

var state := State.OFF
var version: String = ""
var headline: String = ""
## Shown when a reload did not work out.
var problem: String = ""
## Where a new version can be fetched when the game cannot install it itself.
var page: String = ""
## Whether the game can put a new version in place itself or only say that there is one.
var installs: bool = OS.get_name() != "Android"

var _source: GameUpdate
var _thread: Thread
var _timer := Timer.new()
## The commit that waits, or nothing.
var _ready_commit: String = ""
## Set when the player chose to reload while a newer push was still being installed.
var _reload_slot: int = -1
var _logged: String = ""
## The player has seen this one and wants to go on for now.
var _put_off: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_timer.one_shot = true
	_timer.timeout.connect(_look)
	add_child(_timer)


func _exit_tree() -> void:
	if _thread != null:
		_source.is_cancelled = true
		_thread.wait_to_finish()
		_thread = null
	# Whoever quits without reloading has the new version the next time.
	if state == State.READY and _source.applies_on_quit and Settings.read(&"auto_update"):
		var trouble: String = _source.apply()
		if not trouble.is_empty():
			print("Update: ", trouble)


## Called by the main menu, so that tests and tools never look for updates.
func begin() -> void:
	if state != State.OFF or (DisplayServer.get_name() == "headless" and not UpdateProbe.is_wanted()):
		return
	_source = _find_source()
	if _source == null:
		return
	state = State.WAITING
	_timer.start(FIRST_LOOK_SECONDS)


## The way this copy of the game can be updated, or null.
func _find_source() -> GameUpdate:
	if OS.has_feature("editor"):
		var folder := SourceUpdate.new(ProjectSettings.globalize_path("res://"))
		return folder if folder.is_git_folder() else null
	if not OS.get_name() in ["Linux", "Windows", "macOS", "Android"]:
		return null
	var releases := DownloadUpdate.RELEASES
	# So that tools/download_test.sh can play GitHub. Released games ignore it.
	if OS.is_debug_build() and OS.has_environment("WILDBORNE_RELEASES"):
		releases = OS.get_environment("WILDBORNE_RELEASES")
	var download := DownloadUpdate.new(DownloadUpdate.own_pack(), str(ProjectSettings.get_setting("application/config/version")), releases)
	download.only_tells = not installs
	return download if download.is_possible() else null


## Whether there is a switch for it to show.
func is_supported() -> bool:
	return state != State.OFF


## Whether the player should be told now.
func has_news() -> bool:
	return state == State.READY and _ready_commit != _put_off


func put_off() -> void:
	_put_off = _ready_commit
	if not page.is_empty():
		page = ""
		problem = ""
	changed.emit()


func open_page() -> void:
	if page.begins_with("https://"):
		OS.shell_open(page)


## In one short line, for example "Version 0.5.0".
func title() -> String:
	return "Version %s" % version if version != str(ProjectSettings.get_setting("application/config/version")) else "The latest changes"


## Switches to the prepared version and starts it. With a slot, that game goes on there.
## The caller saves first.
func reload(slot: int = 0) -> void:
	if state != State.READY:
		return
	_enter(State.RELOADING)
	if _thread != null:
		_reload_slot = slot
		return
	_reload_slot = -1
	_work(_source.apply, func(trouble: String) -> void:
		if not trouble.is_empty():
			push_warning("Update: " + trouble)
			_give_up("The update could not be put in place. You keep the version you have.")
			return
		OS.set_restart_on_exit(true, _words_for_restart(slot))
		Farewell.quit(get_tree()))


## The slot to go on with after a reload, or 0. Only answers once.
func take_slot_to_continue() -> int:
	for word in OS.get_cmdline_user_args():
		if word.begins_with(CONTINUE_FLAG) and not get_meta(&"continued", false):
			set_meta(&"continued", true)
			return clampi(word.trim_prefix(CONTINUE_FLAG).to_int(), 0, SaveStore.SLOT_COUNT)
	return 0


func was_just_updated() -> bool:
	return OS.get_cmdline_user_args().has(UPDATED_FLAG)


func _words_for_restart(slot: int) -> PackedStringArray:
	var words := _source.words_for_restart()
	var given := OS.get_cmdline_args()
	for i in given.size() - 1:
		if given[i] in KEPT_OPTIONS:
			words.append_array([given[i], given[i + 1]])
	words.append_array(["--headless"] if DisplayServer.get_name() == "headless" else _window_words())
	words.append_array(["--", UPDATED_FLAG])
	if slot > 0:
		words.append(CONTINUE_FLAG + str(slot))
	return words


## The new window opens where the old one was. Full screen comes from the settings.
func _window_words() -> PackedStringArray:
	var window := get_window()
	if window.mode == Window.MODE_MAXIMIZED:
		return ["--maximized"]
	if window.mode != Window.MODE_WINDOWED:
		return []
	return ["--resolution", "%dx%d" % [window.size.x, window.size.y], "--position", "%d,%d" % [window.position.x, window.position.y]]


func _look() -> void:
	if not Settings.read(&"auto_update") or state == State.RELOADING or _thread != null:
		_timer.start(_source.seconds_between)
		return
	# While one is ready, a newer push may still replace it.
	if state == State.WAITING:
		state = State.WORKING
	_work(_look_and_prepare, _on_looked)


func _look_and_prepare() -> GameUpdate.Outcome:
	return _source.prepare() if _source.is_possible() else GameUpdate.Outcome.IMPOSSIBLE


func _on_looked(outcome: GameUpdate.Outcome) -> void:
	if outcome == GameUpdate.Outcome.IMPOSSIBLE:
		_enter(State.OFF)
		return
	if _source.problem != _logged:
		_logged = _source.problem
		if not _logged.is_empty():
			print("Update: ", _logged)
			if outcome == GameUpdate.Outcome.BLOCKED:
				problem = _source.notice
				page = _source.page
				version = _source.version if not _source.version.is_empty() else version
				headline = _source.headline
	_timer.start(_source.seconds_between)
	var wants_reload := state == State.RELOADING
	if not _source.commit.is_empty():
		_ready_commit = _source.commit
		version = _source.version
		headline = _source.headline
		problem = ""
		page = ""
		_enter(State.READY)
		if wants_reload:
			reload(_reload_slot)
	elif wants_reload:
		_give_up("The newest version does not run. You keep the version you have.")
	else:
		_ready_commit = ""
		_enter(State.WAITING)


func _give_up(text: String) -> void:
	problem = text
	_ready_commit = ""
	_enter(State.WAITING)


## Runs one step on a thread and hands its result to `done` on the main thread.
func _work(step: Callable, done: Callable) -> void:
	if _thread != null:
		_thread.wait_to_finish()
	_thread = Thread.new()
	_thread.start(func() -> void:
		var result: Variant = step.call()
		_finish.call_deferred(done, result))


func _finish(done: Callable, result: Variant) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
		done.call(result)


func _enter(new: State) -> void:
	state = new
	changed.emit()
