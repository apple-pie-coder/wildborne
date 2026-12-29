class_name CreditsPanel
extends PanelContainer
## Who made what, and the licences that have to stay with the game.

signal closed

const SOURCES := "res://assets/credits.txt"
const FONTS: Dictionary[String, String] = {"Marcellus": "res://assets/fonts/Marcellus-OFL.txt", "Alegreya Sans": "res://assets/fonts/AlegreyaSans-OFL.txt"}
const STEP := 60

var _text := RichTextLabel.new()
var _back: Button


func _ready() -> void:
	theme = WildTheme.build()
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 760
	add_child(column)
	column.add_child(WildTheme.heading("Credits and licences"))
	_text.custom_minimum_size.y = 560
	_text.add_theme_font_override("normal_font", WildTheme.BODY_FONT)
	_text.add_theme_font_size_override("normal_font_size", WildTheme.scaled(19))
	_text.add_theme_color_override("default_color", WildTheme.TEXT)
	column.add_child(_text)
	_back = WildTheme.button("Back", func() -> void: closed.emit())
	column.add_child(_back)


func open() -> void:
	visible = true
	if _text.get_total_character_count() == 0:
		_fill()
	_text.scroll_to_line(0)
	_back.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var way := int(event.is_action_pressed(&"ui_down", true)) - int(event.is_action_pressed(&"ui_up", true))
	if way != 0:
		_text.get_v_scroll_bar().value += way * STEP
		get_viewport().set_input_as_handled()


func _fill() -> void:
	for line in FileAccess.get_file_as_string(SOURCES).strip_edges().split("\n"):
		if line.begins_with("# "):
			_title(line.trim_prefix("# "))
		elif not line.is_empty():
			_text.add_text(line + "\n\n")
	_title("Godot Engine")
	_text.add_text("This game uses Godot Engine, available under the following licence:\n\n%s\n\n" % Engine.get_license_text())
	for font in FONTS:
		_title("Font: " + font)
		_text.add_text(FileAccess.get_file_as_string(FONTS[font]).strip_edges() + "\n\n")
	_title("Parts of Godot Engine by others")
	for part: Dictionary in Engine.get_copyright_info():
		for piece: Dictionary in part["parts"]:
			_text.add_text("%s\n© %s\nLicence: %s\n\n" % [part["name"], "\n© ".join(piece["copyright"]), piece["license"]])
	var licences := Engine.get_license_info()
	for title: String in licences:
		_title("Licence: " + title)
		_text.add_text(String(licences[title]).strip_edges() + "\n\n")


func _title(text: String) -> void:
	_text.push_color(WildTheme.EMBER)
	_text.push_font_size(WildTheme.scaled(24))
	_text.add_text(text + "\n")
	_text.pop()
	_text.pop()
