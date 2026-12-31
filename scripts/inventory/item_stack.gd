class_name ItemStack
extends RefCounted
## A number of identical items in one slot.

enum Freshness { FRESH, OLD, TURNING }

## From here on food shows its age, and from here on it upsets the stomach.
const OLD_FROM := 0.5
const TURNING_FROM := 0.8
## Clothes keep all their worth down to this share, and this much of it as rags.
const SOUND_FROM := 0.5
const WORTH_AS_RAGS := 0.35

var item: ItemDefinition
var count: int
## Remaining uses, or -1 when the item does not wear out.
var durability: int = -1
## How far food has gone: 0 is fresh, at 1 it is spoiled.
var staleness: float = 0.0


func _init(p_item: ItemDefinition, p_count: int = 1, p_durability: int = -1, p_staleness: float = 0.0) -> void:
	item = p_item
	count = p_count
	if item.max_durability > 0:
		durability = item.max_durability if p_durability < 0 else mini(p_durability, item.max_durability)
	if item.can_spoil():
		staleness = clampf(p_staleness, 0.0, 1.0)


func can_merge_with(other: ItemStack) -> bool:
	return other != null and other.item == item and item.max_durability == 0


func free_space() -> int:
	return item.max_stack - count


func weight() -> float:
	return item.weight_kg * count


func freshness() -> Freshness:
	return Freshness.TURNING if staleness >= TURNING_FROM else (Freshness.OLD if staleness >= OLD_FROM else Freshness.FRESH)


## Lets it grow older by lived minutes at ten degrees. Returns whether it has gone bad.
func age(minutes: float) -> bool:
	if not item.can_spoil():
		return false
	staleness += minutes / (item.keeps_days * 1440.0)
	return staleness >= 1.0


## Puts more on top. Old and new food then have the age between them.
func put_on(amount: int, their_staleness: float) -> void:
	if amount <= 0:
		return
	staleness = (staleness * count + their_staleness * amount) / (count + amount) if item.can_spoil() else 0.0
	count += amount


## How much of what it does it still does. Only clothes do less with the time.
func worth() -> float:
	return lerpf(WORTH_AS_RAGS, 1.0, minf(soundness() / SOUND_FROM, 1.0)) if item.wears_thin() else 1.0


## 1 is new, 0 is worn out.
func soundness() -> float:
	return clampf(float(durability) / item.max_durability, 0.0, 1.0) if item.max_durability > 0 else 1.0


func duplicate_stack() -> ItemStack:
	return ItemStack.new(item, count, durability, staleness)


func to_data() -> Dictionary:
	var data := {"item": String(item.id), "count": count}
	if durability >= 0:
		data["durability"] = durability
	if staleness > 0.0:
		data["stale"] = snappedf(staleness, 0.0001)
	return data


## What a save says about age, whatever is written there.
static func staleness_in(data: Dictionary) -> float:
	return Saved.number(data, "stale", 0.0, 0.0, 1.0)
