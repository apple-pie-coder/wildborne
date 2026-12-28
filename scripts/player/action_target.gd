class_name ActionTarget
extends RefCounted
## What the player is looking at and what can be done with it.

enum Kind { RESOURCE, PICKUP, WATER }

var kind: Kind
var point: Vector3
var title: String
var verb: String
var allowed: bool = true
var reason: String = ""
var resource: PlacedResource
var pickup: ItemPickup
## Share of the work already done, 0 to 1.
var progress: float = 0.0


func is_same_as(other: ActionTarget) -> bool:
	return other != null and other.kind == kind and other.resource == resource and other.pickup == pickup \
		and other.allowed == allowed and is_equal_approx(other.progress, progress) and other.verb == verb
