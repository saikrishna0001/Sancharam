class_name HeadLookModifier
extends SkeletonModifier3D
## Turns the character's head left/right and up/down on top of whatever pose it has (walking,
## riding, idle): the neck takes `neck_share` of the turn and the head the rest, measured from
## where the chest faces, so it works the same seated or standing. Always on the player's
## skeleton (Player adds it, "HeadLook"); kept last in the modifier stack so it turns the
## finished pose. Callers say what to look at:
##   look_at_point(world_point)  follow a point (a vehicle, a sign, a passer-by)
##   set_turn(yaw, pitch)        a fixed turn in radians (+yaw = left, +pitch = up)
##   clear()                     back to straight ahead
## The head eases towards the goal at `turn_rate`, within `max_yaw_deg` / `max_pitch_deg`.

const NODE_NAME: StringName = &"HeadLook"

@export var max_yaw_deg: float = 70.0
@export var max_pitch_deg: float = 35.0
@export_range(0.0, 1.0) var neck_share: float = 0.4
@export var turn_rate: float = 5.0  ## 1/s; higher turns the head faster

enum Mode { AHEAD, TURN, POINT }

var yaw: float = 0.0  ## current turn, radians (+ = left)
var pitch: float = 0.0  ## current turn, radians (+ = up)
var mode: Mode = Mode.AHEAD
var _goal_yaw: float = 0.0
var _goal_pitch: float = 0.0
var _point: Vector3 = Vector3.ZERO
var _chest: int = -1
var _neck: int = -1
var _head: int = -1
var _chest_rest_inv: Basis = Basis()


func look_at_point(world_point: Vector3) -> void:
	mode = Mode.POINT
	_point = world_point


func set_turn(turn_yaw: float, turn_pitch: float = 0.0) -> void:
	mode = Mode.TURN
	_goal_yaw = turn_yaw
	_goal_pitch = turn_pitch


func clear() -> void:
	mode = Mode.AHEAD


func _ready() -> void:
	_find_bones()


func _find_bones() -> void:
	var sk := get_parent() as Skeleton3D
	if sk == null:
		return
	_chest = sk.find_bone("chest")
	_neck = sk.find_bone("neck")
	_head = sk.find_bone("head_2")
	if _head < 0:
		_head = sk.find_bone("head")
	if _chest >= 0:
		_chest_rest_inv = sk.get_bone_global_rest(_chest).basis.orthonormalized().inverse()


func _process_modification_with_delta(delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or _neck < 0 or _head < 0:
		return
	# The chest's frame now, with the rest orientation taken out: -Z forward, +Y up, +X right.
	var frame: Basis = Basis()
	if _chest >= 0:
		frame = sk.get_bone_global_pose(_chest).basis.orthonormalized() * _chest_rest_inv
	var want := Vector2.ZERO
	if mode == Mode.TURN:
		want = Vector2(_goal_yaw, _goal_pitch)
	elif mode == Mode.POINT:
		var eye: Vector3 = sk.get_bone_global_pose(_head).origin
		var local: Vector3 = frame.inverse() * (sk.global_transform.affine_inverse() * _point - eye)
		want = angles_to(local)
	want = clamp_turn(want, deg_to_rad(max_yaw_deg), deg_to_rad(max_pitch_deg))
	var k: float = 1.0 - exp(-turn_rate * delta)
	yaw = lerpf(yaw, want.x, k)
	pitch = lerpf(pitch, want.y, k)
	if absf(yaw) < 0.0005 and absf(pitch) < 0.0005:
		return
	_turn(sk, _neck, frame, neck_share)
	_turn(sk, _head, frame, 1.0 - neck_share)


## Turns `bone` by `share` of the current yaw (about the chest's up) and pitch (about its right).
func _turn(sk: Skeleton3D, bone: int, frame: Basis, share: float) -> void:
	var up: Vector3 = frame.y.normalized()
	var right: Vector3 = frame.x.normalized()
	var r: Basis = Basis(up, yaw * share) * Basis(right, pitch * share)
	var g: Basis = sk.get_bone_global_pose(bone).basis
	var parent: int = sk.get_bone_parent(bone)
	var parent_basis: Basis = sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	sk.set_bone_pose_rotation(bone, (parent_basis.inverse() * (r * g).orthonormalized()).get_rotation_quaternion())


## Yaw (+ left) and pitch (+ up) of a direction given in the chest frame (-Z forward).
static func angles_to(local: Vector3) -> Vector2:
	if local.length_squared() < 1e-6:
		return Vector2.ZERO
	return Vector2(atan2(-local.x, -local.z), atan2(local.y, Vector2(local.x, local.z).length()))


## Keeps a turn inside the head's range; behind the shoulder it stops at the limit.
static func clamp_turn(turn: Vector2, max_yaw: float, max_pitch: float) -> Vector2:
	return Vector2(clampf(turn.x, -max_yaw, max_yaw), clampf(turn.y, -max_pitch, max_pitch))
