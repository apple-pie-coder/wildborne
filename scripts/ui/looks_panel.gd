class_name LooksPanel
extends PanelContainer
## Where somebody chooses who they are. The one on the left is alive and follows every choice.

signal closed

const PREVIEW := Vector2(400.0, 590.0)
const HEADING_WIDTH := 130.0
const CHOICE_WIDTH := 412.0
const CHIP := Vector2(44.0, 38.0)
## Colours to choose from by eye. Hair has its own in Figure.
const SKIN_CHIPS: Dictionary[StringName, Color] = {
	&"fair": Color("e8bfa3"), &"light": Color("d9a583"), &"golden": Color("c88f62"), &"olive": Color("a9764c"), &"brown": Color("7a4e32"), &"dark": Color("4c3022"),
}
const EYE_CHIPS: Dictionary[StringName, Color] = {
	&"brown": Color("5a3a22"), &"amber": Color("a8702c"), &"green": Color("5f7d4a"), &"blue": Color("5b85a8"), &"grey": Color("8b959a"),
}
## These are looked at from close by, the others from further away.
const OF_THE_HEAD: Array[StringName] = [&"face", &"age", &"skin", &"hair", &"hair_colour", &"beard", &"eyes"]
## Metres from the camera, and how high it looks, for the whole body.
const FAR := 4.5
const NEAR := 1.35
const MIDDLE := 0.90
## Seconds that a turn by hand stays.
const HOLDS := 5.0
## What somebody most likely wants who changes the body and never chose any hair.
const USUAL_HAIR: Dictionary[StringName, StringName] = {&"man": &"short02", &"woman": &"ponytail01"}

var looks := Looks.new()

var _before := Looks.new()
var _choices: Dictionary[StringName, Control] = {}
var _view := SubViewport.new()
var _stage := Node3D.new()
var _camera := Camera3D.new()
var _figure: Figure
var _voice := AudioStreamPlayer.new()
var _closeness: float = 0.0
var _wants_close: bool = true
var _yaw: float = 0.25
var _held: float = 0.0
var _time: float = 0.0
var _done: Button
var _undo: Button
var _dice := RandomNumberGenerator.new()


func _ready() -> void:
	theme = WildTheme.build()
	_dice.randomize()
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 26)
	add_child(halves)
	halves.add_child(_build_preview())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	halves.add_child(column)
	column.add_child(WildTheme.heading("Your survivor"))
	for what in Looks.CHOICES:
		var row := HBoxContainer.new()
		var title := WildTheme.label(Looks.HEADINGS[what], 20, WildTheme.MUTED)
		title.custom_minimum_size.x = HEADING_WIDTH
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(title)
		var choice := _make_choice(what)
		choice.custom_minimum_size.x = CHOICE_WIDTH
		_choices[what] = choice
		row.add_child(choice)
		column.add_child(row)
	var room := Control.new()
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(room)
	var below := HBoxContainer.new()
	column.add_child(below)
	below.add_child(WildTheme.button("Surprise me", func() -> void: _become(Looks.anybody(_dice), &"face")))
	_undo = WildTheme.button("As before", func() -> void: _become(_before, &"face"))
	below.add_child(_undo)
	_done = WildTheme.button("Done", func() -> void: closed.emit())
	column.add_child(_done)
	_voice.bus = &"Voice"
	add_child(_voice)
	visibility_changed.connect(_on_visibility_changed)


func open(chosen: Looks) -> void:
	_before = chosen.copy()
	looks = chosen.copy()
	_wants_close = true
	_closeness = 1.0
	_held = 0.0
	visible = true
	_show()
	((_choices[&"body"] as Stepper).value).grab_focus.call_deferred()


func has_changed() -> bool:
	return not looks.is_same_as(_before)


## Changes one thing and shows it.
func choose(what: StringName, wanted: StringName) -> void:
	var next := looks.copy()
	next.set(what, wanted)
	if what == &"body" and looks.hair == USUAL_HAIR.get(looks.body, &""):
		next.hair = USUAL_HAIR[wanted]
	_become(next, what)
	if what in [&"voice", &"body"]:
		_hear()


func _become(wanted: Looks, what: StringName) -> void:
	looks = wanted.copy()
	_wants_close = what in OF_THE_HEAD
	_show()


func _show() -> void:
	for what in Looks.CHOICES:
		var chosen: StringName = looks.get(what)
		var stepper := _choices[what] as Stepper
		if stepper != null:
			stepper.show_choice(chosen)
			continue
		for chip: Chip in _choices[what].get_children():
			chip.show_chosen(chip.id == chosen)
	_undo.disabled = not has_changed()
	if _figure != null:
		_figure.queue_free()
	_figure = Figure.of(looks)
	_stage.add_child(_figure)
	_figure.player.play(&"idle")
	_figure.player.seek(fmod(_time, 10.0), true)


## Nobody has to be in memory whom nobody sees.
func _on_visibility_changed() -> void:
	if not is_visible_in_tree() and _figure != null:
		_figure.queue_free()
		_figure = null
		_voice.stop()


func _hear() -> void:
	if looks.voice == &"":
		_voice.stop()
		return
	var sounds := Sounds.variants(StringName(looks.body + "_effort"))
	if not sounds.is_empty():
		_voice.stream = sounds.pick_random()
		_voice.pitch_scale = Voice.PITCHES[looks.voice]
		_voice.play()


func _process(delta: float) -> void:
	if _figure == null:
		return
	_time += delta
	_held = maxf(_held - delta, 0.0)
	if _held <= 0.0:
		_yaw = lerp_angle(_yaw, sin(_time * 0.55) * 0.75, 1.0 - exp(-1.6 * delta))
	_figure.rotation.y = _yaw
	_figure.strain = 0.8 if _voice.playing else 0.0
	_closeness = move_toward(_closeness, 1.0 if _wants_close else 0.0, delta * 2.4)
	var share := smoothstep(0.0, 1.0, _closeness)
	var eyes := _figure.skeleton.get_bone_global_pose(_figure.skeleton.find_bone("Head")) * _figure.between_eyes()
	var height := lerpf(MIDDLE, eyes.y - 0.085, share)
	_camera.position = Vector3(0.0, height + lerpf(0.15, 0.02, share), lerpf(FAR, NEAR, share))
	_camera.look_at(Vector3(0.0, height, 0.0))


func _build_preview() -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", WildTheme.box(Color(0.15, 0.17, 0.155, 0.9), 8, WildTheme.LINE, 0))
	var window := SubViewportContainer.new()
	window.stretch = true
	window.custom_minimum_size = PREVIEW
	window.mouse_default_cursor_shape = Control.CURSOR_HSIZE
	window.gui_input.connect(_on_dragged)
	window.accessibility_name = "The survivor. Drag to turn"
	frame.add_child(window)
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.handle_input_locally = false
	window.add_child(_view)
	_view.add_child(_stage)
	_camera.fov = 25.0
	_stage.add_child(_camera)
	var surroundings := WorldEnvironment.new()
	surroundings.environment = Environment.new()
	surroundings.environment.background_mode = Environment.BG_COLOR
	surroundings.environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	surroundings.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	surroundings.environment.ambient_light_color = Color(0.72, 0.78, 0.82)
	surroundings.environment.ambient_light_energy = 0.75
	surroundings.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	_stage.add_child(surroundings)
	_add_light(Vector3(-32.0, 38.0, 0.0), Color(1.0, 0.93, 0.82), 1.35, true)
	_add_light(Vector3(-12.0, -150.0, 0.0), Color(0.75, 0.86, 1.0), 1.1, false)
	var ground := MeshInstance3D.new()
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * 1.7
	disc.orientation = PlaneMesh.FACE_Y
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var round_one := GradientTexture2D.new()
	round_one.gradient = Gradient.new()
	round_one.gradient.colors = PackedColorArray([Color(0.0, 0.0, 0.0, 0.55), Color(0.0, 0.0, 0.0, 0.0)])
	round_one.fill = GradientTexture2D.FILL_RADIAL
	round_one.fill_from = Vector2(0.5, 0.5)
	round_one.fill_to = Vector2(1.0, 0.5)
	shade.albedo_texture = round_one
	disc.material = shade
	ground.mesh = disc
	_stage.add_child(ground)
	return frame


func _add_light(turned: Vector3, colour: Color, energy: float, casts: bool) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = turned
	light.light_color = colour
	light.light_energy = energy
	light.shadow_enabled = casts
	light.directional_shadow_max_distance = 8.0
	light.shadow_blur = 2.0
	_stage.add_child(light)


func _on_dragged(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_yaw += motion.relative.x * 0.012
		_held = HOLDS
	var press := event as InputEventMouseButton
	if press != null and press.pressed and press.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_wants_close = press.button_index == MOUSE_BUTTON_WHEEL_UP


func _make_choice(what: StringName) -> Control:
	var colours: Dictionary[StringName, Color] = {}
	match what:
		&"skin":
			colours = SKIN_CHIPS
		&"hair_colour":
			colours = Figure.HAIR_TINTS
		&"eyes":
			colours = EYE_CHIPS
		_:
			var stepper := Stepper.new(Looks.HEADINGS[what], Looks.CHOICES[what])
			stepper.chosen.connect(func(wanted: StringName) -> void: choose(what, wanted))
			return stepper
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 8)
	for id: StringName in Looks.CHOICES[what]:
		var chip := Chip.new(id, "%s: %s" % [Looks.HEADINGS[what], Looks.CHOICES[what][id]], colours[id])
		chip.pressed.connect(func() -> void: choose(what, chip.id))
		chips.add_child(chip)
	return chips


## One of several, with an arrow to each side. Left and right change it, and so does a press.
class Stepper:
	extends HBoxContainer

	signal chosen(id: StringName)

	var value := Button.new()
	var _choices: Dictionary
	var _at: int = 0


	func _init(title: String, choices: Dictionary) -> void:
		_choices = choices
		add_theme_constant_override("separation", 4)
		add_child(_arrow("‹", -1, title))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.accessibility_name = title
		value.pressed.connect(func() -> void: _step(1))
		value.gui_input.connect(func(event: InputEvent) -> void:
			var way := int(event.is_action_pressed(&"ui_right", true)) - int(event.is_action_pressed(&"ui_left", true))
			if way != 0:
				value.accept_event()
				_step(way))
		add_child(value)
		add_child(_arrow("›", 1, title))


	func show_choice(id: StringName) -> void:
		_at = _choices.keys().find(id)
		value.text = _choices[id]


	func _step(way: int) -> void:
		Sounds.play_flat(&"ui_move")
		_at = posmod(_at + way, _choices.size())
		chosen.emit(_choices.keys()[_at])


	func _arrow(text: String, way: int, title: String) -> Button:
		var arrow := Button.new()
		arrow.text = text
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.custom_minimum_size = Vector2(46.0, 0.0)
		arrow.alignment = HORIZONTAL_ALIGNMENT_CENTER
		arrow.accessibility_name = "%s: %s" % [title, "next" if way > 0 else "the one before"]
		arrow.pressed.connect(func() -> void: _step(way))
		return arrow


## A colour to pick. The chosen one has a bright frame and a dot.
class Chip:
	extends Button

	var id: StringName
	var _colour: Color


	func _init(p_id: StringName, title: String, colour: Color) -> void:
		id = p_id
		_colour = colour
		custom_minimum_size = CHIP
		accessibility_name = title
		tooltip_text = title.get_slice(": ", 1)
		pressed.connect(func() -> void: Sounds.play_flat(&"ui_move"))
		var ring := WildTheme.box(Color.TRANSPARENT, 11, WildTheme.EMBER, 4, -1.0, 3)
		ring.set_expand_margin_all(5.0)
		add_theme_stylebox_override("focus", ring)
		show_chosen(false)


	func show_chosen(is_chosen: bool) -> void:
		for state: String in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			var line := WildTheme.TEXT if is_chosen else (WildTheme.MUTED if state == "hover" else Color(0.0, 0.0, 0.0, 0.5))
			add_theme_stylebox_override(state, WildTheme.box(_colour, 8, line, 4, -1.0, 3 if is_chosen else 1))
		text = "•" if is_chosen else ""
		var mark := Color.BLACK if _colour.get_luminance() > 0.35 else Color.WHITE
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(state, mark)
