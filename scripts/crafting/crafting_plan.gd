class_name CraftingPlan
extends RefCounted
## Everything it takes to make something by hand, parts of parts included: what to make
## first, and what is still to be gathered.

const DEEPEST := 5

## Recipes in the order they have to be made, the wanted one last, each with how many times.
var steps: Array[Dictionary] = []
## Raw things that are lacking, item id to amount.
var missing: Dictionary[StringName, int] = {}
## A tool that is needed and not there, or empty.
var missing_tool: StringName = &""

var _book: RecipeBook
var _pack: Inventory
var _stock: Dictionary[StringName, int] = {}


## `reserved` is what other work will still take out of the pack.
static func of(recipe: RecipeDefinition, count: int, pack: Inventory, book: RecipeBook, reserved: Dictionary[StringName, int] = {}) -> CraftingPlan:
	var plan := CraftingPlan.new()
	plan._book = book
	plan._pack = pack
	if CraftingQueue.is_free:
		plan._add_step(recipe, count)
		return plan
	for id in reserved:
		plan._stock[id] = maxi(pack.count_of(id) - reserved[id], 0)
	plan._use(recipe, count, 0)
	return plan


func is_possible() -> bool:
	return missing.is_empty() and missing_tool == &""


## Lived minutes until all of it is done.
func minutes() -> float:
	var sum := 0.0
	for step in steps:
		sum += (step["recipe"] as RecipeDefinition).minutes * step["count"]
	return sum


func _use(recipe: RecipeDefinition, count: int, depth: int) -> void:
	for id in recipe.ingredients:
		_need(id, recipe.ingredients[id] * count, depth)
	if recipe.tool != &"" and _pack.find_tool(recipe.tool) == Inventory.NO_SLOT and missing_tool == &"":
		missing_tool = recipe.tool
	_add_step(recipe, count)


## Joins equal steps, unless something it needs is only made after the first of them.
func _add_step(recipe: RecipeDefinition, count: int) -> void:
	for i in steps.size():
		if steps[i]["recipe"] == recipe:
			for later in range(i + 1, steps.size()):
				if recipe.ingredients.has((steps[later]["recipe"] as RecipeDefinition).main_result()):
					steps.append({"recipe": recipe, "count": count})
					return
			steps[i]["count"] += count
			return
	steps.append({"recipe": recipe, "count": count})


func _need(id: StringName, amount: int, depth: int) -> void:
	if not _stock.has(id):
		_stock[id] = _pack.count_of(id)
	var lacking := amount - _stock[id]
	_stock[id] = maxi(_stock[id] - amount, 0)
	if lacking <= 0:
		return
	var recipe := _book.by_hand(id)
	if recipe == null or depth >= DEEPEST:
		missing[id] = missing.get(id, 0) + lacking
		return
	var times := ceili(float(lacking) / recipe.results[id])
	_use(recipe, times, depth + 1)
	_stock[id] += times * recipe.results[id] - lacking
