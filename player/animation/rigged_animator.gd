class_name RiggedAnimator
extends CharacterAnimator
## Animator for the rigged traveller (player/character/traveller.tscn), built on an AnimationTree:
##   idle (free-running) --move--> walk/run blend space (seeked by stride phase) --air--> fall pose
##   --seat--> a seated pose while on a vehicle: ride (bike; --foot--> left foot down when
##   stopped) or drive (car seat, --car-->); RiderIK then fits hands and feet to the controls
## The walk and run loops are 1 s long with the left foot down at t = 0 and the right at t = 0.5
## (source_art/characters/build_traveller.py). The phase advances with distance travelled, so the
## feet keep pace with the ground and footsteps fire exactly at contact.

const CYCLE_SECONDS: float = 1.0
const LOOPED: Array[StringName] = [&"idle", &"walk", &"run", &"fall"]

@export var character: TravellerCharacter
@export var walk_stride: float = 0.8  ## metres per step at walk speed (matches the authored walk)
@export var run_stride: float = 1.7  ## metres per step at run speed
@export var walk_speed: float = 2.2
@export var run_speed: float = 5.5
@export var land_squash: float = 0.05  ## metres the body dips on a hard landing

var _tree: AnimationTree
var _phase: float = 0.0  # 0..1 of a two-step cycle
var _move: float = 0.0
var _air: float = 0.0
var _squash: float = 0.0
var _last_step: int = 0
var _seated: bool = false


func _ready() -> void:
	if character == null:
		push_warning("RiggedAnimator: no character assigned")
		return
	var player: AnimationPlayer = character.get_animation_player()
	if player == null:
		push_warning("RiggedAnimator: the character has no AnimationPlayer")
		return
	for anim_name: StringName in LOOPED:
		if player.has_animation(anim_name):
			player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_tree.tree_root = _build_tree()
	_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_parent().add_child(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	_tree.active = true


func set_seated(pose: StringName) -> void:
	_seated = pose != &""
	if _tree == null:
		return
	_tree.set(&"parameters/seat/blend_amount", 1.0 if _seated else 0.0)
	_tree.set(&"parameters/foot/blend_amount", 0.0)
	_tree.set(&"parameters/car/blend_amount", 1.0 if pose == &"drive" else 0.0)
	_air = 0.0
	_move = 0.0
	character.position.y = 0.0
	_tree.advance(0.0)


func update_motion(speed: float, _speed_ratio: float, _state: int, on_floor: bool, delta: float) -> void:
	if _tree == null or _seated:
		return
	var moving: bool = on_floor and speed > 0.15
	_move = lerpf(_move, 1.0 if moving else 0.0, PlayerMovement.smoothing(10.0, delta))
	_air = lerpf(_air, 0.0 if on_floor else 1.0, PlayerMovement.smoothing(8.0, delta))
	if moving:
		var stride: float = PlayerMovement.stride_length(speed, walk_speed, run_speed, walk_stride, run_stride)
		_phase = fmod(_phase + speed / (2.0 * stride) * delta, 1.0)
	# Step 0 starts with the left foot down (phase 0), step 1 with the right (phase 0.5).
	var step: int = int(_phase * 2.0)
	if moving and step != _last_step and _move > 0.3:
		foot_planted.emit(LEFT if step == 0 else RIGHT)
	_last_step = step
	_squash = lerpf(_squash, 0.0, PlayerMovement.smoothing(9.0, delta))
	character.position.y = -_squash

	_tree.set(&"parameters/loco/blend_position", clampf(inverse_lerp(walk_speed, run_speed, speed), 0.0, 1.0))
	_tree.set(&"parameters/seek/seek_request", _phase * CYCLE_SECONDS)
	_tree.set(&"parameters/move/blend_amount", _move)
	_tree.set(&"parameters/air/blend_amount", _air)
	_tree.advance(delta)


func set_rider_foot(amount: float, delta: float) -> void:
	if _tree == null or not _seated:
		return
	_tree.set(&"parameters/foot/blend_amount", amount)
	_tree.advance(delta)


func on_landed(impact: float) -> void:
	_squash = land_squash * clampf(impact, 0.0, 1.0)


static func _build_tree() -> AnimationNodeBlendTree:
	var loco := AnimationNodeBlendSpace1D.new()
	loco.min_space = 0.0
	loco.max_space = 1.0
	loco.add_blend_point(_clip(&"walk"), 0.0, -1, &"walk")
	loco.add_blend_point(_clip(&"run"), 1.0, -1, &"run")
	var bt := AnimationNodeBlendTree.new()
	bt.add_node(&"idle", _clip(&"idle"), Vector2(0, 0))
	bt.add_node(&"loco", loco, Vector2(0, 200))
	bt.add_node(&"seek", AnimationNodeTimeSeek.new(), Vector2(200, 200))
	bt.add_node(&"move", AnimationNodeBlend2.new(), Vector2(400, 100))
	bt.add_node(&"fall", _clip(&"fall"), Vector2(400, 300))
	bt.add_node(&"air", AnimationNodeBlend2.new(), Vector2(600, 150))
	bt.add_node(&"ride", _clip(&"ride"), Vector2(400, 450))
	bt.add_node(&"ride_stop", _clip(&"ride_stop"), Vector2(400, 600))
	bt.add_node(&"foot", AnimationNodeBlend2.new(), Vector2(600, 500))
	bt.add_node(&"drive", _clip(&"drive"), Vector2(600, 700))
	bt.add_node(&"car", AnimationNodeBlend2.new(), Vector2(700, 550))
	bt.add_node(&"seat", AnimationNodeBlend2.new(), Vector2(800, 200))
	bt.connect_node(&"seek", 0, &"loco")
	bt.connect_node(&"move", 0, &"idle")
	bt.connect_node(&"move", 1, &"seek")
	bt.connect_node(&"air", 0, &"move")
	bt.connect_node(&"air", 1, &"fall")
	bt.connect_node(&"seat", 0, &"air")
	bt.connect_node(&"foot", 0, &"ride")
	bt.connect_node(&"foot", 1, &"ride_stop")
	bt.connect_node(&"car", 0, &"foot")
	bt.connect_node(&"car", 1, &"drive")
	bt.connect_node(&"seat", 1, &"car")
	bt.connect_node(&"output", 0, &"seat")
	return bt


static func _clip(anim_name: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = anim_name
	return node
