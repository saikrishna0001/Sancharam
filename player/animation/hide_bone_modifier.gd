class_name HideBoneModifier
extends SkeletonModifier3D
## Shrinks one bone, and everything skinned to it and its children, to a point: the rider's
## head while the first-person camera sits inside it, so the view looks over the rider's own
## arms to the handlebars or the wheel. Toggle it with `active`.

@export var bone_names: PackedStringArray = ["head", "head_2"]  ## the first one the rig has

var _bone: int = -2  # -2 = not looked up yet


func _process_modification_with_delta(_delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null:
		return
	if _bone == -2:
		_bone = -1
		for n: String in bone_names:
			if sk.find_bone(n) >= 0:
				_bone = sk.find_bone(n)
				break
	if _bone >= 0:
		sk.set_bone_pose_scale(_bone, Vector3.ONE * 0.001)
