class_name Music
extends Node
## Plays a piece now and then that fits the place and the hour, with long pauses in between.
## When a hunter comes, drums take over, and strings join in when it is after the player.

## The drums begin.
signal alarmed

const FOLDER := "res://assets/music"
const PIECES: Array[StringName] = [&"title", &"dawn", &"forest", &"shore", &"heights", &"evening", &"night", &"cave"]
## Real seconds of nothing but nature between two pieces.
const PAUSE := Vector2(75.0, 170.0)
const FIRST_PAUSE := 14.0
## Seconds it takes a piece to go when it no longer fits.
const FADE := 5.0
## How sure a danger has to be before the drums begin, and how long it stays quiet before they stop.
const ALARM := 0.45
const RELIEF_SECONDS := 9.0
const SILENT_DB := -60.0
const LAST_ROUND_MSEC := 50

## Set by the game, several times a second.
var hour: float = 12.0
var biome: StringName = &""
var is_by_water: bool = false
## 0 outside, 1 deep in a cave.
var depth: float = 0.0
## 0 nothing, 0.5 a hunter is about, 1 it attacks.
var threat: float = 0.0
## Asleep, dead, or on the way across the map.
var is_hushed: bool = false

## Always this piece, whatever the hour: for the main menu.
var only: StringName = &""

var playing: StringName = &""
var is_alarmed: bool = false

var _piece := AudioStreamPlayer.new()
var _low := AudioStreamPlayer.new()
var _high := AudioStreamPlayer.new()
var _pause: float = FIRST_PAUSE
var _relief: float = 0.0
var _leaving: bool = false
var _last_dawn: bool = false


func _ready() -> void:
	if only != &"":
		_pause = 0.6
	process_mode = Node.PROCESS_MODE_ALWAYS
	for player: AudioStreamPlayer in [_piece, _low, _high]:
		player.bus = &"Music"
		add_child(player)
	_piece.finished.connect(_on_finished)
	for pair: Array in [[_low, "danger_low"], [_high, "danger_high"]]:
		# The two go round together.
		var stream := (load("%s/%s.ogg" % [FOLDER, pair[1]]) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		stream.loop = true
		(pair[0] as AudioStreamPlayer).stream = stream
		(pair[0] as AudioStreamPlayer).volume_db = SILENT_DB


## The mixer lets go of a piece one round after it was stopped. Quitting in the middle of one
## would leave it behind.
func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_piece, _low, _high]:
		player.stop()
	OS.delay_msec(LAST_ROUND_MSEC)


## The piece that belongs to a moment, or nothing.
static func fitting(at_hour: float, in_biome: StringName, by_water: bool, cave_depth: float) -> StringName:
	if cave_depth > 0.5:
		return &"cave"
	var light := DayNight.daylight(at_hour)
	if light < 0.2:
		return &"night"
	if at_hour > 12.0 and at_hour > DayNight.SUNSET - 2.2:
		return &"evening"
	if in_biome in [&"mountains", &"snow"]:
		return &"heights"
	return &"shore" if by_water else &"forest"


func play(piece: StringName, from_db: float = 0.0) -> void:
	playing = piece
	_leaving = false
	_piece.stream = load("%s/%s.ogg" % [FOLDER, piece]) as AudioStream
	_piece.volume_db = from_db
	_piece.play()


## Lets the piece that plays die away.
func leave() -> void:
	_leaving = true


func _process(delta: float) -> void:
	_watch_danger(delta)
	if _leaving and playing != &"":
		_piece.volume_db -= -SILENT_DB / FADE * delta * (0.4 if _piece.volume_db > -12.0 else 1.0)
		if _piece.volume_db <= SILENT_DB:
			_piece.stop()
			_on_finished()
	if is_hushed or is_alarmed:
		if playing != &"" and playing != &"dawn":
			leave()
		return
	var wanted := fitting(hour, biome, is_by_water, depth) if only == &"" else only
	# Day pieces may play to the end wherever the player walks. Only a cave or the night cuts them short.
	if playing != &"" and not _leaving and playing != wanted and (playing == &"cave" or wanted == &"cave" or (wanted == &"night" and playing not in [&"evening", &"title"])):
		leave()
		_pause = 3.0
	var is_dawn := hour > DayNight.SUNRISE - 0.2 and hour < DayNight.SUNRISE + 0.8
	if is_dawn and not _last_dawn and depth < 0.5 and playing == &"" and only == &"":
		play(&"dawn")
	_last_dawn = is_dawn
	if playing == &"":
		_pause -= delta
		if _pause <= 0.0:
			play(wanted)


func _watch_danger(delta: float) -> void:
	var is_near := threat >= ALARM and not is_hushed
	_relief = RELIEF_SECONDS if is_near else _relief - delta
	if is_near and not is_alarmed:
		is_alarmed = true
		_low.play()
		_high.play()
		alarmed.emit()
	elif is_alarmed and (_relief <= 0.0 or is_hushed):
		is_alarmed = false
		_pause = maxf(_pause, randf_range(25.0, 60.0))
	_swell(_low, 0.0 if is_alarmed else SILENT_DB, delta, 2.0)
	_swell(_high, -1.0 if is_alarmed and threat > 0.8 else SILENT_DB, delta, 1.2)
	if not is_alarmed and _low.playing and _low.volume_db <= SILENT_DB + 1.0:
		_low.stop()
		_high.stop()


## Louder or softer by its strength, not by decibels, which would jump out of the silence.
static func _swell(player: AudioStreamPlayer, to_db: float, delta: float, seconds: float) -> void:
	var now := db_to_linear(player.volume_db)
	player.volume_db = maxf(linear_to_db(move_toward(now, db_to_linear(to_db), delta / seconds)), SILENT_DB)


func _on_finished() -> void:
	playing = &""
	_leaving = false
	_pause = _pause if _pause > 0.0 and _pause < 4.0 else randf_range(PAUSE.x, PAUSE.y)
