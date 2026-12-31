class_name ItemDefinition
extends Resource
## Data describing one kind of item. Every item rule lives here, never in code
## that checks for a particular item id.

## Where clothing is worn.
enum WearSlot { NONE, HEAD, BODY, BACK, HANDS, FEET, ARM }
enum Category { MATERIAL, FOOD, MEDICAL, TOOL, WEAPON, CLOTHING, SEED, FURNITURE, BUILDING }

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: Category = Category.MATERIAL
@export var icon: Texture2D
@export_range(1, 999) var max_stack: int = 1
@export_range(0.0, 200.0, 0.01, "suffix:kg") var weight_kg: float = 0.1

## Stone, clay and metal go to the bottom of the water. Everything else floats.
@export var sinks: bool = false

@export_group("Tool")
## What the tool can do, for example "axe". Empty for things that are not tools.
@export var tool_tag: StringName = &""
@export_range(0.0, 20.0, 0.1) var tool_power: float = 1.0
## Uses before the tool breaks. Zero means it never wears out.
## Clothes count the hours in which they are worn.
@export_range(0, 10000) var max_durability: int = 0
## What it takes to mend it once. Empty cannot be mended.
@export var mends_with: Dictionary[StringName, int] = {}

@export_group("Weapon")
## Harm done by a blow, and how far it reaches.
@export var damage: float = 0.0
## Share of an attack from the front that it stops when it is held up against it, and how
## much of its own damage an animal does to itself by running into it.
@export_range(0.0, 1.0) var guard: float = 0.0
@export_range(0.0, 1.0) var spikes: float = 0.0
@export var reach_m: float = 1.9
## Harm and speed of what leaves the hand or the bow. Zero cannot be thrown.
@export var throw_damage: float = 0.0
@export var throw_speed: float = 0.0
## Item id a bow needs for each shot. Empty throws the thing itself.
@export var shoots: StringName = &""
## What it looks like on its way, tip upwards. Empty takes the ordinary look.
@export var flies_as: VisualSource

@export_group("Consumable")
@export var restores_health: float = 0.0
@export var restores_hunger: float = 0.0
@export var restores_thirst: float = 0.0
@export var restores_stamina: float = 0.0
@export var restores_warmth: float = 0.0
## Taken away when it is eaten or drunk raw.
@export var harms_health: float = 0.0
## What it leaves in the stomach, see SurvivalState. Raw water and raw food do.
@export var taints: float = 0.0
## Lived hours by which it shortens an upset stomach.
@export var settles_hours: float = 0.0
## Injuries it looks after.
@export_flags("Wound", "Infection", "Sprain") var treats: int = 0
## Lived days that it keeps at ten degrees. Zero keeps for good.
@export var keeps_days: float = 0.0
## What is left of it when it has gone bad.
@export var spoils_into: ItemDefinition
## What is left of it when it lies over a fire for too long.
@export var burns_into: ItemDefinition
## Kinds of food in it, see SurvivalState. Whoever eats of all of them stays strong.
@export_flags("Meat", "Greens", "Fruit", "Grain") var food_kinds: int = 0
## Item id that stays behind afterwards, for example the empty bowl or the burned out lantern.
@export var leaves_behind: StringName = &""

@export_group("Clothing")
@export var wear_slot: WearSlot = WearSlot.NONE
## Degrees of cold it keeps out.
@export var insulation_c: float = 0.0
@export var carry_bonus_kg: float = 0.0
## Share of the rain it keeps off, 0 to 1.
@export_range(0.0, 1.0, 0.01) var rain_cover: float = 0.0
## Share by which deep snow slows less, 0 to 1.
@export_range(0.0, 1.0, 0.05) var sure_footed: float = 0.0
## Share of the effort it saves when working.
@export_range(0.0, 0.5, 0.05) var work_ease: float = 0.0
## Share of a bite that does not get through it, 0 to 1.
@export_range(0.0, 0.8, 0.01) var armour: float = 0.0
## Hangs on the body, in the axes of the head or chest.
@export var worn_visual: VisualSource
## A part of the character model that is shown while it is worn.
@export var worn_model_part: StringName = &""

@export_group("Uses")
## Does in recipes for this other item as well. Clean water does wherever raw water would.
@export var counts_as: StringName = &""
## In-game minutes it burns in a fire. Zero does not burn.
@export var fuel_minutes: float = 0.0
## Item id it becomes when it is filled at a lake or a river. A vessel that holds several
## drinks counts them as uses, and names itself here so that it can be topped up.
@export var fills_into: StringName = &""
## The same at a well or a rain barrel, where the water is clean.
@export var fills_clean_into: StringName = &""
## And at the sea, for a fire or a still, where the salt stays.
@export var fills_salt_into: StringName = &""
## Holds water that a filter can clean, as many drinks as it has uses.
@export var is_raw_water: bool = false
## How much it wets a garden bed, as a share of what the soil can hold.
@export_range(0.0, 1.0, 0.05) var waters: float = 0.0
## Makes soil richer.
@export var is_compost: bool = false
## What is built when it is used on the ground. A tool does it by itself and only wears.
@export var places: StationDefinition
## Light while it is held. It then loses one use per in-game minute.
@export var light_range: float = 0.0
## Rain does not reach its flame.
@export var sheds_rain: bool = false

@export_group("Presentation")
## Shown in the hand, on the ground and in the icon.
@export var visual: VisualSource
@export var use_sound: StringName = &""
## Hangs from the hand by its top instead of lying in it.
@export var hangs: bool = false


## "an axe", "a knife": tool tags in a sentence.
static func a_tool(tag: StringName) -> String:
	return ("an %s" if String(tag).left(1) in ["a", "e", "i", "o", "u"] else "a %s") % tag


func is_consumable() -> bool:
	return restores_health > 0.0 or restores_hunger > 0.0 \
		or restores_thirst > 0.0 or restores_stamina > 0.0 or restores_warmth > 0.0 or treats > 0


## Clothes wear out slowly and stay, as rags. A shield is hit, and breaks like a tool.
func wears_thin() -> bool:
	return is_clothing() and wear_slot != WearSlot.ARM and max_durability > 0


func can_spoil() -> bool:
	return keeps_days > 0.0


func is_tool() -> bool:
	return tool_tag != &""


## Whether it can hurt an animal, near or from afar.
func is_weapon() -> bool:
	return damage > 0.0 or throw_damage > 0.0


## What it becomes when it is filled, or empty when it holds no water.
func filled(with_clean: bool) -> StringName:
	return fills_clean_into if with_clean else fills_into


func is_clothing() -> bool:
	return wear_slot != WearSlot.NONE


func validation_errors() -> PackedStringArray:
	var errors: PackedStringArray = []
	if id == &"":
		errors.append("item has no id")
	if display_name.is_empty():
		errors.append("%s has no display name" % id)
	if max_stack < 1:
		errors.append("%s has a stack limit below one" % id)
	if max_durability > 0 and max_stack != 1:
		errors.append("%s wears out, so it must not stack" % id)
	if is_clothing() and max_stack != 1:
		errors.append("%s is worn, so it must not stack" % id)
	if (keeps_days > 0.0) != (spoils_into != null):
		errors.append("%s spoils, but into nothing, or the other way round" % id)
	if spoils_into != null and (max_durability > 0 or spoils_into.max_stack < max_stack):
		errors.append("%s cannot spoil in its slot" % id)
	if burns_into != null and burns_into.max_stack < max_stack:
		errors.append("%s cannot burn in its slot" % id)
	if not mends_with.is_empty() and max_durability == 0:
		errors.append("%s can be mended but never wears out" % id)
	if weight_kg < 0.0:
		errors.append("%s has a negative weight" % id)
	return errors
