class_name WildTheme
extends RefCounted
## Colours, fonts and small building blocks shared by every screen.

const TEXT := Color("ece5d3")
const MUTED := Color("a9a792")
const EMBER := Color("e0954a")
const MOSS := Color("8aa36b")
const DANGER := Color("d2604a")
const WATER := Color("7fb3c8")
const PANEL := Color(0.055, 0.066, 0.055, 0.90)
const LINE := Color(0.93, 0.90, 0.80, 0.14)

const HEADING_FONT := preload("res://assets/fonts/Marcellus-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/body.tres")
const BOLD_FONT := preload("res://assets/fonts/body_bold.tres")

const TEXT_SIZE := 22
## The choices for bigger text.
const TEXT_SCALES: Array[float] = [1.0, 1.15, 1.3]
## Remembers the size a text was made with, before the player's choice.
const BASE_SIZE := &"base_font_size"
## Quiet colours that become brighter with strong contrast.
const BRIGHTER: Dictionary[Color, Color] = {MUTED: Color("e2dfcc"), TEXT: Color("fffdf5")}

static var _theme: Theme
static var _text_scale: float = 1.0
static var _is_strong: bool = false


## Takes over the player's choices for text and contrast, in everything that is on screen.
static func adopt_settings(root: Node) -> void:
	var wanted: float = TEXT_SCALES[clampi(Settings.read(&"text_size"), 0, TEXT_SCALES.size() - 1)]
	var strong: bool = Settings.read(&"strong_contrast")
	if is_equal_approx(wanted, _text_scale) and strong == _is_strong:
		return
	_text_scale = wanted
	_is_strong = strong
	var theme := build()
	theme.default_font_size = roundi(TEXT_SIZE * _text_scale)
	theme.set_color("font_color", "Label", shown(TEXT))
	_paint_panels(theme)
	_adapt(root)


static func _paint_panels(theme: Theme) -> void:
	theme.set_stylebox("panel", "PanelContainer", box(Color(PANEL, 1.0) if _is_strong else PANEL, 6, Color(TEXT, 0.55) if _is_strong else LINE, 28))
	theme.set_stylebox("focus", "Button", box(Color(EMBER, 0.12), 4, EMBER, 12, 20, 3 if _is_strong else 1))
	theme.set_stylebox("focus", "OptionButton", box(Color(EMBER, 0.12), 4, EMBER, 12, 20, 3 if _is_strong else 1))


static func _adapt(node: Node) -> void:
	var control := node as Control
	if control != null and control.has_meta(BASE_SIZE):
		control.add_theme_font_size_override("font_size", scaled(control.get_meta(BASE_SIZE)))
	var text := node as Label
	if text != null:
		for quiet in BRIGHTER:
			var now := text.get_theme_color("font_color")
			for state: Color in [quiet, BRIGHTER[quiet]]:
				if Color(now, 1.0).is_equal_approx(state):
					text.add_theme_color_override("font_color", Color(shown(quiet), now.a))
	for child in node.get_children(true):
		_adapt(child)


## Another size than usual for a button or a field, which follows the player's choice.
static func resize_text(target: Control, size: int) -> void:
	target.set_meta(BASE_SIZE, size)
	target.add_theme_font_size_override("font_size", scaled(size))


## A size of text after the player's choice.
static func scaled(size: int) -> int:
	return roundi(size * _text_scale)


static func shown(colour: Color) -> Color:
	return BRIGHTER[colour] if _is_strong and BRIGHTER.has(colour) else colour


static func build() -> Theme:
	if _theme != null:
		return _theme
	var theme := Theme.new()
	theme.default_font = BODY_FONT
	theme.default_font_size = TEXT_SIZE
	theme.set_color("font_color", "Label", TEXT)
	theme.set_stylebox("panel", "PanelContainer", box(PANEL, 6, LINE, 28))
	for type: String in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, box(Color(1, 1, 1, 0.045), 4, LINE, 12, 20))
		theme.set_stylebox("hover", type, box(Color(1, 1, 1, 0.10), 4, Color(TEXT, 0.35), 12, 20))
		theme.set_stylebox("pressed", type, box(Color(EMBER, 0.30), 4, EMBER, 12, 20))
		theme.set_stylebox("disabled", type, box(Color(1, 1, 1, 0.015), 4, Color(LINE, 0.06), 12, 20))
		theme.set_stylebox("focus", type, box(Color(EMBER, 0.12), 4, EMBER, 12, 20))
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, Color.WHITE)
		theme.set_color("font_focus_color", type, Color.WHITE)
		theme.set_color("font_disabled_color", type, Color(MUTED, 0.45))
	theme.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.35), 4, LINE, 11, 14))
	theme.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0.35), 4, EMBER, 11, 14))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.6))
	theme.set_stylebox("panel", "PopupMenu", box(Color(0.07, 0.082, 0.068, 0.98), 4, LINE, 8))
	theme.set_stylebox("hover", "PopupMenu", box(Color(EMBER, 0.25), 3, Color.TRANSPARENT, 4))
	theme.set_stylebox("panel", "TooltipPanel", box(Color(0.05, 0.06, 0.05, 0.96), 4, LINE, 8, 12))
	theme.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.13), 3, Color.TRANSPARENT, 3))
	theme.set_stylebox("grabber_area", "HSlider", box(Color(EMBER, 0.85), 3, Color.TRANSPARENT, 3))
	theme.set_stylebox("grabber_area_highlight", "HSlider", box(EMBER, 3, Color.TRANSPARENT, 3))
	theme.set_stylebox("focus", "HSlider", box(Color(EMBER, 0.10), 4, Color(EMBER, 0.7), 6))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		theme.set_stylebox(state, "CheckButton", box(Color.TRANSPARENT, 4, Color.TRANSPARENT, 4))
	theme.set_stylebox("focus", "CheckButton", box(Color(EMBER, 0.10), 4, Color(EMBER, 0.7), 4))
	theme.set_icon("checked", "CheckButton", preload("res://assets/ui/toggle_on.svg"))
	theme.set_icon("unchecked", "CheckButton", preload("res://assets/ui/toggle_off.svg"))
	for part: String in ["scroll", "scroll_focus"]:
		theme.set_stylebox(part, "VScrollBar", box(Color(1, 1, 1, 0.05), 3, Color.TRANSPARENT, 3))
	theme.set_stylebox("grabber", "VScrollBar", box(Color(TEXT, 0.28), 3, Color.TRANSPARENT, 3))
	theme.set_stylebox("grabber_highlight", "VScrollBar", box(Color(TEXT, 0.45), 3, Color.TRANSPARENT, 3))
	theme.set_stylebox("grabber_pressed", "VScrollBar", box(EMBER, 3, Color.TRANSPARENT, 3))
	theme.set_stylebox("background", "ProgressBar", box(Color(1, 1, 1, 0.10), 3, Color.TRANSPARENT, 0))
	theme.set_stylebox("fill", "ProgressBar", box(EMBER, 3, Color.TRANSPARENT, 0))
	theme.set_constant("separation", "VBoxContainer", 12)
	theme.set_constant("separation", "HBoxContainer", 12)
	_theme = theme
	return theme


static func box(fill: Color, corner: int, line: Color, margin: float, side_margin: float = -1.0, border: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(corner)
	style.set_border_width_all(border if line.a > 0.0 else 0)
	style.border_color = line
	style.set_content_margin_all(margin)
	if side_margin >= 0.0:
		style.content_margin_left = side_margin
		style.content_margin_right = side_margin
	return style


static func label(text: String, size: int = 22, colour: Color = TEXT, font: Font = null) -> Label:
	var result := Label.new()
	result.text = text
	resize_text(result, size)
	result.add_theme_color_override("font_color", shown(colour))
	if font != null:
		result.add_theme_font_override("font", font)
	return result


static func heading(text: String, size: int = 38) -> Label:
	return label(text, size, TEXT, HEADING_FONT)


## Text over the open world needs a soft shadow to stay readable on snow or sky.
static func over_world(target: Label) -> Label:
	target.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	target.add_theme_constant_override("shadow_offset_x", 0)
	target.add_theme_constant_override("shadow_offset_y", 1)
	target.add_theme_constant_override("shadow_outline_size", 6)
	return target


## A key or button as it looks on the keyboard, for prompts and lists.
static func key_cap(text: String, size: int = 18) -> PanelContainer:
	var cap := PanelContainer.new()
	cap.add_theme_stylebox_override("panel", box(TEXT, 4, Color.TRANSPARENT, 1, 8))
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var word := label(text, size, Color("17140f"), BOLD_FONT)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.custom_minimum_size.x = size * 0.7
	cap.add_child(word)
	return cap


## A cap with a picture on it, for the buttons on the screen.
static func picture_cap(picture: Texture2D, title: String, size: int = 18) -> PanelContainer:
	var cap := key_cap("", size)
	cap.get_child(0).queue_free()
	var icon := TextureRect.new()
	icon.texture = picture
	icon.modulate = Color("17140f")
	icon.custom_minimum_size = Vector2.ONE * scaled(roundi(size * 1.5))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.accessibility_name = title
	cap.add_child(icon)
	return cap


static func button(text: String, action: Callable, wide: bool = true) -> Button:
	var result := Button.new()
	# Lists can then be pushed along with a finger that began on one of their buttons.
	result.mouse_filter = Control.MOUSE_FILTER_PASS
	result.text = text
	result.alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
	if wide:
		result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.pressed.connect(func() -> void:
		Sounds.play_flat(&"ui_accept")
		action.call())
	result.focus_entered.connect(func() -> void: Sounds.play_flat(&"ui_move", -6.0))
	return result
