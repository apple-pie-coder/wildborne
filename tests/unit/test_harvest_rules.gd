extends TestCase

var axe := SampleItems.tool(&"axe", &"axe", 10, 1.0)
var strong_axe := SampleItems.tool(&"strong_axe", &"axe", 10, 3.0)
var wood := SampleItems.make(&"wood")
var bag := Inventory.new(8)
var tree_kind := ResourceDefinition.new()


func before_each() -> void:
	var given := HarvestYield.new()
	given.item = wood
	given.minimum = 2
	given.maximum = 5
	tree_kind.id = &"tree"
	tree_kind.required_tool = &"axe"
	tree_kind.yields = [given]


func test_needs_the_right_tool() -> void:
	var answer := HarvestRules.check(tree_kind, bag, 0)
	check(not answer["allowed"], "no axe")
	equal(answer["reason"], "Needs an axe", "reason")
	bag.add(axe, 1)
	check(HarvestRules.check(tree_kind, bag, 5)["allowed"], "axe elsewhere in the pack counts")


func test_held_tool_comes_first() -> void:
	bag.add(axe, 1)
	bag.add(strong_axe, 1)
	equal(HarvestRules.check(tree_kind, bag, 0)["slot"], 0, "the one in hand")
	equal(HarvestRules.check(tree_kind, bag, 4)["slot"], 1, "otherwise the best one")


func test_scenery_cannot_be_harvested() -> void:
	tree_kind.yields = []
	check(not HarvestRules.check(tree_kind, bag, 0)["allowed"], "nothing to get")


func test_yields_are_repeatable_and_within_range() -> void:
	var totals: Dictionary[int, bool] = {}
	for i in 60:
		var id := StringName("tree:%d" % i)
		var amount: int = HarvestRules.roll(tree_kind, id, 7, 1)[wood]
		check(amount >= 2 and amount <= 5, "amount %d" % amount)
		equal(HarvestRules.roll(tree_kind, id, 7, 1)[wood], amount, "same again")
		totals[amount] = true
	equal(totals.size(), 4, "every amount turns up")


func test_game_data_is_valid() -> void:
	var catalogue := ItemCatalogue.load_default()
	check(catalogue.ids().size() >= 8, "items found")
	for id in catalogue.ids():
		var item := catalogue.find(id)
		equal(item.validation_errors().size(), 0, "%s is valid" % id)
		check(item.icon != null and item.visual != null and item.visual.get_mesh() != null, "%s can be shown" % id)
	for definition in GameWorld.load_definitions():
		equal(definition.validation_errors(), PackedStringArray(), "%s is valid" % definition.id)
		for sound: StringName in [definition.sound, definition.finish_sound]:
			check(sound == &"" or Sounds.has_sound(sound), "%s has its sound '%s'" % [definition.id, sound])
	for id in Game.START_ITEMS:
		check(catalogue.has(id), "start item %s exists" % id)
