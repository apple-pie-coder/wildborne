class_name KeepTest
extends HuntTest
## Helpers for tests with animals that belong to the player.

var stock: Livestock


func go_to_the_pasture(hour: float = 10.0) -> void:
	await go_to_the_heath(hour)
	stock = game.livestock
	# Nothing wild disturbs these tests unless they ask for it.
	game.player.survival.rules = game.player.survival.rules.duplicate()
	game.player.survival.rules.are_hunters_peaceful = true


func species(id: StringName) -> SpeciesDefinition:
	return life.habitat.species[life.habitat.index_of(id)]


## One of the player's own, a few steps ahead, with its body.
func own(id: StringName, look: int = 0, metres: float = 3.0, side: float = 0.0) -> KeptAnimal:
	var knows := stock.add(species(id), look, ahead(metres, side))
	await wait_until(func() -> bool: return knows.body != null, 5.0)
	return knows


## Fences in a piece of land with its middle `metres` ahead.
func pen(metres: float, width: int = 4, depth: int = 4) -> Building:
	var middle := ahead(metres)
	for thing in game.world.solid_resources_near(middle, 14.0):
		game.world.mark_harvested(thing)
	var building := Building.new(middle - Vector3(width, 0.0, depth) * BuildingGrid.CELL * 0.5, 0.0)
	equal(Huts.pen(building, width, depth, game.world.height_at), PackedStringArray(), "the fence stands")
	game.buildings.add(building)
	game.buildings.focus_on(player.global_position)
	return building


func gate_of(fence: Building) -> PlacedPart:
	for placed in fence.parts():
		if placed.part.is_gate:
			return placed
	return null


func station(id: String, at: Vector3) -> Station:
	return game.stations.place(load("res://data/stations/%s.tres" % id) as StationDefinition, Vector3(at.x, game.world.height_at(at.x, at.z), at.z), 0.0)


## Hours of their life at once, without the rest of the world.
func live(hours: int) -> void:
	for hour in hours:
		stock.live(1.0)


## Looks at an animal and does what the game offers there.
func use(knows: KeptAnimal) -> void:
	aim_at(knows.body.global_position + Vector3.UP * knows.kind.height_m * 0.6)
	await seconds(0.15)
	player.input.interact_held = true
	await seconds(0.15)
	player.input.interact_held = false
	await wait_until(func() -> bool: return not player.actions.is_busy(), 3.0)
