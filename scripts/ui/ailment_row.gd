class_name AilmentRow
extends HBoxContainer
## What is wrong with the body, in a word each, above the needs. Empty when all is well.

const ICON := 22.0
## More would reach the name of what is in the hand.
const MOST := 3

var _shown: PackedStringArray = []


func show_body(body: SurvivalState) -> void:
	var wanted: PackedStringArray = []
	var found := list(body).slice(0, MOST)
	for ailment in found:
		wanted.append(ailment["text"])
	visible = not found.is_empty()
	if wanted == _shown:
		return
	_shown = wanted
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for ailment in found:
		add_child(_chip(ailment))


## Icon, words and colour of everything that is wrong, the worst first.
static func list(body: SurvivalState) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	match body.stomach():
		SurvivalState.Stomach.ILL:
			found.append({"icon": preload("res://assets/ui/stomach.svg"), "text": "Ill · %s" % time_left(body.ill_hours), "colour": WildTheme.DANGER.lightened(0.15)})
		SurvivalState.Stomach.UNEASY:
			found.append({"icon": preload("res://assets/ui/stomach.svg"), "text": "Upset stomach", "colour": WildTheme.EMBER})
	for injury in body.injuries:
		var icon: Texture2D = preload("res://assets/ui/ankle.svg") if injury.kind == Injury.Kind.SPRAIN else preload("res://assets/ui/wound.svg")
		found.append({"icon": icon, "text": "%s · %s" % [injury.describe(), time_left(injury.hours_left)] if injury.is_treated else injury.describe(),
			"colour": WildTheme.MUTED if injury.is_treated else (WildTheme.EMBER if injury.kind == Injury.Kind.SPRAIN else WildTheme.DANGER.lightened(0.15))})
	if body.diet() == SurvivalState.Diet.RICH:
		found.append({"icon": preload("res://assets/ui/diet.svg"), "text": "Well nourished", "colour": WildTheme.MOSS.lightened(0.2)})
	elif body.diet() == SurvivalState.Diet.POOR and found.size() < 2:
		found.append({"icon": preload("res://assets/ui/diet.svg"), "text": "One-sided food", "colour": WildTheme.MUTED})
	return found


## Lived hours in real minutes awake.
static func time_left(hours: float) -> String:
	return "%d min" % maxi(ceili(hours * 60.0 / WorldClock.LIVED_PER_SECOND / 60.0), 1)


func _chip(ailment: Dictionary) -> Control:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", WildTheme.box(Color(0.03, 0.04, 0.03, 0.62), 5, Color(ailment["colour"], 0.45), 5, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	chip.add_child(row)
	var picture := TextureRect.new()
	picture.texture = ailment["icon"]
	picture.custom_minimum_size = Vector2.ONE * ICON
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.modulate = ailment["colour"]
	row.add_child(picture)
	row.add_child(WildTheme.label(ailment["text"], 18))
	return chip
