class_name JobRow
extends HBoxContainer
## One job in the queue with its progress and a button to stop it.

signal cancelled

var job: CraftingQueue.Job

var _bar := ProgressBar.new()
var _title: Label


func _init(p_job: CraftingQueue.Job, item: ItemDefinition) -> void:
	job = p_job
	var icon := TextureRect.new()
	icon.texture = item.icon
	icon.custom_minimum_size = Vector2(38, 38)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 5)
	add_child(column)
	_title = WildTheme.label(item.display_name + (" ×%d" % job.count if job.count > 1 else ""), 19)
	column.add_child(_title)
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 5
	column.add_child(_bar)
	var stop := WildTheme.button("×", func() -> void: cancelled.emit(), false)
	stop.tooltip_text = "Stop and take everything back"
	stop.custom_minimum_size = Vector2(44, 44)
	add_child(stop)


func _process(_delta: float) -> void:
	_bar.value = job.fraction()
