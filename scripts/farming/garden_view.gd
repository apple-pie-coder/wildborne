class_name GardenView
extends Node3D
## Draws what grows in a bed: young, grown and ripe plants in rows.

const SEEN_TO := 90.0
## Where the plants stand, in metres along and across the bed.
const LENGTH := 1.62
const WIDTH := 0.56
const TOP := 0.13
const DRY_SOIL := Color(1.0, 0.95, 0.88)
const WET_SOIL := Color(0.44, 0.41, 0.39)

var garden: GardenState
## Snow and frost, see ResourceBatch.
var warmth: float = 0.56

var _plants := MultiMeshInstance3D.new()
var _soil: StandardMaterial3D
var _shown: CropDefinition
var _stage: int = -1


func setup(p_garden: GardenState, bed: MeshInstance3D, p_warmth: float) -> void:
	garden = p_garden
	warmth = p_warmth
	_soil = bed.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	bed.set_surface_override_material(0, _soil)
	_plants.visibility_range_end = SEEN_TO
	add_child(_plants)
	garden.changed.connect(refresh)
	refresh()


func refresh() -> void:
	_soil.albedo_color = DRY_SOIL.lerp(WET_SOIL, smoothstep(0.02, 0.75, garden.moisture))
	_soil.roughness = lerpf(1.0, 0.62, garden.moisture)
	_plants.visible = garden.crop != null
	if garden.crop == null:
		_shown = null
		return
	var crop := garden.crop
	var stage := crop.stages.size() - 1 if garden.is_ripe() else clampi(floori(garden.growth * (crop.stages.size() - 1)), 0, crop.stages.size() - 2) if crop.stages.size() > 1 else 0
	if crop != _shown or stage != _stage:
		_shown = crop
		_stage = stage
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = crop.stages[stage].get_mesh()
		batch.instance_count = crop.rows * crop.plants_in_row
		_plants.multimesh = batch
	var random := RandomNumberGenerator.new()
	random.seed = hash([crop.id, garden.harvests])
	# Within a stage a plant keeps growing, so that no change is a jump.
	var steps := maxi(crop.stages.size() - 1, 1)
	var within := clampf(garden.growth * steps - stage, 0.0, 1.0) if not garden.is_ripe() else 1.0
	var size := lerpf(0.45 if stage == 0 else 0.8, 1.0 if stage == 0 else 1.08, within) if not garden.is_ripe() else 1.0
	var withered := 1.0 - garden.health
	# All to one side, the way the storm went.
	var fallen := Basis(Vector3(1.0, 0.0, 0.35).normalized(), garden.lodged * 1.2)
	for row in crop.rows:
		for i in crop.plants_in_row:
			var at := Vector3(lerpf(-0.5, 0.5, (i + 0.5) / crop.plants_in_row) * LENGTH, TOP, (lerpf(-0.5, 0.5, row / float(crop.rows - 1)) if crop.rows > 1 else 0.0) * WIDTH)
			at += Vector3(random.randf_range(-0.05, 0.05), 0.0, random.randf_range(-0.04, 0.04))
			var tall := size * random.randf_range(0.85, 1.12)
			var basis := fallen * Basis(Vector3.UP, random.randf() * TAU) * Basis(Vector3.RIGHT, random.randf_range(-0.08, 0.08) + withered * 0.9)
			var place := Transform3D(basis.scaled(Vector3(tall, tall * lerpf(1.0, 0.45, withered), tall)), at) * crop.stages[stage].local_transform()
			_plants.multimesh.set_instance_transform(row * crop.plants_in_row + i, place)
			_plants.multimesh.set_instance_custom_data(row * crop.plants_in_row + i, Color(0.0, maxf(crop.yellows * smoothstep(0.7, 1.0, garden.growth), withered), warmth, 0.0))
