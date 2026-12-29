class_name JournalPanel
extends PanelContainer
## What the player learned and found: skills, the pages of those who were here before, and
## the kinds of places on the island.

signal closed
signal map_wanted(place: Place)

enum Tab { SKILLS, PAGES, PLACES, NOTES }

const TITLES: Dictionary[Tab, String] = {Tab.SKILLS: "Skills", Tab.PAGES: "Pages", Tab.PLACES: "Places", Tab.NOTES: "Notes"}
const WIDE := 916.0
const LIST := 286.0
const PAPER := Color("dccba4")
const INK := Color("33261b")

var _game: Game
var _tab := Tab.SKILLS
var _page: JournalPage
## Where a page that was just read points to, or null.
var _about: Place
var _tabs: Dictionary[Tab, Button] = {}
var _body := VBoxContainer.new()
var _back: Button


func setup(game: Game) -> void:
	_game = game
	var column := VBoxContainer.new()
	add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var title := WildTheme.heading("Journal")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	for tab in TITLES:
		var button := WildTheme.button(TITLES[tab], func() -> void: show_tab(tab), false)
		button.toggle_mode = true
		_tabs[tab] = button
		top.add_child(button)
	_body.custom_minimum_size = Vector2(WIDE, 0)
	column.add_child(_body)
	_back = WildTheme.button("Close", func() -> void: closed.emit())
	column.add_child(_back)


func open() -> void:
	visible = true
	_about = null
	show_tab(_tab)
	_back.grab_focus()


## Opens at a page that has just been taken.
func open_page(page: JournalPage, about: Place) -> void:
	visible = true
	_page = page
	_about = about
	show_tab(Tab.PAGES)
	_back.grab_focus()


func show_tab(tab: Tab) -> void:
	_tab = tab
	_refresh()


func _refresh() -> void:
	for tab in _tabs:
		_tabs[tab].set_pressed_no_signal(tab == _tab)
	var found := _game.places.discoveries
	_tabs[Tab.PAGES].text = "Pages  %d / %d" % [found.read.size(), found.pages.size()]
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_body.custom_minimum_size.y = clampf(get_viewport_rect().size.y - 250.0, 360.0, 520.0)
	match _tab:
		Tab.SKILLS:
			_body.add_child(_make_skills())
		Tab.PAGES:
			_body.add_child(_make_pages(found))
		Tab.PLACES:
			_body.add_child(_make_places(found))
		Tab.NOTES:
			_body.add_child(_make_notes())


func _scrolling(content: Control, wide: float) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	scroll.custom_minimum_size = Vector2(wide, _body.custom_minimum_size.y)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	return scroll


func _make_skills() -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	for skill in _game.player.skills.definitions:
		grid.add_child(SkillCard.new(skill, _game.player.skills, _game.player.knowledge))
	return _scrolling(grid, WIDE)


func _make_pages(found: Discoveries) -> Control:
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 22)
	if found.read.is_empty():
		var nothing := WildTheme.label("Nothing yet. People lived here before you, and they wrote things down. Look around old camps, cottages, caves and hilltops: a page tells how to make something, or where else to look.", 21, WildTheme.MUTED)
		nothing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nothing.custom_minimum_size.x = WIDE
		both.add_child(nothing)
		return both
	var shown: Array[JournalPage] = found.pages.filter(func(page: JournalPage) -> bool: return found.read.has(page.id))
	if _page == null or not shown.has(_page):
		_page = found.page(found.read[-1])
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	for page in shown:
		var button := WildTheme.button(page.title, func() -> void:
			_page = page
			_about = null
			_refresh.call_deferred())
		button.toggle_mode = true
		button.set_pressed_no_signal(page == _page)
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		list.add_child(button)
	var left := found.pages.size() - shown.size()
	if left > 0:
		list.add_child(WildTheme.label("%d more to be found" % left if left > 1 else "One more to be found", 18, WildTheme.MUTED))
	both.add_child(_scrolling(list, LIST))
	both.add_child(_make_paper(_page))
	return both


func _make_paper(page: JournalPage) -> Control:
	var wide := WIDE - LIST - 22.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	var sheet := PanelContainer.new()
	var paper := WildTheme.box(PAPER, 3, Color(0.35, 0.25, 0.14, 0.5), 26, 34)
	paper.shadow_color = Color(0, 0, 0, 0.4)
	paper.shadow_size = 7
	sheet.add_theme_stylebox_override("panel", paper)
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 12)
	sheet.add_child(words)
	words.add_child(WildTheme.label(page.title, 30, INK, WildTheme.HEADING_FONT))
	var text := WildTheme.label(page.text, 21, INK)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = wide - 90.0
	text.add_theme_constant_override("line_spacing", 4)
	words.add_child(text)
	column.add_child(sheet)
	if not page.teaches.is_empty():
		column.add_child(_make_lesson(page))
	if _about != null:
		var target := _about
		var away := target.at() - Vector2(_game.player.global_position.x, _game.player.global_position.z)
		var line := HBoxContainer.new()
		var say := WildTheme.label("On your map now: %s, %s %s" % [target.definition.display_name, MapPanel.distance_text(away.length()), CompassBar.direction_name(CompassBar.heading_to(away))], 19, WildTheme.EMBER)
		say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_child(say)
		line.add_child(WildTheme.button("Show it", func() -> void: map_wanted.emit(target), false))
		column.add_child(line)
	return _scrolling(column, wide)


func _make_lesson(page: JournalPage) -> Control:
	var line := HBoxContainer.new()
	line.add_child(WildTheme.label("You can make:", 19, WildTheme.MOSS, WildTheme.BOLD_FONT))
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 14)
	line.add_child(flow)
	var told := {}
	for id in page.teaches:
		var recipe := Session.recipes.find(id)
		var item := Session.recipes.picture_item(recipe) if recipe != null else null
		if item == null or told.has(item):
			continue
		told[item] = true
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 5)
		var picture := TextureRect.new()
		RecipeRow.show_picture(picture, item.icon, 32)
		one.add_child(picture)
		one.add_child(WildTheme.label(item.display_name, 19))
		flow.add_child(one)
	return line


## An empty sheet for whatever the player wants to remember.
func _make_notes() -> Control:
	var sheet := TextEdit.new()
	sheet.text = _game.notes
	sheet.placeholder_text = "Write down what you want to remember. It is saved with your game."
	sheet.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	sheet.caret_blink = true
	sheet.custom_minimum_size = Vector2(WIDE, _body.custom_minimum_size.y)
	var paper := WildTheme.box(PAPER, 3, Color(0.35, 0.25, 0.14, 0.5), 22, 28)
	for state: String in ["normal", "focus", "read_only"]:
		sheet.add_theme_stylebox_override(state, paper)
	sheet.add_theme_font_size_override("font_size", 21)
	sheet.add_theme_color_override("font_color", INK)
	sheet.add_theme_color_override("font_placeholder_color", Color(INK, 0.55))
	sheet.add_theme_color_override("caret_color", INK)
	sheet.add_theme_color_override("selection_color", Color(WildTheme.EMBER, 0.45))
	sheet.add_theme_constant_override("line_spacing", 5)
	sheet.text_changed.connect(func() -> void:
		if sheet.text.length() > Game.NOTES_LENGTH:
			var line := sheet.get_caret_line()
			var column := sheet.get_caret_column()
			sheet.text = sheet.text.left(Game.NOTES_LENGTH)
			sheet.set_caret_line(mini(line, sheet.get_line_count() - 1))
			sheet.set_caret_column(column)
		_game.notes = sheet.text)
	sheet.grab_focus.call_deferred()
	return sheet


func _make_places(found: Discoveries) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	var known := func(definition: PlaceDefinition) -> bool: return _game.world.places.places.any(func(place: Place) -> bool: return place.definition == definition and (found.has_found(place) or found.rumours.has(place.id)))
	var kinds := _game.world.places.definitions.filter(known)
	kinds.append_array(_game.world.places.definitions.filter(func(definition: PlaceDefinition) -> bool: return not known.call(definition)))
	for definition: PlaceDefinition in kinds:
		var all := _game.world.places.places.filter(func(place: Place) -> bool: return place.definition == definition)
		if all.is_empty():
			continue
		var seen := all.filter(func(place: Place) -> bool: return found.has_found(place)).size()
		var heard := all.filter(func(place: Place) -> bool: return found.rumours.has(place.id)).size()
		var is_known := seen > 0 or heard > 0
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", WildTheme.box(Color(1, 1, 1, 0.035 if is_known else 0.012), 5, WildTheme.LINE, 11, 14))
		card.custom_minimum_size = Vector2(SkillCard.WIDE, 84)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var sign := TextureRect.new()
		RecipeRow.show_picture(sign, definition.map_sign, 36)
		sign.modulate = WildTheme.EMBER if seen > 0 else Color(WildTheme.MUTED, 0.9 if is_known else 0.25)
		row.add_child(sign)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 1)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)
		var top := HBoxContainer.new()
		words.add_child(top)
		var title := WildTheme.label(definition.display_name if is_known else "Not found yet", 21, WildTheme.TEXT if is_known else Color(WildTheme.MUTED, 0.7), WildTheme.BOLD_FONT)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(title)
		if is_known:
			top.add_child(WildTheme.label("%d found" % seen if seen > 0 else "heard of", 18, WildTheme.EMBER if seen > 0 else WildTheme.MUTED))
			var text := WildTheme.label(definition.description if seen > 0 else "Somebody wrote about one. It is on your map.", 17, WildTheme.MUTED)
			text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			text.custom_minimum_size.x = SkillCard.WIDE - 90.0
			words.add_child(text)
		grid.add_child(card)
	return _scrolling(grid, WIDE)
