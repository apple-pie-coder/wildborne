class_name DownloadUpdate
extends GameUpdate
## Brings a downloaded game to the newest release on GitHub. The whole game is one file
## beside the program, `Wildborne.pck`. The new one is downloaded next to it, compared with
## its checksum, and takes its place while nothing reads from it: right before the restart,
## or when the player quits.
##
## It asks for one small file and for the game itself. Nothing about the player is sent.

const RELEASES := "https://github.com/apple-pie-coder/wildborne/releases"
## Every release has this file. It says what is new and which file fits which system.
const NOTE := "update.json"
const NOTE_LIMIT := 65536
const PART := ".part"
const NEW := ".new"
const PATIENCE_MSEC := 20000
const MOST_REDIRECTS := 5
const ROOM_TO_SPARE := 64 * 1024 * 1024

## The game's own file, as a full path.
var pack: String

var _releases: String
var _system: String
var _engine: String
var _own_version: String
## Checksum of what lies ready beside the game.
var _sum: String = ""


func _init(p_pack: String, own_version: String, releases: String = RELEASES, system: String = system_name(), engine: String = engine_name()) -> void:
	pack = p_pack
	_own_version = own_version
	_releases = releases.trim_suffix("/")
	_system = system
	_engine = engine
	seconds_between = 1800.0
	applies_on_quit = true


## "linux", "windows" or "macos", as in the names of the released files.
static func system_name() -> String:
	return OS.get_name().to_lower()


## The program and the game file have to come from the same Godot.
static func engine_name() -> String:
	return "%s.%s" % [Engine.get_version_info()["string"], String(Engine.get_version_info()["hash"]).left(9)]


## The file this program reads its game from.
static func own_pack() -> String:
	var program := OS.get_executable_path()
	if OS.get_name() == "macOS":
		return program.get_base_dir().path_join("../Resources").simplify_path().path_join(program.get_file() + ".pck")
	return program.get_basename() + ".pck"


## 1 when `a` is newer than `b`, -1 when it is older.
static func compare(a: String, b: String) -> int:
	var left := a.split(".")
	var right := b.split(".")
	for i in maxi(left.size(), right.size()):
		var gap := (left[i].to_int() if i < left.size() else 0) - (right[i].to_int() if i < right.size() else 0)
		if gap != 0:
			return signi(gap)
	return 0


func is_possible() -> bool:
	return FileAccess.file_exists(pack)


func prepare() -> Outcome:
	problem = ""
	notice = ""
	var answer := _fetch(_releases + "/latest/download/" + NOTE)
	if not answer["problem"].is_empty():
		problem = answer["problem"]
		return Outcome.OFFLINE
	var reader := JSON.new()
	var wanted := _read_note(reader.data) if reader.parse((answer["body"] as PackedByteArray).get_string_from_utf8()) == OK else {}
	if wanted.is_empty():
		problem = "the note about the newest version makes no sense"
		return Outcome.BROKEN
	if compare(wanted["version"], _own_version) <= 0:
		_forget()
		for left_over: String in [PART, NEW]:
			if FileAccess.file_exists(pack + left_over):
				DirAccess.remove_absolute(pack + left_over)
		return Outcome.CURRENT
	if wanted["sum"] == _sum and FileAccess.file_exists(pack + NEW):
		return Outcome.READY
	_forget()
	if wanted["engine"] != _engine:
		problem = "version %s needs the program of %s, this is %s" % [wanted["version"], wanted["engine"], _engine]
		notice = "Version %s is out, but it needs a fresh download from the game's page. Your saves stay." % wanted["version"]
		return Outcome.BLOCKED
	if not _can_write():
		problem = "no right to write to %s" % pack.get_base_dir()
		notice = "Version %s is out, but the game may not write to its own folder. Move the game to a folder of your own, for example in your documents." % wanted["version"]
		return Outcome.BLOCKED
	var outcome := _download(wanted)
	if outcome != Outcome.READY:
		return outcome
	version = wanted["version"]
	headline = wanted["headline"]
	_sum = wanted["sum"]
	commit = _sum
	return Outcome.READY


func apply() -> String:
	if commit.is_empty() or not FileAccess.file_exists(pack + NEW):
		return "nothing was prepared"
	var trouble := DirAccess.rename_absolute(pack + NEW, pack)
	if trouble != OK:
		return "%s could not be replaced: %s" % [pack.get_file(), error_string(trouble)]
	commit = ""
	_sum = ""
	return ""


func _forget() -> void:
	commit = ""
	_sum = ""


## {"version", "headline", "engine", "name", "size", "sum"}, or nothing when anything in it is off.
func _read_note(note: Variant) -> Dictionary:
	if not note is Dictionary or not note.get("packs") is Dictionary or not note["packs"].get(_system) is Dictionary:
		return {}
	var file: Dictionary = note["packs"][_system]
	var found := {
		"version": str(note.get("version", "")), "headline": str(note.get("headline", "")).left(400), "engine": str(note.get("engine", "")),
		"name": str(file.get("name", "")), "sum": str(file.get("sha256", "")), "size": int(file["size"]) if file.get("size") is float else 0,
	}
	# The name becomes a part of an address, so it may only be a plain name.
	for pair: Array in [["version", "^\\d+(\\.\\d+){1,3}$"], ["name", "^[A-Za-z0-9][A-Za-z0-9._-]*$"], ["sum", "^[0-9a-f]{64}$"]]:
		if RegEx.create_from_string(pair[1]).search(found[pair[0]]) == null:
			return {}
	return found if found["size"] > 0 else {}


func _can_write() -> bool:
	var probe := pack + ".probe"
	var file := FileAccess.open(probe, FileAccess.WRITE)
	if file == null:
		return false
	file.close()
	DirAccess.remove_absolute(probe)
	return true


## Goes on where an earlier download was cut off.
func _download(wanted: Dictionary) -> Outcome:
	var part := pack + PART
	# A complete one may be left from the last time, when nobody reloaded.
	if FileAccess.file_exists(pack + NEW) and FileAccess.get_sha256(pack + NEW) == wanted["sum"]:
		return Outcome.READY
	if FileAccess.file_exists(pack + NEW):
		DirAccess.remove_absolute(pack + NEW)
	var folder := DirAccess.open(pack.get_base_dir())
	if folder != null and folder.get_space_left() < wanted["size"] + ROOM_TO_SPARE:
		problem = "not enough room on the disk"
		notice = "Version %s is out, but there is no room for it on the disk." % wanted["version"]
		return Outcome.BLOCKED
	var file := FileAccess.open(part, FileAccess.READ_WRITE if FileAccess.file_exists(part) else FileAccess.WRITE_READ)
	if file == null:
		problem = "%s could not be written" % part.get_file()
		return Outcome.OFFLINE
	if file.get_length() > wanted["size"]:
		file.resize(0)
	file.seek_end()
	if file.get_length() < wanted["size"]:
		var answer := _fetch("%s/download/v%s/%s" % [_releases, wanted["version"], wanted["name"]], file, wanted["size"])
		if not answer["problem"].is_empty():
			problem = answer["problem"]
			return Outcome.OFFLINE
	file.close()
	if FileAccess.get_sha256(part) != wanted["sum"]:
		# Perhaps two versions were mixed. The next look starts from nothing.
		DirAccess.remove_absolute(part)
		problem = "the download does not match its checksum"
		return Outcome.OFFLINE
	var trouble := DirAccess.rename_absolute(part, pack + NEW)
	if trouble != OK:
		problem = "%s could not be written: %s" % [(pack + NEW).get_file(), error_string(trouble)]
		return Outcome.OFFLINE
	return Outcome.READY


## One download on this thread, following GitHub to where the file really lies. With a file,
## the answer is added to its end; without one it is returned as {"body", "problem"}.
func _fetch(address: String, into: FileAccess = null, whole_size: int = NOTE_LIMIT) -> Dictionary:
	for i in MOST_REDIRECTS:
		var answer := _ask(address, into, whole_size)
		if not answer.has("moved"):
			return answer
		address = answer["moved"]
		if address.begins_with("http://") and not _releases.begins_with("http://"):
			return {"problem": "sent on to an unsafe address"}
	return {"problem": "sent on too often"}


func _ask(address: String, into: FileAccess, whole_size: int) -> Dictionary:
	var parts := RegEx.create_from_string("^(https?)://([^/:]+)(?::(\\d+))?(/.*)$").search(address)
	if parts == null:
		return {"problem": "'%s' is no address" % address.left(80)}
	var is_safe := parts.get_string(1) == "https"
	var port := parts.get_string(3).to_int() if not parts.get_string(3).is_empty() else (443 if is_safe else 80)
	var line := HTTPClient.new()
	line.read_chunk_size = 262144
	if line.connect_to_host(parts.get_string(2), port, TLSOptions.client() if is_safe else null) != OK \
			or not _wait(line, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], HTTPClient.STATUS_CONNECTED):
		return {"problem": "no connection to %s" % parts.get_string(2)}
	var words: PackedStringArray = ["User-Agent: Wildborne", "Accept: */*"]
	var start := into.get_length() if into != null else 0
	if start > 0:
		words.append("Range: bytes=%d-" % start)
	if line.request(HTTPClient.METHOD_GET, parts.get_string(4), words) != OK or not _wait(line, [HTTPClient.STATUS_REQUESTING], HTTPClient.STATUS_BODY):
		# An answer without a body leaves the line connected.
		if line.get_status() != HTTPClient.STATUS_CONNECTED or not line.has_response():
			return {"problem": "no answer from %s" % parts.get_string(2)}
	var code := line.get_response_code()
	if code in [301, 302, 303, 307, 308]:
		# Godot hands them out only once.
		var heads := line.get_response_headers_as_dictionary()
		for key: String in heads:
			if key.to_lower() == "location":
				return {"moved": str(heads[key])}
	if code != 200 and code != 206:
		return {"problem": "%s answers %d" % [parts.get_string(2), code]}
	if into != null and code == 200:
		# The other side starts from the beginning.
		into.resize(0)
		into.seek(0)
		start = 0
	return _read(line, into, whole_size, start)


func _read(line: HTTPClient, into: FileAccess, whole_size: int, start: int) -> Dictionary:
	var body := PackedByteArray()
	var length := start
	var last := Time.get_ticks_msec()
	while line.get_status() == HTTPClient.STATUS_BODY:
		line.poll()
		var piece := line.read_response_body_chunk() if line.get_status() == HTTPClient.STATUS_BODY else PackedByteArray()
		if is_cancelled:
			return {"problem": "cancelled"}
		if piece.is_empty():
			if Time.get_ticks_msec() - last > PATIENCE_MSEC:
				return {"problem": "the download stopped"}
			OS.delay_msec(4)
			continue
		last = Time.get_ticks_msec()
		length += piece.size()
		if length > whole_size:
			return {"problem": "more came than was announced"}
		if into == null:
			body.append_array(piece)
		elif not into.store_buffer(piece):
			return {"problem": "the disk is full"}
	if into != null and length < whole_size:
		return {"problem": "the download was cut off"}
	return {"body": body, "problem": ""}


func _wait(line: HTTPClient, during: Array, wanted: HTTPClient.Status) -> bool:
	var give_up := Time.get_ticks_msec() + PATIENCE_MSEC
	while line.get_status() in during and Time.get_ticks_msec() < give_up and not is_cancelled:
		line.poll()
		OS.delay_msec(4)
	return line.get_status() == wanted
