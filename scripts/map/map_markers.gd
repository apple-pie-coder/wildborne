class_name MapMarkers
extends RefCounted
## The player's own marks on the map, and the one that is being followed.

signal changed
signal followed_changed

const MOST := 200

var all: Array[MapMarker] = []
## The marker the compass points at, or null.
var followed: MapMarker:
	set(value):
		if followed != value:
			followed = value
			followed_changed.emit()

var _next_id: int = 1
var _half: float


func _init(world_size: float) -> void:
	_half = world_size * 0.5


## Null when there are too many already.
func add(at: Vector2, title: String = "", icon: StringName = &"pin", colour: int = 0) -> MapMarker:
	if all.size() >= MOST:
		return null
	var marker := MapMarker.new()
	marker.id = _next_id
	_next_id += 1
	marker.at = _inside(at)
	marker.icon = icon if icon in MapMarker.ICONS else &"pin"
	marker.colour = clampi(colour, 0, MapMarker.COLOURS.size() - 1)
	marker.title = _tidy(title)
	if marker.title.is_empty():
		marker.title = _free_title()
	all.append(marker)
	changed.emit()
	return marker


func remove(marker: MapMarker) -> void:
	all.erase(marker)
	if followed == marker:
		followed = null
	changed.emit()


## An empty name keeps the old one.
func rename(marker: MapMarker, title: String) -> void:
	var tidy := _tidy(title)
	if not tidy.is_empty() and tidy != marker.title:
		marker.title = tidy
		changed.emit()


func move(marker: MapMarker, to: Vector2) -> void:
	marker.at = _inside(to)
	changed.emit()


func dress(marker: MapMarker, icon: StringName, colour: int) -> void:
	marker.icon = icon
	marker.colour = colour
	changed.emit()


func find(id: int) -> MapMarker:
	for marker in all:
		if marker.id == id:
			return marker
	return null


## The closest one within reach, or null.
func near(at: Vector2, reach: float) -> MapMarker:
	var best: MapMarker
	for marker in all:
		var gap := marker.at.distance_to(at)
		if gap <= reach and (best == null or gap < best.at.distance_to(at)):
			best = marker
	return best


func to_data() -> Dictionary:
	return {"markers": all.map(func(marker: MapMarker) -> Dictionary: return marker.to_data()), "followed": followed.id if followed != null else 0}


## Entries that make no sense are left out.
func load_data(data: Dictionary) -> void:
	followed = null
	all.clear()
	_next_id = 1
	var entries: Variant = data.get("markers")
	var wanted := int(data["followed"]) if data.get("followed") is float or data.get("followed") is int else 0
	var target: MapMarker
	for entry: Variant in (entries if entries is Array else []):
		if not entry is Dictionary:
			continue
		var at: Variant = entry.get("at")
		if not (at is Array and (at as Array).size() == 2 and at.all(func(part: Variant) -> bool: return (part is float or part is int) and is_finite(part))):
			continue
		var colour: Variant = entry.get("colour", 0)
		var marker := add(Vector2(at[0], at[1]), str(entry.get("title", "")), StringName(str(entry.get("icon", "pin"))), int(colour) if colour is float or colour is int else 0)
		if marker != null and wanted > 0 and str(entry.get("id", 0)).to_int() == wanted:
			target = marker
	followed = target
	changed.emit()


func _inside(at: Vector2) -> Vector2:
	return at.clamp(Vector2.ONE * -_half, Vector2.ONE * _half)


func _free_title() -> String:
	var number := 1
	while all.any(func(marker: MapMarker) -> bool: return marker.title == "Marker %d" % number):
		number += 1
	return "Marker %d" % number


static func _tidy(title: String) -> String:
	return title.replace("\n", " ").replace("\t", " ").strip_edges().left(MapMarker.LONGEST_TITLE).strip_edges()
