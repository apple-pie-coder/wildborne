class_name Climate
extends RefCounted
## Air temperature in degrees. Weather and seasons will add to it later.

const COLDEST_C := -14.0
const WARMEST_C := 26.0
## Half the difference between the warmest and the coldest hour.
const DAILY_SWING_C := 5.0
const WARMEST_HOUR := 15.0


## What the air feels like to someone. Wet clothes keep out much less cold.
static func felt_c(air: float, insulation: float, wetness: float, fire: float) -> float:
	return air + insulation * (1.0 - 0.65 * wetness) + fire


static func air_c(sampler: TerrainSampler, at: Vector3, hour: float) -> float:
	return lerpf(COLDEST_C, WARMEST_C, clampf(sampler.warmth(at.x, at.z, at.y), 0.0, 1.0)) \
		+ DAILY_SWING_C * cos((hour - WARMEST_HOUR) / 24.0 * TAU)
