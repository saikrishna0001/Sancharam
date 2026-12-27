class_name RiderPostureModifier
extends SkeletonModifier3D
## Settles a seated rider's upper body to the controls and to the ride, before the arm IK:
## - Reach: leans the back forward (bars low or far) or back (high or close) about the waist
##   and chest until the shoulders are, on average, `reach_ratio` of an arm's length from the
##   hand targets, so the elbows keep a natural bend. It goes by the average, so turning the
##   bars at a standstill only leans a little: the inside arm folds, the outside one reaches.
##   It leans further only when an arm would otherwise have to stretch (arms keep their rest
##   length; the IK only rotates).
## - Twist: the shoulders turn a share of the way the bars point.
## - Ride: the vehicle's felt acceleration (VehicleBase.felt_accel) swings the body on a soft
##   spring: forward under braking, back when pulling away, sideways in turns (outwards in a
##   car, into the turn on a bike, by the vehicle's `rider_sway`) and the hips bob over bumps.
## The neck takes back part of the lean and the roll so the rider keeps looking ahead.
## Works for any vehicle: it reads the shoulders and the IkHandL/R markers each frame.

const GRAVITY: float = 9.8

@export var reach_ratio: float = 0.92  ## average shoulder-to-wrist distance / arm length
@export var max_reach_ratio: float = 0.997  ## the far arm may reach out nearly straight (bars turned)
@export var lean_min_deg: float = -15.0  ## furthest back
@export var lean_max_deg: float = 55.0  ## furthest forward (a racing tuck over low bars)
@export var chest_share: float = 0.4  ## of the lean, bent at the chest (the rest at the waist)
@export var twist_share: float = 0.55  ## of the bars' angle the shoulders follow
@export var neck_keep: float = 0.6  ## share of lean and roll the neck takes back
@export var settle_rate: float = 8.0  ## how fast the reach lean follows (1/s)
@export var sway_frequency: float = 1.8  ## Hz of the body's spring against the ride
@export var sway_damping: float = 0.45
@export var sway_max: Vector3 = Vector3(0.12, 0.04, 0.16)  ## rad sideways, m of bob, rad of pitch

var lean: float = 0.0  ## radians of reach lean (forward +), read by tests
var twist: float = 0.0  ## radians the shoulders turn with the bars
var sway: Vector3 = Vector3.ZERO  ## ride sway: x lean to the right (rad), y hip bob (m), z pitch forward (rad)

var _vehicle: VehicleBase
var _hips: int = -1
var _spine: int = -1
var _chest: int = -1
var _neck: int = -1
var _shoulders: PackedInt32Array = []
var _targets: Array[Node3D] = []
var _arm_length: float = 0.0
var _settled: bool = false
var _sway_vel: Vector3 = Vector3.ZERO


## Sets up from the rider's skeleton (add this node to it first), the hand targets and the
## vehicle (for its felt acceleration; null = no ride sway).
func setup(hand_targets: Array[Node3D], vehicle: Node = null) -> bool:
	var sk := get_parent() as Skeleton3D
	if sk == null:
		return false
	_vehicle = vehicle as VehicleBase
	_hips = sk.find_bone("hips")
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
	var dt: float = clampf(delta, 0.0, 0.1)
	_update_sway(dt)
	var to_sk: Transform3D = sk.global_transform.affine_inverse()
	var spine_pose: Transform3D = sk.get_bone_global_pose(_spine)
	var pivot: Vector3 = spine_pose.origin
	var axis: Vector3 = Vector3.UP.cross(Vector3.FORWARD)  # + angle tips the chest forward (-Z)
	var c: Vector3 = sk.get_bone_global_pose(_chest).origin - pivot
	var s0: Vector3 = sk.get_bone_global_pose(_shoulders[0]).origin - pivot - c
	var s1: Vector3 = sk.get_bone_global_pose(_shoulders[1]).origin - pivot - c
	var t0: Vector3 = to_sk * _targets[0].global_position - pivot
	var t1: Vector3 = to_sk * _targets[1].global_position - pivot
	# Shoulders turn a share of the bars' angle (left grip to right grip, seen from above).
	var bar: Vector3 = t1 - t0
	var tw_goal: float = -atan2(bar.z, bar.x) * twist_share
	var k: float = chest_share
	var lo: float = deg_to_rad(lean_min_deg)
	var hi: float = deg_to_rad(lean_max_deg)
	var by_mean: float = _solve(false, _arm_length * reach_ratio, lo, hi, axis, c, k, tw_goal, s0, s1, t0, t1)
	var by_far: float = _solve(true, _arm_length * max_reach_ratio, lo, hi, axis, c, k, tw_goal, s0, s1, t0, t1)
	var goal: float = maxf(by_mean, by_far)
	if not _settled:
		lean = goal
		twist = tw_goal
	else:
		var r: float = PlayerMovement.smoothing(settle_rate, dt)
		lean = lerpf(lean, goal, r)
		twist = lerpf(twist, tw_goal, r)
	_settled = true
	# The ride sways the back on top, but never so far back that an arm would stretch.
	var total: float = clampf(maxf(lean + sway.z, by_far), lo, hi)
	var roll := Basis(Vector3.FORWARD, sway.x)  # + leans to the rider's right (+X)
	_turn_bone(sk, _spine, roll * Basis(axis, total * (1.0 - k)) * spine_pose.basis)
	var chest_pose: Transform3D = sk.get_bone_global_pose(_chest)  # carries the waist's turn
	_turn_bone(sk, _chest, Basis(axis, total * k) * Basis(Vector3.UP, twist) * chest_pose.basis)
	if _neck >= 0:
		var neck_pose: Transform3D = sk.get_bone_global_pose(_neck)
		_turn_bone(sk, _neck, Basis(Vector3.FORWARD, -sway.x * neck_keep) * Basis(axis, -total * neck_keep)
				* Basis(Vector3.UP, -twist * 0.5) * neck_pose.basis)
	if _hips >= 0 and absf(sway.y) > 0.0005:
		sk.set_bone_pose_position(_hips, sk.get_bone_pose_position(_hips)
				+ _parent_space(sk, _hips, Vector3(0.0, sway.y, 0.0)))


## Spring-damper of the body against the felt acceleration (beyond plain gravity).
func _update_sway(dt: float) -> void:
	if _vehicle == null or dt <= 0.0:
		return
	var f: Vector3 = _vehicle.felt_accel - Vector3(0.0, GRAVITY, 0.0)
	var gain: Vector3 = _vehicle.rider_sway
	# Braking (+z) pitches forward; a left turn (+x) pushes right; a bump (+y) drops the hips.
	var goal := Vector3(clampf(f.x * gain.x, -sway_max.x, sway_max.x),
			clampf(-f.y * gain.y, -sway_max.y, sway_max.y),
			clampf(f.z * gain.z, -sway_max.z, sway_max.z))
	var w: float = TAU * sway_frequency
	var acc: Vector3 = (goal - sway) * (w * w) - _sway_vel * (2.0 * sway_damping * w)
	_sway_vel += acc * dt
	sway += _sway_vel * dt


## Solves the lean at which the average (or the farther, `far`) shoulder-to-target distance
## is `gap` (bisection: leaning towards the targets brings the shoulders nearer).
static func _solve(far: bool, gap: float, lo: float, hi: float, axis: Vector3, c: Vector3, k: float,
		tw: float, s0: Vector3, s1: Vector3, t0: Vector3, t1: Vector3) -> float:
	if _gap(lo, axis, c, k, tw, s0, s1, t0, t1, far) <= gap:
		return lo
	if _gap(hi, axis, c, k, tw, s0, s1, t0, t1, far) >= gap:
		return hi
	for i: int in 14:
		var mid: float = (lo + hi) * 0.5
		if _gap(mid, axis, c, k, tw, s0, s1, t0, t1, far) > gap:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


## Shoulder-to-target distance (the farther one if `far`, else the average) with the upper
## body leaned by `angle`: the waist (at the spine bone, the origin here) turns (1 - k) of it,
## then the chest (at `c`) turns k of it and twists `tw` about up; s0, s1 are the shoulders
## from the chest.
static func _gap(angle: float, axis: Vector3, c: Vector3, k: float, tw: float, s0: Vector3, s1: Vector3,
		t0: Vector3, t1: Vector3, far: bool = true) -> float:
	var waist := Basis(axis, angle * (1.0 - k))
	var chest: Vector3 = waist * c
	var turn: Basis = Basis(axis, angle * k) * Basis(Vector3.UP, tw) * waist
	var d0: float = (chest + turn * s0).distance_to(t0)
	var d1: float = (chest + turn * s1).distance_to(t1)
	return maxf(d0, d1) if far else (d0 + d1) * 0.5


## A skeleton-space offset expressed in the bone's parent space (for pose positions).
static func _parent_space(sk: Skeleton3D, bone: int, offset: Vector3) -> Vector3:
	var parent: int = sk.get_bone_parent(bone)
	return sk.get_bone_global_pose(parent).basis.inverse() * offset if parent >= 0 else offset


## Gives a bone this global orientation (skeleton space), keeping its position.
static func _turn_bone(sk: Skeleton3D, bone: int, global_basis_want: Basis) -> void:
	var parent: int = sk.get_bone_parent(bone)
	var parent_basis: Basis = sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	sk.set_bone_pose_rotation(bone, (parent_basis.inverse() * global_basis_want.orthonormalized()).get_rotation_quaternion())
