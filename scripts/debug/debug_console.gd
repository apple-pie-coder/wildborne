class_name DebugConsole
extends PanelContainer
## A line to type debug commands into. Only added to debug builds, opened with F1.

var _commands: DebugCommands
var _line := LineEdit.new()
var _answers := WildTheme.label("", 18, WildTheme.MUTED)
var _said: PackedStringArray = []
var _history: PackedStringArray = []
var _back: int = 0


func _init(game: Game) -> void:
	_commands = DebugCommands.new(game)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_theme_stylebox_override("panel", WildTheme.box(Color(0.03, 0.04, 0.03, 0.88), 0, Color.TRANSPARENT, 16))
	var column := VBoxContainer.new()
	add_child(column)
	_answers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_answers)
	_line.placeholder_text = "Debug command, or help"
	_line.keep_editing_on_text_submit = true
	_line.text_submitted.connect(_submit)
	_line.gui_input.connect(_browse_history)
	column.add_child(_line)


func open() -> void:
	visible = true
	_line.clear()
	_line.grab_focus.call_deferred()


func _submit(text: String) -> void:
	_line.clear()
	if not text.strip_edges().is_empty():
		_history.append(text)
	_back = 0
	_said.append("› %s\n%s" % [text, _commands.run(text)])
	_answers.text = "\n".join(_said.slice(-4))


func _browse_history(event: InputEvent) -> void:
	var step := int(event.is_action_pressed(&"ui_up")) - int(event.is_action_pressed(&"ui_down"))
	if step == 0 or _history.is_empty():
		return
	_back = clampi(_back + step, 0, _history.size())
	_line.text = _history[_history.size() - _back] if _back > 0 else ""
	_line.caret_column = _line.text.length()
	_line.accept_event()
