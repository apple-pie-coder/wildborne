class_name NoticeCard
extends PanelContainer
## Says something that deserves more than a line: a place was found, a skill grew, or a new
## way to make things is known. One after the other.

const SECONDS := 5.5
const WIDE := 520.0
const MOST := 6

var _waiting: Array[Dictionary] = []
var _sign := TextureRect.new()
var _above := WildTheme.label("", 16, WildTheme.EMBER, WildTheme.BOLD_FONT)
var _title := WildTheme.heading("", 27)
var _text := WildTheme.label("", 18, WildTheme.MUTED)
var _tween: Tween
## Waits while something else fills the screen, so that nothing is missed.
var _is_held: bool = false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", WildTheme.box(Color(0.04, 0.05, 0.04, 0.84), 6, Color(WildTheme.EMBER, 0.45), 12, 18))
	custom_minimum_size.x = WIDE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	RecipeRow.show_picture(_sign, null, 52)
	_sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_sign)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = WIDE - 110.0
	for part: Control in [_above, _title, _text]:
		words.add_child(part)
	visible = false


## `tint` colours a white sign. Pictures of things keep their colours.
func say(above: String, title: String, text: String, picture: Texture2D, sound: StringName = &"", tint: Color = WildTheme.TEXT) -> void:
	if _waiting.size() < MOST:
		_waiting.append({"above": above, "title": title, "text": text, "picture": picture, "sound": sound, "tint": tint})
	if not visible and not _is_held:
		_show_next()


func hold(on: bool) -> void:
	if _is_held == on:
		return
	_is_held = on
	if _tween != null and _tween.is_valid():
		visible = not on
		if on:
			_tween.pause()
		else:
			_tween.play()
	elif not on:
		_show_next()


func is_waiting() -> bool:
	return visible or not _waiting.is_empty()


func _show_next() -> void:
	if _waiting.is_empty() or _is_held:
		visible = false
		return
	var next: Dictionary = _waiting.pop_front()
	_above.text = next["above"]
	_title.text = next["title"]
	_text.text = next["text"]
	_text.visible = not _text.text.is_empty()
	_sign.texture = next["picture"]
	_sign.modulate = next["tint"]
	visible = true
	reset_size()
	if next["sound"] != &"":
		Sounds.play_flat(next["sound"])
	modulate.a = 0.0
	if _tween != null:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.35)
	_tween.tween_interval(SECONDS if _waiting.is_empty() else SECONDS * 0.7)
	_tween.tween_property(self, "modulate:a", 0.0, 0.5)
	_tween.tween_callback(_show_next)
