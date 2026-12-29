extends "res://tests/support/play_shot.gd"
## Development aid: which pictures and models are loaded in a running game and how much
## graphics memory they take. Needs no drawing, about half a minute:
##   tools/wb godot --headless --fixed-fps 60 res://tests/support/memory_profile.tscn -- 0
## The number is the quality level.

const SHOWN := 22


func _ready() -> void:
	await get_tree().process_frame
	Session.store = SaveStore.new("user://shots_%d" % OS.get_process_id())
	Settings.write(&"quality", int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 0)
	await _start()
	GraphicsQuality.apply(_game.world)
	CheatCommands.new(_game).run("build hall")
	CheatCommands.new(_game).run("fire")
	for kind: StringName in [&"deer", &"wolf"]:
		_game.wildlife.summon(kind, _player.global_position + Vector3(12.0, 0.0, 6.0), 4)
	await _frames(30)
	var pictures: Array[Array] = []
	var folders := {}
	for path in _files("res://assets", PackedStringArray(["import"])):
		var asset := path.trim_suffix(".import")
		if not ResourceLoader.has_cached(asset):
			continue
		var picture := load(asset) as Texture2D
		if picture == null:
			continue
		var size := _size_of(picture)
		pictures.append([size, asset, "%dx%d" % [picture.get_width(), picture.get_height()]])
		var folder := asset.trim_prefix("res://assets/").get_slice("/", 0)
		folders[folder] = folders.get(folder, 0.0) + size
	pictures.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var sum := 0.0
	for one in pictures:
		sum += one[0]
	print("MEMORY %d pictures, %.0f MB" % [pictures.size(), sum])
	for folder: String in folders:
		print("MEMORY   %s %.1f MB" % [folder, folders[folder]])
	for one in pictures.slice(0, SHOWN):
		print("MEMORY   %.1f MB  %s  %s" % [one[0], one[2], one[1]])
	_list_models()
	OS.kill(OS.get_process_id())


## Models and the lists of where their copies stand, by where they are used first.
func _list_models() -> void:
	var meshes := {}
	var crowds := {}
	for node in _game.find_children("*", "GeometryInstance3D", true, false):
		if node is MeshInstance3D:
			_weigh(node.mesh, node, meshes)
		elif node is MultiMeshInstance3D and node.multimesh != null:
			var many: MultiMesh = node.multimesh
			_weigh(many.mesh, node, meshes)
			crowds[many] = [many.instance_count * (12 + 4 * int(many.use_colors) + 4 * int(many.use_custom_data)) * 4 / 1048576.0, String(_game.get_path_to(node)), many.instance_count]
		elif node is GPUParticles3D:
			for i in node.draw_passes:
				_weigh(node.get_draw_pass_mesh(i), node, meshes)
	for list: Array in [["models", meshes], ["crowds", crowds]]:
		var rows: Array = (list[1] as Dictionary).values()
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("MEMORY %d %s, %.1f MB" % [rows.size(), list[0], rows.reduce(func(total: float, row: Array) -> float: return total + row[0], 0.0)])
		for row: Array in rows.slice(0, SHOWN):
			print("MEMORY   %.2f MB  %s  %s" % [row[0], row[2], row[1]])


func _weigh(mesh: Mesh, node: Node, into: Dictionary) -> void:
	if mesh == null or into.has(mesh):
		return
	var bytes := 0
	var corners := 0
	if mesh is ArrayMesh:
		for i in (mesh as ArrayMesh).get_surface_count():
			var surface := RenderingServer.mesh_get_surface(mesh.get_rid(), i)
			for part: String in ["vertex_data", "attribute_data", "skin_data", "index_data", "blend_shape_data"]:
				bytes += (surface.get(part, PackedByteArray()) as PackedByteArray).size()
			for coarser: Dictionary in surface.get("lods", []):
				bytes += (coarser["index_data"] as PackedByteArray).size()
			corners += int(surface.get("vertex_count", 0))
	into[mesh] = [bytes / 1048576.0, "%s  %s" % [mesh.resource_path.get_file(), _game.get_path_to(node)], corners]


func _size_of(picture: Texture2D) -> float:
	var bits := 8.0
	var compressed := picture as CompressedTexture2D
	if compressed != null:
		var file := FileAccess.open(compressed.load_path, FileAccess.READ)
		if file != null:
			# What is on disk is what goes to the graphics card.
			return file.get_length() / 1048576.0
	return picture.get_width() * picture.get_height() * bits / 8.0 * 1.33 / 1048576.0


func _files(folder: String, endings: PackedStringArray) -> PackedStringArray:
	var found: PackedStringArray = []
	for name_ in DirAccess.get_files_at(folder):
		if name_.get_extension() in endings:
			found.append(folder.path_join(name_))
	for inner in DirAccess.get_directories_at(folder):
		found.append_array(_files(folder.path_join(inner), endings))
	return found
