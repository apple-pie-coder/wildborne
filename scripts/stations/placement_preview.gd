class_name PlacementPreview
extends MeshInstance3D
## Shows where the thing in the hand, or what is going to be built, would stand: pale when
## it fits, red when not.

const FITS := Color(0.80, 0.92, 0.70, 0.62)
const BLOCKED := Color(0.92, 0.26, 0.16, 0.66)
const CHECK_INTERVAL := 0.1
## What goes to a wall moves with the look, which has to be smooth.
const WALL_INTERVAL := 0.03

@export var player: Player
@export var stations: StationField

var _look := ShaderMaterial.new()
var _shown: StationDefinition
var _wait: float = 0.0
var _spot: StationSpot


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look.shader = preload("res://shaders/outline.gdshader")
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(delta: float) -> void:
	var stack := player.held_stack() if player.survival != null and not player.survival.is_dead else null
	var wanted := player.sites.definition if player.sites.is_choosing() else (stack.item.places if stack != null and not player.sites.is_working() else null)
	visible = wanted != null and player.mode == PlayerMovement.Mode.GROUND and not player.actions.is_busy()
	if not visible:
		return
	if wanted != _shown:
		_shown = wanted
		_spot = null
		mesh = wanted.visual.get_mesh()
	_wait -= delta
	var follows := wanted.hangs_on_wall or wanted.backs_to_wall or wanted.floats or wanted.spans_water
	var turned := player.sites.turned() if player.sites.is_choosing() else 0.0
	if player.sites.is_choosing():
		_spot = player.sites.spot
	elif _wait <= 0.0 or _spot == null:
		_wait = WALL_INTERVAL if follows and not wanted.floats and not wanted.spans_water else CHECK_INTERVAL
		_spot = player.actions.spot_for(wanted)
	var at := _spot.at if follows else player.actions.placement_spot(wanted, turned)
	var turn := _spot.turn if follows else player.actions.facing_for_placing() + turned
	global_transform = Transform3D(Basis(Vector3.UP, turn), at) * wanted.visual.local_transform()
	_look.set_shader_parameter(&"colour", FITS if _spot.fits() else BLOCKED)
