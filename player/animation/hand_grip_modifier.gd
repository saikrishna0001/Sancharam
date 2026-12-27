class_name HandGripModifier
extends SkeletonModifier3D
## Turns the rider's hands to hold the controls, after the arm IK has put the wrists there.
## Each hand copies its marker's orientation: the marker's -Z is where the fingers point
## (wrist to knuckles) and its +X where the thumb points. Palm down over a handlebar, palm in
## and thumb up round a steering wheel rim: the vehicle scene decides, per grip.
## The rig's hands hang at rest with the fingers down and the thumb forward (skeleton -Z).

## [bone index, marker, inverse of the hand frame at rest in skeleton space, rest basis]
var _hands: Array[Array] = []


## Adds a hand to turn (add this node to the skeleton first). False if the bone is missing.
func add_hand(bone_name: String, marker: Node3D) -> bool:
	var sk := get_parent() as Skeleton3D  # (get_skeleton() is null until in the tree)
	var bone: int = sk.find_bone(bone_name) if sk else -1
	if bone < 0 or marker == null:
		return false
	var rest: Basis = sk.get_bone_global_rest(bone).basis.orthonormalized()
	_hands.append([bone, marker, _frame(Vector3.DOWN, Vector3.FORWARD).inverse(), rest])
	return true


func hand_count() -> int:
	return _hands.size()


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	var to_skeleton: Basis = sk.global_basis.orthonormalized().inverse()
	for h: Array in _hands:
		var marker := h[1] as Node3D
		if not is_instance_valid(marker):
			continue
		var bone: int = h[0]
		var mb: Basis = to_skeleton * marker.global_basis.orthonormalized()
		var turn: Basis = _frame(-mb.z, mb.x) * (h[2] as Basis)
		var want: Basis = turn * (h[3] as Basis)
		var parent: int = sk.get_bone_parent(bone)
		var parent_basis: Basis = sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
		sk.set_bone_pose_rotation(bone, (parent_basis.inverse() * want).get_rotation_quaternion())


## Right-handed frame from a finger direction and a thumb direction (made square to it).
static func _frame(fingers: Vector3, thumb: Vector3) -> Basis:
	var f: Vector3 = fingers.normalized()
	var t: Vector3 = (thumb - f * f.dot(thumb)).normalized()
	return Basis(f, t, f.cross(t))
