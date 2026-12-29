class_name GuidePanel
extends PanelContainer
## The whole guide: chapters on the left, the steps of one of them on the right.

signal closed

const LIST := 270.0
const STEPS := 640.0
const HEIGHT := 520.0
const LEAST_HEIGHT := 380.0
const AROUND := 210.0

var _guide: Guide
var _seen: int = 0
var _uses_gamepad: bool = false
var _chapters := VBoxContainer.new()
var _about := WildTheme.label("", 19, WildTheme.MUTED)
var _steps := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _follow: Button
var _skip: Button
var _hide: Button
var _back: Button


func setup(guide: Guide) -> void:
	_guide = guide
	var column := VBoxContainer.new()
	add_child(column)
	column.add_child(WildTheme.heading("Guide"))
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 30)
	column.add_child(both)
	_chapters.custom_minimum_size.x = LIST
	_chapters.add_theme_constant_override("separation", 8)
	both.add_child(_chapters)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = STEPS
	both.add_child(right)
	right.add_child(_about)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.custom_minimum_size = Vector2(STEPS, HEIGHT)
	right.add_child(_scroll)
	_steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steps.add_theme_constant_override("separation", 13)
	_scroll.add_child(_steps)
	var bottom := HBoxContainer.new()
	column.add_child(bottom)
	_follow = WildTheme.button("Follow this chapter", func() -> void:
		_guide.follow(_seen)
		refresh())
	_skip = WildTheme.button("Skip the next step", func() -> void:
		_guide.skip_step()
		refresh())
	_hide = WildTheme.button("", func() -> void:
		Settings.write(&"show_guide", not Settings.read(&"show_guide"))
		refresh())
	_back = WildTheme.button("Back", func() -> void: closed.emit())
	for button: Button in [_follow, _skip, _hide, _back]:
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		bottom.add_child(button)


func open(gamepad: bool = false) -> void:
	visible = true
	_uses_gamepad = gamepad
	_seen = maxi(_guide.chapter, 0)
	_scroll.custom_minimum_size.y = clampf(get_viewport_rect().size.y - AROUND, LEAST_HEIGHT, HEIGHT)
	refresh()
	_back.grab_focus()


func refresh() -> void:
	var had_focus := _chapters.is_ancestor_of(get_viewport().gui_get_focus_owner()) if get_viewport().gui_get_focus_owner() != null else false
	for list: Control in [_chapters, _steps]:
		for child in list.get_children():
			list.remove_child(child)
			child.queue_free()
	for i in GuideBook.CHAPTERS.size():
		var chapter := GuideBook.CHAPTERS[i]
		var total := (chapter["steps"] as Array).size()
		var button := WildTheme.button(chapter["title"], func() -> void:
			_seen = i
			refresh())
		button.toggle_mode = true
		button.set_pressed_no_signal(i == _seen)
		var count := WildTheme.label("done" if _guide.done_in(i) == total else "%d / %d" % [_guide.done_in(i), total], 17, WildTheme.MOSS if _guide.done_in(i) == total else WildTheme.MUTED)
		count.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		count.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		count.grow_vertical = Control.GROW_DIRECTION_BOTH
		count.offset_right = -14
		button.add_child(count)
		_chapters.add_child(button)
		if i == _seen and had_focus:
			button.grab_focus.call_deferred()
	var seen := GuideBook.CHAPTERS[_seen]
	_about.text = seen["about"]
	var next: StringName = _guide.current_step().get("id", &"") if _guide.chapter == _seen else &""
	for step: Dictionary in seen["steps"]:
		_steps.add_child(_make_step(step, step["id"] == next))
	_follow.disabled = _guide.chapter == _seen and Settings.read(&"show_guide") or _guide.done_in(_seen) == (seen["steps"] as Array).size()
	_follow.text = "You follow this chapter" if _guide.chapter == _seen and Settings.read(&"show_guide") else "Follow this chapter"
	_skip.disabled = next == &""
	_hide.text = "Hide the guide" if Settings.read(&"show_guide") else "Show the guide"
	_scroll.scroll_vertical = 0


func _make_step(step: Dictionary, is_next: bool) -> Control:
	var is_done := _guide.finished.has(step["id"])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var mark := WildTheme.label("done" if is_done else ("now" if is_next else ""), 17, WildTheme.MOSS if is_done else WildTheme.EMBER, WildTheme.BOLD_FONT)
	mark.custom_minimum_size.x = 42
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mark.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mark.custom_minimum_size.y = 30
	mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(mark)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	words.add_child(top)
	var title := WildTheme.label(step["title"], 21, WildTheme.EMBER if is_next else (WildTheme.MUTED if is_done else WildTheme.TEXT), WildTheme.BOLD_FONT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	for key in ControlsPanel.caps(step["pad"] if _uses_gamepad else step["keys"], _uses_gamepad):
		var cap: Control = WildTheme.label(key, 15, WildTheme.MUTED) if key in ControlsPanel.QUIET else WildTheme.key_cap(key, 15)
		cap.modulate.a = 0.5 if is_done else 1.0
		top.add_child(cap)
	var more := WildTheme.label(InputActions.fill(step["how"], _uses_gamepad), 18, Color(WildTheme.MUTED, 0.6) if is_done else WildTheme.MUTED)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.custom_minimum_size.x = STEPS - 90.0
	words.add_child(more)
	return row
