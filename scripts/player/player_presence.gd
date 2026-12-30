class_name PlayerPresence
extends RefCounted
## Describes the player the way animals notice them.

## How far steps carry in still air, by what the legs do.
const STEPS_M: Dictionary[SurvivalState.Exertion, float] = {
	SurvivalState.Exertion.RESTING: 1.5, SurvivalState.Exertion.WALKING: 13.0, SurvivalState.Exertion.RUNNING: 27.0,
	SurvivalState.Exertion.SPRINTING: 42.0, SurvivalState.Exertion.SWIMMING: 16.0, SurvivalState.Exertion.SLEEPING: 0.5,
	SurvivalState.Exertion.DIVING: 2.0,
}
## A noise dies away this fast, in metres of reach per second.
const NOISE_FADES := 60.0


## Every frame.
static func follow(player: Player, into: Presence, delta: float) -> void:
	into.at = player.global_position
	into.velocity = player.velocity
	into.facing = Basis(Vector3.UP, player.facing()) * Vector3.FORWARD
	into.is_dead = player.survival.is_dead
	into.is_hidden = Session.cheats.is_on(&"unseen")
	into.is_asleep = player.is_asleep
	into.is_crouching = player.is_crouching
	var is_moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.3
	into.loudness_m = STEPS_M[player.exertion] if is_moving else 1.5
	if player.is_crouching:
		into.loudness_m = 4.5 if is_moving else 0.5
	if player.diver.is_under:
		# The water keeps every sound.
		into.loudness_m = STEPS_M[SurvivalState.Exertion.DIVING]
	into.is_riding = player.rider.is_riding()
	if into.is_riding:
		into.loudness_m = 6.0 + player.rider.speed() * 4.0
	into.loudness_m *= player.skills.stealth(&"hunting")
	into.noise_m = maxf(into.noise_m - NOISE_FADES * delta, 0.0)


## Now and then: what changes slowly.
static func judge(player: Player, into: Presence, room: Shelter, day_night: float) -> void:
	var at := player.global_position
	var held := player.held_stack()
	into.has_flame = held != null and held.item.light_range > 0.0 and player.mode != PlayerMovement.Mode.SWIMMING
	into.offers = held.item.id if held != null and player.mode == PlayerMovement.Mode.GROUND else &""
	# Among trees a figure is harder to make out, and only a head shows above the water.
	var seen := (1.0 - 0.3 * player.world.sampler.cover(at.x, at.z, at.y).r) * player.skills.stealth(&"hunting")
	if player.is_crouching:
		seen *= 0.5
	if player.mode == PlayerMovement.Mode.SWIMMING:
		seen *= 0.05 if player.diver.is_under else 0.4
	into.visibility = seen
	into.light = maxf(day_night, 0.75 if into.has_flame else 0.0)
	into.is_sheltered = room.closed > 0.85
	var sky := player.world.weather.now
	into.wind = sky.wind_direction()
	into.din = clampf(sky.falling * 0.8 + smoothstep(0.5, 1.0, sky.wind) * 0.5, 0.0, 1.0)
	into.weakness = 1.0 - clampf(player.survival.health / 60.0, 0.0, 1.0)
	into.is_spared = player.survival.rules.are_hunters_peaceful or player.world.clock.lived_minutes() < WorldClock.FIRST_MORNING + player.survival.rules.quiet_days * WorldClock.MINUTES_PER_DAY


## A blow, a falling tree, a shot.
static func make_noise(into: Presence, reach_m: float) -> void:
	into.noise_m = maxf(into.noise_m, reach_m)
