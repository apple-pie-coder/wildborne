class_name AnimalPanel
extends PanelContainer
## How one of the player's animals is, what it gives, and what it should do.

signal closed
signal bags_wanted(animal: KeptAnimal)

const WIDTH := 520.0
const PICTURE := 104.0
const REFRESH_SECONDS := 0.5
const PLACES := "res://assets/icons/animal_%s.png"

## Kept, because a map draws them and holds on to nothing.
static var _pictures: Dictionary[String, Texture2D] = {}

var animal: KeptAnimal

var _game: Game
var _player: Player
var _picture := TextureRect.new()
var _name := WildTheme.heading("", 32)
var _rename := LineEdit.new()
var _rename_button: Button
var _what := WildTheme.label("", 19, WildTheme.MUTED)
var _food: Bar
var _water: Bar
var _trust: Bar
var _place := WildTheme.label("", 19)
var _young := WildTheme.label("", 19, WildTheme.MUTED)
var _gifts := VBoxContainer.new()
var _gift_rows: Array[Gift] = []
var _order: Button
var _feed: Button
var _ride: Button
var _halter: Button
var _bags: Button
var _open_bags: Button
var _free: Button
var _close: Button
var _is_naming: bool = false
var _asked_free: bool = false
var _wait: float = 0.0


## A word, a bar and what it means.
class Bar:
	extends HBoxContainer
	var _bar := ProgressBar.new()
	var _text := WildTheme.label("", 18, WildTheme.MUTED)
	var _fill := WildTheme.box(WildTheme.MOSS, 3, Color.TRANSPARENT, 0)
	var _usual: Color

	func _init(title: String, colour: Color) -> void:
		_usual = colour
		add_theme_constant_override("separation", 12)
		var word := WildTheme.label(title, 19)
		word.custom_minimum_size.x = 74
		add_child(word)
		_bar.show_percentage = false
		_bar.step = 0.0
		_bar.max_value = 1.0
		_bar.custom_minimum_size = Vector2(150, 8)
		_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bar.add_theme_stylebox_override("fill", _fill)
		add_child(_bar)
		_text.custom_minimum_size.x = 178
		add_child(_text)

	func tell(share: float, text: String, is_bad: bool) -> void:
		_bar.value = share
		_text.text = text
		_fill.bg_color = WildTheme.shown(WildTheme.DANGER if is_bad else _usual)
		_text.add_theme_color_override("font_color", WildTheme.shown(WildTheme.DANGER if is_bad else WildTheme.MUTED))


## Something it gives, how far that has come, and a button to take it.
class Gift:
	extends HBoxContainer
	var product: AnimalProduct
	var _picture := TextureRect.new()
	var _text := WildTheme.label("", 19)
	var take: Button

	func _init(p_product: AnimalProduct, action: Callable) -> void:
		product = p_product
		add_theme_constant_override("separation", 10)
		_picture.texture = product.item.icon
		_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_picture.custom_minimum_size = Vector2.ONE * 34.0
		add_child(_picture)
		_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(_text)
		take = WildTheme.button(product.verb.get_slice(" of", 0), action, false)
		add_child(take)

	func tell(text: String, may_take: bool) -> void:
		_text.text = text
		_text.add_theme_color_override("font_color", WildTheme.shown(WildTheme.TEXT if may_take else WildTheme.MUTED))
		take.disabled = not may_take
		take.visible = not product.is_laid


func setup(game: Game) -> void:
	_game = game
	_player = game.player
	var page := VBoxContainer.new()
	page.custom_minimum_size.x = WIDTH
	page.add_theme_constant_override("separation", 9)
	add_child(page)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	page.add_child(top)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2.ONE * PICTURE
	top.add_child(_picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(words)
	words.add_child(_name)
	_rename.max_length = KeptAnimal.LONGEST_NAME
	_rename.accessibility_name = "Name of the animal"
	_rename.visible = false
	_rename.text_submitted.connect(func(_text: String) -> void:
		_end_naming(true)
		_rename_button.grab_focus())
	_rename.focus_exited.connect(_end_naming.bind(true))
	words.add_child(_rename)
	words.add_child(_what)
	_rename_button = WildTheme.button("Rename", _begin_naming, false)
	_rename_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_rename_button)
	_food = Bar.new("Food", WildTheme.EMBER)
	_water = Bar.new("Water", WildTheme.WATER)
	_trust = Bar.new("Trust", WildTheme.MOSS)
	for bar: Bar in [_food, _water, _trust]:
		page.add_child(bar)
	for line: Label in [_place, _young]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = WIDTH
		page.add_child(line)
	_gifts.add_theme_constant_override("separation", 4)
	page.add_child(_gifts)
	var buttons := GridContainer.new()
	buttons.columns = 2
	buttons.add_theme_constant_override("h_separation", 10)
	buttons.add_theme_constant_override("v_separation", 8)
	page.add_child(buttons)
	_order = WildTheme.button("", _change_order)
	_feed = WildTheme.button("", _give_food)
	_ride = WildTheme.button("Ride", _get_on)
	_open_bags = WildTheme.button("Open the bags", func() -> void: bags_wanted.emit(animal))
	_halter = WildTheme.button("", _change_gear.bind(&"halter"))
	_bags = WildTheme.button("", _change_gear.bind(&"bags"))
	_free = WildTheme.button("", _let_go)
	_close = WildTheme.button("Close", func() -> void: closed.emit())
	for button: Button in [_order, _feed, _ride, _open_bags, _halter, _bags, _free, _close]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)


func open(shown: KeptAnimal) -> void:
	animal = shown
	_asked_free = false
	_is_naming = false
	_rename.visible = false
	_name.visible = true
	_picture.texture = texture_of(animal)
	for row in _gift_rows:
		row.queue_free()
	_gift_rows.clear()
	for product in animal.kind.products:
		if product.females_only and animal.is_male():
			continue
		var row := Gift.new(product, _take.bind(product))
		_gift_rows.append(row)
		_gifts.add_child(row)
	visible = true
	_refresh()
	_order.grab_focus()


## The hen and the cock look different, so each has a picture.
static func texture_of(animal: KeptAnimal) -> Texture2D:
	var title := picture_of(animal)
	if not _pictures.has(title):
		_pictures[title] = load(PLACES % title) as Texture2D
	return _pictures[title]


static func picture_of(animal: KeptAnimal) -> String:
	if animal.kind.id == &"fowl":
		return "cock" if animal.is_male() else "hen"
	return String(animal.kind.id)


func is_naming() -> bool:
	return _is_naming


func _process(delta: float) -> void:
	if not visible or animal == null:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH_SECONDS
		if not _game.livestock.kept.has(animal):
			closed.emit()
			return
		_refresh()


func _refresh() -> void:
	if animal == null or not visible:
		return
	var kind := animal.kind
	_name.text = animal.given_name
	var age := "grown" if animal.is_grown() else "grown up in %s" % _days((1.0 - animal.grown) * kind.grows_days)
	_what.text = "%s  ·  %s" % [animal.title(), age]
	_food.tell(animal.food / KeptAnimal.MOST, "hungry" if animal.food <= 0.0 else "enough for %s" % _days(animal.food), animal.food < 0.25)
	_water.tell(animal.water / KeptAnimal.MOST, "thirsty" if animal.water <= 0.0 else "enough for %s" % _days(animal.water), animal.water < 0.25)
	_trust.tell(animal.trust, "leaves you soon" if animal.trust < 0.4 else ("losing trust" if animal.needs_care() else "stays with you"), animal.trust < 0.4)
	_tell_place()
	_tell_young()
	for row in _gift_rows:
		_tell_gift(row)
	var follows := animal.order == KeptAnimal.Order.FOLLOW
	_order.text = "Stay here" if follows else "Come along"
	var food := _best_food()
	_feed.text = "Feed  ·  %s" % food.display_name.to_lower() if food != null else "Feed  ·  bring %s" % Session.catalogue.find(_likes_best()).display_name.to_lower()
	_feed.disabled = food == null or not animal.has_room()
	if food != null and not animal.has_room():
		_feed.text = "Feed  ·  it is full"
	var can_ride := kind.can_be_ridden() and animal.is_grown()
	_ride.visible = can_ride and animal.has_halter
	_ride.disabled = animal.body == null or not _player.rider.problem(animal.body).is_empty()
	_halter.visible = can_ride
	_halter.text = "Take the halter off" if animal.has_halter else "Put a halter on"
	_halter.disabled = not animal.has_halter and _player.inventory.count_of(&"halter") == 0
	_bags.visible = kind.bag_slots > 0 and animal.is_grown()
	_bags.text = "Take the bags off" if animal.bags != null else "Put bags on"
	_bags.disabled = (animal.bags == null and _player.inventory.count_of(&"saddlebags") == 0) or (animal.bags != null and not animal.bags.is_empty())
	_open_bags.visible = animal.bags != null
	_free.text = "Really set it free?" if _asked_free else "Set it free"
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and is_ancestor_of(focused) and ((focused as Button).disabled or not (focused as Button).is_visible_in_tree()):
		_order.grab_focus()


func _tell_place() -> void:
	var livestock := _game.livestock
	var pasture := livestock.pasture_of(animal)
	var is_bad := false
	if animal.order == KeptAnimal.Order.FOLLOW:
		_place.text = "Comes along with you."
	elif pasture == null or not pasture.is_done:
		_place.text = "Looks around where it is."
	elif pasture.is_closed:
		var grass := livestock.grazing(animal)
		_place.text = "Fenced in on %d m² of ground. %s" % [roundi(pasture.area()), "There is grass enough" if grass > 0.7 else ("The grass is short, put feed in a trough" if grass > 0.05 else "Nothing grows here now, put feed in a trough")]
		is_bad = grass <= 0.05 and animal.food < 0.5
	elif pasture.has_open_gate:
		_place.text = "A gate stands open. Shut it, or hunters get in at night."
		is_bad = true
	else:
		_place.text = "Stands in the open. Without a fence hunters may take it at night."
		is_bad = true
	_place.add_theme_color_override("font_color", WildTheme.shown(WildTheme.EMBER if is_bad else WildTheme.TEXT))


func _tell_young() -> void:
	_young.visible = animal.is_grown() and not animal.is_male()
	if not _young.visible:
		return
	if animal.carrying > 0.0:
		_young.text = "%s in %s." % ["The eggs hatch" if animal.kind.broods else "Has young", _days((1.0 - animal.carrying) * animal.kind.carries_days)]
		return
	var problem := _game.livestock.mating_problem(animal)
	_young.text = "%s: %s." % ["Chicks" if animal.kind.broods else "Young", problem.left(1).to_lower() + problem.substr(1) if not problem.is_empty() else "any day now"]


func _tell_gift(row: Gift) -> void:
	var product := row.product
	var name_ := product.title
	if not animal.is_grown():
		row.tell("%s  ·  when it is grown" % name_, false)
	elif product.is_laid:
		row.tell("%s  ·  %s" % [name_, "looking for a nest" if animal.is_ready(product) else "once it has eaten and drunk" if animal.wellbeing() <= 0.0 else "the next one in %s" % _time_to(product)], false)
	elif not animal.is_ready(product):
		row.tell("%s  ·  %s" % [name_, "once it has eaten and drunk" if animal.wellbeing() <= 0.0 else "in %s" % _time_to(product)], false)
	else:
		var lack := ""
		if product.vessel != &"" and _player.inventory.count_of(product.vessel) == 0:
			lack = "bring a %s" % Session.catalogue.find(product.vessel).display_name.to_lower()
		elif product.tool != &"" and _player.inventory.find_tool(product.tool) == Inventory.NO_SLOT:
			lack = "bring a %s" % String(product.tool)
		row.tell("%s  ·  %s" % [name_, "ready" if lack.is_empty() else lack], lack.is_empty())


func _time_to(product: AnimalProduct) -> String:
	var is_winter := _game.world.clock.season() == Calendar.Season.WINTER
	return _days((1.0 - animal.ready.get(product.id, 0.0)) * product.days / maxf(animal.wellbeing() * (product.winter if is_winter else 1.0), 0.05))


## Lived days in minutes of play, because those are what somebody waits: a lived hour is one of
## them. The clock in the sky runs at its own pace, and in sleep all of it goes faster.
static func _days(days: float) -> String:
	var minutes := days * 24.0
	if minutes < 1.5:
		return "a minute"
	return "%d minutes" % roundi(minutes) if minutes < 90.0 else "%s hours" % str(snappedf(minutes / 60.0, 0.5)).trim_suffix(".0")


func _likes_best() -> StringName:
	var best := &""
	for id in animal.kind.likes:
		if best == &"" or animal.kind.likes[id] > animal.kind.likes[best]:
			best = id
	return best


func _best_food() -> ItemDefinition:
	var best: ItemDefinition
	for slot in _player.inventory.size():
		var stack := _player.inventory.stack_at(slot)
		if stack != null and animal.kind.likes.has(stack.item.id) and (best == null or animal.kind.likes[stack.item.id] > animal.kind.likes[best.id]):
			best = stack.item
	return best


func _change_order() -> void:
	if animal.order == KeptAnimal.Order.FOLLOW:
		animal.order = KeptAnimal.Order.STAY
		animal.home = animal.at
	else:
		animal.order = KeptAnimal.Order.FOLLOW
	_say_and_close("%s stays here" % animal.given_name if animal.order == KeptAnimal.Order.STAY else "%s comes along" % animal.given_name)


func _give_food() -> void:
	var food := _best_food()
	if food == null or not _player.inventory.remove(food.id, 1):
		return
	animal.be_fed(food.id, _game.world.clock.lived_minutes())
	if animal.body != null:
		animal.body.eat_from_hand()
	_refresh()


func _take(product: AnimalProduct) -> void:
	_say(_player.actions.harvest(animal, product))


func _change_gear(what: StringName) -> void:
	var is_on := animal.has_halter if what == &"halter" else animal.bags != null
	var problem := _player.actions.undress(animal, what) if is_on else _player.actions.dress(animal, what)
	if problem.is_empty():
		Sounds.play_flat(&"cloth")
	_say(problem)


func _get_on() -> void:
	if animal.body != null and _player.rider.mount(animal.body):
		closed.emit()


func _let_go() -> void:
	if not _asked_free:
		_asked_free = true
		_refresh()
		return
	_game.livestock.let_go(animal)
	closed.emit()


func _say(problem: String) -> void:
	if not problem.is_empty():
		_player.actions.notified.emit(problem)
	_refresh()


func _say_and_close(text: String) -> void:
	_player.actions.notified.emit(text)
	closed.emit()


func _begin_naming() -> void:
	_is_naming = true
	_name.visible = false
	_rename_button.visible = false
	_rename.visible = true
	_rename.text = animal.given_name
	_rename.grab_focus()
	_rename.edit()
	_rename.select_all()


## Keeps what was typed, unless that is nothing.
func _end_naming(keeps: bool) -> void:
	if _is_naming and keeps and animal != null and not _rename.text.strip_edges().is_empty():
		animal.rename(_rename.text)
	_is_naming = false
	_rename.visible = false
	_name.visible = true
	_rename_button.visible = true
	_refresh()
