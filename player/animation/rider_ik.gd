class_name RiderIK
extends RefCounted
## Fits a seated rider to a vehicle's controls: one TwoBoneIK3D on the rider's skeleton
## with a chain per limb (upper arm > forearm > hand, thigh > shin > foot). Each chain aims
## its wrist or ankle at the vehicle's marker (IkHandL/R, IkFootL/R) and bends its elbow or
## knee towards a pole marker (IkElbowL/R, IkKneeL/R). The markers live in the vehicle
## scene, so the hands follow the handlebars or the steering wheel as they turn and the feet
## sit on the pegs or pedals of whatever vehicle it is. A limb whose markers are missing
## keeps its animated pose. Before the IK a RiderPostureModifier ("RiderPosture") leans the
## upper body towards or away from the hand targets so the arms reach with a natural elbow
## bend at their own length (nothing stretches). After the IK a HandGripModifier ("RiderGrip") turns each hand
## to its marker's orientation, so it wraps the grip or the rim. A HideBoneModifier ("RiderHeadHide", off until the camera asks)
## comes and goes with it, so the head can only be hidden while seated. The player's
## HeadLookModifier ("HeadLook") is moved after them all, to turn the finished pose.

const NODE_NAME: StringName = &"RiderIK"
const HEAD_HIDE_NAME: StringName = &"RiderHeadHide"
const GRIP_NAME: StringName = &"RiderGrip"
const POSTURE_NAME: StringName = &"RiderPosture"
## bone chain (root, middle, end), target marker, pole marker
const CHAINS: Array[Array] = [
	["upper_arm_l", "forearm_l", "hand_l", "IkHandL", "IkElbowL"],
	["upper_arm_r", "forearm_r", "hand_r", "IkHandR", "IkElbowR"],
	["thigh_l", "shin_l", "foot_l", "IkFootL", "IkKneeL"],
	["thigh_r", "shin_r", "foot_r", "IkFootR", "IkKneeR"],
]


## Adds the IK to `skeleton`, aimed at `vehicle`'s markers. Returns it (null if none fit).
static func attach(skeleton: Skeleton3D, vehicle: Node) -> TwoBoneIK3D:
	detach(skeleton)
	var hide := HideBoneModifier.new()
	hide.name = HEAD_HIDE_NAME
	hide.active = false
	skeleton.add_child(hide)
	var found: Array[Array] = []
	for chain: Array in CHAINS:
		var target := vehicle.find_child(chain[3], true, false) as Node3D
		var pole := vehicle.find_child(chain[4], true, false) as Node3D
		if target and pole and skeleton.find_bone(chain[2]) >= 0:
			found.append([chain, target, pole])
	if found.is_empty():
		return null
	# First the upper body leans to the bars, so the arms reach them with bent elbows.
	var hands: Array[Node3D] = []
	for name: String in ["IkHandL", "IkHandR"]:
		var m := vehicle.find_child(name, true, false) as Node3D
		if m:
			hands.append(m)
	if hands.size() == 2:
		var posture := RiderPostureModifier.new()
		posture.name = POSTURE_NAME
		skeleton.add_child(posture)
		posture.setup(hands, vehicle)
	var ik := TwoBoneIK3D.new()
	ik.name = NODE_NAME
	ik.mutable_bone_axes = false  # bone lengths from the rest pose: arms never stretch
	skeleton.add_child(ik)
	ik.setting_count = found.size()
	for i: int in found.size():
		var chain: Array = found[i][0]
		ik.set_root_bone_name(i, chain[0])
		ik.set_middle_bone_name(i, chain[1])
		ik.set_end_bone_name(i, chain[2])
		ik.set_target_node(i, ik.get_path_to(found[i][1]))
		ik.set_pole_node(i, ik.get_path_to(found[i][2]))
	# Then turn the hands to hold the bars or the wheel the way their markers say.
	var grip := HandGripModifier.new()
	grip.name = GRIP_NAME
	skeleton.add_child(grip)
	for f: Array in found:
		var chain: Array = f[0]
		if String(chain[2]).begins_with("hand_"):
			grip.add_hand(chain[2], f[1])
		else:
			grip.add_foot(chain[2], f[1])  # turns only while its marker's "plant" meta is set
	_keep_head_look_last(skeleton)
	return ik


## The head turn (HeadLookModifier) goes on top of the seated pose, so it runs last.
static func _keep_head_look_last(skeleton: Skeleton3D) -> void:
	var look: Node = skeleton.get_node_or_null(NodePath(String(HeadLookModifier.NODE_NAME)))
	if look:
		skeleton.move_child(look, -1)


static func detach(skeleton: Skeleton3D) -> void:
	for n: StringName in [POSTURE_NAME, NODE_NAME, GRIP_NAME, HEAD_HIDE_NAME]:
		var old: Node = skeleton.get_node_or_null(NodePath(String(n)))
		if old:
			skeleton.remove_child(old)
			old.queue_free()


## Hides or shows the head of whoever rides `vehicle` (for the first-person camera).
static func set_head_hidden(vehicle: VehicleBase, hidden: bool) -> void:
	var seat: Node3D = vehicle.seat() if vehicle else null
	if seat == null:
		return
	for sk: Node in seat.find_children("*", "Skeleton3D", true, false):
		var hide := sk.get_node_or_null(NodePath(String(HEAD_HIDE_NAME))) as SkeletonModifier3D
		if hide:
			hide.active = hidden
