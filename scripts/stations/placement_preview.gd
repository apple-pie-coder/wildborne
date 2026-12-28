class_name PlacementPreview
extends MeshInstance3D
## Shows where the thing in the hand would stand: pale when it fits, red when not.

const FITS := Color(0.80, 0.92, 0.70, 0.42)
const BLOCKED := Color(0.90, 0.28, 0.18, 0.42)
const CHECK_INTERVAL := 0.1

@export var player: Player
@export var stations: StationField

var _look := StandardMaterial3D.new()
var _shown: StationDefinition
var _wait: float = 0.0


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
		mesh = wanted.visual.get_mesh()
	var spot := player.actions.placement_spot()
	global_transform = Transform3D(Basis(Vector3.UP, player.facing()), spot) * wanted.visual.local_transform()
	_wait -= delta
	if _wait <= 0.0:
		_wait = CHECK_INTERVAL
		_look.albedo_color = FITS if stations.problem_at(wanted, spot, player.facing()).is_empty() else BLOCKED
