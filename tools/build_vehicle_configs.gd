extends SceneTree
## Writes the vehicle tuning files and test vehicles (WP2.2):
## - shared/physics/surfaces/<id>.tres: grip and rolling resistance per ground surface
## - vehicles/pickup/pickup_config.tres: the 4-wheel example VehicleConfig
## - vehicles/pickup/pickup.tscn: a drivable VehicleBase built from the placeholder pickup's
##   body meshes and collision boxes, with four VehicleWheel nodes.
## - vehicles/bike/bike_config.tres and vehicles/bike/bike.tscn: the Motorbike (WP2.3) from the
##   placeholder bike's meshes; forks, bars and headlight on a raked "Body/Steer" node.
## Re-runnable; tuning edits made later in the editor or the tuning panel live in the .tres.
##   godot --headless --path . -s tools/build_vehicle_configs.gd

## Tyre-road friction for road tyres (dry unless noted), rolling resistance as a share of
## the load (soft ground sinks in), water drag and aquaplaning, and the marks left behind.
## id: [grip, rolling resistance, dust colour, mark_soft, mark_skid, mark colour, mark life s]
const SURFACES: Dictionary = {
	&"asphalt": [1.0, 0.0, Color(0, 0, 0, 0), 0.0, 0.85, Color(0.035, 0.035, 0.04), 90.0],
	&"concrete": [0.98, 0.0, Color(0, 0, 0, 0), 0.0, 0.7, Color(0.06, 0.06, 0.065), 90.0],
	&"grass": [0.72, 0.06, Color(0.45, 0.55, 0.3, 0.5), 0.5, 0.75, Color(0.15, 0.19, 0.07), 35.0],
	&"dirt": [0.7, 0.03, Color(0.6, 0.45, 0.3, 0.7), 0.55, 0.8, Color(0.28, 0.19, 0.11), 60.0],
	&"gravel": [0.62, 0.04, Color(0.7, 0.66, 0.6, 0.7), 0.4, 0.6, Color(0.36, 0.33, 0.29), 45.0],
	&"rock": [0.9, 0.01, Color(0.6, 0.6, 0.6, 0.4), 0.0, 0.3, Color(0.18, 0.18, 0.18), 30.0],
	&"wood": [0.85, 0.005, Color(0, 0, 0, 0), 0.0, 0.4, Color(0.14, 0.09, 0.05), 30.0],
	&"metal": [0.7, 0.0, Color(0, 0, 0, 0), 0.0, 0.3, Color(0.1, 0.1, 0.1), 20.0],
	&"mud": [0.4, 0.12, Color(0.35, 0.25, 0.15, 0.9), 1.0, 0.9, Color(0.15, 0.1, 0.05), 120.0],
	&"sand": [0.55, 0.15, Color(0.85, 0.75, 0.55, 0.8), 0.85, 0.8, Color(0.6, 0.5, 0.34), 60.0],
	&"snow": [0.32, 0.07, Color(0.95, 0.97, 1.0, 0.8), 0.95, 0.7, Color(0.6, 0.66, 0.75), 120.0],
	&"water": [0.6, 0.03, Color(0.8, 0.9, 1.0, 0.6), 0.0, 0.0, Color(0, 0, 0), 1.0],
	&"ice": [0.12, 0.0, Color(0.9, 0.95, 1.0, 0.3), 0.05, 0.3, Color(0.7, 0.78, 0.86), 60.0],
}
## Water: drag per metre of tyre width in N per (m/s)^2, and aquaplaning (km/h, grip kept).
const WATER_DRAG: float = 15.0
const AQUAPLANE_KMH: float = 75.0
const AQUAPLANE_GRIP: float = 0.25
## Tyre widths, from the placeholder wheel meshes.
const PICKUP_TYRE_WIDTH: float = 0.3
const BIKE_TYRE_WIDTH: float = 0.13
const WHEEL_REST_Y: float = 0.42  ## wheel centre height at rest (body origin on the ground)
const BIKE_WHEEL_Y: float = 0.32
## Rider model origin on the bike (the ride pose keeps standing hip height; seat top 0.84 m).
const RIDER_SEAT := Vector3(0.0, -0.02, 0.24)
const BIKE_STEER_PARTS: Array[String] = ["ForkLeft", "ForkRight", "Handlebar", "GripLeft", "GripRight", "Headlight"]


func _init() -> void:
	DirAccess.make_dir_recursive_absolute("res://shared/physics/surfaces")
	for id: StringName in SURFACES:
		var s := SurfaceType.new()
		s.id = id
		s.grip = SURFACES[id][0]
		s.rolling_resistance = SURFACES[id][1]
		s.dust_color = SURFACES[id][2]
		s.mark_soft = SURFACES[id][3]
		s.mark_skid = SURFACES[id][4]
		s.mark_color = SURFACES[id][5]
		s.mark_life = SURFACES[id][6]
		if id == &"water":
			s.wheel_drag = WATER_DRAG
			s.aquaplane_kmh = AQUAPLANE_KMH
			s.aquaplane_grip = AQUAPLANE_GRIP
		_save(s, SurfaceType.DIR + String(id) + ".tres")
	var cfg := _pickup_config()
	_save(cfg, "res://vehicles/pickup/pickup_config.tres")
	_build_pickup(load("res://vehicles/pickup/pickup_config.tres"))
	_save(_bike_config(), "res://vehicles/bike/bike_config.tres")
	_build_bike(load("res://vehicles/bike/bike_config.tres"))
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
	c.rear_brake_share = 0.6  # brake balance about 62/38, as most front-engined cars
	c.traction_control = 0.92
	c.max_steer_deg = 34.0
	c.steer_grip_limit = 0.9
	c.yaw_assist = 1.5  # stability control: the rear holds its line under braking
	c.ensure_curves()
	return c


## Bike with rider: 210 + 75 kg, mid-size twin, 6 gears, 160 km/h.
func _bike_config() -> VehicleConfig:
	var c := VehicleConfig.new()
	c.mass = 285.0
	c.center_of_mass = Vector3(0.0, 0.62, 0.02)
	c.inertia = Vector3(110.0, 95.0, 40.0)
	c.max_speed_kmh = 160.0
	c.drag_coefficient = 0.36
	c.downforce_coefficient = 0.0
	c.anti_roll = 0.0
	c.rest_length = 0.22
	c.max_compression = 0.16
	c.spring_frequency = 1.9
	c.damping_ratio_bump = 0.4
	c.damping_ratio_rebound = 0.6
	c.bump_stop_stiffness = 40000.0
	c.wheel_radius = 0.32
	c.grip = 1.05
	c.rolling_resistance = 0.015
	c.handbrake_rear_grip = 0.6
	c.max_torque = 70.0
	c.idle_rpm = 1300.0
	c.redline_rpm = 10500.0
	c.engine_braking = 0.18
	c.gear_ratios = PackedFloat32Array([2.8, 2.0, 1.6, 1.33, 1.14, 1.0])
	c.final_drive = 7.5
	c.reverse_ratio = 2.8
	c.max_reverse_kmh = 5.0
	c.shift_up_rpm = 9800.0
	c.shift_down_rpm = 5000.0
	c.drivetrain_efficiency = 0.9
	c.brake_force = 2600.0
	c.handbrake_force = 1400.0
	c.max_steer_deg = 32.0
	c.steer_speed_deg = 160.0
	c.steer_grip_limit = 0.9
	c.rear_brake_share = 0.45
	c.traction_control = 0.92
	c.wheelie_max_deg = 8.0
	c.yaw_assist = 9.0
	c.steer_curve = VehicleConfig.make_curve([Vector2(0, 1.0), Vector2(0.15, 0.5), Vector2(0.5, 0.14), Vector2(1.0, 0.06)])
	c.ensure_curves()
	return c


## Wheel mount height: the wheel hangs at its rest height once the static sag is taken up.
func _mount_y(cfg: VehicleConfig, rest_y: float = WHEEL_REST_Y) -> float:
	var w: float = TAU * cfg.spring_frequency
	var sag: float = 9.81 / (w * w)
	return rest_y + cfg.rest_length - sag


func _build_bike(cfg: VehicleConfig) -> void:
	var src: Node3D = (load("res://vehicles/bike/placeholder_bike.tscn") as PackedScene).instantiate()
	var root := Motorbike.new()
	root.name = "Motorbike"
	root.config = cfg
	root.enter_verb = "RIDE"
	root.exit_verb = "GET OFF"
	root.enter_radius = 2.4
	root.rider_visible = true
	root.rider_pose = &"ride"
	root.camera_distance = 4.6
	root.camera_height = 1.8
	root.camera_look_height = 1.0
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	body.owner = root
	_marker(body, root, "Seat", RIDER_SEAT)
	_marker(root, root, "ExitLeft", Vector3(-0.95, 0.0, 0.15))
	_marker(root, root, "ExitRight", Vector3(0.95, 0.0, 0.15))
	var steer := Node3D.new()
	steer.name = "Steer"
	steer.position = Vector3(0.0, 0.62, -0.6)
	steer.rotation_degrees = Vector3(20.0, 0.0, 0.0)  # rake: the axis leans back
	body.add_child(steer)
	steer.owner = root
	var wheel_parts: Dictionary = {}  # "Front"/"Rear" -> [meshes]
	for child: Node in src.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null:
			continue
		if child.name.begins_with("Wheel") or child.name.begins_with("Hub"):
			var key: String = "Front" if child.name.ends_with("Front") else "Rear"
			if not wheel_parts.has(key):
				wheel_parts[key] = []
			wheel_parts[key].append(mesh)
			continue
		var copy: MeshInstance3D = mesh.duplicate()
		if String(child.name) in BIKE_STEER_PARTS:
			copy.transform = steer.transform.affine_inverse() * mesh.transform
			steer.add_child(copy)
		else:
			body.add_child(copy)
		copy.owner = root
	_kickstand(body, root)
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.6, 1.5)
	shape.shape = box
	shape.position = Vector3(0.0, 0.78, 0.0)
	root.add_child(shape)
	shape.owner = root
	var mount_y: float = _mount_y(cfg, BIKE_WHEEL_Y)
	for spec: Array in [["WheelFront", -0.7, true], ["WheelRear", 0.7, false]]:
		var w := VehicleWheel.new()
		w.name = spec[0]
		w.position = Vector3(0.0, mount_y, spec[1])
		w.steer = spec[2]
		w.drive = not spec[2]
		w.brake = true
		w.handbrake = not spec[2]
		w.axle = 0 if spec[2] else 1
		w.side = 0
		w.width = BIKE_TYRE_WIDTH
		root.add_child(w)
		w.owner = root
		var visual := Node3D.new()
		visual.name = "Visual"
		w.add_child(visual)
		visual.owner = root
		for m: MeshInstance3D in wheel_parts["Front" if spec[2] else "Rear"]:
			var copy: MeshInstance3D = m.duplicate()
			copy.position = Vector3.ZERO
			visual.add_child(copy)
			copy.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	_save(packed, "res://vehicles/bike/bike.tscn")
	src.free()
	root.free()


func _build_pickup(cfg: VehicleConfig) -> void:
	var src: Node3D = (load("res://vehicles/pickup/placeholder_pickup.tscn") as PackedScene).instantiate()
	var root := VehicleBase.new()
	root.name = "Pickup"
	root.config = cfg
	root.enter_verb = "DRIVE"
	root.exit_verb = "GET OUT"
	root.enter_radius = 3.6
	root.rider_visible = false  # the cab is solid: the driver sits out of sight
	root.camera_distance = 7.0
	root.camera_height = 2.2
	root.camera_look_height = 1.1
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	body.owner = root
	_marker(body, root, "Seat", Vector3(-0.45, 0.45, -0.35))
	_marker(root, root, "ExitLeft", Vector3(-1.75, 0.0, -0.4))
	_marker(root, root, "ExitRight", Vector3(1.75, 0.0, -0.4))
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
		w.width = PICKUP_TYRE_WIDTH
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


## Side stand on the left behind the engine: a hinge node ("Body/Kickstand") with the leg
## hanging along its -Y; Motorbike swings it down when parked and folds it when ridden.
func _kickstand(body: Node3D, root: Node) -> void:
	var stand := Node3D.new()
	stand.name = "Kickstand"
	stand.position = Vector3(-0.12, 0.3, 0.12)
	body.add_child(stand)
	stand.owner = root
	var metal: Material = load("res://shared/materials/pal_metal.tres")
	for part: Array in [["Leg", Vector3(0.035, 0.32, 0.035), Vector3(0, -0.16, 0)],
			["Foot", Vector3(0.07, 0.016, 0.055), Vector3(0, -0.317, 0)]]:
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		var bm := BoxMesh.new()
		bm.size = part[1]
		mi.mesh = bm
		mi.position = part[2]
		mi.material_override = metal
		stand.add_child(mi)
		mi.owner = root


func _marker(parent: Node, root: Node, marker_name: String, at: Vector3) -> void:
	var m := Marker3D.new()
	m.name = marker_name
	m.position = at
	parent.add_child(m)
	m.owner = root


func _save(res: Resource, path: String) -> void:
	var err: Error = ResourceSaver.save(res, path)
	if err == OK:
		print("saved ", path)
	else:
		push_error("could not save %s (%d)" % [path, err])
