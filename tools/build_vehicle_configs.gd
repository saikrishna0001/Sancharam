extends SceneTree
## Writes the vehicle tuning files and test vehicles (WP2.2):
## - shared/physics/surfaces/<id>.tres: grip and rolling resistance per ground surface
## - vehicles/pickup/pickup_config.tres: the 4-wheel example VehicleConfig
## - vehicles/pickup/pickup.tscn: a drivable VehicleBase built from the placeholder pickup's
##   body meshes and collision boxes, with four VehicleWheel nodes.
## Re-runnable; tuning edits made later in the editor or the tuning panel live in the .tres.
##   godot --headless --path . -s tools/build_vehicle_configs.gd

## id: [grip, rolling resistance, dust colour]
const SURFACES: Dictionary = {
	&"asphalt": [1.0, 0.0, Color(0, 0, 0, 0)],
	&"concrete": [0.98, 0.0, Color(0, 0, 0, 0)],
	&"grass": [0.72, 0.03, Color(0.45, 0.55, 0.3, 0.5)],
	&"dirt": [0.7, 0.025, Color(0.6, 0.45, 0.3, 0.7)],
	&"gravel": [0.66, 0.035, Color(0.7, 0.66, 0.6, 0.7)],
	&"rock": [0.9, 0.01, Color(0.6, 0.6, 0.6, 0.4)],
	&"wood": [0.85, 0.005, Color(0, 0, 0, 0)],
	&"metal": [0.7, 0.0, Color(0, 0, 0, 0)],
	&"mud": [0.42, 0.09, Color(0.35, 0.25, 0.15, 0.9)],
	&"sand": [0.55, 0.12, Color(0.85, 0.75, 0.55, 0.8)],
	&"ice": [0.13, 0.0, Color(0.9, 0.95, 1.0, 0.3)],
}
const WHEEL_REST_Y: float = 0.42  ## wheel centre height at rest (body origin on the ground)


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://shared/physics/surfaces")
	for id: StringName in SURFACES:
		var s := SurfaceType.new()
		s.id = id
		s.grip = SURFACES[id][0]
		s.rolling_resistance = SURFACES[id][1]
		s.dust_color = SURFACES[id][2]
		_save(s, SurfaceType.DIR + String(id) + ".tres")
	var cfg := _pickup_config()
	_save(cfg, "res://vehicles/pickup/pickup_config.tres")
	_build_pickup(load("res://vehicles/pickup/pickup_config.tres"))
	quit()


func _pickup_config() -> VehicleConfig:
	var c := VehicleConfig.new()
	c.mass = 1650.0
	c.center_of_mass = Vector3(0.0, 0.55, 0.1)
	c.max_speed_kmh = 155.0
	c.drag_coefficient = 0.45
	c.downforce_coefficient = 0.5
	c.anti_roll = 14000.0
	c.rest_length = 0.35
	c.max_compression = 0.26
	c.spring_frequency = 1.6
	c.damping_ratio_bump = 0.38
	c.damping_ratio_rebound = 0.55
	c.wheel_radius = 0.42
	c.grip = 1.05
	c.max_torque = 430.0
	c.redline_rpm = 6000.0
	c.shift_up_rpm = 5500.0
	c.shift_down_rpm = 2500.0
	c.gear_ratios = PackedFloat32Array([3.6, 2.2, 1.5, 1.12, 0.88])
	c.final_drive = 3.73
	c.brake_force = 9500.0
	c.max_steer_deg = 34.0
	c.ensure_curves()
	return c


## Wheel mount height: the wheel hangs at its rest height once the static sag is taken up.
func _mount_y(cfg: VehicleConfig) -> float:
	var w: float = TAU * cfg.spring_frequency
	var sag: float = 9.81 / (w * w)
	return WHEEL_REST_Y + cfg.rest_length - sag


func _build_pickup(cfg: VehicleConfig) -> void:
	var src: Node3D = (load("res://vehicles/pickup/placeholder_pickup.tscn") as PackedScene).instantiate()
	var root := VehicleBase.new()
	root.name = "Pickup"
	root.config = cfg
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	body.owner = root
	var wheel_mesh: MeshInstance3D
	var hub_mesh: MeshInstance3D
	for child: Node in src.get_children():
		if child.name.begins_with("Wheel"):
			wheel_mesh = child
		elif child.name.begins_with("Hub"):
			hub_mesh = child
		elif child is MeshInstance3D:
			var copy: MeshInstance3D = child.duplicate()
			body.add_child(copy)
			copy.owner = root
		elif child is StaticBody3D:
			for shape: Node in child.get_children():
				var cs: CollisionShape3D = shape.duplicate()
				root.add_child(cs)
				cs.owner = root
	var mount_y: float = _mount_y(cfg)
	# name, x, z, front
	for spec: Array in [["WheelFL", -0.86, -1.62, true], ["WheelFR", 0.86, -1.62, true],
			["WheelRL", -0.86, 1.55, false], ["WheelRR", 0.86, 1.55, false]]:
		var w := VehicleWheel.new()
		w.name = spec[0]
		w.position = Vector3(spec[1], mount_y, spec[2])
		w.steer = spec[3]
		w.drive = not spec[3]  # rear-wheel drive
		w.brake = true
		w.handbrake = not spec[3]
		w.axle = 0 if spec[3] else 1
		w.side = -1 if spec[1] < 0.0 else 1
		root.add_child(w)
		w.owner = root
		var visual := Node3D.new()
		visual.name = "Visual"
		w.add_child(visual)
		visual.owner = root
		for m: MeshInstance3D in [wheel_mesh, hub_mesh]:
			var copy: MeshInstance3D = m.duplicate()
			copy.position = Vector3(signf(spec[1]) * (absf(m.position.x) - 0.86), 0.0, 0.0)
			visual.add_child(copy)
			copy.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	_save(packed, "res://vehicles/pickup/pickup.tscn")
	src.free()
	root.free()


func _save(res: Resource, path: String) -> void:
	var err: Error = ResourceSaver.save(res, path)
	if err == OK:
		print("saved ", path)
	else:
		push_error("could not save %s (%d)" % [path, err])
