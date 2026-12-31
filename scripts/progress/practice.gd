class_name Practice
extends RefCounted
## Turns what happens in the game into practice.

const FIND_PLACE := 14.0
const READ_PAGE := 8.0
const LOOK_OUT := 12.0
## For a square of land that was never seen before.
const NEW_LAND := 0.06
const GARDEN: Dictionary[StringName, float] = {&"dug": 2.0, &"sowed": 1.5, &"watered": 0.5, &"fed": 1.0, &"harvested": 5.0}
const GUARD: Dictionary[Bite.Answer, float] = {Bite.Answer.BLOCKED: 0.8, Bite.Answer.TURNED: 1.6}


static func follow(game: Game) -> void:
	var skills := game.player.skills
	var actions := game.player.actions
	actions.resource_finished.connect(func(resource: PlacedResource) -> void: skills.practise(&"gathering", 1.0 + resource.definition.work * 0.6))
	actions.gardened.connect(func(what: StringName, _crop: CropDefinition) -> void: skills.practise(&"farming", GARDEN.get(what, 0.0)))
	actions.carcass_cut.connect(func(carcass: Animal, is_done: bool) -> void: skills.practise(&"hunting", 1.0 + carcass.kind.butcher_work * 0.5 if is_done else 0.0))
	game.player.angler.caught.connect(func(_kind: SpeciesDefinition) -> void: skills.practise(&"hunting", 4.0))
	game.wildlife.died.connect(func(_animal: Animal, by_person: bool) -> void: skills.practise(&"hunting", 6.0 if by_person else 0.0))
	game.player.guard.met.connect(func(bite: Bite) -> void: skills.practise(&"hunting", GUARD.get(bite.answer, 0.0)))
	game.traps.caught.connect(func(_station: Station, _kind: SpeciesDefinition) -> void: skills.practise(&"hunting", 3.0))
	game.player.crafting.finished.connect(func(recipe: RecipeDefinition) -> void: skills.practise(&"crafting", worth(recipe)))
	game.player.sites.finished.connect(func(recipe: RecipeDefinition, _station: Station) -> void: skills.practise(&"crafting", worth(recipe)))
	game.stations.work_finished.connect(func(_station: Station, recipe: RecipeDefinition) -> void: skills.practise(&"crafting", worth(recipe) * 0.5))
	game.buildings.built.connect(func(_placed: PlacedPart, _at: Vector3) -> void: skills.practise(&"building", 2.5))
	game.buildings.mended.connect(func(_placed: PlacedPart, _at: Vector3) -> void: skills.practise(&"building", 1.0))
	game.player.digger.dug.connect(func(_at: Vector3, _moved: Vector2) -> void: skills.practise(&"building", 0.5))
	game.places.place_found.connect(func(_place: Place) -> void: skills.practise(&"exploring", FIND_PLACE))
	game.places.page_read.connect(func(_page: JournalPage, _about: Place) -> void: skills.practise(&"exploring", READ_PAGE))
	game.places.viewed.connect(func(_place: Place) -> void: skills.practise(&"exploring", LOOK_OUT))
	game.atlas.explored.seen_more.connect(func(squares: int) -> void: skills.practise(&"exploring", squares * NEW_LAND))


## Long work teaches more, but not without end.
static func worth(recipe: RecipeDefinition) -> float:
	return clampf(recipe.minutes * 0.2, 0.5, 8.0)
