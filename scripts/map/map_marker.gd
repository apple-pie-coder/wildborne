class_name MapMarker
extends RefCounted
## A place the player wants to find again.

const LONGEST_TITLE := 32
const ICONS: Array[StringName] = [&"pin", &"home", &"fire", &"water", &"food", &"game", &"fish", &"wood", &"stone", &"danger"]
const ICON_NAMES: Dictionary[StringName, String] = {
	&"pin": "Place", &"home": "Home", &"fire": "Camp", &"water": "Water", &"food": "Food", &"game": "Animals", &"fish": "Fish",
	&"wood": "Wood", &"stone": "Stone", &"danger": "Danger",
}
const COLOURS: Array[Color] = [Color("c0502f"), Color("c98a2b"), Color("5f8a3c"), Color("2f7f8f"), Color("6a5aa8"), Color("4b4640")]
const COLOUR_NAMES: PackedStringArray = ["Red", "Amber", "Green", "Blue", "Violet", "Black"]

var id: int
var at: Vector2
var title: String
var icon: StringName = &"pin"
var colour: int = 0


func tint() -> Color:
	return COLOURS[colour]


static func picture_of(kind: StringName) -> Texture2D:
	return load("res://assets/ui/markers/%s.svg" % kind) as Texture2D


func to_data() -> Dictionary:
	return {"id": id, "at": [at.x, at.y], "title": title, "icon": String(icon), "colour": colour}
