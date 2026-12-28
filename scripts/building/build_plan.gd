class_name BuildPlan
extends RefCounted
## Where a part would go if the player built it now.

## Null when it would begin a building of its own.
var building: Building
var placed: PlacedPart
var frame := Transform3D.IDENTITY
## Why it cannot be built here, or nothing.
var problem: String = ""


func place() -> Transform3D:
	return (building.frame if building != null else frame) * placed.transform()
