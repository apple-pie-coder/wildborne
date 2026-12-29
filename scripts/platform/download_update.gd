class_name DownloadUpdate
extends GameUpdate
## Brings a downloaded game to the newest release on GitHub. The whole game is one file
## beside the program, `Wildborne.pck`. The new one is downloaded next to it, compared with
## its checksum, and takes its place while nothing reads from it: right before the restart,
## or when the player quits.
##
## Most of a new version is the same as before. Every release therefore has a list of its
## pieces (PackPieces), and only the ones the player does not have are downloaded. When
## anything about that fails, the whole file is.
##
## It asks for one small file and for the game itself. Nothing about the player is sent.
##
## Android does not let a game replace itself. There it only says that a new version is out
## and where to get it (`only_tells`).

const RELEASES := "https://github.com/apple-pie-coder/wildborne/releases"
## Every release has this file. It says what is new and which file fits which system.
const NOTE := "update.json"
const NOTE_LIMIT := 65536
const PART := ".part"
const NEW := ".new"
const PATIENCE_MSEC := 20000
const MOST_REDIRECTS := 5
const ROOM_TO_SPARE := 64 * 1024 * 1024
const PIECES_LIMIT := 8 * 1024 * 1024
## Pieces the player has are downloaded along when so little lies between two missing ones.
const BRIDGE := 131072
## With more than this share missing, one long download is quicker than many short ones.
const MOST_MISSING := 0.7
const COPY_AT_ONCE := 1048576
const ALL_AT_ONCE := "all at once"

## The game's own file, as a full path.
var pack: String
var only_tells: bool = false

var _releases: String
var _system: String
var _engine: String
var _own_version: String
## Checksum of what lies ready beside the game.
var _sum: String = ""
## An open line that the next question to the same place may use.
var _line: HTTPClient
var _line_to: String = ""
## Bytes that came over the line for the last download, for the log and the tests.
var _loaded: int = 0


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
	return only_tells or FileAccess.file_exists(pack)


func prepare() -> Outcome:
	var outcome := _prepare()
	_hang_up()
	return outcome


func _prepare() -> Outcome:
	problem = ""
	notice = ""
	page = ""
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
		if only_tells:
			return Outcome.CURRENT
		for left_over: String in [PART, NEW]:
			if FileAccess.file_exists(pack + left_over):
				DirAccess.remove_absolute(pack + left_over)
		return Outcome.CURRENT
	if wanted["sum"] == _sum and FileAccess.file_exists(pack + NEW):
		return Outcome.READY
	_forget()
	if only_tells:
		version = wanted["version"]
		headline = wanted["headline"]
		page = _releases + "/latest"
		problem = "version %s is out" % version
		notice = "Install it over this one and your worlds stay."
		return Outcome.BLOCKED
	if wanted["engine"] != _engine:
		page = _releases + "/latest"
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
	if RegEx.create_from_string("^\\d+(\\.\\d+){1,3}$").search(found["version"]) == null or not _is_name(found["name"]) or not _is_sum(found["sum"]):
		return {}
	if found["size"] <= 0:
		return {}
	found["pieces"] = _read_pieces_note(file.get("pieces"))
	return found


## The list of pieces is a help and no condition, so an odd one only counts as missing.
func _read_pieces_note(note: Variant) -> Dictionary:
	if not note is Dictionary or not note.get("size") is float:
		return {}
	var found := {"name": str(note.get("name", "")), "sum": str(note.get("sha256", "")), "size": int(note["size"])}
	if not _is_name(found["name"]) or not _is_sum(found["sum"]) or found["size"] <= 0 or found["size"] > PIECES_LIMIT:
		return {}
	return found


## The name becomes a part of an address, so it may only be a plain name.
static func _is_name(text: String) -> bool:
	return RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9._-]*$").search(text) != null


static func _is_sum(text: String) -> bool:
	return RegEx.create_from_string("^[0-9a-f]{64}$").search(text) != null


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
	_loaded = 0
	var pieces := _load_pieces(wanted)
	var trouble_with_pieces := ""
	if pieces != null:
		trouble_with_pieces = _put_together(wanted, pieces, part)
		if is_cancelled:
			problem = "cancelled"
			return Outcome.OFFLINE
		# A line that broke is no reason to load everything: the next look goes on from there.
		if not trouble_with_pieces.is_empty() and trouble_with_pieces != ALL_AT_ONCE:
			problem = trouble_with_pieces
			return Outcome.OFFLINE
	if pieces == null or trouble_with_pieces == ALL_AT_ONCE:
		var file := FileAccess.open(part, FileAccess.READ_WRITE if FileAccess.file_exists(part) else FileAccess.WRITE_READ)
		if file == null:
			problem = "%s could not be written" % part.get_file()
			return Outcome.OFFLINE
		if file.get_length() > wanted["size"]:
			file.resize(0)
		file.seek_end()
		if file.get_length() < wanted["size"]:
			var answer := _fetch(_address_of(wanted, wanted["name"]), file, wanted["size"])
			if not answer["problem"].is_empty():
				problem = answer["problem"]
				return Outcome.OFFLINE
		file.close()
	if FileAccess.get_sha256(part) != wanted["sum"]:
		# Perhaps two versions were mixed. The next look starts from nothing.
		DirAccess.remove_absolute(part)
		problem = "the download does not match its checksum"
		return Outcome.OFFLINE
	print("Update: version %s is ready, %.1f of %.1f MB were downloaded" % [wanted["version"], _loaded / 1048576.0, wanted["size"] / 1048576.0])
	var trouble := DirAccess.rename_absolute(part, pack + NEW)
	if trouble != OK:
		problem = "%s could not be written: %s" % [(pack + NEW).get_file(), error_string(trouble)]
		return Outcome.OFFLINE
	return Outcome.READY


func _address_of(wanted: Dictionary, file: String) -> String:
	return "%s/download/v%s/%s" % [_releases, wanted["version"], file]


## Null when this release has no list, or none that fits.
func _load_pieces(wanted: Dictionary) -> PackPieces:
	var note: Dictionary = wanted["pieces"]
	if note.is_empty():
		return null
	var answer := _fetch(_address_of(wanted, note["name"]), null, note["size"])
	if not answer["problem"].is_empty():
		answer = _fetch(_address_of(wanted, note["name"]), null, note["size"])
	if not answer["problem"].is_empty():
		return null
	if PackPieces.sum_of(answer["body"]).hex_encode() != note["sum"]:
		return null
	var pieces := PackPieces.from_bytes(answer["body"])
	return pieces if pieces != null and pieces.total() == wanted["size"] else null


## Writes the new file from front to back, out of the game that is here and what is missing.
## Goes on behind what an earlier look has written. Returns what went wrong, or
## ALL_AT_ONCE when the whole file should be downloaded instead.
func _put_together(wanted: Dictionary, pieces: PackPieces, part: String) -> String:
	var own := PackPieces.of_file(pack, func() -> bool: return not is_cancelled)
	var old := FileAccess.open(pack, FileAccess.READ)
	if own == null or old == null:
		return ALL_AT_ONCE
	var runs := pieces.runs_from(own, BRIDGE)
	var missing := 0
	for run in runs:
		missing += run[0] if run[1] < 0 else 0
	if missing > wanted["size"] * MOST_MISSING:
		return ALL_AT_ONCE
	var file := FileAccess.open(part, FileAccess.READ_WRITE if FileAccess.file_exists(part) else FileAccess.WRITE_READ)
	if file == null:
		return "%s could not be written" % part.get_file()
	# Only what is right stays, whoever wrote it.
	file.resize(pieces.right_until(file))
	file.seek_end()
	var where := {"address": _address_of(wanted, wanted["name"])}
	var at := 0
	for run in runs:
		var end := at + run[0]
		var done := maxi(file.get_length() - at, 0)
		var trouble := ""
		if done < run[0]:
			trouble = _copy(old, run[1] + done, run[0] - done, file) if run[1] >= 0 else _load_until(end, file, where)
		if not trouble.is_empty():
			return trouble
		at = end
	file.close()
	if FileAccess.get_sha256(part) == wanted["sum"]:
		return ""
	DirAccess.remove_absolute(part)
	return ALL_AT_ONCE


func _copy(from: FileAccess, at: int, size: int, into: FileAccess) -> String:
	from.seek(at)
	while size > 0:
		if is_cancelled:
			return "cancelled"
		var some := from.get_buffer(mini(size, COPY_AT_ONCE))
		if some.is_empty():
			return ALL_AT_ONCE
		if not into.store_buffer(some):
			return "the disk is full"
		size -= some.size()
	return ""


## Asks for what lies between the end of the file and `end`. `where` remembers the place that
## GitHub sent us to. That address does not hold for ever, so one failure asks GitHub again.
func _load_until(end: int, into: FileAccess, where: Dictionary) -> String:
	var first: String = where["address"]
	var answer := _fetch(where.get("found", first), into, end, true)
	if not answer["problem"].is_empty() and not answer.has("whole") and not is_cancelled:
		_hang_up()
		answer = _fetch(first, into, end, true)
	if answer.has("whole"):
		return ALL_AT_ONCE
	where["found"] = answer.get("address", first)
	return answer["problem"]


## One download on this thread, following GitHub to where the file really lies. With a file,
## the answer is added to its end; without one it is returned as {"body", "problem"}. `until`
## asks for no more than `whole_size`, and "whole" in the answer says that this was not understood.
func _fetch(address: String, into: FileAccess = null, whole_size: int = NOTE_LIMIT, until: bool = false) -> Dictionary:
	for i in MOST_REDIRECTS:
		var answer := _ask(address, into, whole_size, until)
		if not answer.has("moved"):
			answer["address"] = address
			return answer
		address = answer["moved"]
		if address.begins_with("http://") and not _releases.begins_with("http://"):
			return {"problem": "sent on to an unsafe address"}
	return {"problem": "sent on too often"}


func _ask(address: String, into: FileAccess, whole_size: int, until: bool) -> Dictionary:
	var parts := RegEx.create_from_string("^(https?)://([^/:]+)(?::(\\d+))?(/.*)$").search(address)
	if parts == null:
		return {"problem": "'%s' is no address" % address.left(80)}
	var words: PackedStringArray = ["User-Agent: Wildborne", "Accept: */*"]
	var start := into.get_length() if into != null else 0
	if start > 0 or until:
		words.append("Range: bytes=%d-%s" % [start, str(whole_size - 1) if until else ""])
	var trouble := _say(parts, words)
	if not trouble.is_empty():
		return {"problem": trouble}
	var line := _line
	var code := line.get_response_code()
	if code in [301, 302, 303, 307, 308]:
		# Godot hands them out only once.
		var heads := line.get_response_headers_as_dictionary()
		for key: String in heads:
			if key.to_lower() == "location":
				# Read to the end, or the line could not be used again.
				_read(line, null, NOTE_LIMIT, 0)
				return {"moved": str(heads[key])}
	if code != 200 and code != 206:
		return {"problem": "%s answers %d" % [parts.get_string(2), code]}
	if code == 200 and until:
		return {"problem": "%s only knows whole files" % parts.get_string(2), "whole": true}
	if into != null and code == 200:
		# The other side starts from the beginning.
		into.resize(0)
		into.seek(0)
		start = 0
	return _read(line, into, whole_size, start)


## Sends the question over the open line when it leads to the same place, or over a new one.
## Afterwards `_line` has the answer's first words.
func _say(parts: RegExMatch, words: PackedStringArray) -> String:
	var is_safe := parts.get_string(1) == "https"
	var host := parts.get_string(2)
	var port := parts.get_string(3).to_int() if not parts.get_string(3).is_empty() else (443 if is_safe else 80)
	var to := "%s %s %d" % [is_safe, host, port]
	if _line != null and _line_to == to and _line.get_status() == HTTPClient.STATUS_CONNECTED and _send(parts.get_string(4), words):
		return ""
	_hang_up()
	_line = HTTPClient.new()
	_line.read_chunk_size = 262144
	if _line.connect_to_host(host, port, TLSOptions.client() if is_safe else null) != OK \
			or not _wait(_line, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], HTTPClient.STATUS_CONNECTED):
		return "no connection to %s" % host
	_line_to = to
	return "" if _send(parts.get_string(4), words) else "no answer from %s" % host


func _send(path: String, words: PackedStringArray) -> bool:
	if _line.request(HTTPClient.METHOD_GET, path, words) != OK:
		return false
	if _wait(_line, [HTTPClient.STATUS_REQUESTING], HTTPClient.STATUS_BODY):
		return true
	# An answer without a body leaves the line connected.
	return _line.get_status() == HTTPClient.STATUS_CONNECTED and _line.has_response()


func _hang_up() -> void:
	if _line != null:
		_line.close()
	_line = null
	_line_to = ""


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
		_loaded += piece.size()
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
