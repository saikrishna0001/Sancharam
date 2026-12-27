class_name WheelSpray
extends Node3D
## What a vehicle's tyres throw up, for every vehicle (VehicleBase adds one): low-poly,
## lit like the world, no outlines.
## - dust puffs from the rear tyres on dirt, gravel, sand and snow (the surface's dust_color);
## - clumps flicked up behind the rear tyres in mud;
## - grass bits behind the rear tyres on grass;
## - a splash from every tyre in water.
## Emitters are made the first time a wheel meets that kind of ground (GPUParticles3D, world
## space, no shadows), then each tick sit at the contact patch facing back along the motion
## and emit more with speed and wheelspin. Nothing is allocated per tick.

enum Kind { DUST, MUD, GRASS, SPLASH }

const KIND_COUNT: int = 4
## Below this speed (m/s) nothing is thrown up unless the tyre spins or slides.
const MIN_SPEED: float = 1.2
## Speed (m/s) at which an emitter runs at its full rate.
const FULL_SPEED: float = 8.0

static var _meshes: Array[Mesh] = []

var _vehicle: VehicleBase
## Per wheel: an emitter per kind (null until needed), and the dust surface it is tinted for.
var _emitters: Array[Array] = []
var _dust_surface: Array[StringName] = []


func _ready() -> void:
	_vehicle = get_parent() as VehicleBase
	if _vehicle == null:
		set_physics_process(false)
		return
	for w: VehicleWheel in _vehicle.wheels:
		var row: Array = []
		row.resize(KIND_COUNT)
		_emitters.append(row)
		_dust_surface.append(&"")


## Which kind of spray a surface makes (-1 = none).
static func kind_for(surface: StringName) -> int:
	match surface:
		&"dirt", &"gravel", &"sand", &"snow":
			return Kind.DUST
		&"mud":
			return Kind.MUD
		&"grass":
			return Kind.GRASS
		&"water":
			return Kind.SPLASH
	return -1


## Emission share for a wheel moving at `speed` m/s that scrubs `slide` (0..1).
static func rate_for(speed: float, slide: float) -> float:
	var by_speed: float = clampf((absf(speed) - MIN_SPEED) / (FULL_SPEED - MIN_SPEED), 0.0, 1.0)
	return clampf(maxf(by_speed, slide), 0.0, 1.0)


func _physics_process(_delta: float) -> void:
	var v: Vector3 = _vehicle.linear_velocity
	var flat := Vector3(v.x, 0.0, v.z)
	var speed: float = flat.length()
	var back: Vector3 = -flat / speed if speed > 0.3 else _vehicle.global_basis.z
	for i: int in _vehicle.wheels.size():
		var w: VehicleWheel = _vehicle.wheels[i]
		var want: int = kind_for(w.surface) if w.in_contact else -1
		if want != Kind.SPLASH and w.steer:
			want = -1  # dust, mud and grass come off the rear tyres
		var rate: float = rate_for(speed, w.slide) if want >= 0 else 0.0
		for k: int in KIND_COUNT:
			var e := _emitters[i][k] as GPUParticles3D
			var on: bool = k == want and rate > 0.0
			if on and e == null:
				e = _make(k)
				_emitters[i][k] = e
			if e == null:
				continue
			if on:
				if k == Kind.DUST and _dust_surface[i] != w.surface:
					_dust_surface[i] = w.surface
					_tint(e, SurfaceType.lookup(w.surface).dust_color)
				e.global_transform = Transform3D(Basis.looking_at(-back, Vector3.UP), w.contact_point)
				e.amount_ratio = rate
			if e.emitting != on:
				e.emitting = on


## An emitter for `kind`: top level, world-space particles, its own process material.
func _make(kind: int) -> GPUParticles3D:
	var e := GPUParticles3D.new()
	e.name = "Spray%d" % kind
	e.top_level = true
	e.local_coords = false
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	e.visibility_aabb = AABB(Vector3(-6.0, -1.0, -6.0), Vector3(12.0, 6.0, 12.0))
	e.draw_pass_1 = _mesh(kind)
	var m := ParticleProcessMaterial.new()
	# Emitter space: +Z is back along the motion (the emitter looks forward), +Y up.
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.08, 0.02, 0.06)
	m.scale_curve = _curve(kind)
	m.color_ramp = _fade(kind)
	match kind:
		Kind.DUST:
			e.amount = 30
			e.lifetime = 1.3
			m.direction = Vector3(0.0, 0.8, 1.0)
			m.spread = 35.0
			m.initial_velocity_min = 1.0
			m.initial_velocity_max = 2.6
			m.gravity = Vector3(0.0, 0.35, 0.0)  # light puffs drift up a little
			m.damping_min = 1.5
			m.damping_max = 2.5
			m.scale_min = 0.7
			m.scale_max = 1.4
		Kind.MUD:
			e.amount = 16
			e.lifetime = 0.9
			m.direction = Vector3(0.0, 0.9, 1.0)
			m.spread = 25.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 3.6
			m.gravity = Vector3(0.0, -9.8, 0.0)
			m.scale_min = 0.6
			m.scale_max = 1.4
			m.particle_flag_rotate_y = true
			m.angular_velocity_min = -540.0
			m.angular_velocity_max = 540.0
			m.color = Color(0.3, 0.21, 0.12)
		Kind.GRASS:
			e.amount = 26
			e.lifetime = 0.9
			m.direction = Vector3(0.0, 1.0, 0.8)
			m.spread = 35.0
			m.initial_velocity_min = 1.4
			m.initial_velocity_max = 2.8
			m.gravity = Vector3(0.0, -5.0, 0.0)
			m.damping_min = 0.5
			m.damping_max = 1.0
			m.scale_min = 0.7
			m.scale_max = 1.3
			m.particle_flag_rotate_y = true
			m.angular_velocity_min = -720.0
			m.angular_velocity_max = 720.0
			m.color = Color(0.5, 0.68, 0.27)  # fresh-cut, lighter than the sward
		Kind.SPLASH:
			e.amount = 64
			e.lifetime = 0.75
			m.direction = Vector3(0.0, 1.0, 0.5)
			m.spread = 55.0
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 4.6
			m.gravity = Vector3(0.0, -9.8, 0.0)
			m.emission_box_extents = Vector3(0.2, 0.02, 0.15)
			m.scale_min = 0.6
			m.scale_max = 1.5
			m.color = Color(0.86, 0.94, 1.0, 0.85)
	e.process_material = m
	e.emitting = false
	add_child(e)
	return e


func _tint(e: GPUParticles3D, c: Color) -> void:
	var m := e.process_material as ParticleProcessMaterial
	# A little lighter than the ground it comes off, so the puff reads against it.
	var light: Color = c.lerp(Color.WHITE, 0.15)
	m.color = Color(light.r, light.g, light.b, clampf(c.a + 0.1, 0.0, 0.9))


## Size over life: dust swells as it spreads; clumps, bits and drops stay, then shrink away.
static func _curve(kind: int) -> CurveTexture:
	var c := Curve.new()
	if kind == Kind.DUST:
		c.add_point(Vector2(0.0, 0.35))
		c.add_point(Vector2(0.5, 0.9))
		c.add_point(Vector2(1.0, 1.0))
	else:
		c.add_point(Vector2(0.0, 1.0))
		c.add_point(Vector2(0.7, 0.9))
		c.add_point(Vector2(1.0, 0.0))
	var t := CurveTexture.new()
	t.curve = c
	return t


## Opacity over life: dust and spray thin out; solid bits stay opaque (they shrink instead).
static func _fade(kind: int) -> GradientTexture1D:
	var g := Gradient.new()
	var end_alpha: float = 0.0 if kind == Kind.DUST or kind == Kind.SPLASH else 1.0
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, end_alpha))
	var t := GradientTexture1D.new()
	t.gradient = g
	return t


## Shared low-poly shapes: a 6-sided puff, a chunky clump, a grass blade, a drop.
static func _mesh(kind: int) -> Mesh:
	if _meshes.is_empty():
		var puff := SphereMesh.new()
		puff.radius = 0.15
		puff.height = 0.26
		puff.radial_segments = 6
		puff.rings = 3
		puff.material = _material(true)
		var clump := BoxMesh.new()
		clump.size = Vector3(0.06, 0.045, 0.055)
		clump.material = _material(false)
		var blade := BoxMesh.new()
		blade.size = Vector3(0.022, 0.1, 0.008)
		blade.material = _material(false)
		var drop := SphereMesh.new()
		drop.radius = 0.05
		drop.height = 0.09
		drop.radial_segments = 5
		drop.rings = 2
		drop.material = _material(true)
		_meshes = [puff, clump, blade, drop]
	return _meshes[kind]


static func _material(see_through: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true  # the particle colour
	m.roughness = 1.0
	if see_through:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m
