class_name TouchControls
extends Control
## Play with fingers: a stick under one thumb, the view under the other, and buttons that
## appear when there is something to do with them. They press the same actions as keys do,
## so nothing else in the game has to know about fingers.

const STICK := &"stick"
const LOOK := &"look"
const MOUSE := -7
## Turn of the view per unit of the picture.
const LOOK_SPEED := 0.0056
const STICK_RADIUS := 84.0
## Pushed this far out one sprints, and beyond FOLLOWS the whole stick comes along.
const RUNS_AT := 1.3
const FOLLOWS := 1.75
const TREMBLE := 0.08
## Letting go up here walks on without a finger.
const WALK_ON := Vector2(0.0, -2.35)
## The part of the picture that belongs to the stick.
const STICK_SHARE := 0.42
## Fingers are not exact.
const GENEROUS := 1.18
## Middle and radius of every button. Those of the thumb count from the lower corner on its
## side, the small ones from the upper corner.
const PLACES: Dictionary[StringName, Vector3] = {
	&"interact": Vector3(-104, -108, 56), &"use_item": Vector3(-232, -78, 48), &"jump": Vector3(-84, -240, 40), &"crouch": Vector3(-198, -194, 38), &"guard": Vector3(-322, -122, 40),
	&"take_down": Vector3(-318, -200, 36), &"turn_part": Vector3(-292, -268, 36), &"build_menu": Vector3(-196, -292, 36),
	&"pause": Vector3(-46, 46, 28), &"inventory": Vector3(-112, 46, 28), &"crafting": Vector3(-178, 46, 28), &"map": Vector3(-244, 46, 28),
}
const AT_TOP: Array[StringName] = [&"pause", &"inventory", &"crafting", &"map"]
## These open something. They work when the finger leaves, so that it does not lie on the new screen.
const OPENS: Array[StringName] = [&"pause", &"inventory", &"crafting", &"map", &"build_menu"]
## What two of the buttons do in the water.
const RISE := preload("res://assets/ui/touch/rise.svg")
const DIVE := preload("res://assets/ui/touch/dive.svg")
const ICONS: Dictionary[StringName, Texture2D] = {
	&"interact": preload("res://assets/ui/touch/hand.svg"), &"use_item": preload("res://assets/ui/touch/use.svg"), &"jump": preload("res://assets/ui/touch/jump.svg"),
	&"crouch": preload("res://assets/ui/touch/crouch.svg"), &"take_down": preload("res://assets/ui/touch/apart.svg"), &"turn_part": preload("res://assets/ui/touch/turn.svg"),
	&"guard": preload("res://assets/ui/touch/guard.svg"),
	&"build_menu": preload("res://assets/ui/touch/build.svg"), &"pause": preload("res://assets/ui/touch/menu.svg"), &"inventory": preload("res://assets/ui/touch/pack.svg"),
	&"crafting": preload("res://assets/ui/touch/craft.svg"), &"map": preload("res://assets/ui/touch/map.svg"),
}
const GO_ON := preload("res://assets/ui/touch/walk_on.svg")

## One thumb steers and the other blocks. The guard stays up this long after it is let go, so that
## the same thumb can step aside or strike.
const GUARD_STAYS := 0.6

## Other things in the picture that can be tapped, and what that does.
var tappable: Dictionary[Control, Callable] = {}
## While buttons are being moved about, all of them show and nothing is pressed.
var is_arranging: bool = false

var _player: Player
## What each finger is doing: STICK, LOOK, an action, or nothing that counts.
var _fingers: Dictionary[int, StringName] = {}
var _stick_from := Vector2.ZERO
var _stick_at := Vector2.ZERO
var _shown: Array[StringName] = []
var _seen: Array = []
var _held: Array[StringName] = []
## Seconds the guard still stays up after the thumb has left its button.
var _guard_left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(player: Player) -> void:
	_player = player


## Whether fingers are what this player plays with. Automatic follows the last thing used.
static func is_wanted() -> bool:
	return InputActions.by_touch or int(Settings.read(&"touch")) == InputActions.Touch.ON


func is_steering() -> bool:
	return _fingers.values().has(STICK)


## On a computer without a touch screen the mouse can play the finger.
static func uses_mouse() -> bool:
	return int(Settings.read(&"touch")) == InputActions.Touch.ON and not OS.has_feature("mobile")


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree() or what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		let_go()


func _process(delta: float) -> void:
	if _player == null or not is_visible_in_tree():
		return
	if _guard_left > 0.0:
		_guard_left -= delta
		if _guard_left <= 0.0:
			Input.action_release(&"guard")
	_shown = _wanted_buttons()
	for finger in _fingers.keys():
		# A button that is gone cannot be held any longer.
		if ICONS.has(_fingers[finger]) and _fingers[finger] not in _shown:
			_release(finger)
	var is_swimming := _player.mode == PlayerMovement.Mode.SWIMMING
	var state := [is_swimming, _shown, _held.duplicate(), _stick_at, _stick_from, _player.actions.target != null, _player.is_crouching, _held_picture(), size]
	if state != _seen:
		_seen = state
		queue_redraw()


func _wanted_buttons() -> Array[StringName]:
	if is_arranging:
		return PLACES.keys()
	var wanted: Array[StringName] = [&"interact", &"jump", &"crouch", &"pause", &"inventory", &"crafting", &"map"]
	if _player.held_stack() != null or _player.sites.is_choosing():
		wanted.append(&"use_item")
	if _player.guard.has_shield() or _player.guard.is_needed():
		wanted.append(&"guard")
	var builder := _player.builder
	if builder.removal != null and not builder.is_removing and not builder.removal.is_under_foot or _player.sites.is_choosing():
		wanted.append(&"take_down")
	if builder.plan != null or builder.is_removing:
		wanted.append(&"build_menu")
	if builder.plan != null or _player.digger.plan != null or _player.sites.can_turn():
		wanted.append(&"turn_part")
	return wanted


func _input(event: InputEvent) -> void:
	if _player == null or is_arranging or not is_visible_in_tree():
		return
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch != null:
		if touch.pressed:
			_press(touch.index, touch.position)
		else:
			_release(touch.index, true)
	elif drag != null:
		_drag(drag.index, drag.position, drag.relative)
	elif uses_mouse() and event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var click := event as InputEventMouseButton
		if click.pressed:
			_press(MOUSE, click.position)
		else:
			_release(MOUSE, true)
	elif uses_mouse() and event is InputEventMouseMotion:
		_drag(MOUSE, (event as InputEventMouseMotion).position, (event as InputEventMouseMotion).relative)
	else:
		return
	queue_redraw()
	get_viewport().set_input_as_handled()


func _press(finger: int, at: Vector2) -> void:
	_release(finger)
	var button := button_at(at)
	if button != &"":
		_fingers[finger] = button
		_held.append(button)
		if button == &"guard" and _guard_left > 0.0:
			_guard_left = 0.0
			Input.action_release(button)
		if button not in OPENS:
			Input.action_press(button)
		return
	for thing in tappable:
		if thing.is_visible_in_tree() and thing.get_global_rect().grow(4.0).has_point(at):
			_fingers[finger] = &""
			tappable[thing].call()
			return
	var share := at.x / size.x
	if (1.0 - share if _is_left_handed() else share) < STICK_SHARE and not _fingers.values().has(STICK):
		_fingers[finger] = STICK
		_stick_from = at
		_stick_at = at
	else:
		_fingers[finger] = LOOK


func _drag(finger: int, at: Vector2, by: Vector2) -> void:
	var role: StringName = _fingers.get(finger, &"")
	if role == STICK:
		_stick_at = at
		var out := (at - _stick_from) / STICK_RADIUS
		if out.length() > FOLLOWS and not _is_walk_on(at):
			_stick_from = at - out.normalized() * FOLLOWS * STICK_RADIUS
		_push(out)
	elif role == LOOK or (role != &"" and role not in OPENS):
		# The thumb on a button still turns the view: that is how one aims.
		_player.camera_rig.look(by * LOOK_SPEED)


func _release(finger: int, is_lifted: bool = false) -> void:
	if not _fingers.has(finger):
		return
	var role := _fingers[finger]
	_fingers.erase(finger)
	_held.erase(role)
	if role == STICK:
		var goes_on := is_lifted and _is_walk_on(_stick_at)
		_push(Vector2.ZERO)
		if goes_on:
			_player.input.walks_on = true
	elif role in OPENS:
		if is_lifted:
			tap(role)
	elif role == &"guard" and is_lifted:
		_guard_left = GUARD_STAYS
	elif ICONS.has(role):
		Input.action_release(role)


## Lets go of everything, for example because a screen opened.
func let_go() -> void:
	for finger: int in _fingers.keys():
		_release(finger)
	if _guard_left > 0.0:
		_guard_left = 0.0
		Input.action_release(&"guard")
	queue_redraw()


## A press and nothing more, as an event for the screens.
static func tap(action: StringName) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)


func _is_walk_on(at: Vector2) -> bool:
	return ((at - _stick_from) / STICK_RADIUS).distance_to(WALK_ON) < 0.75


## `out` is where the thumb is, in radii of the stick.
func _push(out: Vector2) -> void:
	var move := out.limit_length()
	# A thumb trembles less than a worn stick, so the dead middle of one is stepped over.
	if move.length() > TREMBLE:
		move = move.normalized() * lerpf(InputActions.DEADZONE, 1.0, move.length())
	else:
		move = Vector2.ZERO
	for pair: Array in [[&"move_right", move.x], [&"move_left", -move.x], [&"move_back", move.y], [&"move_forward", -move.y]]:
		if pair[1] > 0.0:
			Input.action_press(pair[0], pair[1])
		else:
			Input.action_release(pair[0])
	if out.length() > RUNS_AT:
		Input.action_press(&"sprint")
	else:
		Input.action_release(&"sprint")


func button_at(at: Vector2) -> StringName:
	var best: StringName = &""
	var nearest := 1.0
	for button in _shown:
		var place := place_of(button)
		var gap := at.distance_to(Vector2(place.x, place.y)) / (place.z * GENEROUS)
		if gap < nearest:
			nearest = gap
			best = button
	return best


static func _is_left_handed() -> bool:
	return Settings.read(&"touch_mirrored")


## Middle and radius of a button in the picture.
func place_of(button: StringName) -> Vector3:
	var usual := PLACES[button]
	var scaled: float = Settings.read(&"touch_size")
	var moved: Vector2 = (Settings.read(&"touch_places") as Dictionary).get(String(button), Vector2.ZERO)
	var room := safe_room()
	var from := Vector2(room.end.x, room.position.y if button in AT_TOP else room.end.y)
	var at := from + Vector2(usual.x, usual.y) * scaled
	if _is_left_handed():
		at.x = room.position.x + room.end.x - at.x
	at += moved
	var radius := usual.z * scaled
	return Vector3(clampf(at.x, room.position.x + radius, room.end.x - radius), clampf(at.y, room.position.y + radius, room.end.y - radius), radius)


## The picture without rounded corners and holes for cameras.
func safe_room() -> Rect2:
	return safe_part(size)


static func safe_part(size: Vector2) -> Rect2:
	var whole := Rect2(Vector2.ZERO, size)
	if not OS.has_feature("mobile"):
		return whole
	var window := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if window.x <= 0.0 or window.y <= 0.0 or not safe.has_area():
		return whole
	var share := size / window
	return whole.intersection(Rect2(safe.position * share, safe.size * share))


func _held_picture() -> Texture2D:
	if _player == null:
		return null
	if _player.sites.is_choosing():
		return Session.recipes.picture_item(_player.sites.recipe).icon
	var stack := _player.held_stack()
	return stack.item.icon if stack != null else null


func _draw() -> void:
	var strength: float = Settings.read(&"touch_strength")
	if _fingers.values().has(STICK):
		_draw_stick(strength)
	for button in (_shown if not is_arranging else PLACES.keys()):
		var place := place_of(button)
		var at := Vector2(place.x, place.y)
		var is_down := button in _held
		var is_on := button == &"crouch" and _player != null and _player.is_crouching
		var is_useful := button != &"interact" or is_arranging or _player.actions.target != null
		var ink := WildTheme.EMBER if is_down or is_on else WildTheme.TEXT
		draw_circle(at, place.z, Color(0.03, 0.04, 0.03, (0.62 if is_down else 0.42) * strength), true, -1.0, true)
		draw_circle(at, place.z - 1.0, Color(WildTheme.EMBER if button == &"interact" and is_useful else ink, (0.85 if is_useful else 0.3) * strength), false, 2.0, true)
		var icon := ICONS[button]
		if _player != null and not is_arranging and _player.mode == PlayerMovement.Mode.SWIMMING:
			icon = {&"jump": RISE, &"crouch": DIVE}.get(button, icon)
		var side := place.z * 1.12
		if button == &"use_item" and _held_picture() != null:
			icon = _held_picture()
			side = place.z * 1.3
			ink = Color.WHITE
		draw_texture_rect(icon, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), false, Color(ink, (1.0 if is_useful else 0.45) * minf(strength * 1.25, 1.0)))


func _draw_stick(strength: float) -> void:
	var out := (_stick_at - _stick_from) / STICK_RADIUS
	var runs := out.length() > RUNS_AT
	draw_circle(_stick_from, STICK_RADIUS, Color(0.03, 0.04, 0.03, 0.35 * strength), true, -1.0, true)
	draw_circle(_stick_from, STICK_RADIUS, Color(WildTheme.EMBER if runs else WildTheme.TEXT, 0.6 * strength), false, 2.0, true)
	draw_circle(_stick_from + out.limit_length() * STICK_RADIUS, STICK_RADIUS * 0.42, Color(WildTheme.EMBER if runs else WildTheme.TEXT, 0.75 * strength), true, -1.0, true)
	var goal := _stick_from + WALK_ON * STICK_RADIUS
	if out.y < -0.5 and goal.y > 0.0:
		var is_there := _is_walk_on(_stick_at)
		draw_circle(goal, 26.0, Color(WildTheme.EMBER if is_there else WildTheme.TEXT, 0.7 * strength), false, 2.0, true)
		draw_set_transform(goal, -PI * 0.5)
		draw_texture_rect(GO_ON, Rect2(-15, -15, 30, 30), false, Color(WildTheme.EMBER if is_there else WildTheme.TEXT, 0.9 * strength))
		draw_set_transform(Vector2.ZERO)
