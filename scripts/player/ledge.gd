class_name Ledge
extends RefCounted
## The edge of a jetty, a raft or a flat rock that somebody in the water can pull themselves
## up on.

## How far in front of the body it may be, and how high above the water.
const REACH := 1.15
const MOST_ABOVE := 0.85
const FLAT := 0.8
const SECONDS := 1.15
## Share of that in which the arms push the body up, and after which a knee comes over the edge.
const RISES := 0.62
const KNEELS := 0.5

## Where the hands go, and where the feet will stand.
var edge: Vector3
var top: Vector3
var from: Vector3
var progress: float = 0.0


## The first one ahead, or null.
static func ahead_of(player: Player) -> Ledge:
	var here := player.global_position
	var level := player.world.water_level_around(here)
	if here.y > level - player.movement.step_height or player.world.is_underground(here):
		return null
	var view := player.camera_rig.forward()
	var way := (view * Vector3(1, 0, 1)).normalized()
	var space := player.get_world_3d().direct_space_state
	var out := 0.35
	while out <= REACH:
		var spot := here + way * out
		out += 0.16
		var query := PhysicsRayQueryParameters3D.create(Vector3(spot.x, level + MOST_ABOVE + 0.02, spot.z), Vector3(spot.x, level - 0.1, spot.z), GameLayers.SCENERY)
		var hit := space.intersect_ray(query)
		# What one can step onto needs no hands.
		if hit.is_empty() or (hit["normal"] as Vector3).y < FLAT or hit["position"].y < here.y + player.movement.step_height:
			continue
		return onto(player, hit["position"], hit["position"] + way * 0.45)
	return null


## Up onto a known place, or null when there is no room to stand.
static func onto(player: Player, p_edge: Vector3, p_top: Vector3) -> Ledge:
	var found := Ledge.new()
	found.from = player.global_position
	found.edge = p_edge
	for goal: Vector3 in [p_top, p_edge + (p_top - p_edge) * 0.4]:
		found.top = goal
		if _is_free(player, goal):
			return found
	return null


static func _is_free(player: Player, feet: Vector3) -> bool:
	var space := player.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = Player.STAND_HEIGHT - 0.1
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = body
	room.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (Player.STAND_HEIGHT * 0.5 + 0.08))
	room.collision_mask = GameLayers.SOLID
	if not space.intersect_shape(room, 1).is_empty():
		return false
	var below := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.3, feet + Vector3.DOWN * 0.3, GameLayers.SOLID)
	return not space.intersect_ray(below).is_empty()


## Where the feet are after this much of it.
func at(share: float) -> Vector3:
	var up := smoothstep(0.0, RISES, share)
	var over := smoothstep(0.34, 0.92, share)
	var flat := from.lerp(top, over)
	return Vector3(flat.x, lerpf(from.y, top.y, up), flat.z)


func is_done() -> bool:
	return progress >= 1.0
