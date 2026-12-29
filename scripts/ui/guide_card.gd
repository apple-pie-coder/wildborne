class_name GuideCard
extends PanelContainer
## The next step of the guide at the side of the screen: what to do, how, what it takes and
## where to find it. Changes by itself while playing.

const WIDTH := 330.0
const PRAISE_SECONDS := 2.2

var _guide: Guide
var _player: Player
var _uses_gamepad: bool = false
var _chapter := WildTheme.label("", 17, WildTheme.EMBER, WildTheme.BOLD_FONT)
var _count := WildTheme.label("", 17, WildTheme.MUTED)
var _title := WildTheme.label("", 23, WildTheme.TEXT, WildTheme.BOLD_FONT)
var _keys := HBoxContainer.new()
var _how := WildTheme.label("", 18, Color("c9c4b0"))
var _needs := VBoxContainer.new()
var _advice := WildTheme.label("", 18, WildTheme.EMBER)
var _footer := HBoxContainer.new()
var _shown_step: StringName = &""
## Set while a finished step is praised, before the next one is shown.
var _praise_left: float = 0.0
var _refresh_wait: float = 0.0
var _seen_needs: String = ""


func setup(guide: Guide, player: Player) -> void:
	_guide = guide
	_player = player
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = WIDTH
	add_theme_stylebox_override("panel", WildTheme.box(Color(0.04, 0.05, 0.04, 0.72), 6, WildTheme.LINE, 13, 16))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var top := HBoxContainer.new()
	_chapter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_chapter)
	top.add_child(_count)
	column.add_child(top)
	for text: Label in [_title, _how, _advice]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = WIDTH - 32.0
	column.add_child(_title)
	_keys.add_theme_constant_override("separation", 5)
	column.add_child(_keys)
	column.add_child(_how)
	_needs.add_theme_constant_override("separation", 2)
	column.add_child(_needs)
	column.add_child(_advice)
	_footer.add_theme_constant_override("separation", 6)
	column.add_child(_footer)
	minimum_size_changed.connect(_shrink)
	guide.changed.connect(_on_changed)
	guide.step_done.connect(func(step: Dictionary) -> void: _praise("Done: %s" % step["title"]))
	guide.chapter_done.connect(func(chapter: Dictionary) -> void: _praise("%s: all done" % chapter["title"], 1.8))
	Settings.changed.connect(refresh)
	refresh()


func use_gamepad(gamepad: bool) -> void:
	if gamepad != _uses_gamepad:
		_uses_gamepad = gamepad
		_shown_step = &""
		refresh()


## After a change in the settings, such as another key.
func rewrite() -> void:
	_shown_step = &""
	refresh()


func refresh() -> void:
	visible = _guide.is_wanted() or _praise_left > 0.0
	if not visible or _praise_left > 0.0:
		return
	var step := _guide.current_step()
	if step.is_empty():
		visible = false
		return
	var chapter := _guide.current_chapter()
	if _shown_step != step["id"]:
		_shown_step = step["id"]
		_seen_needs = ""
		_title.add_theme_color_override("font_color", WildTheme.shown(WildTheme.TEXT))
		_title.text = step["title"]
		_how.text = GuideBook.how(step, _uses_gamepad)
		_how.visible = true
		_fill_keys(_keys, step["pad"] if _uses_gamepad else step["keys"])
		_fill_footer()
	_chapter.text = chapter["title"]
	_count.text = "%d of %d" % [_guide.done_in(_guide.chapter) + 1, (chapter["steps"] as Array).size()]
	_show_needs(step)


func _process(delta: float) -> void:
	if _guide == null:
		return
	if _praise_left > 0.0:
		_praise_left -= delta
		if _praise_left <= 0.0:
			_shown_step = &""
			refresh()
		return
	_refresh_wait -= delta
	if visible and _refresh_wait <= 0.0:
		_refresh_wait = 0.3
		var step := _guide.current_step()
		if not step.is_empty():
			_show_needs(step)


func _on_changed() -> void:
	refresh()


## The step that was just done, before the next one takes its place.
func _praise(text: String, times: float = 1.0) -> void:
	if not Settings.read(&"show_guide"):
		return
	_praise_left = PRAISE_SECONDS * times
	visible = true
	_title.text = text
	_title.add_theme_color_override("font_color", WildTheme.MOSS)
	_how.visible = false
	_advice.visible = false
	for box: Control in [_keys, _needs, _footer]:
		box.visible = false
	Sounds.play_flat(&"ui_accept", -5.0)


func _show_needs(step: Dictionary) -> void:
	var wanted := _guide.needs(step)
	var lack := _guide.next_lack(step)
	var now := str([wanted.keys(), wanted.values(), wanted.keys().map(func(id: StringName) -> int: return _player.inventory.count_of(id)), lack.get("item", ""), _guide.target_name, lack.get("missing", 0)])
	if now == _seen_needs:
		return
	_seen_needs = now
	for child in _needs.get_children():
		_needs.remove_child(child)
		child.queue_free()
	for id in wanted:
		var line := CraftingPanel.need_line(Session.catalogue.find(id), _player.inventory.count_of(id), wanted[id])
		(line.get_child(0) as TextureRect).custom_minimum_size = Vector2(26, 26)
		_needs.add_child(line)
	_needs.visible = not wanted.is_empty()
	_advice.text = advice_for(lack, _uses_gamepad)
	var recipe := _guide.recipe_for(step["make"]) if step.has("make") else null
	if recipe != null and not _player.knowledge.knows(recipe):
		_advice.text = _player.knowledge.how_to_learn(recipe)
	elif lack.is_empty() and step.has("make") and not wanted.is_empty():
		_advice.text = "You have everything. Press %s and make it." % InputActions.prompt(&"crafting", _uses_gamepad)
	_advice.visible = not _advice.text.is_empty()


## What to do about the first thing that is missing, in one sentence.
func advice_for(lack: Dictionary, gamepad: bool) -> String:
	if lack.is_empty():
		return ""
	var item := Session.catalogue.find(lack["item"])
	var recipe := lack["recipe"] as RecipeDefinition
	if recipe != null:
		if recipe.station != &"":
			return "Next: make %s at the %s" % [item.display_name.to_lower(), String(recipe.station).replace("_", " ")]
		return "Next: press %s and make %s" % [InputActions.prompt(&"crafting", gamepad), item.display_name.to_lower()]
	if GuideBook.HINTS.has(lack["item"]):
		return InputActions.fill(GuideBook.HINTS[lack["item"]], gamepad)
	if not _guide.target_name.is_empty():
		return "Next: %s, %d more. Look for %s" % [item.display_name.to_lower(), lack["missing"], _guide.target_name.to_lower()]
	return "Next: %s, %d more" % [item.display_name.to_lower(), lack["missing"]]


func _fill_keys(row: HBoxContainer, keys: Array) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for cap in ControlsPanel.make_caps(keys, _uses_gamepad, 17):
		row.add_child(cap)
	row.visible = true


func _fill_footer() -> void:
	for child in _footer.get_children():
		_footer.remove_child(child)
		child.queue_free()
	if InputActions.by_touch and not _uses_gamepad:
		_footer.add_child(WildTheme.label("Tap here for all chapters, skip or hide", 16, WildTheme.MUTED))
	else:
		_footer.add_child(WildTheme.key_cap("Start" if _uses_gamepad else InputActions.prompt(&"guide", false), 14))
		_footer.add_child(WildTheme.label("All chapters, skip or hide", 16, WildTheme.MUTED))
	_footer.visible = true


## A panel never gets smaller by itself.
func _shrink() -> void:
	size = Vector2.ZERO
