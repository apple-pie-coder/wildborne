class_name Hud
extends Control
## What is shown while playing. Reads the player, never changes anything.

const FEED_SECONDS := 3.2
const FEED_LIMIT := 5
const WORK_ABOVE := -100.0

var _game: Game
var _player: Player
var _needs: Dictionary[StringName, NeedGauge] = {}
var _stamina := ProgressBar.new()
var _quick: Array[ItemSlot] = []
var _clock := WildTheme.over_world(WildTheme.label("", 22))
var _day := WildTheme.over_world(WildTheme.label("", 27, WildTheme.TEXT, WildTheme.BOLD_FONT))
var _sky_icon := TextureRect.new()
var _clock_box := VBoxContainer.new()
var _prompt := PanelContainer.new()
var _prompt_key := WildTheme.label("", 20, Color("17140f"), WildTheme.BOLD_FONT)
var _prompt_verb := WildTheme.label("", 23)
var _prompt_title := WildTheme.label("", 18, WildTheme.MUTED)
var _prompt_work := ProgressBar.new()
## The second half of the prompt: taking away what the player made.
var _apart_key := WildTheme.label("", 20, Color("17140f"), WildTheme.BOLD_FONT)
var _apart_verb := WildTheme.label("", 23)
var _apart_title := WildTheme.label("", 18, WildTheme.MUTED)
var _prompt_halves: Array[Control] = []
var _held_name := WildTheme.over_world(WildTheme.label("", 20))
var _feed := VBoxContainer.new()
var _message := WildTheme.over_world(WildTheme.label("", 24))
var _message_tween: Tween
var _name_tween: Tween
var _uses_gamepad: bool = false
var _bottom := VBoxContainer.new()
var _work := HBoxContainer.new()
var _ailments := AilmentRow.new()
var _work_view := MakingView.new(76.0)
var _work_name := WildTheme.over_world(WildTheme.label("", 20))
var _work_time := WildTheme.over_world(WildTheme.label("", 18, Color(WildTheme.TEXT, 0.85)))
var _build_card := BuildCard.new()
var _compass := CompassBar.new()
var _pin_ahead := WayPin.new()
var _was_told_to_craft: bool = false
var _aim := AimMark.new()
var guide_card := GuideCard.new()
var _guide_pin := GuidePin.new()
var mini_map := MiniMap.new()
var notices := NoticeCard.new()
var captions := CaptionList.new()
var _dot := CentreDot.new()
var _hurt := ColorRect.new()
var _hurt_look := ShaderMaterial.new()
## How red the edges are, and the health seen last.
var _pain: float = 0.0
var _last_health: float = -1.0


func setup(game: Game) -> void:
	_game = game
	_player = game.player
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()
	_player.inventory.changed.connect(_refresh_quick_bar)
	_player.actions.target_changed.connect(func(_target: ActionTarget) -> void: _refresh_prompt())
	_player.builder.removal_changed.connect(_refresh_prompt)
	_player.builder.chosen_changed.connect(_refresh_prompt)
	_player.actions.collected.connect(func(item: ItemDefinition, count: int) -> void: _add_to_feed(item.icon, "+%d  %s" % [count, item.display_name]))
	_player.actions.notified.connect(show_message)
	_player.crafting.finished.connect(_work_view.finish)
	_player.crafting.finished.connect(func(recipe: RecipeDefinition) -> void:
		for id in recipe.results:
			var item := Session.catalogue.find(id)
			_add_to_feed(item.icon, "+%d  %s" % [recipe.results[id], item.display_name]))
	_player.actions.collected.connect(func(_item: ItemDefinition, _count: int) -> void: _hint_at_crafting())
	_game.notified.connect(show_message)
	_game.region_entered.connect(func(title: String) -> void: show_message(title, 3.5))
	_refresh_quick_bar()
	_show_target(null)
	_pin(notices, Control.PRESET_CENTER_TOP, Vector2(0, 150))
	_connect_notices()
	_pin(UpdateCard.new(UpdateCard.Spot.PLAYING), Control.PRESET_TOP_LEFT, Vector2(28, 24))
	_pin_ahead.setup(_player, _game.atlas.markers)
	add_child(_pin_ahead)
	move_child(_pin_ahead, 0)
	_pin_ahead.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_compass.setup(_player, _game.atlas.markers)
	_pin(_compass, Control.PRESET_CENTER_TOP, Vector2(0, 20))
	guide_card.setup(_game.guide, _player)
	_pin(guide_card, Control.PRESET_CENTER_LEFT, Vector2(28, -150))
	mini_map.setup(_game)
	_pin(mini_map, Control.PRESET_TOP_LEFT, Vector2(28, 24))
	_guide_pin.setup(_game.guide, _player, guide_card)
	add_child(_guide_pin)
	move_child(_guide_pin, 0)
	_guide_pin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_card.setup(_player)
	_pin(_build_card, Control.PRESET_CENTER_RIGHT, Vector2(-30, 40))
	_player.builder.view_changed.connect(_show_build_card)
	_show_build_card()
	Settings.changed.connect(_on_settings_changed)
	_game.ambience.birds_fell_silent.connect(func(_is_hunter: bool) -> void: captions.tell("The birds fall silent", true))
	_game.music.alarmed.connect(func() -> void: captions.tell("Low drums: a hunter is close", true))
	for middle: Control in [_dot, _aim]:
		add_child(middle)
		middle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


## Keys may have changed, and the way they are used.
func _on_settings_changed() -> void:
	_show_target(_player.actions.target)
	_build_card.use_gamepad(_uses_gamepad)
	guide_card.rewrite()
	for slot in _quick:
		slot.hint = _short(InputActions.prompt(StringName("quick_%d" % (slot.index + 1)), false))


## Long names do not fit into the corner of a slot.
static func _short(key: String) -> String:
	return key if key.length() < 4 else ""


func _connect_notices() -> void:
	_game.places.place_found.connect(func(place: Place) -> void:
		notices.say("Found", place.definition.display_name, place.definition.description, place.definition.map_sign, &"discovery"))
	_game.places.viewed.connect(func(_place: Place) -> void:
		show_message("You can see far from here. What you see is on your map", 5.0))
	_player.skills.grown.connect(func(skill: SkillDefinition, level: int) -> void:
		notices.say("You got better", "%s %d" % [skill.display_name, level], skill.effects(level).left(1).to_upper() + skill.effects(level).substr(1), skill.icon, &"learned", WildTheme.EMBER))
	_player.knowledge.learned.connect(func(recipes: Array[RecipeDefinition]) -> void:
		var names: PackedStringArray = []
		for recipe in recipes:
			var title := Session.recipes.title(recipe)
			if not names.has(title):
				names.append(title)
		notices.say("New in crafting", ", ".join(names.slice(0, 2)) + (" and more" if names.size() > 2 else ""), "You know how to make this now. Press %s to see what it takes." % InputActions.prompt(&"crafting", _uses_gamepad), Session.recipes.picture_item(recipes[0]).icon, &"learned", Color.WHITE))


func _show_build_card() -> void:
	_build_card.visible = _bottom.visible and (_player.builder.plan != null or _player.builder.is_removing)


## With the backpack open only the needs and the clock stay: the rest is in the pack.
func set_quiet(quiet: bool) -> void:
	_bottom.visible = not quiet
	_message.visible = not quiet
	notices.hold(quiet)
	guide_card.modulate.a = 0.0 if quiet else 1.0
	_guide_pin.visible = not quiet
	_compass.visible = not quiet and Settings.read(&"show_compass")
	_pin_ahead.visible = _compass.visible
	_show_build_card()
	_refresh_prompt()


func uses_gamepad() -> bool:
	return _uses_gamepad


func show_message(text: String, seconds: float = 2.6) -> void:
	_message.text = text
	if _message_tween != null:
		_message_tween.kill()
	_message.modulate.a = 1.0
	_message_tween = create_tween()
	_message_tween.tween_interval(seconds)
	_message_tween.tween_property(_message, "modulate:a", 0.0, 0.6)


func _unhandled_input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.5)
	if pad != _uses_gamepad and (pad or event is InputEventKey or event is InputEventMouseButton):
		_uses_gamepad = pad
		_show_target(_player.actions.target)
		_build_card.use_gamepad(pad)
		guide_card.use_gamepad(pad)


func _process(_delta: float) -> void:
	if _player == null or _player.survival == null:
		return
	var body := _player.survival
	_needs[&"health"].set_value(body.health / 100.0)
	_needs[&"hunger"].set_value(body.hunger / 100.0)
	_needs[&"thirst"].set_value(body.thirst / 100.0)
	_needs[&"warmth"].set_value(body.warmth / 100.0)
	_needs[&"rest"].set_value(body.rest / 100.0)
	_ailments.show_body(body)
	_show_work()
	_show_pain(body)
	_show_aim()
	_stamina.value = body.stamina
	var tired := body.stamina < 99.0
	_stamina.modulate.a = move_toward(_stamina.modulate.a, 1.0 if tired else 0.0, 0.06)
	_stamina.self_modulate = WildTheme.DANGER if body.is_exhausted else Color.WHITE
	var clock := _game.world.clock
	_clock_box.visible = Settings.read(&"show_clock")
	_day.text = "Day %d  ·  %s" % [clock.day(), Calendar.NAMES[clock.season()]]
	_clock.text = "%s  %s\n%s  ·  %d °C" % [clock.part_of_day(), clock.clock_text(), _game.world.weather.now.describe(_game.air_c), roundi(_game.air_c)]
	_sky_icon.texture = preload("res://assets/ui/sun.svg") if DayNight.daylight(clock.sun_hour()) > 0.4 else preload("res://assets/ui/moon.svg")
	for slot in _quick:
		if slot.is_selected != (slot.index == _player.held_slot):
			slot.is_selected = slot.index == _player.held_slot
			if slot.is_selected:
				_show_held_name()


## Slow losses such as hunger show on the gauge only. A wound shows at once.
func _show_pain(body: SurvivalState) -> void:
	if _last_health >= 0.0 and body.health < _last_health - 1.5:
		_pain = clampf(_pain + (_last_health - body.health) / 22.0, 0.35, 1.0)
	_last_health = body.health
	_pain = move_toward(_pain, 0.0, get_process_delta_time() * 0.7)
	_hurt.visible = _pain > 0.0
	_hurt_look.set_shader_parameter(&"strength", _pain * 0.85)


func _show_aim() -> void:
	var is_aiming := _player.weapons.is_aiming() and _bottom.visible
	if is_aiming != _aim.visible:
		_aim.visible = is_aiming
		_show_target(null if is_aiming else _player.actions.target)
	_aim.tightness = _player.weapons.draw
	_dot.visible = (Settings.read(&"centre_dot") or _player.builder.is_removing) and _bottom.visible and not is_aiming


func _build() -> void:
	_hurt_look.shader = preload("res://shaders/hurt_edge.gdshader")
	_hurt.material = _hurt_look
	_hurt.visible = false
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hurt)
	_hurt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var needs := HBoxContainer.new()
	needs.add_theme_constant_override("separation", 6)
	_pin(needs, Control.PRESET_BOTTOM_LEFT, Vector2(28, -26))
	resized.connect(_fit_quick_bar.bind(needs))
	for need: Array in [[&"health", WildTheme.DANGER.lightened(0.1), "Health"], [&"hunger", WildTheme.EMBER, "Hunger"], [&"thirst", WildTheme.WATER, "Thirst"], [&"warmth", Color("dcb25a"), "Warmth"], [&"rest", Color("b3a5d6"), "Rest"]]:
		_needs[need[0]] = NeedGauge.new(load("res://assets/ui/%s.svg" % need[0]), need[1], need[2])
		needs.add_child(_needs[need[0]])
	_bottom.add_theme_constant_override("separation", 8)
	_bottom.alignment = BoxContainer.ALIGNMENT_END
	_pin(_bottom, Control.PRESET_CENTER_BOTTOM, Vector2(0, -26))
	_held_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bottom.add_child(_held_name)
	_stamina.show_percentage = false
	_stamina.custom_minimum_size = Vector2(0, 5)
	_stamina.modulate.a = 0.0
	_stamina.add_theme_stylebox_override("fill", WildTheme.box(Color("d9cf9c"), 3, Color.TRANSPARENT, 0))
	_bottom.add_child(_stamina)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	_bottom.add_child(bar)
	for i in Player.QUICK_SLOTS:
		var slot := ItemSlot.new(i)
		slot.custom_minimum_size = Vector2.ONE * 66.0
		slot.hint = _short(InputActions.prompt(StringName("quick_%d" % (i + 1)), false))
		bar.add_child(slot)
		_quick.append(slot)
	_clock_box.add_theme_constant_override("separation", 0)
	_pin(_clock_box, Control.PRESET_TOP_RIGHT, Vector2(-30, 24))
	var day_row := HBoxContainer.new()
	day_row.alignment = BoxContainer.ALIGNMENT_END
	_clock_box.add_child(day_row)
	_sky_icon.custom_minimum_size = Vector2(24, 24)
	_sky_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sky_icon.modulate = Color("f0dcae")
	day_row.add_child(_sky_icon)
	day_row.add_child(_day)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock_box.add_child(_clock)
	_build_prompt()
	_build_work()
	_feed.add_theme_constant_override("separation", 6)
	_feed.alignment = BoxContainer.ALIGNMENT_END
	_pin(_feed, Control.PRESET_BOTTOM_RIGHT, Vector2(-30, -30))
	_pin(captions, Control.PRESET_CENTER_RIGHT, Vector2(-30, -60))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.modulate.a = 0.0
	_pin(_message, Control.PRESET_CENTER_TOP, Vector2(0, 112))


func _build_prompt() -> void:
	_prompt.add_theme_stylebox_override("panel", WildTheme.box(Color(0.04, 0.05, 0.04, 0.72), 5, WildTheme.LINE, 9, 12))
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 22)
	_prompt.add_child(halves)
	for half: Array in [[_prompt_key, _prompt_verb, _prompt_title], [_apart_key, _apart_verb, _apart_title]]:
		var row := HBoxContainer.new()
		halves.add_child(row)
		_prompt_halves.append(row)
		var key := PanelContainer.new()
		key.add_theme_stylebox_override("panel", WildTheme.box(WildTheme.TEXT, 4, Color.TRANSPARENT, 2, 9))
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_child(half[0])
		row.add_child(key)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", -2)
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(words)
		words.add_child(half[1])
		words.add_child(half[2])
	_prompt_work.show_percentage = false
	_prompt_work.max_value = 1.0
	_prompt_work.custom_minimum_size = Vector2(120, 5)
	_prompt_title.add_sibling(_prompt_work)
	_pin(_prompt, Control.PRESET_CENTER_BOTTOM, Vector2(0, -210))


## The quick bar gives way to the needs beside it when the window is narrow.
func _fit_quick_bar(needs: Control) -> void:
	var beside := needs.offset_left + needs.get_combined_minimum_size().x + 18.0
	var side := clampf((size.x - beside * 2.0) / Player.QUICK_SLOTS - 6.0, 44.0, 66.0)
	for slot in _quick:
		slot.custom_minimum_size = Vector2.ONE * side


## What the hands are busy with, above the needs.
func _build_work() -> void:
	_work.add_child(_work_view)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_work.add_child(column)
	column.add_child(_work_name)
	column.add_child(_work_time)
	_pin(_work, Control.PRESET_BOTTOM_LEFT, Vector2(32, WORK_ABOVE))
	_ailments.add_theme_constant_override("separation", 8)
	_pin(_ailments, Control.PRESET_BOTTOM_LEFT, Vector2(30, -98))


func _show_work() -> void:
	var queue := _player.crafting
	_work.visible = _bottom.visible and (not queue.jobs.is_empty() or _work_view.is_finishing())
	if not _work.visible or queue.jobs.is_empty():
		return
	var above := WORK_ABOVE - (44.0 if _ailments.visible else 0.0)
	if _work.offset_bottom != above:
		_work.offset_top = above - _work.size.y
		_work.offset_bottom = above
	var item := Session.recipes.picture_item(queue.jobs[0].recipe)
	_work_view.show_work(queue.jobs[0].recipe, queue.jobs[0].fraction(), queue.waiting_for.is_empty() and _player.can_work())
	_work_name.text = item.display_name
	_work_time.text = "%s left" % WorkStrip.time_text(WorkStrip.seconds_left(queue.jobs[0], queue.pace)) if queue.waiting_for.is_empty() else queue.waiting_for


## Once, early in a new game, as soon as there is something to make.
func _hint_at_crafting() -> void:
	if _was_told_to_craft or _game.played_seconds > 1200.0 or _game.guide.is_wanted():
		return
	for recipe in Session.recipes.for_station(&""):
		if _player.crafting.problem_with(recipe, 1, _player.inventory).is_empty():
			_was_told_to_craft = true
			show_message("You can make something from this. Press %s to craft." % InputActions.prompt(&"crafting", _uses_gamepad), 6.0)
			return


func _refresh_prompt() -> void:
	_show_target(_player.actions.target)
	_show_removal()


## Shown for all that can be taken away from here, beside what else can be done with it.
func _show_removal() -> void:
	var builder := _player.builder
	var removal := builder.removal
	_prompt_halves[1].visible = removal != null and removal.is_there(builder.buildings)
	if _prompt_halves[1].visible:
		_apart_key.text = InputActions.prompt(&"use_item" if builder.is_removing else &"take_down", _uses_gamepad)
		_apart_verb.text = removal.verb()
		var problem := removal.problem(_game.stations)
		var is_named := removal.station == null or builder.is_removing or _player.actions.target == null or _player.actions.target.station != removal.station
		_apart_title.text = removal.title() if is_named else ""
		if not problem.is_empty():
			_apart_title.text += (" · " if is_named else "") + problem
		elif not builder.doomed.is_empty() and builder.doomed[0] == removal.placed:
			_apart_verb.text = "Press again"
			_apart_title.text = "%s and %d more" % [removal.title(), builder.doomed.size() - 1]
		elif removal.falling.size() > 1:
			_apart_title.text = "%s and %d more" % [removal.title(), removal.falling.size() - 1]
		_apart_title.visible = not _apart_title.text.is_empty()
		_apart_key.get_parent_control().modulate.a = 1.0 if problem.is_empty() else 0.35
		var is_loud := not problem.is_empty() or _apart_verb.text == "Press again"
		_apart_title.add_theme_color_override("font_color", WildTheme.shown(WildTheme.EMBER if is_loud else WildTheme.MUTED))
	_show_prompt()


func _show_prompt() -> void:
	# Whoever takes down does not want to open doors by mistake, but may see both.
	_prompt.visible = _bottom.visible and not _aim.visible and (_prompt_halves[0].visible or _prompt_halves[1].visible)


func _show_target(target: ActionTarget) -> void:
	_prompt_halves[0].visible = target != null
	_show_prompt()
	if target == null:
		return
	_prompt_key.text = InputActions.prompt(&"interact", _uses_gamepad)
	_prompt_key.get_parent_control().modulate.a = 1.0 if target.allowed else 0.35
	_prompt_verb.text = target.verb
	_prompt_title.text = target.title if target.allowed else "%s · %s" % [target.title, target.reason]
	_prompt_title.add_theme_color_override("font_color", WildTheme.shown(WildTheme.MUTED if target.allowed else WildTheme.EMBER))
	_prompt_work.visible = target.progress > 0.0
	_prompt_work.value = target.progress


func _refresh_quick_bar() -> void:
	for slot in _quick:
		slot.show_stack(_player.inventory.stack_at(slot.index))


func _show_held_name() -> void:
	var stack := _player.held_stack()
	var how := ItemFacts.how_to_use(stack.item, _uses_gamepad) if stack != null else ""
	_held_name.text = stack.item.display_name if stack != null else ""
	if not how.is_empty():
		_held_name.text += "\n" + how
	if _name_tween != null:
		_name_tween.kill()
	_held_name.modulate.a = 1.0
	_name_tween = create_tween()
	_name_tween.tween_interval(1.4 if how.is_empty() else 4.0)
	_name_tween.tween_property(_held_name, "modulate:a", 0.0, 0.5)


func _add_to_feed(icon: Texture2D, text: String) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	var picture := TextureRect.new()
	picture.texture = icon
	picture.custom_minimum_size = Vector2(38, 38)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	row.add_child(picture)
	row.add_child(WildTheme.over_world(WildTheme.label(text, 22)))
	_feed.add_child(row)
	if _feed.get_child_count() > FEED_LIMIT:
		_feed.get_child(0).free()
	var tween := row.create_tween()
	tween.tween_interval(FEED_SECONDS)
	tween.tween_property(row, "modulate:a", 0.0, 0.5)
	tween.tween_callback(row.queue_free)


## Anchors a control to an edge so that it grows inwards from there.
func _pin(control: Control, preset: Control.LayoutPreset, offset: Vector2) -> void:
	add_child(control)
	control.set_anchors_and_offsets_preset(preset)
	control.grow_horizontal = Control.GROW_DIRECTION_BEGIN if control.anchor_left >= 1.0 else (Control.GROW_DIRECTION_BOTH if control.anchor_left > 0.0 else Control.GROW_DIRECTION_END)
	control.grow_vertical = Control.GROW_DIRECTION_BEGIN if control.anchor_top >= 1.0 else Control.GROW_DIRECTION_END
	control.offset_left = offset.x
	control.offset_right = offset.x
	control.offset_top = offset.y
	control.offset_bottom = offset.y
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
