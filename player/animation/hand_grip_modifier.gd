class_name HandGripModifier
extends SkeletonModifier3D
## Turns the rider's hands to hold the controls, after the arm IK has put the wrists there.
## Each hand copies its marker's orientation: the marker's -Z is where the fingers point
## (wrist to knuckles) and its +X where the thumb points. Palm down over a handlebar, palm in
## and thumb up round a steering wheel rim: the vehicle scene decides, per grip.
## The rig's hands hang at rest with the fingers down and the thumb forward (skeleton -Z).
## Feet work the same way (add_foot): the marker's -Z is where the toes point and +X the
## rider's right; the rig stands at rest with the toes forward. A foot turns only as much as
## its marker's "plant" meta says (0..1, e.g. while walking a bike), else it keeps the pose
## the IK gave it.

const PLANT_META: StringName = &"plant"

## [bone index, marker, inverse of the bone's frame at rest in skeleton space, rest basis, foot]
var _hands: Array[Array] = []


## Adds a hand to turn (add this node to the skeleton first). False if the bone is missing.
func add_hand(bone_name: String, marker: Node3D) -> bool:
	var sk := get_parent() as Skeleton3D  # (get_skeleton() is null until in the tree)
	var bone: int = sk.find_bone(bone_name) if sk else -1
	if bone < 0 or marker == null:
		return false
	var rest: Basis = sk.get_bone_global_rest(bone).basis.orthonormalized()
	_hands.append([bone, marker, _frame(Vector3.DOWN, Vector3.FORWARD).inverse(), rest, false])
	return true


## Adds a foot to turn to its marker, weighted by the marker's "plant" meta.
func add_foot(bone_name: String, marker: Node3D) -> bool:
	var sk := get_parent() as Skeleton3D
	var bone: int = sk.find_bone(bone_name) if sk else -1
	if bone < 0 or marker == null:
		return false
	var rest: Basis = sk.get_bone_global_rest(bone).basis.orthonormalized()
	_hands.append([bone, marker, _frame(Vector3.FORWARD, Vector3.RIGHT).inverse(), rest, true])
	return true


func hand_count() -> int:
	var n: int = 0
	for h: Array in _hands:
		if not h[4]:
			n += 1
	return n


func foot_count() -> int:
	return _hands.size() - hand_count()


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	var to_skeleton: Basis = sk.global_basis.orthonormalized().inverse()
	for h: Array in _hands:
		var marker := h[1] as Node3D
		if not is_instance_valid(marker):
			continue
		var weight: float = 1.0
		if h[4]:
			weight = clampf(float(marker.get_meta(PLANT_META, 0.0)), 0.0, 1.0)
			if weight <= 0.0:
				continue
		var bone: int = h[0]
		var mb: Basis = to_skeleton * marker.global_basis.orthonormalized()
		var turn: Basis = _frame(-mb.z, mb.x) * (h[2] as Basis)
		var want: Basis = turn * (h[3] as Basis)
		var parent: int = sk.get_bone_parent(bone)
		var parent_basis: Basis = sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
		var q: Quaternion = (parent_basis.inverse() * want).get_rotation_quaternion()
		if weight < 1.0:
			q = sk.get_bone_pose_rotation(bone).slerp(q, weight)
		sk.set_bone_pose_rotation(bone, q)


## Right-handed frame from a finger direction and a thumb direction (made square to it).
static func _frame(fingers: Vector3, thumb: Vector3) -> Basis:
	var f: Vector3 = fingers.normalized()
	var t: Vector3 = (thumb - f * f.dot(thumb)).normalized()
	return Basis(f, t, f.cross(t))
