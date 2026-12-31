class_name Storms
extends Node3D
## What a storm does around the player that can be seen: lightning in trees and roofs. And it
## tells what the weather has done to the houses, once the player is there to see it.

signal notified(text: String)

## One in so many bolts comes down into a tree nearby.
const TREE_CHANCE := 1.0 / 14.0
const TREE_THUNDER := 0.45
const TREE_REACH := Vector2(28.0, 85.0)
## Nothing falls on what somebody built.
const CLEAR_OF_HOUSES := 9.0
## Somebody who comes this near sees what has happened to a building.
const TELL_WITHIN := 32.0
const TELL_SECONDS := 1.0

var _game: Game
var _torn: Dictionary[Building, int] = {}
var _holes: Dictionary[Building, bool] = {}
var _wait: float = 0.0
var _said_how: bool = false


func setup(game: Game) -> void:
	_game = game
	var weathering := game.buildings.weathering
	weathering.torn.connect(func(building: Building, count: int) -> void: _torn[building] = _torn.get(building, 0) + count)
	weathering.struck.connect(_on_house_struck)
	game.weather_view.flashed.connect(_on_flash)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _game == null or not _game.is_running or _is_away():
		return
	_wait = TELL_SECONDS
	_tell()


## Lightning goes into a tree not far from the player, and it comes down. False without one.
func strike_tree() -> bool:
	var tree := _tree_to_strike()
	if tree == null:
		return false
	var at := tree.transform.origin
	_show(at + Vector3.UP * tree.definition.collider_height * tree.scale * 0.5 if tree.definition.has_collider() else at, at)
	_game.world.mark_harvested(tree)
	_game.effects.fell(tree, _game.player.global_position)
	# What is left of it: split wood, and some of it burnt.
	for left: Array in [[&"log", 2], [&"stick", 3], [&"charcoal", 3]]:
		_game.pickups.drop_all(Session.catalogue.find(left[0]), left[1], at + Vector3.UP * 0.3)
	return true


func _is_away() -> bool:
	return _game.sleeper.is_asleep or _game.traveller.is_travelling or _game.player.survival.is_dead


func _on_flash() -> void:
	if not _is_away() and _game.world.weather.now.storm > TREE_THUNDER and randf() < TREE_CHANCE and not _game.world.is_underground(_game.player.global_position):
		strike_tree()


## One in view if there is any: nobody should wonder where that tree has gone.
func _tree_to_strike() -> PlacedResource:
	var here := _game.player.global_position
	var view := _game.player.camera_rig.forward()
	var best: PlacedResource
	var best_worth := -INF
	for tree in _game.world.harvestable_near(here, TREE_REACH.y):
		var at := tree.transform.origin
		if not tree.definition.falls_over or at.distance_to(here) < TREE_REACH.x or not _game.buildings.near(at, CLEAR_OF_HOUSES).is_empty():
			continue
		var worth := (at - here).normalized().dot(view) + randf() * 0.4
		if worth > best_worth:
			best = tree
			best_worth = worth
	return best


func _on_house_struck(building: Building, placed: PlacedPart, is_now: bool) -> void:
	_holes[building] = true
	var at := building.frame * (placed.transform() * Vector3(0.0, BuildingGrid.STEP * placed.part.rise * 0.6, 0.0))
	if is_now and not _is_away() and at.distance_to(_game.player.global_position) < 1500.0:
		_show(at, at)
		_wait = TELL_SECONDS * 1.5


## The bolt, its light, and the thunder right after it.
func _show(at: Vector3, near: Vector3) -> void:
	var away := near.distance_to(_game.player.global_position)
	_game.weather_view.strike(away)
	if DisplayServer.get_name() != "headless":
		add_child(Bolt.create(at, _game.player.camera_rig.camera.global_position, randi()))


func _tell() -> void:
	var here := _game.player.global_position
	for building: Building in _torn.keys() + _holes.keys():
		if building not in _game.buildings.buildings:
			_torn.erase(building)
			_holes.erase(building)
	for building in _game.buildings.near(here, TELL_WITHIN):
		var is_house := Weathering.highest_roof(building) != null
		if _holes.has(building):
			notified.emit("Lightning has struck your house. There is a hole in its roof")
		elif _torn.has(building):
			notified.emit("The storm tore at %s in %s" % ["your house" if is_house else "what you built", "one place" if _torn[building] == 1 else "%d places" % _torn[building]])
		elif not _said_how and is_house and building.parts().any(func(placed: PlacedPart) -> bool: return Wear.state_of(placed.sound) != Wear.State.SOUND):
			_said_how = true
			notified.emit("The weather wears your house out. Take the mallet in your hand, look at a worn part and {hold} {interact} to mend it")
		else:
			continue
		_torn.erase(building)
		_holes.erase(building)
		return
