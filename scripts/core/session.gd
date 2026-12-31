extends Node
## Autoload "Session". Remembers which game is being played while scenes change
## and is the only place that starts, loads and leaves games.

const GAME_SCENE := "res://scenes/game.tscn"
const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const RULES_FOLDER := "res://data/rules"
const DEFAULT_RULES := "settler"

var catalogue: ItemCatalogue
var recipes: RecipeBook
var store := SaveStore.new()
var slot: int = 1
var world_name: String = "New World"
var rules_id: String = DEFAULT_RULES
## Fine adjustments of this world, see Difficulty.
var tuning: Dictionary[StringName, float] = {}
## What was made easier in this world by typing it in.
var cheats := Cheats.new()
var world_seed: int = 0
## The version of the world generator this game began with.
var generator: int = LandGenerators.CURRENT
## Whoever lives in this world.
var looks := Looks.new()
## Days in each season of this world.
var season_days: int = Calendar.USUAL_SEASON_DAYS
## Saved data waiting to be applied, empty for a new game.
var pending: Dictionary = {}
## Shown once in the game, for example that a backup was used.
var notice: String = ""


func _ready() -> void:
	get_tree().auto_accept_quit = false
	catalogue = ItemCatalogue.load_default()
	recipes = RecipeBook.load_default(catalogue)
	if OS.get_cmdline_user_args().has(SmokeTest.FLAG):
		add_child(SmokeTest.new())
	elif UpdateProbe.is_wanted():
		add_child(UpdateProbe.new())


## The window is being closed. A running game saves itself, see GameUI.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Everybody hears of it first, and nothing can be added to the tree meanwhile.
		Farewell.quit.call_deferred(get_tree())


func start_new(p_slot: int, p_name: String, p_seed: int, p_rules: String, p_season_days: int = Calendar.USUAL_SEASON_DAYS, p_tuning: Dictionary[StringName, float] = {}, p_looks: Looks = null) -> void:
	slot = p_slot
	world_name = p_name.strip_edges() if not p_name.strip_edges().is_empty() else "New World"
	world_seed = p_seed
	generator = LandGenerators.CURRENT
	season_days = p_season_days if p_season_days in Calendar.LENGTHS else Calendar.USUAL_SEASON_DAYS
	rules_id = p_rules if p_rules in rule_ids() else DEFAULT_RULES
	tuning = Difficulty.clean(p_tuning)
	looks = p_looks.copy() if p_looks != null else Looks.new()
	cheats.load_data(null)
	pending = {}
	notice = ""
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)


## Returns an empty string when the game is starting, otherwise what is wrong.
func start_saved(p_slot: int) -> String:
	var found := store.read(p_slot)
	if found.has("error"):
		return found["error"]
	var problem := adopt(p_slot, found["payload"])
	if not problem.is_empty():
		return problem
	if found["source"] != "save":
		notice = "The last save was damaged. An older backup was loaded."
	get_tree().paused = false
	get_tree().change_scene_to_file(GAME_SCENE)
	return ""


func adopt(p_slot: int, payload: Dictionary) -> String:
	var world: Variant = payload.get("world")
	if not world is Dictionary or not str(world.get("seed", "")).is_valid_int():
		return "this save does not describe a world"
	if not LandGenerators.has(Saved.whole(world, "generator")):
		return "this save needs a world generator this version does not have"
	slot = p_slot
	generator = Saved.whole(world, "generator")
	var days := Saved.whole(world, "season_days", Calendar.USUAL_SEASON_DAYS)
	season_days = days if days in Calendar.LENGTHS else Calendar.USUAL_SEASON_DAYS
	world_name = Saved.text(world, "name", "New World")
	world_seed = str(world["seed"]).to_int()
	rules_id = Saved.text(world, "rules", DEFAULT_RULES)
	if rules_id not in rule_ids():
		rules_id = DEFAULT_RULES
	tuning = Difficulty.clean(world.get("tuning"))
	cheats.load_data(world.get("cheats"))
	looks = Looks.from_data(Saved.table(payload, "player").get("looks"))
	pending = payload
	notice = ""
	return ""


func leave() -> void:
	pending = {}
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


## The rules of this world with its adjustments and cheats.
func rules() -> SurvivalRules:
	return cheats.bend(Difficulty.applied(rules_named(rules_id), tuning))


func rules_named(id: String) -> SurvivalRules:
	return load(RULES_FOLDER.path_join(id + ".tres")) as SurvivalRules


func rule_ids() -> PackedStringArray:
	return ["wanderer", "settler", "hardened"]


## Any text can be a seed. Numbers are used as they are, nothing picks one at random.
static func seed_from_text(text: String) -> int:
	var clean := text.strip_edges()
	if clean.is_empty():
		return randi()
	return clean.to_int() if clean.is_valid_int() else clean.hash()


## Short facts for the slot list, without building the world.
func describe(p_slot: int) -> Dictionary:
	if not store.exists(p_slot):
		return {}
	var found := store.read(p_slot)
	if found.has("error"):
		return {"error": found["error"]}
	var summary: Variant = found["payload"].get("summary")
	return summary if summary is Dictionary else {}


## The slot that was played last, or 0.
func latest_slot() -> int:
	var latest := 0
	var newest := -1.0
	for candidate in range(1, SaveStore.SLOT_COUNT + 1):
		var saved_at := Saved.number(describe(candidate), "saved_at", -1.0, -1.0, 1e12)
		if saved_at > newest:
			newest = saved_at
			latest = candidate
	return latest
