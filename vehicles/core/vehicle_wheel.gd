@tool
class_name VehicleWheel
extends Node3D
## One wheel of a VehicleBase. Place the node at the suspension mount (top of travel); the
## wheel hangs below it by up to the config's rest length. VehicleBase casts the ray, applies
## the forces and writes the state below; this node only holds settings, the ray and the
## visual (its first MeshInstance3D / Node3D child named "Visual" spins and moves).

@export var steer: bool = false
@export var drive: bool = false
@export var brake: bool = true
@export var handbrake: bool = false
@export var axle: int = 0  ## wheels on the same axle share an anti-roll bar
@export_enum("Left:-1", "Centre:0", "Right:1") var side: int = 0
@export var width: float = 0.2  ## tyre width, m (tyre marks, water drag)

# State written by VehicleBase every physics tick (read by telemetry, debug draw, effects).
var in_contact: bool = false
var spring_length: float = 0.0
var prev_spring_length: float = -1.0
var compression: float = 0.0  ## 0..1 of the rest length
var load: float = 0.0  ## N
var contact_point: Vector3 = Vector3.ZERO
var contact_normal: Vector3 = Vector3.UP
var surface: StringName = &"asphalt"
var slip_angle_deg: float = 0.0
var sliding: bool = false  ## tyre force hit the friction limit (skid, wheelspin)
var slide: float = 0.0  ## 0..1 how hard the tyre scrubs (skid marks)
var force_long: float = 0.0
var force_lat: float = 0.0
var spin: float = 0.0  ## visual rotation, radians
var travel_speed: float = 0.0  ## m/s, + = compressing
# This wheel's suspension (set by VehicleBase from its axle's config values).
var spring_k: float = 40000.0  ## N/m
var damp_bump: float = 2000.0  ## N s/m while compressing
var damp_rebound: float = 3000.0  ## N s/m while extending
var mark_open: bool = false  ## a tyre mark is being laid (TyreMarks)
var mark_from: Vector3 = Vector3.ZERO
var mark_strength: float = 0.0

var ray: RayCast3D
var visual: Node3D


func _ready() -> void:
	ray = RayCast3D.new()
	ray.name = "Ray"
	ray.enabled = false  # cast on demand by VehicleBase (force_raycast_update)
	ray.collision_mask = 1  # world
	ray.hit_back_faces = false
	add_child(ray, false, Node.INTERNAL_MODE_FRONT)
	visual = get_node_or_null(^"Visual") as Node3D


## Called by VehicleBase once it knows the suspension length and the body.
func setup(rest_length: float, radius: float, body: CollisionObject3D) -> void:
	set_reach(rest_length, radius)
	ray.clear_exceptions()
	ray.add_exception(body)
	spring_length = rest_length
	prev_spring_length = rest_length


## How far the ray looks for the ground (changes live without touching the suspension state).
func set_reach(rest_length: float, radius: float) -> void:
	if ray:
		ray.target_position = Vector3(0.0, -(rest_length + radius), 0.0)


## Moves and spins the visual to match the suspension and road speed.
func update_visual(steer_angle: float, delta_spin: float) -> void:
	spin = fmod(spin + delta_spin, TAU)
	if visual:
		visual.position = Vector3(0.0, -spring_length, 0.0)
		visual.rotation = Vector3(spin, steer_angle if steer else 0.0, 0.0)
