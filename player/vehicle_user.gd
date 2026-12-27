class_name VehicleUser
extends Node
## Lets the player get on and off vehicles (WP2.4, first pass). Child of Player.
## - Near a parked vehicle (its enter_radius, on foot, on the ground): `nearby` is set and the
##   HUD shows "F  RIDE" / "F  DRIVE". The enter/exit action (F, gamepad Y) gets on.
## - On board: the player's model sits on the vehicle (or hides in the cab), the vehicle
##   takes keyboard/gamepad input, the chase camera (group "chase_camera") takes over and the
##   player's body rides along so terrain collision and grass follow.
## - F again gets off beside the vehicle (left side, else right) once it is slow; the vehicle
##   parks with the handbrake on. R resets it upright; 3 s upside down does that too.
## Saved with the game (group "persist"): which vehicle the player was in.

signal entered(vehicle: VehicleBase)
signal exited(vehicle: VehicleBase)

const MAX_EXIT_KMH: float = 12.0
const MAX_ENTER_SPEED: float = 2.0  ## m/s: the vehicle must be (nearly) parked
const CAPSULE_RADIUS: float = 0.3
const CAPSULE_HEIGHT: float = 1.75

## On board the rider's head turns this much of the steering angle into the turn.
@export var look_into_turn: float = 0.9

var vehicle: VehicleBase  ## the one the player is in, or null
var nearby: VehicleBase  ## the one F would get into, or null
var message: String = ""  ## short notice for the HUD (e.g. "SLOW DOWN TO GET OFF")
var message_time: float = 0.0

var _player: Player
var _chase: ChaseCamera
var _capsule := CapsuleShape3D.new()
var _shape_query := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	_player = get_parent() as Player
	add_to_group(&"vehicle_user")
	add_to_group(&"persist")
	_capsule.radius = CAPSULE_RADIUS
	_capsule.height = CAPSULE_HEIGHT
	_shape_query.shape = _capsule
	_shape_query.collision_mask = 1 | 4  # world, vehicles
	VehicleBase.focus = _player
	_find_chase.call_deferred()


func _find_chase() -> void:
	_chase = get_tree().get_first_node_in_group(&"chase_camera") as ChaseCamera


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vehicle_enter_exit"):
		toggle()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("vehicle_reset") and vehicle:
		vehicle.reset_upright()
		if _chase:
			_chase.snap_to_target()


## What F does: get in if something is near, get out if riding.
func toggle() -> bool:
	if vehicle:
		return exit_vehicle()
	if nearby:
		return enter(nearby)
	return false


func enter(v: VehicleBase) -> bool:
	if v == null or vehicle != null or v.occupied or _chase == null:
		return false
	var seat: Node3D = v.seat()
	if seat == null:
		push_warning("VehicleUser: %s has no Body/Seat" % v.name)
		return false
	vehicle = v
	nearby = null
	_player.board(seat, v.rider_visible, v.rider_pose, v)
	v.set_driven(true)
	_chase.follow(v)
	_chase.set_active(true)
	entered.emit(v)
	return true


## Gets off if the vehicle is slow enough and there is room beside it.
func exit_vehicle() -> bool:
	if vehicle == null:
		return false
	if vehicle.speed_kmh() > MAX_EXIT_KMH:
		_notify("SLOW DOWN TO %s" % vehicle.exit_verb)
		return false
	var spot: Vector3 = _exit_spot(vehicle)
	var v: VehicleBase = vehicle
	v.set_driven(false)
	vehicle = null
	if _chase:
		_chase.set_active(false)
	_player.alight(spot, v.global_basis.get_euler().y)
	exited.emit(v)
	return true


## Instant exit with no checks (loading a save while riding).
## Gets off at once, at any speed. keep_position: stay where the body is (loading a save,
## where the player's own saved position wins whichever node loads first).
func force_exit(keep_position: bool = false) -> void:
	if vehicle == null:
		return
	var v: VehicleBase = vehicle
	v.set_driven(false)
	vehicle = null
	if _chase:
		_chase.set_active(false)
	var at: Vector3 = _player.global_position if keep_position else _exit_spot(v)
	_player.alight(at, v.global_basis.get_euler().y)
	exited.emit(v)


func _physics_process(delta: float) -> void:
	message_time = maxf(message_time - delta, 0.0)
	if vehicle:
		_player.follow_vehicle(vehicle.global_position)
		var bike := vehicle as Motorbike
		if bike and bike.rider_visible:
			_player.set_rider_foot(bike.foot_down, delta)
		# The rider looks a little into the turn.
		_player.look_turn(clampf(vehicle.steer_angle * look_into_turn, -0.5, 0.5), 0.0)
		if vehicle.upside_down_time > 3.0:
			vehicle.reset_upright()
		return
	nearby = null
	if not _player.is_on_floor():
		return
	var p: Vector3 = _player.global_position
	var best: float = INF
	for v: VehicleBase in VehicleBase.all:
		if v.occupied or v.linear_velocity.length() > MAX_ENTER_SPEED:
			continue
		var d: Vector3 = v.global_position - p
		if absf(d.y) > 2.0:
			continue
		var flat: float = Vector2(d.x, d.z).length()
		if flat < v.enter_radius and flat < best:
			best = flat
			nearby = v
	# On foot the player glances at the vehicle they could get on.
	if nearby:
		_player.look_at_point(nearby.global_position + Vector3.UP * 0.9)
	else:
		_player.look_ahead()


## A free, grounded spot beside the vehicle; above it as a last resort.
func _exit_spot(v: VehicleBase) -> Vector3:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	for m: Node3D in v.exit_points():
		var at: Vector3 = m.global_position
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 3.0, 1)
		ray.exclude = [v.get_rid(), _player.get_rid()]
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			continue
		var ground: Vector3 = hit["position"]
		_shape_query.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (CAPSULE_HEIGHT * 0.5 + 0.08))
		_shape_query.exclude = [_player.get_rid()]
		if space.intersect_shape(_shape_query, 1).is_empty():
			return ground + Vector3.UP * 0.05
	return v.global_position + Vector3.UP * 2.2


func _notify(text: String) -> void:
	message = text
	message_time = 2.0


func save_state() -> Dictionary:
	var scene: Node = get_tree().current_scene
	return {"vehicle": str(scene.get_path_to(vehicle)) if vehicle and scene else ""}


func load_state(data: Dictionary) -> void:
	force_exit(true)
	var path: String = str(data.get("vehicle", ""))
	if path != "":
		_enter_saved.call_deferred(path)


func _enter_saved(path: String) -> void:
	var scene: Node = get_tree().current_scene
	var v := scene.get_node_or_null(path) as VehicleBase if scene else null
	if v:
		enter(v)
