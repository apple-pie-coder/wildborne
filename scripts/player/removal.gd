class_name Removal
extends RefCounted
## Something the player made that can be taken apart from here: a part of a house, or
## furniture, a fire, a trap, a bed of soil, or something that is not finished yet.

var building: Building
var placed: PlacedPart
var station: Station
var site: BuildSite
var at: Vector3
## Everything that comes down, the part itself first. Only filled in where it is shown.
var falling: Array[PlacedPart] = []
## Why furniture has to stay for now, as it was when it was found.
var kept_by: String = ""
## A raft one stands on. Nothing worth offering all the time.
var is_under_foot: bool = false


static func of_part(p_building: Building, p_placed: PlacedPart, p_at: Vector3) -> Removal:
	var found := Removal.new()
	found.building = p_building
	found.placed = p_placed
	found.at = p_at
	return found


## Nobody packs up the raft that these feet stand on.
static func of_station(p_station: Station, feet: Vector3) -> Removal:
	var found := Removal.new()
	found.station = p_station
	found.at = p_station.focus_point()
	found.kept_by = p_station.state.kept_by()
	if found.kept_by.is_empty() and p_station is Raft and (p_station as Raft).carries(feet):
		found.kept_by = "Step ashore first"
		found.is_under_foot = true
	return found


static func of_site(p_site: BuildSite) -> Removal:
	var found := Removal.new()
	found.site = p_site
	found.at = p_site.focus_point()
	return found


## Whether it still stands.
func is_there(buildings: BuildingField) -> bool:
	if site != null:
		return is_instance_valid(site) and not site.is_queued_for_deletion()
	if placed == null:
		return is_instance_valid(station) and not station.is_queued_for_deletion()
	return building in buildings.buildings and building.find(placed.part.layer, placed.at) == placed


func is_same_as(other: Removal) -> bool:
	return other != null and other.placed == placed and other.station == station and other.site == site and other.falling.size() == falling.size() and other.kept_by == kept_by


func title() -> String:
	if site != null:
		return site.definition.display_name
	return placed.part.display_name if placed != null else station.state.definition.display_name


func verb() -> String:
	if site != null:
		return "Give it up"
	return "Take down" if placed != null else station.state.definition.way_apart()


## What has to be done first, or nothing.
func problem(stations: StationField) -> String:
	if site != null:
		return ""
	if placed == null:
		return kept_by
	for part in (falling if not falling.is_empty() else building.falls_with(placed)):
		var on_it := stations.standing_on(building, part)
		if on_it != null:
			return "Clear away the %s first" % on_it.definition.display_name.to_lower()
	return ""
