class_name Injury
extends RefCounted
## Something that is hurt, for as long as it takes to heal. All numbers of it live here.

enum Kind { WOUND, INFECTION, SPRAIN }

## Lived hours until it has healed, by itself and once it is looked after.
const HEALS_IN: Dictionary[Kind, Vector2] = {Kind.WOUND: Vector2(30, 10), Kind.INFECTION: Vector2(24, 9), Kind.SPRAIN: Vector2(16, 6)}
## Health lost per lived hour while nobody looks after it.
const HURTS: Dictionary[Kind, float] = {Kind.WOUND: 2.5, Kind.INFECTION: 2.0, Kind.SPRAIN: 0.0}
## An open wound turns bad after this many lived hours.
const TURNS_BAD_AFTER := 6.0

var kind: Kind
var hours_left: float
var is_treated: bool = false
## Lived hours that a wound has been open.
var open_hours: float = 0.0


func _init(p_kind: Kind) -> void:
	kind = p_kind
	hours_left = HEALS_IN[kind].x


func treat() -> void:
	is_treated = true
	hours_left = minf(hours_left, HEALS_IN[kind].y)


## Lets time pass. Returns the health it costs.
func advance(hours: float) -> float:
	var cost := 0.0 if is_treated else HURTS[kind] * minf(hours, hours_left)
	hours_left = maxf(hours_left - hours, 0.0)
	if kind == Kind.WOUND and not is_treated:
		open_hours += hours
		if open_hours >= TURNS_BAD_AFTER:
			kind = Kind.INFECTION
			hours_left = HEALS_IN[kind].x
	return cost


func is_healed() -> bool:
	return hours_left <= 0.0


## Share of the usual pace that is left on foot.
func pace() -> float:
	return (0.88 if is_treated else 0.68) if kind == Kind.SPRAIN else 1.0


## What it looks like to the player, and what helps.
func describe() -> String:
	match kind:
		Kind.WOUND:
			return "Bandaged wound" if is_treated else "Bleeding: use a bandage"
		Kind.INFECTION:
			return "Healing infection" if is_treated else "Infected: needs a nettle poultice"
	return "Splinted ankle" if is_treated else "Sprained ankle: splint it"


func to_data() -> Dictionary:
	return {"kind": int(kind), "left": hours_left, "treated": is_treated, "open": open_hours}


## Returns null when the data makes no sense.
static func from_data(data: Variant) -> Injury:
	if not data is Dictionary or not (data.get("kind") is float or data.get("kind") is int) or int(data["kind"]) not in HEALS_IN:
		return null
	var injury := Injury.new(int(data["kind"]) as Kind)
	injury.is_treated = data.get("treated") == true
	injury.hours_left = clampf(float(str(data.get("left", 0.0))), 0.0, HEALS_IN[injury.kind].x)
	injury.open_hours = maxf(float(str(data.get("open", 0.0))), 0.0)
	return injury if injury.hours_left > 0.0 else null
