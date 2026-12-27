class_name Player
extends CharacterBody3D
## Third-person walking character (WP1.1, prompt P1-A).
## Walk by default, hold `sprint` to run; analog sticks scale speed. Jump with coyote time and
## a jump buffer, heavier gravity on the way down, smooth turning, slope handling via
## CharacterBody3D floor settings. Footstep events come from the animator's foot contacts.
## Movement maths lives in PlayerMovement (unit-tested).

signal state_changed(previous: State, current: State)
signal footstep(surface: StringName, strength: float)
signal landed(fall_speed: float)
signal interacted

enum State { IDLE, WALK, RUN, JUMP, FALL, LAND, INTERACT }

@export_group("Speed")
@export var walk_speed: float = 2.2
@export var run_speed: float = 5.5
@export var acceleration: float = 16.0  ## m/s² towards target speed on the ground
@export var deceleration: float = 20.0
@export var air_acceleration: float = 4.0
@export var turn_rate: float = 12.0  ## smoothing rate for the model's facing
@export_group("Jump and fall")
@export var jump_height: float = 1.1
@export var fall_gravity_multiplier: float = 1.6
@export var max_fall_speed: float = 40.0
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12
@export var hard_landing_speed: float = 7.0  ## fall speed (m/s) that triggers the LAND state
@export var land_recovery_time: float = 0.25
@export_group("Interact")
@export var interact_time: float = 0.5
@export_group("Surfaces")
@export var default_surface: StringName = &"grass"
@export_group("Automation")
## For benchmarks and tests: when enabled, this replaces player input (x right, y back).
@export var bot_enabled: bool = false
@export var bot_input: Vector2 = Vector2.ZERO
@export var bot_running: bool = false

var state: State = State.IDLE
var in_vehicle: bool = false  ## riding or driving: no walking, the model sits on the vehicle
var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

var _coyote_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _state_time: float = 0.0
var _was_on_floor: bool = true
var _last_vertical_speed: float = 0.0
var _collision_layer: int = 2
var _collision_mask: int = 5
var _restore_ticks: int = 0  ## physics ticks until collision returns after getting off
var _head_look: HeadLookModifier

@onready var _model: Node3D = $Model
@onready var _animator: CharacterAnimator = $Model/Animator
@onready var _camera: PlayerCamera = $CameraRig


func _ready() -> void:
	add_to_group(&"player")
	add_to_group(&"persist")
	_animator.foot_planted.connect(_on_foot_planted)
	# The body never rotates: its spawn yaw becomes the model's facing (the camera child has
	# already read it in its own _ready). Facing is then set in world terms on the model.
	_model.rotation.y = rotation.y
	rotation = Vector3.ZERO
	var skeleton: Skeleton3D = _skeleton()
	if skeleton:
		_head_look = HeadLookModifier.new()
		_head_look.name = HeadLookModifier.NODE_NAME
		skeleton.add_child(_head_look)


## Head turn for any situation (see HeadLookModifier): look at a world point...
func look_at_point(world_point: Vector3) -> void:
	if _head_look:
		_head_look.look_at_point(world_point)


## ...or turn by yaw (+ left) and pitch (+ up), radians, from where the chest faces...
func look_turn(yaw: float, pitch: float = 0.0) -> void:
	if _head_look:
		_head_look.set_turn(yaw, pitch)


## ...or face ahead again.
func look_ahead() -> void:
	if _head_look:
		_head_look.clear()


func head_look() -> HeadLookModifier:
	return _head_look


## Saved by SaveSystem: where the player stands, which way they face, the camera view.
func save_state() -> Dictionary:
	var p: Vector3 = global_position
	return {
		"position": [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)],
		"facing": snappedf(_model.rotation.y, 0.0001),
		"camera_yaw": snappedf(_camera.yaw, 0.0001),
		"camera_pitch": snappedf(_camera.pitch, 0.0001),
		"camera_distance": snappedf(_camera.distance, 0.01),
	}


func load_state(data: Dictionary) -> void:
	var pos: Array = data.get("position", [])
	if pos.size() == 3:
		global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	velocity = Vector3.ZERO
	_model.rotation.y = float(data.get("facing", _model.rotation.y))
	_camera.distance = float(data.get("camera_distance", _camera.distance))
	_camera.set_view(rad_to_deg(float(data.get("camera_yaw", _camera.yaw))),
			rad_to_deg(float(data.get("camera_pitch", _camera.pitch))))
	_camera.snap_to_target()
	_set_state(State.IDLE)


func _unhandled_input(event: InputEvent) -> void:
	if in_vehicle:
		return
	if event.is_action_pressed("jump"):
		request_jump()
	elif event.is_action_pressed("interact"):
		request_interact()


## Seated rider: 0 = feet on the pegs, 1 = left foot on the ground.
func set_rider_foot(amount: float, delta: float) -> void:
	_animator.set_rider_foot(amount, delta)


## Gets on a vehicle: the model moves onto `seat` (shown in `pose`, or hidden), walking and
## collision stop, and the view goes to the vehicle's camera (VehicleUser). With `vehicle`
## given, IK fits the hands and feet to its controls (RiderIK).
func board(seat: Node3D, show_model: bool, pose: StringName, vehicle: Node = null) -> void:
	in_vehicle = true
	velocity = Vector3.ZERO
	# No collision at all while on board: the body is carried along with the vehicle.
	if collision_layer != 0:
		_collision_layer = collision_layer
		_collision_mask = collision_mask
	collision_layer = 0
	collision_mask = 0
	_restore_ticks = 0
	_model.reparent(seat, false)
	_model.transform = Transform3D.IDENTITY
	_model.visible = show_model
	_model.reset_physics_interpolation()
	_animator.set_seated(pose)
	var skeleton: Skeleton3D = _skeleton()
	if skeleton and vehicle and show_model:
		RiderIK.attach(skeleton, vehicle)
	_camera.set_active(false)
	_set_state(State.IDLE)


func _skeleton() -> Skeleton3D:
	var found: Array[Node] = _model.find_children("*", "Skeleton3D", true, false)
	return found[0] as Skeleton3D if not found.is_empty() else null


## Gets off at `at` (on the ground), facing `yaw`; the view swings round behind.
func alight(at: Vector3, yaw: float) -> void:
	var skeleton: Skeleton3D = _skeleton()
	if skeleton:
		RiderIK.detach(skeleton)
	_model.reparent(self, false)
	_model.transform = Transform3D.IDENTITY
	_model.rotation.y = yaw
	_model.visible = true
	_animator.set_seated(&"")
	global_position = at
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	_model.reset_physics_interpolation()
	# Collision returns two ticks later: Jolt treats the teleport as a fast move, and a body
	# colliding during it would knock the vehicle away.
	_restore_ticks = 2
	in_vehicle = false
	_camera.set_view(rad_to_deg(yaw), -12.0)
	_camera.set_active(true)
	_was_on_floor = true
	_set_state(State.IDLE)


## Moves the (inactive) body along with the vehicle, so whatever follows the player
## (terrain collision, grass, sound) keeps up.
func follow_vehicle(at: Vector3) -> void:
	global_position = at


## Buffers a jump; it happens on the next physics tick if grounded (or within coyote time).
func request_jump() -> void:
	_jump_buffer_left = jump_buffer_time


func request_interact() -> void:
	if is_on_floor() and _can_move():
		_set_state(State.INTERACT)
		interacted.emit()


func _physics_process(delta: float) -> void:
	if in_vehicle:
		return
	if _restore_ticks > 0:
		_restore_ticks -= 1
		if _restore_ticks == 0:
			collision_layer = _collision_layer
			collision_mask = _collision_mask
		return
	_state_time += delta
	var on_floor: bool = is_on_floor()
	_coyote_left = coyote_time if on_floor else _coyote_left - delta
	_jump_buffer_left -= delta

	# Gravity: heavier when falling for a snappier arc.
	if not on_floor:
		var g: float = gravity * (fall_gravity_multiplier if velocity.y < 0.0 else 1.0)
		velocity.y = maxf(velocity.y - g * delta, -max_fall_speed)

	# Jump.
	if _jump_buffer_left > 0.0 and _coyote_left > 0.0 and _can_move():
		velocity.y = PlayerMovement.jump_velocity(jump_height, gravity)
		_jump_buffer_left = 0.0
		_coyote_left = 0.0
		_set_state(State.JUMP)

	# Horizontal movement relative to the camera.
	var input: Vector2 = _read_move_input()
	var running: bool = bot_running if bot_enabled else Input.is_action_pressed("sprint")
	var dir: Vector3 = PlayerMovement.camera_relative(input, _camera.yaw)
	if not _can_move():
		dir = Vector3.ZERO
	var speed: float = PlayerMovement.target_speed(dir.length(), walk_speed, run_speed, running)
	var target := Vector2(dir.x, dir.z).normalized() * speed if dir.length_squared() > 0.0 else Vector2.ZERO
	var planar := Vector2(velocity.x, velocity.z)
	var rate: float = air_acceleration
	if on_floor:
		rate = acceleration if target.length_squared() > planar.length_squared() else deceleration
	planar = PlayerMovement.approach(planar, target, rate * delta)
	velocity.x = planar.x
	velocity.z = planar.y

	_last_vertical_speed = velocity.y
	move_and_slide()
	on_floor = is_on_floor()

	if on_floor and not _was_on_floor:
		var fall_speed: float = -_last_vertical_speed
		landed.emit(fall_speed)
		_animator.on_landed(clampf(fall_speed / (hard_landing_speed * 1.5), 0.0, 1.0))
		if fall_speed >= hard_landing_speed:
			_set_state(State.LAND)
	_was_on_floor = on_floor

	# Face the direction of travel.
	if planar.length() > 0.3:
		var yaw: float = PlayerMovement.facing_yaw(planar)
		_model.rotation.y = lerp_angle(_model.rotation.y, yaw, PlayerMovement.smoothing(turn_rate, delta))

	_update_state(on_floor, planar.length())
	_animator.update_motion(planar.length(), planar.length() / run_speed, state, on_floor, delta)


func _read_move_input() -> Vector2:
	if bot_enabled:
		return bot_input
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


func _can_move() -> bool:
	return state != State.INTERACT and state != State.LAND


func _update_state(on_floor: bool, planar_speed: float) -> void:
	match state:
		State.INTERACT:
			if _state_time >= interact_time:
				_set_state(State.IDLE)
			return
		State.LAND:
			if _state_time >= land_recovery_time:
				_set_state(State.IDLE)
			return
		State.JUMP:
			if velocity.y > 0.0 and not on_floor:
				return
	if not on_floor:
		if _coyote_left <= 0.0:
			_set_state(State.FALL)
		return
	if planar_speed < 0.15:
		_set_state(State.IDLE)
	elif planar_speed > (walk_speed + run_speed) * 0.5:
		_set_state(State.RUN)
	else:
		_set_state(State.WALK)


func _set_state(next: State) -> void:
	if next == state:
		return
	var previous: State = state
	state = next
	_state_time = 0.0
	state_changed.emit(previous, next)


func _on_foot_planted(_side: int) -> void:
	if not is_on_floor():
		return
	var strength: float = clampf(Vector2(velocity.x, velocity.z).length() / run_speed, 0.0, 1.0)
	footstep.emit(floor_surface(), strength)


## Surface under the player: the floor collider's "surface" metadata, else default_surface.
## A short ray down; runs only on footsteps, never per frame.
func floor_surface() -> StringName:
	var from: Vector3 = global_position + up_direction * 0.3
	var query := PhysicsRayQueryParameters3D.create(from, from - up_direction * 0.8, collision_mask, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		if collider and collider.has_meta(&"surface"):
			return collider.get_meta(&"surface")
		# Terrain: the region knows which ground texture is here.
		var provider: Node = get_tree().get_first_node_in_group(&"surface_provider")
		if provider:
			return provider.call(&"surface_at", hit["position"])
	return default_surface
