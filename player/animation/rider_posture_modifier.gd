class_name RiderPostureModifier
extends SkeletonModifier3D
## Settles a seated rider's upper body to the controls before the arm IK runs: it leans the
## spine forward (bars low or far) or back (bars high or close) about the waist until the
## shoulders are `reach_ratio` of an arm's length from the hands' targets, so the arms never
## have to stretch and the elbows keep a natural bend. The neck turns back part of the lean
## so the rider keeps looking ahead. The arms keep their rest length (the IK only rotates).
## Works for any vehicle: it reads the shoulders and the IkHandL/R markers each frame.

@export var reach_ratio: float = 0.92  ## shoulder-to-wrist distance / arm length (0.92 = elbows bent ~45 deg)
@export var lean_min_deg: float = -15.0  ## furthest back
@export var lean_max_deg: float = 55.0  ## furthest forward (a racing tuck over low bars)
@export var chest_share: float = 0.4  ## of the lean, bent at the chest (the rest at the waist): a rounded back
@export var neck_keep: float = 0.6  ## share of the lean the neck takes back (head stays level)
@export var settle_rate: float = 8.0  ## how fast the lean follows (1/s)

var lean: float = 0.0  ## radians added this frame, forward positive (read by tests)

var _spine: int = -1
var _chest: int = -1
var _neck: int = -1
var _shoulders: PackedInt32Array = []
var _targets: Array[Node3D] = []
var _arm_length: float = 0.0
var _settled: bool = false


## Sets up from the rider's skeleton (add this node to it first) and the hand targets.
func setup(hand_targets: Array[Node3D]) -> bool:
	var sk := get_parent() as Skeleton3D
	if sk == null:
		return false
	_spine = sk.find_bone("spine")
	_chest = sk.find_bone("chest")
	_neck = sk.find_bone("neck")
	_targets = hand_targets
	_shoulders.clear()
	for s: String in ["l", "r"]:
		_shoulders.append(sk.find_bone("upper_arm_" + s))
	var fore: int = sk.find_bone("forearm_l")
	var hand: int = sk.find_bone("hand_l")
	if _spine < 0 or _chest < 0 or _shoulders.has(-1) or fore < 0 or hand < 0 or _targets.size() != 2:
		return false
	_arm_length = sk.get_bone_global_rest(_shoulders[0]).origin.distance_to(sk.get_bone_global_rest(fore).origin) \
			+ sk.get_bone_global_rest(fore).origin.distance_to(sk.get_bone_global_rest(hand).origin)
	return true


func _process_modification_with_delta(delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or _arm_length <= 0.0:
		return
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var spine_pose: Transform3D = sk.get_bone_global_pose(_spine)
	var pivot: Vector3 = spine_pose.origin
	# Lean axis: sideways in the skeleton, so a positive angle tips the chest forward (-Z).
	var axis: Vector3 = Vector3.UP.cross(Vector3.FORWARD)
	var c: Vector3 = sk.get_bone_global_pose(_chest).origin - pivot
	var s0: Vector3 = sk.get_bone_global_pose(_shoulders[0]).origin - pivot - c
	var s1: Vector3 = sk.get_bone_global_pose(_shoulders[1]).origin - pivot - c
	var k: float = chest_share
	var t0: Vector3 = to_sk * _targets[0].global_position - pivot
	var t1: Vector3 = to_sk * _targets[1].global_position - pivot
	var want: float = _arm_length * reach_ratio
	var lo: float = deg_to_rad(lean_min_deg)
	var hi: float = deg_to_rad(lean_max_deg)
	var goal: float
	if _gap(lo, axis, c, k, s0, s1, t0, t1) <= want:
		goal = lo  # close even sitting back
	elif _gap(hi, axis, c, k, s0, s1, t0, t1) >= want:
		goal = hi  # out of reach: lean all the way; the hands fall short, never stretch
	else:
		for i: int in 14:  # bisection: the gap shrinks as the rider leans towards the bars
			var mid: float = (lo + hi) * 0.5
			if _gap(mid, axis, c, k, s0, s1, t0, t1) > want:
				lo = mid
			else:
				hi = mid
		goal = (lo + hi) * 0.5
	lean = goal if not _settled else lerpf(lean, goal, PlayerMovement.smoothing(settle_rate, maxf(delta, 0.0)))
	_settled = true
	_turn_bone(sk, _spine, Basis(axis, lean * (1.0 - k)) * spine_pose.basis)
	var chest_pose: Transform3D = sk.get_bone_global_pose(_chest)  # carries the waist's share
	_turn_bone(sk, _chest, Basis(axis, lean * k) * chest_pose.basis)
	if _neck >= 0:
		var neck_pose: Transform3D = sk.get_bone_global_pose(_neck)  # already carries the lean
		_turn_bone(sk, _neck, Basis(axis, -lean * neck_keep) * neck_pose.basis)


## The longer shoulder-to-target distance with the upper body leaned by `angle`: the waist
## (at the spine bone, the origin here) turns by (1 - k) of it and the chest (at `c`) by the
## rest, so the shoulders (s0, s1, from the chest) turn by all of it about the moved chest.
static func _gap(angle: float, axis: Vector3, c: Vector3, k: float, s0: Vector3, s1: Vector3,
		t0: Vector3, t1: Vector3) -> float:
	var chest: Vector3 = Basis(axis, angle * (1.0 - k)) * c
	var r := Basis(axis, angle)
	return maxf((chest + r * s0).distance_to(t0), (chest + r * s1).distance_to(t1))


## Gives a bone this global orientation (skeleton space), keeping its position.
static func _turn_bone(sk: Skeleton3D, bone: int, global_basis_want: Basis) -> void:
	var parent: int = sk.get_bone_parent(bone)
	var parent_basis: Basis = sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	sk.set_bone_pose_rotation(bone, (parent_basis.inverse() * global_basis_want.orthonormalized()).get_rotation_quaternion())
