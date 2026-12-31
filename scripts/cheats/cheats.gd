class_name Cheats
extends RefCounted
## What the player switched off or made easier by typing it into the cheat console. These
## last until they are switched off, and are kept with the game. What happens only once, such
## as a gift, is in CheatCommands.

signal changed

## What to type, what it is called, and what it does.
const LASTING: Dictionary[StringName, Array] = {
	&"nodamage": ["No harm", "Nothing hurts or kills you"],
	&"nohunger": ["No hunger", "You never have to eat"],
	&"nothirst": ["No thirst", "You never have to drink"],
	&"nocold": ["No cold", "Cold, rain and snow do nothing to you"],
	&"notired": ["No sleep", "You never get tired"],
	&"stamina": ["Endless breath", "Sprinting, swimming, diving and work cost no strength"],
	&"noillness": ["No illness", "No wounds, no bad stomach"],
	&"peace": ["Peace", "No animal attacks you"],
	&"nowear": ["Nothing wears out", "Tools never break, torches never burn down, houses stay as they are"],
	&"nospoil": ["Fresh food", "Food never goes bad"],
	&"noweight": ["Light pack", "Whatever you carry weighs nothing"],
	&"freecraft": ["Free crafting", "Make anything, anywhere, from nothing"],
	&"freebuild": ["Free building", "Parts of a house cost nothing"],
	&"instant": ["At once", "Crafting, cooking and chopping take no time"],
	&"fly": ["Fly", "Jump goes up, crouch goes down. Through trees and walls too"],
	&"unseen": ["Unseen", "Animals do not notice you"],
	&"daylight": ["Always bright", "Nights and caves are as bright as day"],
	&"stoptime": ["Time stands still", "Sun, weather, hunger and cold wait. Work and plants go on"],
}
## All that helps without changing how the world looks or how one moves.
const EVERYTHING: Array[StringName] = [&"nodamage", &"nohunger", &"nothirst", &"nocold", &"notired", &"stamina", &"noillness", &"peace", &"nowear", &"nospoil", &"noweight", &"freecraft", &"freebuild", &"instant"]
## Cheats with a number, 1 is the usual: what it is called, what it does, and its limits.
const NUMBERS: Dictionary[StringName, Array] = {
	&"speed": ["Speed", "How fast you move, from 0.5 to 10", 0.5, 10.0],
	&"jump": ["Jump", "How high you jump, from 0.5 to 10", 0.5, 10.0],
}

var _on: Dictionary[StringName, bool] = {}
var _numbers: Dictionary[StringName, float] = {}


func is_on(id: StringName) -> bool:
	return _on.has(id)


func switch(id: StringName, on: bool) -> void:
	if not LASTING.has(id) or is_on(id) == on:
		return
	if on:
		_on[id] = true
	else:
		_on.erase(id)
	_tell()


## Everything that helps, or without `on` every single cheat.
func switch_all(on: bool) -> void:
	if on:
		for id in EVERYTHING:
			_on[id] = true
	else:
		_on.clear()
		_numbers.clear()
	_tell()


func has_everything() -> bool:
	return EVERYTHING.all(is_on)


func number(id: StringName) -> float:
	return _numbers.get(id, 1.0)


func set_number(id: StringName, value: float) -> void:
	if not NUMBERS.has(id) or not is_finite(value):
		return
	var kept := clampf(value, NUMBERS[id][2], NUMBERS[id][3])
	if is_equal_approx(kept, 1.0):
		_numbers.erase(id)
	else:
		_numbers[id] = kept
	_tell()


func are_any() -> bool:
	return not _on.is_empty() or not _numbers.is_empty()


## What is on now, in words.
func names() -> PackedStringArray:
	var found: PackedStringArray = []
	for id in LASTING:
		if is_on(id):
			found.append(LASTING[id][0])
	for id in _numbers:
		found.append("%s ×%s" % [NUMBERS[id][0], plain(_numbers[id])])
	return found


## A number without a useless ".0".
static func plain(value: float) -> String:
	return String.num(value, 1).trim_suffix(".0")


## Works the cheats into the rules of the game.
func bend(rules: SurvivalRules) -> SurvivalRules:
	if is_on(&"nodamage"):
		rules.can_be_hurt = false
		rules.bite_factor = 0.0
		rules.fall_damage_per_speed = 0.0
	# Nobody breaks a leg from the jump they typed in.
	rules.safe_fall_speed *= maxf(sqrt(number(&"jump")), 1.0)
	if is_on(&"nohunger"):
		rules.hunger_loss_per_hour = 0.0
	if is_on(&"nothirst"):
		rules.thirst_loss_per_hour = 0.0
	if is_on(&"nocold"):
		rules.cooling_per_degree = 0.0
		rules.soaking_per_hour = 0.0
	if is_on(&"notired"):
		rules.rest_loss_per_hour = 0.0
	if is_on(&"stamina"):
		rules.has_endless_breath = true
	if is_on(&"noillness"):
		rules.can_fall_ill = false
	if is_on(&"peace"):
		rules.are_hunters_peaceful = true
	if is_on(&"nowear"):
		rules.wear_factor = 0.0
		rules.clothes_factor = 0.0
		rules.weathering_factor = 0.0
	if is_on(&"nospoil"):
		rules.spoiling_factor = 0.0
	return rules


## Makes good at once what can no longer happen.
func soothe(body: SurvivalState) -> void:
	if body.is_dead:
		return
	for pair: Array in [[&"nodamage", &"health"], [&"nohunger", &"hunger"], [&"nothirst", &"thirst"], [&"nocold", &"warmth"], [&"notired", &"rest"], [&"stamina", &"stamina"]]:
		if is_on(pair[0]):
			body.set(pair[1], SurvivalState.MAXIMUM)
	if is_on(&"nocold"):
		body.wetness = 0.0
	if is_on(&"stamina"):
		body.is_exhausted = false
	if is_on(&"noillness"):
		body.cure()


func to_data() -> Dictionary:
	var data := {"on": _on.keys().map(func(id: StringName) -> String: return String(id))}
	for id in _numbers:
		data[String(id)] = _numbers[id]
	return data


## Takes over what it knows and leaves out the rest, whatever a file says.
func load_data(data: Variant) -> void:
	_on.clear()
	_numbers.clear()
	if data is Dictionary:
		if data.get("on") is Array:
			for id: Variant in data["on"]:
				if LASTING.has(StringName(str(id))):
					_on[StringName(str(id))] = true
		for id in NUMBERS:
			var value: Variant = data.get(String(id))
			if (value is float or value is int) and is_finite(float(value)) and not is_equal_approx(float(value), 1.0):
				_numbers[id] = clampf(float(value), NUMBERS[id][2], NUMBERS[id][3])
	_tell()


func _tell() -> void:
	# The work itself knows nothing about a game, so it is told.
	CraftingQueue.is_free = is_on(&"freecraft")
	CraftingQueue.is_instant = is_on(&"instant")
	changed.emit()
