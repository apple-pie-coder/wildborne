class_name ActionTarget
extends RefCounted
## What the player is looking at and what can be done with it.

enum Kind { RESOURCE, PICKUP, WATER, STATION, DOOR, CARCASS, FIND, LEDGE, SITE, ANIMAL, GRASS, ICE, MEND }

var kind: Kind
var point: Vector3
var title: String
var verb: String
var allowed: bool = true
var reason: String = ""
var resource: PlacedResource
var pickup: ItemPickup
var station: Station
## Something big that is not finished yet.
var site: BuildSite
## What else there is to do at a station: "paddle", "put_away" or "board" at a raft.
var task: StringName = &""
## The edge that somebody in the water can get out at.
var ledge: Ledge
var building: Building
var door: PlacedPart
## A worn part of the building.
var placed: PlacedPart
var carcass: Animal
## A living one that knows the player, or would like to eat out of the hand. `task` says what for.
var animal: Animal
## A chest to search or a page to read.
var find: PlacedFind
## What a vessel in the hand becomes at this water, or null to drink.
var fills: ItemDefinition
## Water from a well or a barrel. What the rest leaves in the stomach with every drink.
var is_clean: bool = false
var taints: float = 0.0
## Share of the work already done, 0 to 1.
var progress: float = 0.0


func is_same_as(other: ActionTarget) -> bool:
	return other != null and other.kind == kind and other.resource == resource and other.pickup == pickup and other.station == station and other.site == site and other.door == door and other.placed == placed and other.carcass == carcass and other.animal == animal and other.find == find and other.fills == fills \
		and other.allowed == allowed and is_equal_approx(other.progress, progress) and other.verb == verb and other.task == task and other.title == title
