class_name WorkStrip
extends HBoxContainer
## The work of one queue: what is being made right now, put together before your eyes, and
## what waits behind it. Every job can be stopped.

signal cancelled(job: CraftingQueue.Job)
signal focus_lost

const SIDE := 92.0
const NEXT_SIDE := 46.0

var queue: CraftingQueue
## Said while nothing goes on.
var idle_text: String = ""

var _view := MakingView.new(SIDE)
var _title := WildTheme.label("", 21)
var _note := WildTheme.label("", 18, WildTheme.MUTED)
var _stop: Button
var _next := HBoxContainer.new()


func _init() -> void:
	custom_minimum_size.y = SIDE
	add_theme_constant_override("separation", 14)
	add_child(_view)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(words)
	for text: Label in [_title, _note]:
		text.clip_text = true
		text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		words.add_child(text)
	_next.add_theme_constant_override("separation", 6)
	_next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_next)
	_stop = WildTheme.button("Stop", func() -> void: cancelled.emit(queue.jobs[0]), false)
	_stop.tooltip_text = "Stop and take everything back"
	_stop.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_stop)


func use(wanted: CraftingQueue) -> void:
	if queue == wanted:
		return
	if queue != null:
		queue.changed.disconnect(refresh)
		queue.finished.disconnect(_view.finish)
	queue = wanted
	if queue != null:
		queue.changed.connect(refresh)
		queue.finished.connect(_view.finish)
	refresh()


## Real seconds that are left for everything in a job.
static func seconds_left(job: CraftingQueue.Job, pace: float = 1.0) -> float:
	return (job.recipe.minutes * job.count - job.progress) / WorldClock.LIVED_PER_SECOND / pace


static func time_text(seconds: float) -> String:
	if seconds < 91.0:
		return "%d s" % maxi(ceili(seconds), 1)
	return "%d min" % roundi(seconds / 60.0)


func refresh() -> void:
	var held := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var had_focus := held != null and is_ancestor_of(held)
	for child in _next.get_children():
		_next.remove_child(child)
		child.queue_free()
	var count := queue.jobs.size() if queue != null else 0
	_stop.visible = count > 0
	for i in range(1, count):
		var job := queue.jobs[i]
		var item := Session.recipes.picture_item(job.recipe)
		var button := WildTheme.button("", func() -> void: cancelled.emit(job), false)
		button.icon = item.icon
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(NEXT_SIDE, NEXT_SIDE)
		button.add_theme_stylebox_override("normal", WildTheme.box(Color(1, 1, 1, 0.045), 4, WildTheme.LINE, 4))
		button.add_theme_stylebox_override("hover", WildTheme.box(Color(WildTheme.DANGER, 0.25), 4, WildTheme.DANGER, 4))
		button.tooltip_text = "%s%s comes next. Press to take it off the list." % [item.display_name, " ×%d" % job.count if job.count > 1 else ""]
		button.accessibility_name = button.tooltip_text
		_next.add_child(button)
	if had_focus and (not is_instance_valid(held) or not held.is_inside_tree() or not held.is_visible_in_tree()):
		focus_lost.emit()
	_show()


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_show()


func _show() -> void:
	var job: CraftingQueue.Job = queue.jobs[0] if queue != null and not queue.jobs.is_empty() else null
	_view.visible = job != null or _view.is_finishing()
	if job == null:
		_title.text = ""
		_note.text = idle_text
		_note.add_theme_color_override("font_color", WildTheme.shown(WildTheme.MUTED))
		return
	var stands := not queue.waiting_for.is_empty()
	_view.show_work(job.recipe, job.fraction(), not stands)
	var item := Session.recipes.picture_item(job.recipe)
	_title.text = item.display_name + (" ×%d" % job.count if job.count > 1 else "")
	_note.text = queue.waiting_for if stands else "%s left" % time_text(seconds_left(job, queue.pace))
	_note.add_theme_color_override("font_color", WildTheme.shown(WildTheme.EMBER if stands else WildTheme.MUTED))
