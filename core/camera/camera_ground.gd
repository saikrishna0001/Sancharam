class_name CameraGround
extends RefCounted
## Keeps cameras above the ground. Reads the region's terrain height (the "surface_provider"
## group's height_at: the height data itself, so it works where terrain collision has not
## been generated yet and costs no physics query), so a camera pulled low by an orbit, a
## spring arm or a cinematic shot never sinks into the terrain and shows its underside.
## No provider (test scenes) or outside the terrain: positions pass through unchanged.

var _owner: Node
var _provider: Node


func _init(owner: Node) -> void:
	_owner = owner


## Terrain height at x, z, or NAN where there is none.
func height(x: float, z: float) -> float:
	if _provider == null or not is_instance_valid(_provider):
		if _owner == null or not _owner.is_inside_tree():
			return NAN
		_provider = _owner.get_tree().get_first_node_in_group(&"surface_provider")
		if _provider == null or not _provider.has_method(&"height_at"):
			_provider = null
			return NAN
	var h: float = _provider.call(&"height_at", x, z)
	return h if is_finite(h) else NAN


## `pos` raised to at least `clearance` above the terrain.
func lift(pos: Vector3, clearance: float) -> Vector3:
	var h: float = height(pos.x, pos.z)
	if is_nan(h) or pos.y >= h + clearance:
		return pos
	return Vector3(pos.x, h + clearance, pos.z)


## How far along `dir` (unit) from `from` a camera can go and stay `clearance` above the
## terrain, up to `length`. Assumes `from` itself is above it.
func clear_length(from: Vector3, dir: Vector3, length: float, clearance: float) -> float:
	if _above(from + dir * length, clearance):
		return length
	if not _above(from, clearance):
		return length  # the pivot is already low (under a bridge, in a dip): leave it
	var lo: float = 0.0
	var hi: float = length
	for i: int in 6:
		var mid: float = (lo + hi) * 0.5
		if _above(from + dir * mid, clearance):
			lo = mid
		else:
			hi = mid
	return lo


func _above(p: Vector3, clearance: float) -> bool:
	var h: float = height(p.x, p.z)
	return is_nan(h) or p.y >= h + clearance
