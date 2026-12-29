class_name Climate
extends RefCounted
## Air temperature in degrees, from place, season, hour and weather.

const COLDEST_C := -14.0
const WARMEST_C := 26.0
## Half the difference between the warmest and the coldest hour.
const DAILY_SWING_C := 5.0
const WARMEST_HOUR := 15.0
## How much warmer it feels out of the wind and under a roof.
const SHELTER_C := 7.0
## How much colder a gale feels in the open.
const GALE_C := 7.0


## What the air feels like to someone. Wet clothes keep out much less cold.
## `shelter` runs from 0 in the open to 1 in a sound room, `wind` from still to a gale.
static func felt_c(air: float, insulation: float, wetness: float, fire: float, shelter: float = 0.0, wind: float = 0.0) -> float:
	return air + insulation * (1.0 - 0.65 * wetness) + fire + shelter * SHELTER_C - smoothstep(0.25, 1.0, wind) * GALE_C * (1.0 - shelter)


## Deep in the rock it is as warm as the whole year on average.
const CAVE_C := 9.0


## `warmth` is how warm the place is all in all, from 0 to 1; see TerrainSampler.warmth().
## Under clouds day and night differ less.
static func air_c(warmth: float, year: float, sun_hour: float, sky: SkyState) -> float:
	return lerpf(COLDEST_C, WARMEST_C, warmth) + Calendar.around(Calendar.WARMTH_C, year) + sky.shift_c \
		+ DAILY_SWING_C * (1.0 - 0.6 * sky.cloud) * cos((sun_hour - WARMEST_HOUR) / 24.0 * TAU)
