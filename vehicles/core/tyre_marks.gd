class_name TyreMarks
extends MultiMeshInstance3D
## Tyre marks for every vehicle in the scene, drawn as one MultiMesh of short ground strips
## (one draw call for all of them). Each wheel lays a strip every SEGMENT_LENGTH metres:
## - soft ground (grass, dirt, mud, sand, snow) takes a rut from any rolling tyre, darker for
##   more load per metre of tyre width (heavier vehicles, narrower tyres);
## - any ground takes a skid mark where a tyre slides, locks or spins.
## Width follows the tyre. Marks fade out over their surface's `mark_life` in the shader
## (birth time and life are per-instance data), so nothing is updated per frame but one
## uniform. The oldest strip is reused once MAX_SEGMENTS are down.

const MAX_SEGMENTS: int = 12000
const SEGMENT_LENGTH: float = 0.3  ## m between strip ends
const LIFT: float = 0.025  ## m above the ground along its normal
## Load per metre of tyre width that leaves a full-strength rut (N/m): a laden pickup
## corner on a 0.3 m tyre is about 14 000.
const PRESSURE_FULL: float = 20000.0
const MIN_STRENGTH: float = 0.04
const SHADER: Shader = preload("res://shared/shaders/tyre_mark.gdshader")

static var _instance: TyreMarks

var _next: int = 0
var _now: float = 0.0
var _material: ShaderMaterial


## The scene's marks node, created on first use (added to the current scene).
static func get_for(from: Node) -> TyreMarks:
	if is_instance_valid(_instance) and _instance.is_inside_tree():
		return _instance
	var tree: SceneTree = from.get_tree()
	if tree == null:
		return null
	var marks := TyreMarks.new()
	marks.name = "TyreMarks"
	var parent: Node = tree.current_scene if tree.current_scene else tree.root
	parent.add_child.call_deferred(marks)
	_instance = marks
	return marks


func _init() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE  # scaled per strip: x = width, z = length
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_SEGMENTS
	mm.visible_instance_count = 0
	multimesh = mm
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Marks can be anywhere in the world: never cull the whole set by its bounds.
	custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	add_to_group(&"tyre_marks")


func _process(delta: float) -> void:
	_now += delta
	_material.set_shader_parameter(&"now", _now)


## Mark strength for a wheel on a surface (0 = none): the rut from its load, or the skid.
static func strength(w: VehicleWheel, surf: SurfaceType) -> float:
	var rut: float = 0.0
	if surf.mark_soft > 0.0:
		rut = surf.mark_soft * clampf(w.load / maxf(w.width, 0.05) / PRESSURE_FULL, 0.15, 1.0)
	return maxf(rut, surf.mark_skid * w.slide)


## Called by the vehicle every physics tick for each wheel.
func track(w: VehicleWheel, surf: SurfaceType) -> void:
	var s: float = strength(w, surf) if w.in_contact else 0.0
	if s < MIN_STRENGTH:
		w.mark_open = false
		return
	if not w.mark_open:
		w.mark_open = true
		w.mark_from = w.contact_point
		w.mark_strength = s
		return
	w.mark_strength = maxf(w.mark_strength, s)
	var to: Vector3 = w.contact_point
	if w.mark_from.distance_squared_to(to) < SEGMENT_LENGTH * SEGMENT_LENGTH:
		return
	var width: float = w.width * (1.0 + 0.25 * surf.mark_soft)  # soft ground spreads a little
	_add(w.mark_from, to, w.contact_normal, width, w.mark_strength, surf)
	w.mark_from = to
	w.mark_strength = s


func _add(from: Vector3, to: Vector3, normal: Vector3, width: float, s: float, surf: SurfaceType) -> void:
	var along: Vector3 = to - from
	var length: float = along.length()
	if length < 0.01 or length > 3.0:  # a teleport or a reset: no strip across the gap
		return
	var z: Vector3 = along / length
	var x: Vector3 = normal.cross(z).normalized()
	var y: Vector3 = z.cross(x)
	var basis := Basis(x * width, y, z * (length + 0.04))  # slight overlap: no gaps between strips
	var origin: Vector3 = (from + to) * 0.5 + y * LIFT
	var mm: MultiMesh = multimesh
	mm.set_instance_transform(_next, Transform3D(basis, origin))
	mm.set_instance_color(_next, surf.mark_color)
	mm.set_instance_custom_data(_next, Color(_now, surf.mark_life, clampf(s, 0.0, 1.0), randf()))
	_next = (_next + 1) % MAX_SEGMENTS
	if mm.visible_instance_count < MAX_SEGMENTS:
		mm.visible_instance_count = maxi(mm.visible_instance_count, _next if _next > 0 else MAX_SEGMENTS)


## How many strips are down (tests).
func segment_count() -> int:
	return multimesh.visible_instance_count


## Clears every mark.
func clear() -> void:
	multimesh.visible_instance_count = 0
	_next = 0
