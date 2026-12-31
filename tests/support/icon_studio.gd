extends Node
## Development aid: renders the item models into the pictures used by the UI.
## tools/wb shot res://tests/support/icon_studio.tscn

const VIEWS: Dictionary[String, Array] = {
	# item: model, turn in degrees, room around it, and the colour of a drop in the corner
	"worn_hatchet": ["hatchet", Vector3(38, 90, 0), 1.06], "log": ["log", Vector3(14, 38, 12), 1.08],
	"stick": ["sticks", Vector3(30, 28, 26), 1.02], "stone": ["stone", Vector3(18, 25, 0), 1.2],
	"plant_fibre": ["fibre", Vector3(20, 25, 28), 1.0], "wild_berries": ["berries", Vector3(28, 0, 0), 1.25],
	"dried_meat": ["dried_meat", Vector3(34, 26, 10), 1.05], "bandage": ["bandage", Vector3(16, 38, 0), 1.25],
	"cord": ["cord", Vector3(48, 20, 0), 1.05], "stone_flake": ["flake", Vector3(62, 24, 0), 1.08],
	"stone_knife": ["knife", Vector3(35, 90, 0), 1.06], "stone_axe": ["stone_axe", Vector3(38, 90, 0), 1.06],
	"stone_pickaxe": ["stone_pickaxe", Vector3(38, 90, 0), 1.06], "torch": ["torch", Vector3(30, 90, 0), 1.06],
	"firewood": ["firewood", Vector3(22, 38, 0), 1.08], "campfire_kit": ["campfire", Vector3(28, 20, 0), 1.06],
	"wooden_bowl": ["bowl", Vector3(32, 0, 0), 1.12], "bowl_of_water": ["bowl_water", Vector3(42, 0, 0), 1.12],
	"hot_water": ["bowl_hot_water", Vector3(42, 0, 0), 1.12], "nettle_soup": ["nettle_soup", Vector3(42, 0, 0), 1.12],
	"hearty_stew": ["hearty_stew", Vector3(42, 0, 0), 1.12], "berry_compote": ["berry_compote", Vector3(42, 0, 0), 1.12],
	"reed": ["reed_bundle", Vector3(22, 24, 30), 1.02], "reed_root": ["reed_root", Vector3(34, 20, 8), 1.1],
	"roasted_root": ["roasted_root", Vector3(34, 20, 8), 1.1], "nettle_leaves": ["nettle_leaves", Vector3(50, 10, 28), 1.04],
	"reed_hat": ["reed_hat", Vector3(26, 0, 0), 1.06], "pack_basket": ["pack_basket", Vector3(16, 30, 0), 1.12],
	"reed_cape": ["ReedCape", Vector3(4, 205, 0), 1.08],
	"boards": ["board_stack", Vector3(26, 38, 0), 1.06], "cut_stone": ["cut_stone", Vector3(24, 34, 0), 1.12],
	"mallet": ["mallet", Vector3(38, 90, 0), 1.06], "dried_berries": ["dried_berries", Vector3(34, 20, 0), 1.15],
	"dried_nettles": ["dried_nettles", Vector3(44, 10, 24), 1.06], "nettle_tea": ["nettle_tea", Vector3(42, 0, 0), 1.12],
	"workbench": ["workbench", Vector3(24, 32, 0), 1.06], "chest": ["chest", Vector3(24, 32, 0), 1.08],
	"storage_basket": ["storage_basket", Vector3(24, 20, 0), 1.12], "drying_rack": ["drying_rack", Vector3(18, 34, 0), 1.06],
	"reed_mat": ["reed_mat", Vector3(38, 50, 0), 1.06], "bed": ["bed", Vector3(28, 48, 0), 1.06],
	"raw_meat": ["raw_meat", Vector3(34, 30, 8), 1.12], "roasted_meat": ["roasted_meat", Vector3(34, 30, 8), 1.12],
	"raw_fish": ["raw_fish", Vector3(58, 28, 0), 1.06], "roasted_fish": ["roasted_fish", Vector3(58, 28, 0), 1.06],
	"hide": ["hide", Vector3(26, 34, 0), 1.08], "bone": ["bone", Vector3(52, 18, 0), 1.06], "feather": ["feather", Vector3(60, 24, 0), 1.06],
	"spear": ["spear", Vector3(38, 90, 0), 1.04], "bow": ["bow", Vector3(38, 90, 0), 1.06], "arrow": ["arrows", Vector3(50, 30, 0), 1.04],
	"fishing_rod": ["fishing_rod", Vector3(38, 90, 0), 1.04], "snare": ["snare", Vector3(16, 24, 0), 1.08],
	"basket_trap": ["basket_trap", Vector3(24, 32, 0), 1.08], "bedroll": ["bedroll", Vector3(38, 50, 0), 1.06],
	"stone_hoe": ["stone_hoe", Vector3(38, 90, 0), 1.06], "barley_grain": ["barley_grain", Vector3(34, 20, 0), 1.12],
	"turnip_seeds": ["turnip_seeds", Vector3(38, 20, 0), 1.3], "beans": ["beans", Vector3(34, 20, 0), 1.12], "turnip": ["turnip", Vector3(48, 24, 0), 1.06],
	"compost": ["compost", Vector3(26, 20, 0), 1.12], "compost_heap": ["compost_heap", Vector3(24, 34, 0), 1.06], "flatbread": ["flatbread", Vector3(34, 20, 0), 1.1],
	"roasted_turnip": ["roasted_turnip", Vector3(30, 24, 0), 1.1], "barley_porridge": ["barley_porridge", Vector3(42, 0, 0), 1.12], "bean_stew": ["bean_stew", Vector3(42, 0, 0), 1.12],
	"clean_water": ["bowl_clean_water", Vector3(42, 0, 0), 1.12], "waterskin": ["waterskin", Vector3(52, 24, 0), 1.06],
	"waterskin_raw": ["waterskin_full", Vector3(40, 24, 0), 1.06, Color("8a8450")], "waterskin_clean": ["waterskin_full", Vector3(40, 24, 0), 1.06, Color("6fb4d8")],
	"rain_barrel": ["rain_barrel", Vector3(24, 20, 0), 1.08], "well": ["well", Vector3(18, 32, 0), 1.08],
	"splint": ["splint", Vector3(48, 38, 0), 1.06], "nettle_poultice": ["nettle_poultice", Vector3(44, 24, 0), 1.12], "spoiled_food": ["spoiled_food", Vector3(34, 20, 0), 1.12],
	"clay": ["clay", Vector3(28, 20, 0), 1.12], "alder_bark": ["alder_bark", Vector3(38, 34, 0), 1.06], "charcoal": ["charcoal", Vector3(30, 20, 0), 1.12],
	"leather": ["leather", Vector3(24, 36, 0), 1.08], "tallow": ["tallow", Vector3(30, 20, 0), 1.14], "copper_ore": ["copper_ore", Vector3(26, 24, 0), 1.1],
	"copper": ["copper", Vector3(34, 30, 0), 1.12], "clay_pot": ["clay_pot", Vector3(26, 20, 0), 1.12],
	"pot_raw": ["clay_pot", Vector3(26, 20, 0), 1.12, Color("8a8450")], "pot_sea": ["clay_pot", Vector3(26, 20, 0), 1.12, Color("e6ebe8")], "pot_clean": ["clay_pot", Vector3(26, 20, 0), 1.12, Color("6fb4d8")],
	"storage_jar": ["storage_jar", Vector3(16, 20, 0), 1.08], "kiln": ["kiln", Vector3(18, 24, 0), 1.08], "lantern": ["lantern", Vector3(14, 28, 0), 1.06], "empty_lantern": ["empty_lantern", Vector3(14, 28, 0), 1.06],
	"copper_axe": ["copper_axe", Vector3(38, 90, 0), 1.06], "copper_pickaxe": ["copper_pickaxe", Vector3(38, 90, 0), 1.06], "copper_knife": ["copper_knife", Vector3(35, 90, 0), 1.06],
	"leather_boots": ["leather_boots", Vector3(20, 32, 0), 1.08], "leather_gloves": ["leather_gloves", Vector3(58, 10, 0), 1.08], "leather_jacket": ["LeatherJacket", Vector3(4, 12, 0), 1.06],
	"part_foundation": ["foundation", Vector3(26, 35, 0), 1.06],
	"part_stone_foundation": ["stone_foundation", Vector3(26, 35, 0), 1.06],
	"part_floor": ["floor", Vector3(34, 35, 0), 1.06],
	"part_stairs": ["stairs", Vector3(22, 145, 0), 1.08],
	"part_wall": ["wall", Vector3(14, 32, 0), 1.08],
	"part_window_wall": ["window_wall", Vector3(14, 32, 0), 1.08],
	"part_doorway": ["doorway", Vector3(14, 32, 0), 1.08],
	"part_door": ["door", Vector3(14, 32, 0), 1.08],
	"part_half_wall": ["half_wall", Vector3(14, 32, 0), 1.08],
	"part_gable": ["gable", Vector3(14, 32, 0), 1.08],
	"part_stone_wall": ["stone_wall", Vector3(14, 32, 0), 1.08],
	"part_stone_window_wall": ["stone_window_wall", Vector3(14, 32, 0), 1.08],
	"part_stone_doorway": ["stone_doorway", Vector3(14, 32, 0), 1.08],
	"part_stone_half_wall": ["stone_half_wall", Vector3(14, 32, 0), 1.08],
	"part_stone_gable": ["stone_gable", Vector3(14, 32, 0), 1.08],
	"part_roof": ["roof", Vector3(24, 40, 0), 1.08],
	"part_shingle_roof": ["shingle", Vector3(24, 40, 0), 1.08], "part_slab_roof": ["slab", Vector3(24, 40, 0), 1.08],
	"part_steep_roof": ["steep_roof", Vector3(18, 48, 0), 1.08], "part_steep_shingle_roof": ["steep_shingle", Vector3(18, 48, 0), 1.08], "part_steep_slab_roof": ["steep_slab", Vector3(18, 48, 0), 1.08],
	"part_roof_window": ["roof_window", Vector3(34, 32, 0), 1.08], "part_pane": ["pane", Vector3(14, 32, 0), 1.08],
	"part_small_window_wall": ["small_window_wall", Vector3(14, 32, 0), 1.08], "part_wide_window_wall": ["wide_window_wall", Vector3(14, 32, 0), 1.08],
	"part_stone_small_window_wall": ["stone_small_window_wall", Vector3(14, 32, 0), 1.08], "part_stone_wide_window_wall": ["stone_wide_window_wall", Vector3(14, 32, 0), 1.08],
	"part_open_frame": ["open_frame_shown", Vector3(14, 32, 0), 1.08], "part_railing": ["railing_shown", Vector3(14, 32, 0), 1.08], "part_railed_frame": ["railed_frame_shown", Vector3(14, 32, 0), 1.08],
	"part_fence": ["fence", Vector3(14, 32, 0), 1.08],
	"part_barred_door": ["barred_door_shown", Vector3(14, 212, 0), 1.08], "part_shutters": ["shutters", Vector3(14, 212, 0), 1.08],
	"torch_holder": ["torch_holder", Vector3(16, 38, 0), 1.08], "clay_lamp": ["clay_lamp", Vector3(20, 38, 0), 1.08],
	"hearth": ["hearth", Vector3(14, 32, 0), 1.06], "smoke_rack": ["smoke_rack", Vector3(14, 32, 0), 1.06],
	"sand_filter": ["sand_filter", Vector3(16, 32, 0), 1.06], "sand": ["sand", Vector3(26, 0, 0), 1.08],
	"salt": ["salt", Vector3(34, 0, 0), 1.12], "salted_meat": ["salted_meat", Vector3(34, 30, 8), 1.12],
	"smoked_meat": ["smoked_meat", Vector3(38, 30, 8), 1.1], "salted_fish": ["salted_fish", Vector3(58, 28, 0), 1.06],
	"smoked_fish": ["smoked_fish", Vector3(58, 28, 0), 1.06], "burnt_food": ["burnt_food", Vector3(34, 20, 0), 1.12],
	"driftwood": ["driftwood", Vector3(26, 32, 14), 0.86], "resin": ["resin", Vector3(34, 28, 0), 0.92],
	"mussels": ["mussels", Vector3(40, 18, 0), 0.86], "roasted_mussels": ["roasted_mussels", Vector3(40, 18, 0), 0.86],
	"mussel_shells": ["mussel_shells", Vector3(46, 20, 0), 0.88], "seaweed": ["seaweed", Vector3(40, 20, 0), 0.86],
	"dried_seaweed": ["dried_seaweed", Vector3(40, 24, 0), 0.84], "bucket": ["bucket", Vector3(24, 24, 0), 1.04],
	"bucket_raw": ["bucket_water", Vector3(32, 24, 0), 1.10, Color("8a8450")], "bucket_clean": ["bucket_clean", Vector3(32, 24, 0), 1.10, Color("6fb4d8")],
	"paddle": ["paddle", Vector3(38, 90, 0), 1.04], "shell_knife": ["shell_knife", Vector3(35, 90, 0), 1.08],
	"cut_grass": ["cut_grass", Vector3(30, 28, 26), 1.02], "hay": ["hay", Vector3(24, 32, 0), 1.06], "egg": ["egg", Vector3(34, 20, 0), 1.14], "baked_egg": ["baked_egg", Vector3(40, 10, 0), 1.12],
	"bowl_of_milk": ["bowl_milk", Vector3(42, 0, 0), 1.12], "cheese": ["cheese", Vector3(34, 24, 0), 1.12], "goat_hair": ["goat_hair", Vector3(34, 20, 0), 1.1], "dung": ["dung", Vector3(30, 20, 0), 1.14],
	"halter": ["halter", Vector3(62, 18, 0), 1.06], "saddlebags": ["saddlebags", Vector3(20, 28, 0), 1.08], "wool_cap": ["wool_cap", Vector3(14, 28, 0), 1.08],
	"trough": ["trough", Vector3(24, 30, 0), 1.06], "nest": ["nest", Vector3(34, 20, 0), 1.1], "part_gate": ["gate", Vector3(14, 32, 0), 1.08],
	"raft": ["raft", Vector3(28, 40, 0), 0.84], "part_jetty": ["jetty_shown", Vector3(20, 32, 0), 0.94],
	"part_platform": ["platform_shown", Vector3(18, 32, 0), 0.98], "part_bridge": ["bridge_shown", Vector3(24, 34, 0), 0.94], "spade": ["spade", Vector3(-20, 15, -38), 1.0],
	"tusk": ["tusk", Vector3(48, 24, 0), 1.06], "hide_shield": ["hide_shield", Vector3(10, 24, 0), 1.06], "tusk_helmet": ["tusk_helmet", Vector3(14, 28, 0), 1.06],
	"ice": ["ice", Vector3(30, 28, 0), 0.92], "oysters": ["oysters", Vector3(44, 18, 0), 0.88], "roasted_oysters": ["roasted_oysters", Vector3(46, 18, 0), 0.88],
	"bucket_sea": ["bucket_water", Vector3(32, 24, 0), 1.10, Color("e6ebe8")], "fishing_net": ["fishing_net", Vector3(32, 24, 0), 0.92], "still": ["still", Vector3(16, 24, 0), 0.92],
	"bone_vest": ["BoneVest", Vector3(4, 14, 0), 1.06], "copper_spear": ["copper_spear", Vector3(38, 90, 0), 1.04],
}
const SIZE := 192
## Long thin things of which only the business end is shown: the share of their length, and how
## far they are rolled so that the flat of the blade is seen.
const TIPS: Dictionary[String, Vector2] = {"spear": Vector2(0.21, 0.0), "copper_spear": Vector2(0.21, 90.0)}


## Tells apart what looks the same from outside.
func _add_drop(picture: Image, colour: Color) -> void:
	var side := 72
	var drop := (load("res://assets/ui/thirst.svg") as Texture2D).get_image()
	drop.convert(Image.FORMAT_RGBA8)
	drop.resize(side, side, Image.INTERPOLATE_LANCZOS)
	for look: Array in [[Color(0.05, 0.06, 0.05), 1.0], [colour, 0.76]]:
		var layer := drop.duplicate() as Image
		layer.resize(int(side * look[1]), int(side * look[1]), Image.INTERPOLATE_LANCZOS)
		for y in layer.get_height():
			for x in layer.get_width():
				layer.set_pixel(x, y, Color(look[0], layer.get_pixel(x, y).a))
		var inset := (side - layer.get_width()) / 2
		picture.blend_rect(layer, Rect2i(Vector2i.ZERO, layer.get_size()), Vector2i(SIZE - side - 4 + inset, SIZE - side - 4 + inset + int(inset * 0.35)))


## Animals that can be kept, with the room around them, and the size of their pictures.
const ANIMALS: Dictionary[String, float] = {"goat": 1.35, "hen": 1.5, "cock": 1.4, "horse": 1.32}
const PORTRAIT := 256


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/icons")
	var sources: Array[Node] = []
	for path: String in ["res://assets/items/items.glb", "res://assets/items/crafted.glb", "res://assets/items/hunt.glb", "res://assets/items/garden.glb", "res://assets/items/water.glb", "res://assets/items/care.glb", "res://assets/items/finds.glb", "res://assets/items/home.glb", "res://assets/items/shore.glb", "res://assets/items/sea.glb", "res://assets/items/hillside.glb", "res://assets/items/fight.glb", "res://assets/items/keeping.glb", "res://assets/characters/survivor.glb", "res://assets/building/parts.glb", "res://assets/building/roofs.glb", "res://assets/building/openings.glb"]:
		sources.append((load(path) as PackedScene).instantiate())
	# Names after "--" limit it to those items.
	var wanted := OS.get_cmdline_user_args()
	for item in VIEWS:
		if not wanted.is_empty() and item not in wanted:
			continue
		var found: Node
		for source in sources:
			found = found if found != null else source.find_child(VIEWS[item][0], true, false) as MeshInstance3D
		if found == null:
			push_error("There is no model called %s" % VIEWS[item][0])
			continue
		var viewport := SubViewport.new()
		viewport.size = Vector2i(SIZE, SIZE) * 2
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var model := MeshInstance3D.new()
		model.mesh = (found as MeshInstance3D).mesh
		viewport.add_child(model)
		model.basis = Basis.from_euler((VIEWS[item][1] as Vector3) * PI / 180.0)
		var box := model.transform * model.mesh.get_aabb()
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = maxf(box.size.x, box.size.y) * (VIEWS[item][2] as float) * 1.08
		camera.position = box.get_center() + Vector3(0, 0, 3)
		if TIPS.has(item):
			var shape := model.mesh.get_aabb()
			var along := shape.get_longest_axis()
			var reach := shape.get_longest_axis_size()
			var middle := shape.get_center()
			var tip := middle + along * reach * (0.5 if middle.dot(along) >= 0.0 else -0.5)
			var share := TIPS[item].x
			model.basis = model.basis * Basis(along, deg_to_rad(TIPS[item].y))
			camera.size = reach * share * 0.8
			camera.position = model.transform * tip.lerp(middle, share) + Vector3(0, 0, 3)
		var environment := Environment.new()
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = Color(0, 0, 0, 0)
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.72, 0.78, 0.85)
		environment.ambient_light_energy = 0.45
		environment.tonemap_mode = Environment.TONE_MAPPER_ACES
		environment.tonemap_exposure = 0.85
		camera.environment = environment
		viewport.add_child(camera)
		for light: Array in [[Vector3(-42, -35, 0), 1.5, Color(1.0, 0.93, 0.82)], [Vector3(-10, 140, 0), 0.5, Color(0.7, 0.85, 1.0)]]:
			var lamp := DirectionalLight3D.new()
			lamp.rotation_degrees = light[0]
			lamp.light_energy = light[1]
			lamp.light_color = light[2]
			viewport.add_child(lamp)
		for i in 4:
			await RenderingServer.frame_post_draw
		var picture := viewport.get_texture().get_image()
		picture.convert(Image.FORMAT_RGBA8)
		picture.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		if VIEWS[item].size() > 3:
			_add_drop(picture, VIEWS[item][3])
		picture.save_png("res://assets/icons/%s.png" % item)
		viewport.queue_free()
	for source in sources:
		source.free()
	for animal: String in ANIMALS:
		if wanted.is_empty() or "animal_" + animal in wanted:
			await _portrait(animal)
	get_tree().quit()


## The whole animal from the side, for the window about one that is kept.
func _portrait(animal: String) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE * PORTRAIT * 2
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var body := (load("res://assets/animals/%s.glb" % animal) as PackedScene).instantiate() as Node3D
	viewport.add_child(body)
	body.rotation.y = PI * 0.5 - 0.5
	var box := AABB()
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D"):
		mesh.visible = mesh.name not in AnimalView.GEAR
		if mesh.visible:
			AnimalCoat.dress(mesh, animal, 12)
	var player := body.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
	player.play(&"look")
	player.seek(0.0, true)
	player.pause()
	var skeleton := body.find_children("*", "Skeleton3D")[0] as Skeleton3D
	for bone in skeleton.get_bone_count():
		if not skeleton.get_bone_name(bone).begins_with("IK"):
			var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
			box = AABB(at, Vector3.ZERO) if box == AABB() else box.expand(at)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(box.size.x, box.size.y) * ANIMALS[animal]
	camera.position = box.get_center() + Vector3(0, camera.size * 0.02, 4)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.78, 0.85)
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	camera.environment = environment
	viewport.add_child(camera)
	for light: Array in [[Vector3(-42, -35, 0), 1.5, Color(1.0, 0.93, 0.82)], [Vector3(-10, 140, 0), 0.5, Color(0.7, 0.85, 1.0)]]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = light[0]
		lamp.light_energy = light[1]
		lamp.light_color = light[2]
		viewport.add_child(lamp)
	for i in 6:
		await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	picture.resize(PORTRAIT, PORTRAIT, Image.INTERPOLATE_LANCZOS)
	picture.save_png("res://assets/icons/animal_%s.png" % animal)
	viewport.queue_free()
