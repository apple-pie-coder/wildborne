extends GameTest


func test_picking_up_a_stone() -> void:
	var stone := nearest(&"loose_stone")
	await stand_by(stone.transform.origin, 0.9)
	check(player.actions.target != null, "something is in reach")
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"stone") > 0, 6.0), "stone in the pack")
	check(game.world.changes.harvested.size() > 0, "remembered by the world")


func test_felling_a_tree() -> void:
	var fir := nearest(&"fir")
	await stand_by(fir.transform.origin, 1.1)
	equal(player.actions.target.resource, fir, "looking at the tree")
	equal(player.actions.target.verb, "Chop", "prompt")
	var solid := _is_solid(fir)
	check(solid, "trunk has a collider")
	check(await interact_until(func() -> bool: return game.world.is_harvested(fir), 30.0), "tree felled")
	var logs := player.inventory.count_of(&"log")
	check(logs >= 3 and logs <= 4, "logs received (%d)" % logs)
	equal(player.inventory.stack_at(0).durability, 90 - 8, "hatchet wore down once per swing")
	await seconds(0.1)
	check(not _is_solid(fir), "trunk no longer blocks the way")


func test_half_chopped_trees_stay_half_chopped() -> void:
	var fir := nearest(&"fir")
	await stand_by(fir.transform.origin, 1.1)
	await interact_until(func() -> bool: return game.world.changes.progress.get(fir.id, 0.0) >= 3.0, 10.0)
	check(not game.world.is_harvested(fir), "still standing")
	near(player.actions.target.progress, 3.0 / 8.0, "progress shown", 0.13)


func test_a_tree_needs_an_axe() -> void:
	player.inventory.remove(&"worn_hatchet", 1)
	var fir := nearest(&"fir")
	await stand_by(fir.transform.origin, 1.1)
	check(not player.actions.target.allowed, "not allowed")
	equal(player.actions.target.reason, "Needs an axe", "reason")
	check(not await interact_until(func() -> bool: return game.world.is_harvested(fir), 2.0), "nothing happens")


func test_a_worn_out_axe_breaks() -> void:
	player.inventory.wear(0, 88)
	var fir := nearest(&"fir")
	await stand_by(fir.transform.origin, 1.1)
	await interact_until(func() -> bool: return player.inventory.count_of(&"worn_hatchet") == 0, 8.0)
	equal(player.inventory.count_of(&"worn_hatchet"), 0, "gone")
	check(not game.world.is_harvested(fir), "and the tree still stands")


func test_berries_are_eaten_and_grow_back() -> void:
	var bush := nearest(&"berry_bush")
	await stand_by(bush.transform.origin, 1.0)
	check(await interact_until(func() -> bool: return game.world.is_harvested(bush), 6.0), "picked")
	var berries := player.inventory.count_of(&"wild_berries")
	check(berries >= 3, "berries received")
	player.survival.hunger = 50.0
	var slot := 0
	while player.inventory.stack_at(slot) == null or player.inventory.stack_at(slot).item.id != &"wild_berries":
		slot += 1
	check(player.actions.use_slot(slot), "eating")
	await seconds(1.6)
	check(player.survival.hunger > 54.0, "less hungry")
	equal(player.inventory.count_of(&"wild_berries"), berries - 1, "one eaten")
	game.world.clock.advance_minutes(2.0 * WorldClock.MINUTES_PER_DAY)
	check(game.world.is_harvested(bush), "not yet")
	game.world.clock.advance_minutes(1.1 * WorldClock.MINUTES_PER_DAY)
	check(not game.world.is_harvested(bush), "grown back")


func test_drinking_from_the_lake() -> void:
	player.survival.thirst = 40.0
	var lake := game.world.sampler.lake_centre
	var from := game.world.sampler.spawn_point
	var direction := Vector2(from.x, from.z).direction_to(lake)
	var at := Vector2(from.x, from.z)
	while game.world.height_at(at.x, at.y) > game.world.water_level_at(at.x, at.y) + 0.12:
		at += direction * 0.25
	player.place_at(Vector3(at.x, game.world.height_at(at.x, at.y) + 0.08, at.y), 0.0)
	look_at_point(Vector3(lake.x, game.world.water_level_at(lake.x, lake.y), lake.y))
	await seconds(0.5)
	check(player.actions.target != null and player.actions.target.kind == ActionTarget.Kind.WATER, "water offered")
	check(await interact_until(func() -> bool: return player.survival.thirst > 55.0, 5.0), "thirst quenched")


func test_a_full_pack_leaves_items_on_the_ground() -> void:
	var stick := Session.catalogue.find(&"stick")
	player.inventory.add(stick, 99999)
	var bush := nearest(&"berry_bush")
	await stand_by(bush.transform.origin, 1.0)
	await interact_until(func() -> bool: return game.world.is_harvested(bush), 6.0)
	equal(player.inventory.count_of(&"wild_berries"), 0, "no room")
	var lying := 0
	for pickup in game.pickups.near(player.global_position, 6.0):
		lying += pickup.stack.count
	check(lying >= 3, "berries on the ground")
	player.inventory.remove(&"stick", 60)
	await seconds(0.3)
	look_at_point(game.pickups.near(player.global_position, 6.0)[0].global_position)
	check(await interact_until(func() -> bool: return player.inventory.count_of(&"wild_berries") == lying, 6.0), "picked up later, none lost or doubled")


func _is_solid(resource: PlacedResource) -> bool:
	var from := resource.transform.origin + Vector3(3.0, 1.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3(3.0, 0.0, 0.0), GameLayers.SCENERY)
	return not game.world.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
