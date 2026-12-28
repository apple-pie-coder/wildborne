class_name MissileField
extends Node3D
## Everything that flies: it falls, meets animals, trees, walls, ground and water, and is
## left there to be picked up again.

signal hit_animal(animal: Animal, zone: StringName, at: Vector3, has_killed: bool)
signal hit_something(at: Vector3)

const GRAVITY := 9.8
const DRAG := 0.012
const LONGEST_SECONDS := 8.0
## Harm by where it hits.
const ZONES: Dictionary[StringName, float] = {&"head": 2.4, &"chest": 1.6, &"belly": 1.0, &"leg": 0.6}
## Share of the arrows that can be used again.
const SURVIVES_FLESH := 0.75
const SURVIVES_STONE := 0.7
## A miss close by is noticed too.
const HEARD_WITHIN := 12.0

var world: GameWorld
var pickups: PickupField
var wildlife: Wildlife


func launch(item: ItemDefinition, durability: int, from: Vector3, velocity: Vector3, damage: float) -> Missile:
	var missile := Missile.new()
	add_child(missile)
	missile.global_position = from
	missile.setup(item, durability, velocity, damage)
	return missile


func _physics_process(delta: float) -> void:
	for child in get_children():
		var missile := child as Missile
		if missile != null and not missile.is_queued_for_deletion():
			_move(missile, delta)


func _move(missile: Missile, delta: float) -> void:
	missile.age += delta
	missile.velocity += Vector3.DOWN * GRAVITY * delta
	missile.velocity *= 1.0 - DRAG * delta * missile.velocity.length() * 0.2
	var from := missile.global_position
	var to := from + missile.velocity * delta
	# The first thing in the way counts.
	var stop := _first_stop(from, to)
	var met := wildlife.met_by(from, to)
	if not met.is_empty() and met["share"] < stop["share"]:
		_hit_animal(missile, met)
		return
	if stop["share"] <= 1.0:
		_come_to_rest(missile, from.lerp(to, stop["share"]), stop["is_hard"])
		return
	missile.global_position = to
	missile.point()
	if missile.age > LONGEST_SECONDS or not world.sampler.is_inside(to.x, to.z):
		missile.queue_free()


## Trees and walls have colliders near the player. The ground is asked for its height, so
## a long shot does not fall through land that has none.
func _first_stop(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, GameLayers.SCENERY)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return {"share": from.distance_to(hit["position"]) / maxf(from.distance_to(to), 0.001), "is_hard": true}
	var ground := maxf(world.height_at(to.x, to.z), world.water_level_at(to.x, to.z))
	if to.y > ground:
		return {"share": INF, "is_hard": false}
	return {"share": clampf((from.y - ground) / maxf(from.y - to.y, 0.001), 0.0, 1.0), "is_hard": false}


func _hit_animal(missile: Missile, met: Dictionary) -> void:
	var animal: Animal = met["animal"]
	var harm: float = missile.damage * ZONES[met["zone"]]
	var is_arrow := missile.item.max_stack > 1
	if is_arrow and randf() < SURVIVES_FLESH:
		animal.arrows.append(missile.item.id)
	var has_killed := animal.hurt(harm, missile.from, true)
	if not is_arrow:
		pickups.drop(ItemStack.new(missile.item, 1, missile.durability), met["point"] - missile.velocity.normalized() * 0.4, atan2(-missile.velocity.x, -missile.velocity.z))
	hit_animal.emit(animal, met["zone"], met["point"], has_killed)
	missile.queue_free()


func _come_to_rest(missile: Missile, at: Vector3, is_hard: bool) -> void:
	hit_something.emit(at)
	wildlife.alarm_near(at, HEARD_WITHIN, missile.from)
	missile.queue_free()
	if is_hard and missile.item.max_stack > 1 and randf() > SURVIVES_STONE:
		return
	var stack := ItemStack.new(missile.item, 1, missile.durability)
	if world.water_depth(at.x, at.z) > 0.02:
		pickups.drop(stack, at, randf() * TAU)
		return
	# It sticks where it hit, a hand deep.
	var way := missile.velocity.normalized()
	var length := (missile.item.flies_as if missile.item.flies_as != null else missile.item.visual).get_mesh().get_aabb().end.y
	pickups.stick(stack, Transform3D(Missile.pointing(way), at - way * (length - 0.09)))
