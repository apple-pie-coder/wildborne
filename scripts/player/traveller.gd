class_name Traveller
extends Node
## Walks a known way without the player having to watch: the hours pass quickly, but the
## body needs all that the walk would have cost.

signal began(marker: MapMarker)
## `has_arrived` is false when the journey ended on the way.
signal ended(reason: String, has_arrived: bool)

## A steady walk, a little slower than the usual run of the player.
const METRES_PER_MINUTE := 3.0
## Real seconds that a journey lasts at most, and in-game minutes per second at least.
const LONGEST_SECONDS := 7.0
const SLOWEST_PACE := 55.0
const TOO_CLOSE := 25.0
## Whoever arrives with less than this in reserve does not set out.
const SPARE := 6.0

var is_travelling: bool = false
var marker: MapMarker
var route := PackedVector2Array()
## Lived minutes the whole way takes, and those already walked.
var minutes: float = 0.0
var walked: float = 0.0

var _player: Player
var _atlas: Atlas
var _wildlife: Wildlife
var _health: float


## What a journey would cost, or why it is not possible.
class Plan:
	var problem: String = ""
	var route := PackedVector2Array()
	var metres: float = 0.0
	## What it costs the body, and what the clock will show.
	var lived: float = 0.0
	var minutes: float = 0.0
	var hunger: float = 0.0
	var thirst: float = 0.0


func setup(player: Player, atlas: Atlas, wildlife: Wildlife) -> void:
	_player = player
	_atlas = atlas
	_wildlife = wildlife


func plan_to(at: Vector2) -> Plan:
	var plan := Plan.new()
	var from := Vector2(_player.global_position.x, _player.global_position.z)
	plan.metres = from.distance_to(at)
	if plan.metres < TOO_CLOSE:
		plan.problem = "You are already there"
		return plan
	if not _atlas.survey.is_done:
		plan.problem = "The map is still being drawn"
		return plan
	if not _atlas.explored.knows(at):
		plan.problem = "You have never been near there. Walk there first"
		return plan
	plan.route = _atlas.route(from, at)
	if plan.route.is_empty():
		plan.problem = "You know no way there over land"
		return plan
	plan.metres = 0.0
	for i in plan.route.size() - 1:
		plan.metres += plan.route[i].distance_to(plan.route[i + 1])
	plan.lived = _atlas.effort_of(plan.route) / METRES_PER_MINUTE / _player.survival.foot_pace()
	plan.minutes = plan.lived * WorldClock.RATE
	var body := _player.survival
	var hours := plan.lived / 60.0
	plan.hunger = body.hunger_cost(hours, SurvivalState.Exertion.WALKING)
	plan.thirst = body.thirst_cost(hours, SurvivalState.Exertion.WALKING)
	plan.problem = _problem(plan, hours)
	return plan


func _problem(plan: Plan, hours: float) -> String:
	var body := _player.survival
	if body.is_dead:
		return "It is too late for that"
	if _player.world.is_underground(_player.global_position):
		return "Go outside first"
	if _player.mode != PlayerMovement.Mode.GROUND:
		return "You need firm ground under your feet"
	if _wildlife.is_person_hunted():
		return "Not while something hunts you"
	if body.thirst - plan.thirst < Sleeper.WAKES_AT + SPARE:
		return "Too far without drinking first"
	if body.hunger - plan.hunger < Sleeper.WAKES_AT + SPARE:
		return "Too far without eating first"
	if body.warmth < Sleeper.WAKES_AT + SPARE:
		return "You are too cold to set out"
	if body.rest - body.rules.rest_loss_per_hour * hours * WorldClock.RATE < 2.0:
		return "Too far without sleeping first"
	return ""


## Returns why not, or nothing.
func begin(to: MapMarker) -> String:
	if is_travelling:
		return "You are on your way already"
	var plan := plan_to(to.at)
	if not plan.problem.is_empty():
		return plan.problem
	marker = to
	route = plan.route
	minutes = plan.lived
	walked = 0.0
	_health = _player.survival.health
	is_travelling = true
	began.emit(to)
	return ""


## Lived hours to pass in this frame, instead of the clock's own.
func hours(delta: float) -> float:
	var pace := maxf(minutes / LONGEST_SECONDS, SLOWEST_PACE)
	return minf(minf(delta, 0.1) * pace, minutes - walked) / 60.0


## Call after the needs have moved on.
func watch(passed: float) -> void:
	walked += passed * 60.0
	var body := _player.survival
	if body.is_dead:
		end("", false)
	elif body.health < _health - 1.0:
		end("You are too weak to go on", false)
	elif body.warmth <= Sleeper.WAKES_AT:
		end("You are too cold to go on", false)
	elif body.thirst <= Sleeper.WAKES_AT:
		end("Thirst stops you", false)
	elif body.hunger <= Sleeper.WAKES_AT:
		end("Hunger stops you", false)
	elif walked >= minutes - 0.01:
		end("You reach %s" % marker.title, true)


func end(reason: String, has_arrived: bool) -> void:
	if is_travelling:
		is_travelling = false
		ended.emit(reason, has_arrived)


func share() -> float:
	return clampf(walked / maxf(minutes, 0.01), 0.0, 1.0)


## Where on the way the walker is now.
func place() -> Vector2:
	var left := share() * _length()
	for i in route.size() - 1:
		var gap := route[i].distance_to(route[i + 1])
		if left <= gap:
			return route[i].lerp(route[i + 1], left / maxf(gap, 0.001))
		left -= gap
	return route[route.size() - 1]


func _length() -> float:
	var sum := 0.0
	for i in route.size() - 1:
		sum += route[i].distance_to(route[i + 1])
	return sum


## Dry, fairly level ground without trees or walls, as close to a point as there is.
static func standing_place(at: Vector2, world: GameWorld, buildings: BuildingField) -> Vector3:
	# Whoever wants to go to a cave arrives before its mouth.
	var place := world.places.taken_by(at, 1.0)
	if place != null and place.definition.cave != null:
		var out := place.frame * Vector3(0.0, 0.0, 6.0)
		at = Vector2(out.x, out.z)
	for i in 500:
		var spot := at + Vector2.from_angle(i * 2.4) * sqrt(i) * 1.3
		if not world.sampler.is_inside(spot.x, spot.y) or world.water_depth(spot.x, spot.y) > 0.25 or world.sampler.normal(spot.x, spot.y, 1.0).y < 0.8:
			continue
		if world.places.taken_by(spot, 0.4) != null:
			continue
		var ground := Vector3(spot.x, world.height_at(spot.x, spot.y), spot.y)
		if buildings.near(ground, 1.5).any(func(building: Building) -> bool: return building.covers(ground)):
			continue
		if world.solid_resources_near(ground, 3.0).all(func(resource: PlacedResource) -> bool:
				return Vector2(resource.transform.origin.x - spot.x, resource.transform.origin.z - spot.y).length() > resource.definition.footprint * resource.scale + 0.5):
			return ground
	return Vector3(at.x, world.surface_height_at(at.x, at.y), at.y)
