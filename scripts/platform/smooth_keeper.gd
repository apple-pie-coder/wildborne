class_name SmoothKeeper
extends Node
## Draws the world with fewer pixels when the device cannot keep up, and with more again when
## it can. The interface always keeps its full sharpness.

const LEAST_SCALE := 0.5
const STEP := 0.05
## How long is looked at before anything changes.
const LOOK_SECONDS := 1.5
## This much slower than wanted is too slow, this close to it leaves room.
const TOO_SLOW := 1.22
const IN_TIME := 1.06
## How long all has to go well before more is tried. Doubles whenever that was too much.
const PATIENCE := 12.0
const MOST_PATIENCE := 200.0
const USUAL_RATE := 60.0

## 1 is what the player chose in the settings.
var share: float = 1.0

var _seconds: float = 0.0
var _frames: int = 0
var _calm_seconds: float = 0.0
var _patience: float = PATIENCE
var _has_just_raised: bool = false


func _ready() -> void:
	Settings.changed.connect(begin)
	begin()


## Everything anew, for example after other settings were chosen.
func begin() -> void:
	share = 1.0
	_seconds = 0.0
	_frames = 0
	_calm_seconds = 0.0
	_patience = PATIENCE
	_has_just_raised = false
	_apply()


func _process(delta: float) -> void:
	if Settings.read(&"keep_smooth"):
		feel(delta, wanted_seconds())


## Seconds that a frame may take: as the settings limit it, or as often as the screen shows one.
static func wanted_seconds() -> float:
	var rate := float(Engine.max_fps)
	var screen := DisplayServer.screen_get_refresh_rate()
	if screen > 1.0:
		rate = minf(rate, screen) if rate > 0.0 else minf(screen, USUAL_RATE)
	return 1.0 / (rate if rate > 0.0 else USUAL_RATE)


func feel(delta: float, wanted: float) -> void:
	# A single long moment is loading, not drawing.
	if delta > 0.4:
		return
	_seconds += delta
	_frames += 1
	if _seconds < LOOK_SECONDS:
		return
	var slowness := _seconds / _frames / wanted
	_calm_seconds = _calm_seconds + _seconds if slowness < IN_TIME else 0.0
	_seconds = 0.0
	_frames = 0
	if slowness > TOO_SLOW:
		if _has_just_raised:
			_patience = minf(_patience * 2.0, MOST_PATIENCE)
		_has_just_raised = false
		_change(-STEP * (3.0 if slowness > 1.8 else 1.0))
	elif share < 1.0 and _calm_seconds >= _patience:
		_calm_seconds = 0.0
		_has_just_raised = true
		_change(STEP)
	elif _calm_seconds > LOOK_SECONDS * 2.0:
		_has_just_raised = false


func _change(by: float) -> void:
	var usual: float = Settings.read(&"render_scale")
	share = clampf(share + by, minf(LEAST_SCALE / usual, 1.0), 1.0)
	_apply()


func _apply() -> void:
	if is_inside_tree():
		get_viewport().scaling_3d_scale = clampf(float(Settings.read(&"render_scale")) * share, LEAST_SCALE, 1.0)
