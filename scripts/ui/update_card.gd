class_name UpdateCard
extends PanelContainer
## Says that an update is installed and offers to reload. While playing the mouse is not
## free, so there it only says where to find the button.

signal reload_wanted

enum Place { MENU, PLAYING }

const SHOWN_SECONDS := 9.0

var _place: Place
var _title := WildTheme.label("", 22, WildTheme.TEXT, WildTheme.BOLD_FONT)
var _text := WildTheme.label("", 18, WildTheme.MUTED)
var _buttons := HBoxContainer.new()
var _reload: Button
var _fade: Tween
## What the card showed last, so that it does not come back for the same thing.
var _told: String = ""


func _init(place: Place = Place.MENU) -> void:
	_place = place


func _ready() -> void:
	theme = WildTheme.build()
	add_theme_stylebox_override("panel", WildTheme.box(WildTheme.PANEL, 6, WildTheme.LINE, 16, 20))
	visible = false
	if _place == Place.PLAYING:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	column.add_child(_title)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 330
	column.add_child(_text)
	_buttons.add_theme_constant_override("separation", 10)
	var room := MarginContainer.new()
	room.add_theme_constant_override("margin_top", 12)
	room.add_child(_buttons)
	column.add_child(room)
	_reload = WildTheme.button("Reload", func() -> void: reload_wanted.emit(), false)
	_buttons.add_child(_reload)
	_buttons.add_child(WildTheme.button("Later", Updates.put_off, false))
	minimum_size_changed.connect(_shrink)
	Updates.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if Updates.state == Updates.State.RELOADING:
		_show("Reloading", "The new version starts in a moment.", false)
	elif not Updates.problem.is_empty():
		_show("Update not installed", Updates.problem, false)
		if _place == Place.PLAYING:
			_leave_after(SHOWN_SECONDS)
	elif Updates.has_news():
		if _place == Place.PLAYING:
			if _told != Updates.title() + Updates.headline:
				_told = Updates.title() + Updates.headline
				_show("Update installed", "%s is ready. Pause and choose Reload when it suits you." % Updates.title(), false)
				_leave_after(SHOWN_SECONDS)
		else:
			var about := Updates.headline.left(110) + ("…" if Updates.headline.length() > 110 else "")
			_show("Update installed", "%s is ready.%s" % [Updates.title(), "\n" + about if not about.is_empty() else ""], true)
	elif _fade == null or not _fade.is_running():
		visible = false


## Without a container around it, a control keeps the height of the longest text it had.
func _shrink() -> void:
	if get_parent() is Container:
		return
	if grow_vertical == Control.GROW_DIRECTION_BEGIN:
		offset_top = offset_bottom
	else:
		offset_bottom = offset_top


## Shown once after a reload.
func greet(text: String) -> void:
	_show("Up to date", text, false)
	_leave_after(6.0)


func _show(title: String, text: String, has_buttons: bool) -> void:
	if _fade != null:
		_fade.kill()
	_title.text = title
	_text.text = text
	(_buttons.get_parent() as Control).visible = has_buttons
	if not visible:
		modulate.a = 0.0
	visible = true
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, 0.35)


func _leave_after(seconds: float) -> void:
	_fade.tween_interval(seconds)
	_fade.tween_property(self, "modulate:a", 0.0, 0.6)
	_fade.tween_callback(func() -> void: visible = false)
