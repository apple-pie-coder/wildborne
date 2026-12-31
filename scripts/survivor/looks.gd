class_name Looks
extends RefCounted
## What the survivor looks and sounds like, as somebody chose it. Nothing of it changes the rules.

## In the order in which they are offered: the name in files, and the name on screen.
const BODIES: Dictionary[StringName, String] = {&"man": "Man", &"woman": "Woman"}
const FACES: Dictionary[StringName, String] = {&"": "One", &"face_1": "Two", &"face_2": "Three", &"face_3": "Four", &"face_4": "Five", &"face_5": "Six"}
const AGES: Dictionary[StringName, String] = {&"young": "Young", &"middle": "Middle-aged", &"old": "Old"}
const SKINS: Dictionary[StringName, String] = {&"fair": "Fair", &"light": "Light", &"golden": "Golden", &"olive": "Olive", &"brown": "Brown", &"dark": "Dark"}
const HAIR: Dictionary[StringName, String] = {
	&"short02": "Short", &"short01": "Short and neat", &"cropped": "Cropped", &"short03": "Swept aside", &"short04": "Combed back", &"curls": "Curls", &"bob01": "Chin length", &"bob02": "Fringe",
	&"ponytail01": "Ponytail", &"braid01": "Braid", &"long01": "Long", &"": "Shaved",
}
const HAIR_COLOURS: Dictionary[StringName, String] = {
	&"black": "Black", &"dark_brown": "Dark brown", &"brown": "Brown", &"chestnut": "Chestnut", &"red": "Red", &"blond": "Blond", &"grey": "Grey", &"white": "White",
}
const BEARDS: Dictionary[StringName, String] = {&"": "None", &"stubble": "Stubble", &"short": "Short", &"full": "Full"}
const EYES: Dictionary[StringName, String] = {&"brown": "Brown", &"amber": "Amber", &"green": "Green", &"blue": "Blue", &"grey": "Grey"}
const VOICES: Dictionary[StringName, String] = {&"low": "Low", &"middle": "Middle", &"high": "High", &"": "Silent"}

## What can be chosen: the property, its heading and its choices.
const CHOICES: Dictionary[StringName, Dictionary] = {
	&"body": BODIES, &"face": FACES, &"age": AGES, &"skin": SKINS, &"hair": HAIR, &"hair_colour": HAIR_COLOURS, &"beard": BEARDS, &"eyes": EYES, &"voice": VOICES,
}
const HEADINGS: Dictionary[StringName, String] = {
	&"body": "Body", &"face": "Face", &"age": "Age", &"skin": "Skin", &"hair": "Hair", &"hair_colour": "Hair colour", &"beard": "Beard", &"eyes": "Eyes", &"voice": "Voice",
}

var body: StringName = &"man"
var face: StringName = &""
var age: StringName = &"young"
var skin: StringName = &"fair"
var hair: StringName = &"short02"
var hair_colour: StringName = &"brown"
var beard: StringName = &""
var eyes: StringName = &"brown"
var voice: StringName = &"middle"


func definition() -> BodyDefinition:
	return load("res://data/looks/%s.tres" % body) as BodyDefinition


## In a few words, for a button that leads to all of it.
func describe() -> String:
	var hair_words := "shaved" if hair == &"" else "%s hair" % HAIR_COLOURS[hair_colour].to_lower()
	return "%s, %s, %s" % [BODIES[body], AGES[age].to_lower(), hair_words]


func copy() -> Looks:
	return from_data(to_data())


func is_same_as(other: Looks) -> bool:
	return to_data() == other.to_data()


func to_data() -> Dictionary:
	var data := {}
	for what in CHOICES:
		data[String(what)] = String(get(what) as StringName)
	return data


## Whatever a file says that cannot be chosen is left as it is without a choice.
static func from_data(data: Variant) -> Looks:
	var looks := Looks.new()
	if data is Dictionary:
		for what in CHOICES:
			var found: Variant = (data as Dictionary).get(String(what))
			if found is String and CHOICES[what].has(StringName(found as String)):
				looks.set(what, StringName(found as String))
	return looks


## Somebody else each time. Grey hair comes with the years.
static func anybody(dice: RandomNumberGenerator) -> Looks:
	var looks := Looks.new()
	for what in CHOICES:
		var names := CHOICES[what].keys()
		looks.set(what, names[dice.randi_range(0, names.size() - 1)])
	if looks.voice == &"":
		looks.voice = &"middle"
	if looks.body == &"woman":
		looks.beard = &""
	elif looks.hair in [&"bob01", &"bob02"]:
		looks.hair = &"short02"
	if looks.age == &"young" and looks.hair_colour in [&"grey", &"white"]:
		looks.hair_colour = &"brown"
	return looks
