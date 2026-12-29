class_name SlotsPanel
extends PanelContainer
## The list of save slots, for loading, saving or starting in one.

signal closed
signal picked(slot: int)

enum Purpose { LOAD, SAVE, NEW_GAME }

var purpose := Purpose.LOAD
var _title := WildTheme.heading("")
var _rows := VBoxContainer.new()
var _problem := WildTheme.label("", 20, WildTheme.DANGER)
var _back: Button
## Slot waiting for a second press before something is lost.
var _confirming: String = ""


func _ready() -> void:
	theme = WildTheme.build()
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 700
	add_child(column)
	column.add_child(_title)
	column.add_child(_rows)
	_problem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_problem)
	_back = WildTheme.button("Back", func() -> void: closed.emit())
	column.add_child(_back)


func open(wanted: Purpose) -> void:
	purpose = wanted
	_confirming = ""
	_title.text = {Purpose.LOAD: "Load game", Purpose.SAVE: "Save game", Purpose.NEW_GAME: "Choose a slot"}[purpose]
	show_problem("")
	visible = true
	_refresh()


func show_problem(text: String) -> void:
	_problem.text = text
	_problem.visible = not text.is_empty()


func _refresh() -> void:
	for child in _rows.get_children():
		child.queue_free()
	var first: Button
	for slot in range(1, SaveStore.SLOT_COUNT + 1):
		var facts := Session.describe(slot)
		var is_used := Session.store.exists(slot)
		var row := HBoxContainer.new()
		_rows.add_child(row)
		var main := WildTheme.button("", _choose.bind(slot, is_used))
		main.custom_minimum_size.y = 74
		main.disabled = purpose == Purpose.LOAD and (not is_used or facts.has("error"))
		main.text = _describe(slot, facts, is_used)
		row.add_child(main)
		if first == null and not main.disabled:
			first = main
		if is_used:
			var sure := _confirming == "delete %d" % slot
			var remove := WildTheme.button("Delete forever?" if sure else "Delete", _delete.bind(slot), false)
			if sure:
				remove.add_theme_color_override("font_color", WildTheme.DANGER)
			row.add_child(remove)
			if sure:
				first = remove
	(first if first != null else _back).grab_focus.call_deferred()


func _describe(slot: int, facts: Dictionary, is_used: bool) -> String:
	if _confirming == "replace %d" % slot:
		return "Replace “%s”? Press again to confirm." % Saved.text(facts, "name", "this save")
	if not is_used:
		return "Slot %d\nEmpty" % slot
	if facts.has("error"):
		return "Slot %d\nCannot be read: %s" % [slot, facts["error"]]
	var minutes := int(Saved.number(facts, "played_seconds", 0.0, 0.0) / 60.0)
	@warning_ignore("integer_division")
	var played := "%d h %02d min" % [minutes / 60, minutes % 60]
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var saved := Time.get_datetime_string_from_unix_time(Saved.whole(facts, "saved_at", 0, 0, 253000000000) + bias, true).left(16)
	return "%s\nDay %d, %s  ·  %s played  ·  saved %s" % [Saved.text(facts, "name", "World"), Saved.whole(facts, "day", 1), Saved.text(facts, "time"), played, saved]


func _choose(slot: int, is_used: bool) -> void:
	# Saving over the slot being played is what the player expects. Anything else asks first.
	var replaces := is_used and (purpose == Purpose.NEW_GAME or (purpose == Purpose.SAVE and slot != Session.slot))
	if replaces and _confirming != "replace %d" % slot:
		_confirming = "replace %d" % slot
		_refresh()
		return
	_confirming = ""
	picked.emit(slot)


func _delete(slot: int) -> void:
	if _confirming != "delete %d" % slot:
		_confirming = "delete %d" % slot
	else:
		_confirming = ""
		if not Session.store.delete(slot):
			show_problem("That save could not be deleted.")
	_refresh()
