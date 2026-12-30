class_name CraftingPanel
extends ScreenCentre
## What can be made, and from what. Recipes on the left with their parts beside them, the
## chosen one on the right with where every part comes from, the work itself below.
## Works for bare hands and for any station. What is too big for the hands is only chosen here:
## then a place for it is looked for in the world, see PlayerSites.

signal backpack_wanted
signal closed

## The first tab, before those of the groups.
const READY := -1
const TAB_NAMES: Dictionary[int, String] = {
	READY: "Ready now", RecipeDefinition.Group.TOOLS: "Tools", RecipeDefinition.Group.FIRE: "Fire", RecipeDefinition.Group.CLOTHING: "Clothing",
	RecipeDefinition.Group.MATERIALS: "Materials", RecipeDefinition.Group.FURNITURE: "Furniture", RecipeDefinition.Group.FOOD: "Food",
}
const HEIGHT := 566.0
const LEAST_HEIGHT := 330.0
## Title, tabs, work and edges around the columns.
const AROUND := 326.0
const LIST_WIDTH := 500.0
const DETAILS_WIDTH := 440.0
const MOST_USES := 8

var _player: Player
var _station: Station
var _tab: int = READY
var _chosen: RecipeDefinition
var _amount: int = 1
## Recipes looked at before following a part to its own.
var _trail: Array[RecipeDefinition] = []
var _rows: Array[RecipeRow] = []
var _title := WildTheme.heading("", 32)
var _tabs := HBoxContainer.new()
var _tab_buttons: Dictionary[int, Button] = {}
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _nothing := WildTheme.label("", 20, WildTheme.MUTED)
var _picture := TextureRect.new()
var _name := WildTheme.heading("", 28)
var _facts := WildTheme.label("", 18, WildTheme.EMBER)
var _text := WildTheme.label("", 18, WildTheme.MUTED)
var _back: Button
var _parts := VBoxContainer.new()
var _uses_title := WildTheme.label("Used for", 17, WildTheme.MUTED)
var _uses := HBoxContainer.new()
var _problem := WildTheme.label("", 18, WildTheme.EMBER)
var _less: Button
var _more: Button
var _amount_text := WildTheme.label("1", 24, WildTheme.TEXT, WildTheme.BOLD_FONT)
var _make: Button
var _work := WorkStrip.new()
## Shows at a station what the hands do meanwhile.
var _hand_work := WorkStrip.new()
var _box := StationBox.new()
var _backpack: Button


func setup(player: Player, stations: StationField) -> void:
	_player = player
	_build()
	_box.setup(player, stations)
	_box.removed.connect(closed.emit)
	_player.inventory.changed.connect(_refresh)
	_player.crafting.changed.connect(_refresh)
	get_parent_control().resized.connect(_use_height)


## Opens for a station, or for bare hands when it is null. `wanted` is looked at first.
func open(station: Station, wanted: RecipeDefinition = null) -> void:
	_station = station
	_work.use(_player.crafting if station == null else station.state.queue)
	_work.idle_text = "What you make is put together here. You can walk on meanwhile." if station == null else ("Put something on the fire." if station.state.definition.burns else "Nothing in work. It goes on while you are away.")
	_hand_work.use(_player.crafting if station != null else null)
	visible = true
	_title.text = station.state.definition.display_name if station != null else "Crafting"
	_backpack.visible = station == null
	_tabs.visible = station == null
	_box.show_station(station)
	_trail.clear()
	var tab := READY
	if station == null:
		var ready_now := _recipes_of(READY)
		if wanted != null and not ready_now.has(wanted):
			tab = wanted.group
		elif ready_now.is_empty():
			tab = RecipeDefinition.Group.TOOLS
	_fill_list(tab)
	_use_height()
	_look_at(wanted if wanted != null and _row_of(wanted) != null else _rows[0].recipe)
	_row_of(_chosen).grab_focus()


func close() -> void:
	visible = false
	_box.show_station(null)


## Lists get shorter before anything has to be drawn smaller.
func _use_height() -> void:
	var around := AROUND + (WorkStrip.SIDE + 12.0 if _hand_work.visible else 0.0)
	_scroll.custom_minimum_size.y = clampf(get_parent_control().size.y - around, LEAST_HEIGHT, HEIGHT)


func _build() -> void:
	var frame := PanelContainer.new()
	add_child(frame)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	frame.add_child(page)
	var top := HBoxContainer.new()
	page.add_child(top)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_title)
	_backpack = WildTheme.button("Backpack", func() -> void: backpack_wanted.emit(), false)
	top.add_child(_backpack)
	top.add_child(WildTheme.button("Close", func() -> void: closed.emit(), false))
	_tabs.add_theme_constant_override("separation", 6)
	page.add_child(_tabs)
	var tabs := ButtonGroup.new()
	for tab in TAB_NAMES:
		var button := WildTheme.button(TAB_NAMES[tab], func() -> void: _open_tab(tab), false)
		button.toggle_mode = true
		button.button_group = tabs
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		WildTheme.resize_text(button, 19)
		_tabs.add_child(button)
		_tab_buttons[tab] = button
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 26)
	page.add_child(columns)
	_scroll.custom_minimum_size = Vector2(LIST_WIDTH, HEIGHT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	columns.add_child(_scroll)
	var padding := MarginContainer.new()
	padding.add_theme_constant_override("margin_right", 14)
	padding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(padding)
	_list.add_theme_constant_override("separation", 5)
	padding.add_child(_list)
	_nothing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_build_details(columns)
	_box.custom_minimum_size.x = 300
	columns.add_child(_box)
	page.add_child(HSeparator.new())
	for strip: WorkStrip in [_work, _hand_work]:
		page.add_child(strip)
		strip.cancelled.connect(func(job: CraftingQueue.Job) -> void: _cancel(strip.queue, job))
		strip.focus_lost.connect(func() -> void: _focus_something())


func _build_details(columns: HBoxContainer) -> void:
	var side := VBoxContainer.new()
	side.custom_minimum_size.x = DETAILS_WIDTH
	side.add_theme_constant_override("separation", 6)
	columns.add_child(side)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	side.add_child(head)
	RecipeRow.show_picture(_picture, null, 72)
	head.add_child(_picture)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(words)
	for text: Label in [_name, _facts, _text, _problem]:
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 300 if text in [_name, _facts] else DETAILS_WIDTH
	words.add_child(_name)
	words.add_child(_facts)
	_back = WildTheme.button("‹ Back", _go_back, false)
	_back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	head.add_child(_back)
	side.add_child(_text)
	var caption := HBoxContainer.new()
	side.add_child(caption)
	var made_from := WildTheme.label("Made from", 17, WildTheme.MUTED)
	made_from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_child(made_from)
	caption.add_child(WildTheme.label("you have / it takes", 17, WildTheme.MUTED))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size.y = PartTile.HEIGHT
	scroll.follow_focus = true
	side.add_child(scroll)
	_parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parts.add_theme_constant_override("separation", 4)
	scroll.add_child(_parts)
	var uses := HBoxContainer.new()
	uses.custom_minimum_size.y = 44
	side.add_child(uses)
	_uses_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	uses.add_child(_uses_title)
	_uses.add_theme_constant_override("separation", 5)
	uses.add_child(_uses)
	side.add_child(_problem)
	var bottom := HBoxContainer.new()
	side.add_child(bottom)
	_less = WildTheme.button("−", func() -> void: _change_amount(-1), false)
	_more = WildTheme.button("+", func() -> void: _change_amount(1), false)
	_amount_text.custom_minimum_size.x = 40
	_amount_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for part: Control in [_less, _amount_text, _more]:
		bottom.add_child(part)
	for button: Button in [_less, _more]:
		button.custom_minimum_size.x = 48
	_make = WildTheme.button("Make", _start)
	_make.alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_child(_make)


func _here() -> StringName:
	return _station.state.definition.work_kind() if _station != null else &""


## Whether it can be made right here, by hand or at the open station.
func _is_here(recipe: RecipeDefinition) -> bool:
	if _is_big(recipe):
		return _player.sites.has_bench_for(recipe)
	return recipe.station == &"" or recipe.station == _here() or CraftingQueue.is_free


## Whether it is built where it will stand.
static func _is_big(recipe: RecipeDefinition) -> bool:
	return Session.recipes.raised_by(recipe) != null


## Whether the open station does the work, and not the hands.
func _is_for_station(recipe: RecipeDefinition) -> bool:
	return not _is_big(recipe) and recipe.station != &"" and recipe.station == _here()


## With bare hands the tabs also show what is made elsewhere, after the rest.
func _recipes_of(tab: int) -> Array[RecipeDefinition]:
	if _station != null:
		return _known_first(Session.recipes.for_station(_here()))
	var by_hand := Session.recipes.for_station(&"")
	if tab == READY:
		var found: Array[RecipeDefinition] = []
		for state: RecipeRow.State in [RecipeRow.State.READY, RecipeRow.State.WITH_PARTS]:
			found.append_array((Session.recipes.all() if CraftingQueue.is_free else _within_reach(by_hand)).filter(func(recipe: RecipeDefinition) -> bool: return _state_of(recipe) == state))
		return found
	var found := by_hand.filter(func(recipe: RecipeDefinition) -> bool: return recipe.group == tab)
	for recipe in Session.recipes.all():
		if recipe.group == tab and recipe.station != &"":
			found.append(recipe)
	return _known_first(found)


## What the hands can make, and what needs a workbench that is close by.
func _within_reach(by_hand: Array[RecipeDefinition]) -> Array[RecipeDefinition]:
	var found := by_hand.duplicate()
	found.append_array(Session.recipes.all().filter(func(recipe: RecipeDefinition) -> bool: return recipe.station != &"" and _is_big(recipe) and _is_here(recipe)))
	return found


func _known_first(recipes: Array[RecipeDefinition]) -> Array[RecipeDefinition]:
	var known := recipes.filter(_player.knowledge.knows)
	known.append_array(recipes.filter(func(recipe: RecipeDefinition) -> bool: return not _player.knowledge.knows(recipe)))
	return known


func _state_of(recipe: RecipeDefinition) -> RecipeRow.State:
	if not _player.knowledge.knows(recipe):
		return RecipeRow.State.UNKNOWN
	if not _is_here(recipe):
		return RecipeRow.State.MISSING
	var plan := _plan(recipe, 1)
	if not plan.is_possible():
		return RecipeRow.State.MISSING
	return RecipeRow.State.READY if plan.steps.size() == 1 else RecipeRow.State.WITH_PARTS


func _plan(recipe: RecipeDefinition, count: int) -> CraftingPlan:
	var taken := _player.crafting.reserved()
	if recipe.station != &"" or _is_big(recipe):
		# A station, or a building site, can count on what the hands are making for it.
		for job in _player.crafting.jobs:
			for id in job.recipe.results:
				taken[id] = taken.get(id, 0) - job.recipe.results[id] * job.count
	return CraftingPlan.of(recipe, count, _player.inventory, Session.recipes, taken)


func _open_tab(tab: int) -> void:
	_trail.clear()
	_fill_list(tab)
	if _rows.is_empty():
		_refresh()
	else:
		_look_at(_rows[0].recipe)


func _fill_list(tab: int) -> void:
	_tab = tab
	for other in _tab_buttons:
		_tab_buttons[other].set_pressed_no_signal(other == tab)
	for child in _list.get_children():
		_list.remove_child(child)
		if child != _nothing:
			child.queue_free()
	_rows.clear()
	for recipe in _recipes_of(tab):
		_add_row(recipe)
	if _rows.is_empty():
		_nothing.text = "Nothing yet. Pick up branches and stones and cut some nettles, then look here again. The other tabs show what everything is made from."
		_list.add_child(_nothing)
	_scroll.scroll_vertical = 0


func _add_row(recipe: RecipeDefinition) -> void:
	var note := ""
	if _is_big(recipe):
		note = "" if _is_here(recipe) else "near a " + ItemSources.station_name(recipe.station)
	elif recipe.station != _here() and recipe.station != &"":
		note = "at a " + ItemSources.station_name(recipe.station)
	var row := RecipeRow.new(recipe, Session.recipes.picture_item(recipe), note if _player.knowledge.knows(recipe) else "not known yet")
	row.focus_entered.connect(func() -> void: _choose(row))
	row.pressed.connect(func() -> void: _choose(row))
	# A double click, or a second press on the same recipe, makes it at once.
	row.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if (click != null and click.double_click and click.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed(&"ui_accept"):
			_start())
	_list.add_child(row)
	_rows.append(row)


func _row_of(recipe: RecipeDefinition) -> RecipeRow:
	for row in _rows:
		if row.recipe == recipe:
			return row
	return null


func _choose(row: RecipeRow) -> void:
	if _chosen != row.recipe:
		_trail.clear()
		Sounds.play_flat(&"ui_move", -6.0)
	_look_at(row.recipe)


func _look_at(recipe: RecipeDefinition) -> void:
	if _chosen != recipe:
		_chosen = recipe
		_amount = 1
	_refresh()


## Follows a part to the recipe that makes it.
func _follow(recipe: RecipeDefinition) -> void:
	_trail.append(_chosen)
	_go_to(recipe)


func _go_back() -> void:
	if not _trail.is_empty():
		_go_to(_trail.pop_back())


func _go_to(recipe: RecipeDefinition) -> void:
	if _station == null and _row_of(recipe) == null:
		_fill_list(recipe.group)
	_look_at(recipe)
	if _row_of(recipe) != null:
		_scroll.ensure_control_visible.call_deferred(_row_of(recipe))
	_focus_something()


func _focus_something() -> void:
	(_make if not _make.disabled else (_back if _back.visible else (_row_of(_chosen) if _row_of(_chosen) != null else _rows[0]))).grab_focus()


func _is_feasible(count: int) -> bool:
	if count > (1 if _is_big(_chosen) else CraftingQueue.MOST_AT_ONCE) or not _is_here(_chosen):
		return false
	return _plan(_chosen, count).is_possible()


## Whether the hands are still busy with the parts for work at a station.
func _is_on_the_way(plan: CraftingPlan) -> bool:
	if _is_big(_chosen):
		return plan.is_possible() and plan.steps.size() == 1 and _player.crafting.possible(_chosen, _player.inventory) < 1
	return _is_for_station(_chosen) and plan.is_possible() and plan.steps.size() == 1 and _station != null \
			and _station.state.queue.possible(_chosen, _player.inventory) < _amount


func _change_amount(by: int) -> void:
	if by < 0 or _is_feasible(_amount + by):
		_amount = maxi(_amount + by, 1)
	_refresh()


func _start() -> void:
	var problem := ""
	if not _player.knowledge.knows(_chosen):
		problem = "unknown"
	elif not _is_here(_chosen):
		problem = "elsewhere"
	else:
		var plan := _plan(_chosen, _amount)
		if _is_big(_chosen):
			_build_it(plan)
			return
		if not _is_for_station(_chosen):
			problem = _player.crafting.add_plan(plan, _player.inventory)
		elif _is_on_the_way(plan):
			problem = "in work"
		elif plan.steps.size() == 1 or not plan.is_possible():
			problem = _station.state.queue.add(_chosen, _amount, _player.inventory)
		else:
			# The hands make the parts, then the station can begin.
			plan.steps.pop_back()
			problem = _player.crafting.add_plan(plan, _player.inventory)
	Sounds.play_flat(&"ui_accept" if problem.is_empty() else &"ui_back")
	if problem.is_empty():
		_amount = 1
		_refresh()


## The hands make what is lacking. When all of it is there, the list closes and a place is
## looked for.
func _build_it(plan: CraftingPlan) -> void:
	var problem := ""
	if _is_on_the_way(plan):
		problem = "in work"
	elif plan.is_possible() and plan.steps.size() > 1:
		plan.steps.pop_back()
		problem = _player.crafting.add_plan(plan, _player.inventory)
	else:
		problem = _player.sites.choose(_chosen)
	Sounds.play_flat(&"ui_accept" if problem.is_empty() else &"ui_back")
	if _player.sites.is_choosing() and problem.is_empty():
		closed.emit()
	elif problem.is_empty():
		_refresh()


func _refresh() -> void:
	if not visible or _chosen == null:
		return
	if _station != null and _hand_work.visible != not _player.crafting.jobs.is_empty():
		_hand_work.visible = not _hand_work.visible
		_use_height()
	elif _station == null:
		_hand_work.visible = false
		_use_height()
	if _station == null:
		var ready_now := _recipes_of(READY)
		_tab_buttons[READY].text = "Ready now  ·  %d" % ready_now.size()
		if _tab == READY:
			# New ones come at the end, so that nothing moves away under the pointer.
			for recipe in ready_now:
				if _row_of(recipe) == null:
					_nothing.get_parent().remove_child(_nothing) if _nothing.get_parent() != null else null
					_add_row(recipe)
	for row in _rows:
		row.show_state(_state_of(row.recipe), _player.inventory)
		row.set_pressed_no_signal(row.recipe == _chosen)
	while _amount > 1 and not _is_feasible(_amount):
		_amount -= 1
	_show_details()


func _show_details() -> void:
	var item := Session.recipes.picture_item(_chosen)
	var given := _chosen.results[item.id]
	_picture.texture = item.icon
	_name.text = item.display_name + (" ×%d" % given if given > 1 else "")
	_text.text = item.description
	_facts.text = ItemFacts.effects(item)
	_facts.visible = not _facts.text.is_empty()
	_back.visible = not _trail.is_empty()
	var is_here := _is_here(_chosen)
	var plan := _plan(_chosen, _amount)
	_show_parts(plan, is_here)
	_show_uses(item.id)
	_amount_text.text = str(_amount)
	for part: Control in [_less, _amount_text, _more]:
		part.visible = not _is_big(_chosen)
	_less.disabled = _amount <= 1
	_more.disabled = not _is_feasible(_amount + 1)
	_problem.text = _what_to_say(plan, is_here)
	_problem.add_theme_color_override("font_color", WildTheme.shown(WildTheme.EMBER if not is_here or not plan.is_possible() or plan.steps.size() > 1 else WildTheme.MUTED))
	var queue := (_station.state.queue if _is_for_station(_chosen) else _player.crafting) if is_here else null
	_make.disabled = queue == null or not plan.is_possible() or _is_on_the_way(plan) or queue.jobs.size() + plan.steps.size() > CraftingQueue.JOB_LIMIT
	var is_known := _player.knowledge.knows(_chosen)
	_picture.modulate = Color.WHITE if is_known else Color(0, 0, 0, 0.6)
	if not is_known:
		_problem.text = _player.knowledge.how_to_learn(_chosen) + "."
		_problem.add_theme_color_override("font_color", WildTheme.EMBER)
		_make.disabled = true
		_make.text = "Not known yet"
		return
	# Skill makes the hands quicker, but not a fire.
	var hands := WorldClock.LIVED_PER_SECOND * _player.crafting.pace
	var own := _chosen.minutes * _amount / (hands if _chosen.station == &"" or _is_big(_chosen) else WorldClock.LIVED_PER_SECOND)
	var parts := (plan.minutes() - _chosen.minutes * _amount) / hands
	if _is_big(_chosen) and (plan.steps.size() == 1 or not plan.is_possible()):
		_make.text = "Choose a place"
		if plan.is_possible() and is_here and not _is_on_the_way(plan):
			_problem.text += " It is built right where it will stand: %s." % SiteCard.time_text(_chosen, _player.crafting.pace).to_lower()
	elif (_is_big(_chosen) or _chosen.station != &"") and is_here and plan.steps.size() > 1 and plan.is_possible():
		_make.text = "Make the parts  ·  %s" % WorkStrip.time_text(parts)
	elif CraftingQueue.is_instant:
		_make.text = "Make  ·  at once"
	else:
		_make.text = "Make  ·  %s" % WorkStrip.time_text(own + (parts if plan.is_possible() else 0.0))


## The one sentence above the button.
func _what_to_say(plan: CraftingPlan, is_here: bool) -> String:
	if not is_here and _is_big(_chosen):
		return "It has to be built near a %s. Come closer to one." % ItemSources.station_name(_chosen.station)
	if not is_here:
		return "This is made at a %s. Go there and open it." % ItemSources.station_name(_chosen.station)
	if CraftingQueue.is_free:
		return "It takes nothing while free crafting is on."
	if not plan.missing.is_empty():
		var lacking: PackedStringArray = []
		for id in plan.missing:
			lacking.append("%d %s" % [plan.missing[id], Session.catalogue.find(id).display_name.to_lower()])
		return "Still to get: " + ", ".join(lacking)
	if plan.missing_tool != &"":
		return "You need " + ItemDefinition.a_tool(plan.missing_tool)
	if _player.crafting.jobs.size() + plan.steps.size() > CraftingQueue.JOB_LIMIT:
		return "Too many jobs are waiting already"
	if _is_on_the_way(plan):
		return "Your hands are still making the parts."
	if plan.steps.size() > 1:
		var first: PackedStringArray = []
		for step in plan.steps.slice(0, -1):
			var recipe: RecipeDefinition = step["recipe"]
			first.append("%d %s" % [step["count"] * recipe.results[recipe.main_result()], Session.recipes.picture_item(recipe).display_name.to_lower()])
		return "Makes the parts first: " + ", ".join(first)
	return "You have everything for it."


func _show_parts(plan: CraftingPlan, is_here: bool) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var had_focus := focus != null and _parts.is_ancestor_of(focus)
	for child in _parts.get_children():
		_parts.remove_child(child)
		child.queue_free()
	var made := {}
	for step in plan.steps:
		made[(step["recipe"] as RecipeDefinition).main_result()] = true
	var is_low := _chosen.ingredients.size() + (1 if _chosen.tool != &"" else 0) + (0 if is_here else 1) > 2
	for id in _chosen.ingredients:
		var item := Session.catalogue.find(id)
		var needed := _chosen.ingredients[id] * _amount
		var have := _player.inventory.count_of(id)
		var recipe := ItemSources.best_recipe(id)
		var is_made := have < needed and made.has(id) and not plan.missing.has(id) and plan.is_possible()
		_add_tile(PartTile.new(item.icon, item.display_name, ItemSources.line(id), "free" if CraftingQueue.is_free else "%d / %d" % [have, needed], WildTheme.MOSS if have >= needed or CraftingQueue.is_free else (WildTheme.EMBER if is_made else WildTheme.DANGER), recipe != null, is_low), recipe)
	if _chosen.tool != &"":
		var slot := _player.inventory.find_tool(_chosen.tool)
		var tool_item := _player.inventory.stack_at(slot).item if slot != Inventory.NO_SLOT else _tool_for(_chosen.tool)
		var recipe := Session.recipes.by_hand(tool_item.id)
		_add_tile(PartTile.new(tool_item.icon, tool_item.display_name, "A tool. You keep it.", "have it" if slot != Inventory.NO_SLOT else ("not needed" if CraftingQueue.is_free else "missing"), WildTheme.MOSS if slot != Inventory.NO_SLOT or CraftingQueue.is_free else WildTheme.DANGER, recipe != null, is_low), recipe)
	if not is_here:
		var kit := _kit_of(_chosen.station)
		if kit != null:
			_add_tile(PartTile.new(kit.icon, ("Near a " if _is_big(_chosen) else "At a ") + ItemSources.station_name(_chosen.station), "Build one first" if _is_big(_chosen) else "Build one, then open it", "", WildTheme.MUTED, true, is_low), Session.recipes.by_hand(kit.id))
	if had_focus:
		_focus_something()


func _add_tile(tile: PartTile, recipe: RecipeDefinition) -> void:
	if recipe != null:
		tile.pressed.connect(_follow.bind(recipe))
	_parts.add_child(tile)


func _show_uses(id: StringName) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	var had_focus := focus != null and _uses.is_ancestor_of(focus)
	for child in _uses.get_children():
		_uses.remove_child(child)
		child.queue_free()
	var shown := {}
	for recipe in ItemSources.used_in(id):
		var item := Session.recipes.picture_item(recipe)
		if shown.has(item) or shown.size() >= MOST_USES:
			continue
		shown[item] = true
		var button := WildTheme.button("", _follow.bind(recipe), false)
		button.icon = item.icon
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = Vector2(42, 42)
		button.add_theme_stylebox_override("normal", WildTheme.box(Color(1, 1, 1, 0.045), 4, WildTheme.LINE, 3))
		button.add_theme_stylebox_override("hover", WildTheme.box(Color(1, 1, 1, 0.12), 4, Color(WildTheme.TEXT, 0.35), 3))
		button.add_theme_stylebox_override("focus", WildTheme.box(Color(WildTheme.EMBER, 0.12), 4, WildTheme.EMBER, 3))
		button.tooltip_text = item.display_name
		button.accessibility_name = button.tooltip_text
		_uses.add_child(button)
	(_uses_title.get_parent() as Control).visible = not shown.is_empty()
	if had_focus:
		_focus_something()


static func _tool_for(tag: StringName) -> ItemDefinition:
	var found: ItemDefinition
	for id in Session.catalogue.ids():
		var item := Session.catalogue.find(id)
		if item.tool_tag == tag and (found == null or Session.recipes.by_hand(id) != null):
			found = item
	return found


## The thing in the pack that becomes a station when it is set up.
static func _kit_of(station: StringName) -> ItemDefinition:
	for id in Session.catalogue.ids():
		var item := Session.catalogue.find(id)
		if item.places != null and item.places.id == station and Session.recipes.by_hand(id) != null:
			return item
	return null


static func need_line(item: ItemDefinition, have: int, needed: int) -> HBoxContainer:
	var line := HBoxContainer.new()
	var icon := TextureRect.new()
	RecipeRow.show_picture(icon, item.icon, 32)
	line.add_child(icon)
	var title := WildTheme.label(item.display_name, 20)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(WildTheme.label("%d / %d" % [have, needed], 20, WildTheme.MOSS if have >= needed else WildTheme.DANGER, WildTheme.BOLD_FONT))
	return line


func _cancel(queue: CraftingQueue, job: CraftingQueue.Job) -> void:
	for stack in queue.cancel(queue.jobs.find(job)):
		_player.actions.give(stack.item, stack.count, stack.durability)
	Sounds.play_flat(&"ui_back")


## The line is only in the list while there is nothing else to show.
func _exit_tree() -> void:
	if _nothing.get_parent() == null:
		_nothing.queue_free()
