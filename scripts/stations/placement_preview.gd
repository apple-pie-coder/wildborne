class_name PlacementPreview
extends MeshInstance3D
## Shows where the thing in the hand would stand: pale when it fits, red when not.

const FITS := Color(0.80, 0.92, 0.70, 0.42)
const BLOCKED := Color(0.90, 0.28, 0.18, 0.42)
const CHECK_INTERVAL := 0.1
## What goes to a wall moves with the look, which has to be smooth.
const WALL_INTERVAL := 0.03

@export var player: Player
@export var stations: StationField

var _look := StandardMaterial3D.new()
var _shown: StationDefinition
var _wait: float = 0.0
var _spot: StationSpot


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(delta: float) -> void:
	var stack := player.held_stack() if player.survival != null and not player.survival.is_dead else null
	var wanted := stack.item.places if stack != null else null
	visible = wanted != null and player.mode == PlayerMovement.Mode.GROUND and not player.actions.is_busy()
	if not visible:
		return
	if wanted != _shown:
		_shown = wanted
		_spot = null
		mesh = wanted.visual.get_mesh()
	_wait -= delta
	var follows := wanted.hangs_on_wall or wanted.backs_to_wall or wanted.floats
	if _wait <= 0.0 or _spot == null:
		_wait = WALL_INTERVAL if follows and not wanted.floats else CHECK_INTERVAL
		_spot = player.actions.spot_for(wanted)
	elif not follows:
		_spot.at = player.actions.placement_spot()
		_spot.turn = player.facing()
	global_transform = Transform3D(Basis(Vector3.UP, _spot.turn), _spot.at) * wanted.visual.local_transform()
	_look.albedo_color = FITS if _spot.fits() else BLOCKED
