class_name MakingView
extends Control
## Shows something being made: its parts fly in one after the other, every one of them gives
## it a knock, and it takes on colour from below until it is whole.

enum Craft { KNOCK, WEAVE, COOK }

## Real seconds from one part to the next, and the share of it a part is on its way.
const BEAT := 0.95
const FLIGHT := 0.62
const DONE_SECONDS := 0.75
const SPARKS := 7

var recipe: RecipeDefinition

var _picture := TextureRect.new()
var _look := ShaderMaterial.new()
## Drawn on top of the picture.
var _front := Control.new()
var _parts: Array[Texture2D] = []
var _craft := Craft.KNOCK
var _time: float = 0.0
var _working: float = 0.0
var _is_working: bool = false
var _done_left: float = 0.0
var _shown: float = 0.0


func _init(side: float) -> void:
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_look.shader = preload("res://shaders/item_making.gdshader")
	_picture.material = _look
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picture)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)


## `share` from 0 to 1. Nobody works on it while it waits for something.
func show_work(wanted: RecipeDefinition, share: float, is_working: bool) -> void:
	_is_working = is_working
	if _done_left > 0.0:
		return
	if wanted != recipe:
		_take(wanted)
	# Forwards smoothly, back at once for the next piece.
	_shown = share if share < _shown else maxf(_shown, share)


## The last knock: it is whole.
func finish(made: RecipeDefinition) -> void:
	_take(made)
	_shown = 1.0
	_done_left = DONE_SECONDS


func is_finishing() -> bool:
	return _done_left > 0.0


func _take(wanted: RecipeDefinition) -> void:
	recipe = wanted
	_shown = 0.0
	_time = 0.0
	_parts.clear()
	if recipe == null:
		return
	_picture.texture = Session.recipes.picture_item(recipe).icon
	for id in recipe.ingredients:
		_parts.append(Session.catalogue.find(id).icon)
	_craft = Craft.KNOCK
	if recipe.group == RecipeDefinition.Group.FOOD or recipe.station == &"compost_heap":
		_craft = Craft.COOK
	elif recipe.group == RecipeDefinition.Group.CLOTHING or recipe.ingredients.keys().all(func(id: StringName) -> bool: return id in [&"plant_fibre", &"cord", &"reed", &"hide"]):
		_craft = Craft.WEAVE


func _process(delta: float) -> void:
	if recipe == null or not is_visible_in_tree():
		return
	_working = move_toward(_working, 1.0 if _is_working or _done_left > 0.0 else 0.0, delta * 4.0)
	_time += delta * _working
	_done_left = maxf(_done_left - delta, 0.0)
	_look.set_shader_parameter(&"done", _shown)
	_look.set_shader_parameter(&"working", _working)
	_place_picture()
	queue_redraw()
	_front.queue_redraw()


## Knocks, turns and swells the picture.
func _place_picture() -> void:
	var side := size.x * 0.68
	_picture.size = Vector2(side, side)
	_picture.position = (size - _picture.size) * 0.5
	_picture.pivot_offset = _picture.size * 0.5
	if _done_left > 0.0:
		var out := 1.0 - _done_left / DONE_SECONDS
		_picture.scale = Vector2.ONE * (1.0 + 0.24 * sin(out * PI) * (1.0 - out * 0.4))
		_picture.rotation = 0.0
		return
	var since := _since_hit()
	var kick := exp(-since * 9.0) * cos(since * 26.0) * _working if since >= 0.0 else 0.0
	match _craft:
		Craft.KNOCK:
			_picture.scale = Vector2(1.0 + kick * 0.09, 1.0 - kick * 0.12)
			_picture.rotation = kick * 0.07 * (1.0 if _beat() % 2 == 0 else -1.0)
		Craft.WEAVE:
			_picture.scale = Vector2.ONE * (1.0 + kick * 0.04)
			_picture.rotation = sin(_time * 3.2) * 0.06 * _working
		Craft.COOK:
			_picture.scale = Vector2.ONE * (1.0 + kick * 0.05)
			_picture.rotation = 0.0
			_picture.position.y += sin(_time * 2.4) * size.y * 0.018


func _beat() -> int:
	return floori(_time / BEAT)


## Seconds since the last part arrived, or less than nothing before the first.
func _since_hit() -> float:
	var within := fposmod(_time, BEAT) - BEAT * FLIGHT
	return within if within >= 0.0 else (within + BEAT if _time > BEAT else -1.0)


func _draw() -> void:
	var middle := size * 0.5
	draw_circle(middle, size.x * 0.49, Color(0.0, 0.0, 0.0, 0.32), true, -1.0, true)
	draw_arc(middle, size.x * 0.485, 0.0, TAU, 48, Color(WildTheme.TEXT, 0.13), 1.5, true)


func _draw_front() -> void:
	if recipe == null:
		return
	var middle := size * 0.5
	var unit := size.x
	if _done_left > 0.0:
		var out := 1.0 - _done_left / DONE_SECONDS
		var wide := 1.0 - pow(1.0 - out, 3.0)
		_front.draw_arc(middle, unit * lerpf(0.30, 0.56, wide), 0.0, TAU, 48, Color(WildTheme.EMBER, (1.0 - out) * 0.9), unit * 0.035 * (1.0 - out) + 1.0, true)
		_draw_sparks(middle, out, 12, unit * 0.30, unit * 0.30, 0.4)
		return
	if _working <= 0.01 or _parts.is_empty():
		return
	_draw_part(middle, unit)
	var since := _since_hit()
	match _craft:
		Craft.KNOCK:
			if since >= 0.0 and since < 0.36:
				_draw_sparks(middle + _way_of(_last_hit()) * unit * 0.16, since / 0.36, SPARKS, unit * 0.05, unit * 0.22, float(_last_hit()) * 1.7)
		Craft.WEAVE:
			_draw_thread(middle, unit)
		Craft.COOK:
			_draw_steam(middle, unit)


func _last_hit() -> int:
	return _beat() if fposmod(_time, BEAT) >= BEAT * FLIGHT else _beat() - 1


func _way_of(beat: int) -> Vector2:
	# Food is dropped in from above.
	return Vector2.from_angle(-PI * 0.5 + sin(beat * 2.1) * 0.55) if _craft == Craft.COOK else Vector2.from_angle(beat * 2.4 - 0.9)


## The part that is on its way in.
func _draw_part(middle: Vector2, unit: float) -> void:
	var share := fposmod(_time, BEAT) / (BEAT * FLIGHT)
	if share >= 1.0:
		return
	var way := _way_of(_beat())
	var near := share * share
	var at := middle + way * unit * lerpf(0.52, 0.10, near) + way.orthogonal() * unit * 0.13 * sin(share * PI)
	var side := unit * lerpf(0.36, 0.20, near)
	var clear := smoothstep(0.0, 0.25, share) * (1.0 - smoothstep(0.86, 1.0, share)) * _working
	_front.draw_set_transform(at, (1.0 - near) * 0.9 * (1.0 if _beat() % 2 == 0 else -1.0))
	_front.draw_texture_rect(_parts[posmod(_beat(), _parts.size())], Rect2(Vector2(-side, -side) * 0.5, Vector2(side, side)), false, Color(1, 1, 1, clear))
	_front.draw_set_transform(Vector2.ZERO)


func _draw_sparks(at: Vector2, share: float, count: int, from: float, reach: float, turn: float) -> void:
	var out := 1.0 - pow(1.0 - share, 2.0)
	for i in count:
		var way := Vector2.from_angle(turn + TAU * i / count + sin(i * 5.3) * 0.25)
		var far := from + reach * out * (0.65 + 0.35 * sin(i * 7.7 + turn))
		var tip := at + way * far + Vector2.DOWN * share * share * size.y * 0.06
		_front.draw_line(tip - way * reach * 0.28 * (1.0 - share), tip, Color(1.0, 0.76, 0.42, 1.0 - share), maxf(size.x * 0.016, 1.2), true)


## Cord winding round and round.
func _draw_thread(middle: Vector2, unit: float) -> void:
	var head := _time * 4.2
	var last := Vector2.ZERO
	for i in 26:
		var angle := head - i * 0.13
		var at := middle + Vector2(cos(angle) * 0.37, sin(angle) * 0.15 - sin(_time * 0.9) * 0.16) * unit
		if i > 0:
			_front.draw_line(last, at, Color(0.90, 0.80, 0.55, (1.0 - i / 26.0) * 0.85 * _working), maxf(unit * 0.020, 1.5), true)
		last = at


func _draw_steam(middle: Vector2, unit: float) -> void:
	for i in 4:
		var share := fposmod(_time * 0.42 + i * 0.25, 1.0)
		var x := (i - 1.5) * 0.12 + sin(share * 5.0 + i * 2.0) * 0.045
		var at := middle + Vector2(x, 0.06 - share * 0.50) * unit
		_front.draw_circle(at, unit * lerpf(0.025, 0.075, share), Color(0.95, 0.94, 0.90, 0.26 * sin(share * PI) * _working), true, -1.0, true)
