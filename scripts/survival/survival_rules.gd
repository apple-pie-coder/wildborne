class_name SurvivalRules
extends Resource
## Every tunable number of the survival simulation. Rates are per in-game hour
## unless the name says otherwise.

@export var difficulty_name: String = "Settler"
@export_multiline var difficulty_description: String = ""

@export_group("Needs")
@export var hunger_loss_per_hour: float = 2.4
@export var thirst_loss_per_hour: float = 3.3
## How much harder the body burns through food and water while working.
@export var walking_need_factor: float = 1.15
@export var running_need_factor: float = 1.4
@export var sprinting_need_factor: float = 2.4
## A day awake uses up all rest.
@export var rest_loss_per_hour: float = 4.2
## In a good bed.
@export var rest_gain_per_hour: float = 12.0
@export var sleeping_need_factor: float = 0.6
## Below this value a need starts to weaken the player.
@export_range(0.0, 100.0) var weakness_threshold: float = 25.0

@export_group("Warmth")
## How cold the air may feel before the body loses warmth.
@export var comfortable_c: float = 9.0
## Warmth lost per hour for each degree below that.
@export var cooling_per_degree: float = 0.9
@export var warming_per_hour: float = 8.0
@export var warming_per_degree: float = 1.4
@export var freezing_damage_per_hour: float = 12.0
## How much colder soaked clothes feel.
@export var wet_chill_c: float = 10.0
@export var drying_per_hour: float = 0.45
## How fast a downpour soaks someone without cover or rain clothes.
@export var soaking_per_hour: float = 1.3

@export_group("Health")
@export var starvation_damage_per_hour: float = 4.0
@export var dehydration_damage_per_hour: float = 9.0
@export var healing_per_hour: float = 3.0
## Both needs must be above this for wounds to heal.
@export_range(0.0, 100.0) var healing_threshold: float = 50.0

@export_group("Stomach")
## How hard bad water and raw food hit.
@export var taint_factor: float = 1.0
## What the body gets rid of, per lived hour.
@export var taint_loss_per_hour: float = 1.5
## Lived hours that an illness lasts.
@export var illness_hours: float = 8.0
@export var ill_thirst_factor: float = 1.7
@export var ill_hunger_factor: float = 1.2

@export_group("Animals")
## How hard bites and blows of animals hit.
@export var bite_factor: float = 1.0
## Days from the start on which hunters leave the player alone.
@export var quiet_days: int = 1
## They never come for the player.
@export var are_hunters_peaceful: bool = false

@export_group("Things")
## How fast food goes bad and tools wear out.
@export var spoiling_factor: float = 1.0
@export var wear_factor: float = 1.0
## How fast clothes wear out.
@export var clothes_factor: float = 1.0
## How fast weather wears out houses, and what storms do to beds of soil.
@export var weathering_factor: float = 1.0

@export_group("Stamina, per real second")
@export var sprint_cost: float = 9.0
@export var swim_cost: float = 3.5
@export var stamina_recovery: float = 14.0
@export var stamina_recovery_delay: float = 0.9
@export var jump_cost: float = 7.0
## An exhausted player has to recover this much before sprinting again.
@export_range(0.0, 100.0) var exhausted_until: float = 20.0
@export var drowning_damage_per_second: float = 6.0

@export_group("Falling")
@export var safe_fall_speed: float = 9.5
@export var fall_damage_per_speed: float = 7.0

## Only cheats change these, see Cheats.bend.
var can_be_hurt: bool = true
var can_fall_ill: bool = true
var has_endless_breath: bool = false


func fall_damage(impact_speed: float) -> float:
	return maxf(impact_speed - safe_fall_speed, 0.0) * fall_damage_per_speed
