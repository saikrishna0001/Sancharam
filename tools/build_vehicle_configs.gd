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
## Ride roughness per surface: bump height (m, +-) and spacing (m). Stones on gravel and rock,
## ruts on dirt and mud, tussocks on grass, soft waves in sand and snow, plank joints on wood.
const ROUGHNESS: Dictionary = {
	&"asphalt": [0.002, 3.0], &"concrete": [0.003, 2.0], &"grass": [0.012, 1.4], &"dirt": [0.01, 1.1],
	&"gravel": [0.016, 0.5], &"rock": [0.022, 0.6], &"wood": [0.004, 0.3], &"mud": [0.012, 1.0],
	&"sand": [0.014, 2.2], &"snow": [0.01, 1.6],
}
## How a sliding tyre sounds (VehicleAudio, D-58): [squeal on hard ground, scrub on loose ground].
const TYRE_SOUND: Dictionary = {
	&"asphalt": [1.0, 0.0], &"concrete": [0.9, 0.0], &"wood": [0.35, 0.2], &"metal": [0.5, 0.0],
	&"rock": [0.3, 0.4], &"ice": [0.05, 0.1], &"dirt": [0.0, 0.8], &"grass": [0.0, 0.5],
	&"gravel": [0.0, 1.0], &"mud": [0.0, 0.6], &"sand": [0.0, 0.8], &"snow": [0.0, 0.45], &"water": [0.0, 0.3],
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
## Pickup driver: model origin (hips 0.92 m above it, on the seat), wheel centre, inside camera.
const PICKUP_SEAT := Vector3(-0.45, 0.11, -0.14)
const PICKUP_WHEEL_CENTRE := Vector3(-0.45, 1.34, -0.64)
const PICKUP_EYE := Vector3(-0.45, 1.74, -0.24)
const PICKUP_EYE_PITCH: float = -9.0
## The pickup cab's insides: no shadows of their own (the roof shades them), and the small
## parts are drawn only within PICKUP_DETAIL_VIEW of the camera (seen through the windows).
const PICKUP_INTERIOR: Array[String] = ["SeatBase", "SeatBack", "Dashboard", "Mirror", "Gauges", "Column",
	"SteeringWheel", "PedalGas", "PedalBrake"]
const PICKUP_DETAILS: Array[String] = ["Mirror", "Gauges", "Column", "SteeringWheel", "PedalGas", "PedalBrake"]
const PICKUP_DETAIL_VIEW: float = 15.0
## Bike footpeg (centre height and z) and the rider's eye for the inside camera.
const BIKE_PEG := Vector3(0.2, 0.33, 0.1)
## (The rider's head bone sits at y 1.45, z 0 on the bike and y 1.65, z -0.07 in the pickup:
## the truck camera goes at eye height just in front of the face; the bike's sits in the head,
## which the first-person view hides, so it can look over the arms to the bars.)
const BIKE_EYE := Vector3(0.0, 1.52, -0.06)  # in the (hidden) head
const BIKE_EYE_PITCH: float = -20.0
## Rear suspension: swingarm pivot behind the engine and the shock's upper mount.
const BIKE_SWINGARM_PIVOT := Vector3(0.0, 0.38, 0.14)
const BIKE_SHOCK_TOP := Vector3(0.11, 0.8, 0.42)  ## right shock's top mount (left mirrored)
const BIKE_SHOCK_FOOT: float = 0.85  ## shock's lower mount, share of the swingarm's length
const BIKE_SHOCK_COILS: int = 7
const BIKE_SLIDER_LENGTH: float = 0.3  ## fork lower legs, bottom end at the front axle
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
		if ROUGHNESS.has(id):
			s.roughness = ROUGHNESS[id][0]
			s.bump_length = ROUGHNESS[id][1]
		s.squeal = TYRE_SOUND[id][0]
		s.scrub = TYRE_SOUND[id][1]
		if id == &"water":
			s.wheel_drag = WATER_DRAG
			s.aquaplane_kmh = AQUAPLANE_KMH
			s.aquaplane_grip = AQUAPLANE_GRIP
		_save(s, SurfaceType.DIR + String(id) + ".tres")
	var cfg := _pickup_config()
	cfg.audio_set = load("res://vehicles/pickup/pickup_audio.tres")
	_save(cfg, "res://vehicles/pickup/pickup_config.tres")
	_build_pickup(load("res://vehicles/pickup/pickup_config.tres"))
	var bike_cfg := _bike_config()
	bike_cfg.audio_set = load("res://vehicles/bike/bike_audio.tres")
	_save(bike_cfg, "res://vehicles/bike/bike_config.tres")
	_build_bike(load("res://vehicles/bike/bike_config.tres"))
	quit()


func _pickup_config() -> VehicleConfig:
	var c := VehicleConfig.new()
	c.mass = 1650.0
	c.gravity_scale = 1.5  # weight: sits down on its tyres, stops harder (D-45)
	c.headlight_power = 1.1  # per lamp: large lamps, seen past a long bonnet
	c.center_of_mass = Vector3(0.0, 0.55, 0.1)
	c.max_speed_kmh = 155.0
	c.drag_coefficient = 0.45
	c.downforce_coefficient = 0.5
	c.anti_roll = 1000.0  # light bar: the springs already carry the extra weight (gravity_scale)
	c.rest_length = 0.35
	c.max_compression = 0.26
	c.spring_frequency = 1.3  # a pickup's soft ride
	c.damping_ratio_bump = 0.38
	c.damping_ratio_rebound = 0.55
	# Leaf springs at the back: a little stiffer for a load in the bed, more rebound damping.
	c.rear_spring_frequency = 1.45
	c.rear_damping_ratio_bump = 0.35
	c.rear_damping_ratio_rebound = 0.6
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
	c.max_steer_deg = 36.0
	c.steer_speed_deg = 320.0  # quick hands: lock to lock in about 0.2 s
	c.steer_grip_limit = 0.9
	c.yaw_assist = 1.5  # stability control: the rear holds its line under braking
	c.turn_assist = 6.0  # arcade turn-in: rotates as the wheel turns
	c.ensure_curves()
	return c


## Bike with rider: 210 + 75 kg, mid-size twin, 6 gears, 160 km/h.
func _bike_config() -> VehicleConfig:
	var c := VehicleConfig.new()
	c.mass = 285.0
	c.gravity_scale = 1.5
	c.center_of_mass = Vector3(0.0, 0.62, 0.02)
	c.inertia = Vector3(110.0, 95.0, 40.0)
	c.max_speed_kmh = 160.0
	c.drag_coefficient = 0.36
	c.downforce_coefficient = 0.0
	c.anti_roll = 0.0
	c.rest_length = 0.22
	c.max_compression = 0.16
	c.spring_frequency = 1.9  # forks
	c.damping_ratio_bump = 0.4
	c.damping_ratio_rebound = 0.6
	# Twin rear shocks: the forks' spring rate, softer compression to soak up bumps and keep
	# the tyre on the ground, firmer rebound so the rear does not pogo.
	c.rear_spring_frequency = 1.9
	c.rear_damping_ratio_bump = 0.35
	c.rear_damping_ratio_rebound = 0.62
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
	c.max_reverse_kmh = 3.0  # walked backwards with both feet (Motorbike), a step at a time
	c.shift_up_rpm = 9800.0
	c.shift_down_rpm = 5000.0
	c.drivetrain_efficiency = 0.9
	c.brake_force = 3400.0  # with the extra weight (gravity_scale) the tyres take more
	c.handbrake_force = 1400.0
	c.max_steer_deg = 32.0
	c.steer_speed_deg = 320.0
	c.steer_grip_limit = 0.75
	c.turn_assist = 6.0
	c.lean_rate = 7.0  # tips into the turn quickly (the turn follows the lean)
	c.lean_lead = 0.85  # leans by the turn the bars ask for, not the one already made
	c.balance_frequency = 2.8
	c.rear_brake_share = 0.45
	c.traction_control = 0.92
	c.wheelie_max_deg = 8.0
	c.yaw_assist = 9.0
	c.steer_curve = VehicleConfig.make_curve([Vector2(0, 1.0), Vector2(0.15, 0.5), Vector2(0.5, 0.14), Vector2(1.0, 0.06)])
	c.ensure_curves()
	return c


## Wheel mount height: the wheel hangs at its rest height once the static sag is taken up.
func _mount_y(cfg: VehicleConfig, rest_y: float = WHEEL_REST_Y, axle: int = 0) -> float:
	var w: float = TAU * cfg.axle_frequency(axle)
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
	root.rider_sway = Vector3(-0.02, 0.003, 0.012)  # leans into turns, braces harder under braking
	root.rider_pose = &"ride"
	root.camera_distance = 4.9  # chase view: up a little and looking down at the bike (~18 deg)
	root.camera_height = 2.4
	root.camera_look_height = 0.8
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
	_bike_suspension(body, steer, root)
	_bike_rider_points(body, steer, root)
	_bike_lamps(body, steer, root)
	var shape := CollisionShape3D.new()
	shape.name = "Collision"
	var box := BoxShape3D.new()
	box.size = Vector3(0.42, 0.6, 1.5)
	shape.shape = box
	shape.position = Vector3(0.0, 0.78, 0.0)
	root.add_child(shape)
	shape.owner = root
	for spec: Array in [["WheelFront", -0.7, true], ["WheelRear", 0.7, false]]:
		var w := VehicleWheel.new()
		w.name = spec[0]
		w.position = Vector3(0.0, _mount_y(cfg, BIKE_WHEEL_Y, 0 if spec[2] else 1), spec[1])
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
	root.rider_visible = true  # seen through the glass, hands on the wheel (IK)
	# Suspension feel (D-41): tyre forces act low, so the body rolls in corners, dives
	# braking and squats pulling away about as much as a real pickup.
	root.tyre_force_height = 0.0
	root.long_force_height = 0.15
	root.drive_force_height = 0.2
	root.rider_pose = &"drive"
	root.rider_sway = Vector3(0.012, 0.003, 0.008)  # the driver sways a little in the cab
	root.camera_distance = 7.4  # chase view: up a little and looking down at the truck (~16 deg)
	root.camera_height = 3.0
	root.camera_look_height = 0.9
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	body.owner = root
	_marker(body, root, "Seat", PICKUP_SEAT)
	_marker(root, root, "ExitLeft", Vector3(-1.75, 0.0, -0.4))
	_marker(root, root, "ExitRight", Vector3(1.75, 0.0, -0.4))
	var wheel_mesh: MeshInstance3D
	var hub_mesh: MeshInstance3D
	var clear_glass: Material = load("res://shared/materials/pal_glass_clear.tres")
	for child: Node in src.get_children():
		if child.name.begins_with("Wheel"):
			wheel_mesh = child
		elif child.name.begins_with("Hub"):
			hub_mesh = child
		elif child.name in ["Lower", "Cab"]:
			continue  # rebuilt hollow below
		elif child is MeshInstance3D:
			var copy: MeshInstance3D = child.duplicate()
			if child.name in ["Windshield", "GlassL", "GlassR", "RearGlass"]:
				copy.set_surface_override_material(0, clear_glass)
			body.add_child(copy)
			copy.owner = root
		elif child is StaticBody3D:
			for shape: Node in child.get_children():
				var cs: CollisionShape3D = shape.duplicate()
				root.add_child(cs)
				cs.owner = root
	_pickup_cab(body, root)
	_pickup_lamps(body, root)
	# name, x, z, front
	for spec: Array in [["WheelFL", -0.86, -1.62, true], ["WheelFR", 0.86, -1.62, true],
			["WheelRL", -0.86, 1.55, false], ["WheelRR", 0.86, 1.55, false]]:
		var w := VehicleWheel.new()
		w.name = spec[0]
		w.position = Vector3(spec[1], _mount_y(cfg, WHEEL_REST_Y, 0 if spec[3] else 1), spec[2])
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


## The pickup's cab, hollow so the driver shows through the glass and the inside view
## has something to look at: body panels round the windows, floor, bench seat, dashboard
## with live gauges, steering wheel (turns with the steering), pedals, and the driver's
## markers (Seat, IK targets for hands and feet with elbow and knee poles, inside camera).
## Cab box: x +-0.96, y 1.17..2.07, z -1.295..0.455; the lower body runs y 0.55..1.17.
func _pickup_cab(body: Node3D, root: Node) -> void:
	var red: Material = load("res://shared/materials/pal_paint_red.tres")
	var dark: Material = load("res://shared/materials/pal_cloth_dark.tres")
	var rubber: Material = load("res://shared/materials/pal_rubber.tres")
	var metal: Material = load("res://shared/materials/pal_metal.tres")
	var cream: Material = load("res://shared/materials/pal_paint_cream.tres")
	# Lower body ahead of and behind the cab, the cab tub between.
	_box(body, root, "LowerFront", Vector3(2.0, 0.62, 1.25), Vector3(0, 0.86, -1.925), red)
	_box(body, root, "LowerRear", Vector3(2.0, 0.62, 2.09), Vector3(0, 0.86, 1.505), red)
	for sx: float in [-1.0, 1.0]:
		var side: String = "L" if sx < 0.0 else "R"
		_box(body, root, "Door" + side, Vector3(0.06, 0.91, 1.75), Vector3(sx * 0.97, 1.005, -0.42), red)
		_box(body, root, "PillarA" + side, Vector3(0.06, 0.6, 0.225), Vector3(sx * 0.97, 1.76, -1.18), red)
		_box(body, root, "PillarB" + side, Vector3(0.06, 0.6, 0.225), Vector3(sx * 0.97, 1.76, 0.343), red)
		_box(body, root, "RearPillar" + side, Vector3(0.16, 0.45, 0.05), Vector3(sx * 0.88, 1.78, 0.43), red)
	_box(body, root, "Floor", Vector3(1.88, 0.06, 1.75), Vector3(0, 0.62, -0.42), dark)
	_box(body, root, "Roof", Vector3(1.96, 0.07, 1.79), Vector3(0, 2.035, -0.42), red)
	_box(body, root, "RearWall", Vector3(1.92, 0.98, 0.05), Vector3(0, 1.065, 0.43), red)
	_box(body, root, "Cowl", Vector3(1.92, 0.3, 0.05), Vector3(0, 1.3, -1.29), red)
	_box(body, root, "Firewall", Vector3(1.88, 0.6, 0.05), Vector3(0, 0.9, -1.27), dark)
	# Interior.
	_box(body, root, "SeatBase", Vector3(1.7, 0.16, 0.52), Vector3(0, 0.87, -0.16), dark)
	_box(body, root, "SeatBack", Vector3(1.7, 0.62, 0.12), Vector3(0, 1.26, 0.18), dark, Vector3(-12, 0, 0))
	_box(body, root, "Dashboard", Vector3(1.88, 0.2, 0.38), Vector3(0, 1.2, -1.08), dark)
	_box(body, root, "Mirror", Vector3(0.22, 0.06, 0.02), Vector3(0, 1.9, -1.12), metal)
	var cluster := _box(body, root, "Gauges", Vector3(0.38, 0.16, 0.04), Vector3(-0.45, 1.36, -0.92), rubber, Vector3(-20, 0, 0))
	for g: Array in [["Speedo", -0.085], ["Tacho", 0.085]]:
		var face := _cylinder(cluster, root, String(g[0]), 0.062, 0.01, Vector3(g[1], 0, 0.022), cream, Vector3(90, 0, 0))
		var needle := Node3D.new()
		needle.name = "Needle"
		needle.position = Vector3(0, 0.007, 0)
		face.add_child(needle)
		needle.owner = root
		_box(needle, root, "Hand", Vector3(0.008, 0.004, 0.05), Vector3(0, 0, -0.02), red)
	_cylinder(body, root, "Column", 0.035, 0.42, Vector3(-0.45, 1.25, -0.8), rubber, Vector3(65, 0, 0))
	var wheel := Node3D.new()
	wheel.name = "SteeringWheel"
	wheel.position = PICKUP_WHEEL_CENTRE
	wheel.rotation_degrees = Vector3(65, 0, 0)  # its axis (local Y) tips back towards the driver
	body.add_child(wheel)
	wheel.owner = root
	var rim := MeshInstance3D.new()
	rim.name = "Rim"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.15
	torus.outer_radius = 0.185
	torus.rings = 16
	torus.ring_segments = 6
	rim.mesh = torus
	rim.material_override = rubber
	wheel.add_child(rim)
	rim.owner = root
	_box(wheel, root, "Spoke", Vector3(0.32, 0.02, 0.04), Vector3.ZERO, rubber)
	_cylinder(wheel, root, "Hub", 0.05, 0.04, Vector3.ZERO, rubber)
	for pedal: Array in [["PedalGas", Vector3(-0.33, 0.76, -0.98)], ["PedalBrake", Vector3(-0.5, 0.78, -0.98)]]:
		_box(body, root, pedal[0], Vector3(0.07 if pedal[0] == "PedalGas" else 0.1, 0.02, 0.12), pedal[1], metal, Vector3(55, 0, 0))
	for part: String in PICKUP_INTERIOR:
		var top: Node = body.get_node(part)
		for n: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if part in PICKUP_DETAILS:
					mi.visibility_range_end = PICKUP_DETAIL_VIEW
	# Driver: hands round the rim at 9 and 3 o'clock (they turn with the wheel): palm in,
	# fingers forward and a little inward round the rim, thumb up along it (the wheel's
	# local -Y faces the dashboard, -Z runs up the rim). Right foot on the gas or the brake,
	# left on the floor; elbows down and out, knees up.
	for sx: float in [-1.0, 1.0]:
		var fingers := Vector3(-sx * 0.35, -1.0, 0.0).normalized()
		var rim_at := Vector3(sx * 0.1675, 0.0, 0.0)
		_grip_marker(wheel, root, "IkHandL" if sx < 0.0 else "IkHandR",
				rim_at - fingers * 0.06 + Vector3(sx * 0.03, 0.0, 0.0), fingers, Vector3(0, 0, -1))
	_marker(body, root, "IkElbowL", Vector3(-0.95, 1.0, -0.3))
	_marker(body, root, "IkElbowR", Vector3(0.05, 1.0, -0.3))
	_marker(body, root, "FootGas", Vector3(-0.35, 0.84, -0.9))
	_marker(body, root, "FootBrake", Vector3(-0.5, 0.86, -0.9))
	_marker(body, root, "IkFootR", Vector3(-0.35, 0.84, -0.9))
	_marker(body, root, "IkFootL", Vector3(-0.62, 0.74, -0.86))
	_marker(body, root, "IkKneeL", Vector3(-0.65, 1.5, -1.2))
	_marker(body, root, "IkKneeR", Vector3(-0.3, 1.5, -1.2))
	_marker(body, root, "PovCamera", PICKUP_EYE, PICKUP_EYE_PITCH)


## Footpegs and the rider's IK targets on the bike: wrists just behind the grips (on the
## steering node, so the hands turn with the bars), elbows out, ankles over the pegs with
## the knees forward against the tank, the left foot's spot on the ground for stops
## (Motorbike moves IkFootL between PegL and FootDownL), and the inside (rider's eye) camera.
func _bike_rider_points(body: Node3D, steer: Node3D, root: Node) -> void:
	var metal: Material = load("res://shared/materials/pal_metal.tres")
	var rubber: Material = load("res://shared/materials/pal_rubber.tres")
	for sx: float in [-1.0, 1.0]:
		var side: String = "L" if sx < 0.0 else "R"
		_cylinder(body, root, "Peg" + side + "Mesh", 0.018, 0.12, Vector3(sx * 0.2, BIKE_PEG.y, BIKE_PEG.z), rubber, Vector3(0, 0, 90))
		_box(body, root, "PegMount" + side, Vector3(0.06, 0.04, 0.05), Vector3(sx * 0.13, BIKE_PEG.y, BIKE_PEG.z), metal)
		# Palm down over the grip at (+-0.32, 0.98, -0.5): fingers forward and 30 deg down
		# (a little outward, along the forearm), thumb inward along the bar under it; the
		# wrist sits behind and above so the mitten wraps the grip.
		var grip := Vector3(sx * 0.32, 0.98, -0.5)
		var fingers := Vector3(sx * 0.15, -0.5, -0.85).normalized()
		var back_of_hand: Vector3 = (Vector3.UP - fingers * fingers.dot(Vector3.UP)).normalized()
		var wrist: Vector3 = grip + back_of_hand * 0.045 - fingers * 0.065
		var inv: Transform3D = steer.transform.affine_inverse()
		_grip_marker(steer, root, "IkHand" + side, inv * wrist, inv.basis * fingers, inv.basis * Vector3(-sx, 0, 0))
		_marker(body, root, "IkElbow" + side, Vector3(sx * 0.62, 1.0, 0.05))
		_marker(body, root, "Peg" + side, Vector3(sx * 0.2, BIKE_PEG.y + 0.07, BIKE_PEG.z + 0.07))
		_marker(body, root, "IkKnee" + side, Vector3(sx * 0.3, 0.85, -0.7))
	_marker(body, root, "IkFootR", Vector3(0.2, BIKE_PEG.y + 0.07, BIKE_PEG.z + 0.07))
	_marker(root, root, "IkFootL", Vector3(-0.2, BIKE_PEG.y + 0.07, BIKE_PEG.z + 0.07))
	_marker(root, root, "FootDownL", Vector3(-0.42, 0.085, 0.1))
	_marker(body, root, "PovCamera", BIKE_EYE, BIKE_EYE_PITCH)


## Working suspension parts (Motorbike moves them every tick to follow the wheels):
## telescopic forks (the placeholder's fork boxes become the fixed upper tubes; new
## "ForkSliderL/R" ride up and down them with the front axle) and a rear swingarm pivoting
## behind the engine ("Body/Swingarm", arms along its +Z to the rear axle) held up by twin
## coil-over shocks ("Body/ShockL/R": a node at the top mount whose -Y runs to the lower
## mount near the axle, with a damper body ("Body") at the top, a shaft ("Rod") at the
## bottom and coil rings ("Coil0".."Coil6") that close up as it compresses).
func _bike_suspension(body: Node3D, steer: Node3D, root: Node) -> void:
	var metal: Material = load("res://shared/materials/pal_metal.tres")
	var dark: Material = load("res://shared/materials/pal_rubber.tres")
	for sx: float in [-1.0, 1.0]:
		var side: String = "Left" if sx < 0.0 else "Right"
		var tube := steer.get_node_or_null(NodePath("Fork" + side)) as MeshInstance3D
		if tube:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.04, 0.44, 0.04)
			tube.mesh = bm
			tube.position = Vector3(sx * 0.08, 0.11, 0.0)  # top 0.33 m up the steering axis
		_box(steer, root, "ForkSlider" + ("L" if sx < 0.0 else "R"), Vector3(0.055, BIKE_SLIDER_LENGTH, 0.055),
				Vector3(sx * 0.08, -0.33 + BIKE_SLIDER_LENGTH * 0.5, 0.0), dark)
	var arm := Node3D.new()
	arm.name = "Swingarm"
	arm.position = BIKE_SWINGARM_PIVOT
	body.add_child(arm)
	arm.owner = root
	var rest_axle := Vector3(0.0, BIKE_WHEEL_Y, 0.7)  # rear axle at rest
	var to_axle: Vector3 = rest_axle - BIKE_SWINGARM_PIVOT
	arm.rotation.x = atan2(-to_axle.y, to_axle.z)  # its +Z points at the axle
	for sx: float in [-1.0, 1.0]:
		_box(arm, root, "Arm" + ("L" if sx < 0.0 else "R"), Vector3(0.03, 0.05, to_axle.length()),
				Vector3(sx * 0.09, 0.0, to_axle.length() * 0.5), metal)
	var red: Material = load("res://shared/materials/pal_paint_red.tres")
	var chrome: Material = load("res://shared/materials/pal_chrome.tres")
	for sx: float in [-1.0, 1.0]:
		var shock := Node3D.new()
		shock.name = "Shock" + ("L" if sx < 0.0 else "R")
		shock.position = Vector3(sx * BIKE_SHOCK_TOP.x, BIKE_SHOCK_TOP.y, BIKE_SHOCK_TOP.z)
		body.add_child(shock)
		shock.owner = root
		_cylinder(shock, root, "Body", 0.024, 0.2, Vector3(0.0, -0.1, 0.0), dark)
		_cylinder(shock, root, "Rod", 0.012, 0.22, Vector3(0.0, -0.35, 0.0), chrome)
		for i: int in BIKE_SHOCK_COILS:
			var ring := MeshInstance3D.new()
			ring.name = "Coil%d" % i
			var torus := TorusMesh.new()
			torus.inner_radius = 0.03
			torus.outer_radius = 0.042
			torus.rings = 8
			torus.ring_segments = 4
			ring.mesh = torus
			ring.material_override = red
			ring.position = Vector3(0.0, -0.05 - i * 0.055, 0.0)
			shock.add_child(ring)
			ring.owner = root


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


func _box(parent: Node, root: Node, node_name: String, size: Vector3, at: Vector3, mat: Material,
		rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	mi.owner = root
	return mi


func _cylinder(parent: Node, root: Node, node_name: String, radius: float, height: float, at: Vector3,
		mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 10
	cm.rings = 1
	mi.mesh = cm
	mi.position = at
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	parent.add_child(mi)
	mi.owner = root
	return mi


## Lamps (VehicleLights, D-53): front indicators on the bars so they turn with them, a tail
## lamp at the end of the rear fender with an indicator either side. (The beam comes from the
## headlight itself: VehicleLights puts one on every headlight.)
func _bike_lamps(body: Node3D, steer: Node3D, root: Node) -> void:
	var to_steer: Transform3D = steer.transform.affine_inverse()
	var off: Material = load("res://shared/materials/pal_lamp_indicator_off.tres")
	for side: float in [-1.0, 1.0]:
		var n: String = "IndicatorF" + ("L" if side < 0.0 else "R")
		var mi: MeshInstance3D = _box(steer, root, n, Vector3(0.08, 0.045, 0.045), Vector3.ZERO, off)
		mi.transform = to_steer * Transform3D(Basis(), Vector3(side * 0.16, 0.84, -0.68))
		_box(body, root, "IndicatorR" + ("L" if side < 0.0 else "R"), Vector3(0.07, 0.04, 0.04),
				Vector3(side * 0.12, 0.74, 0.86), off)
	_box(body, root, "Tail", Vector3(0.12, 0.06, 0.04), Vector3(0.0, 0.745, 0.9),
			load("res://shared/materials/pal_lamp_tail.tres"))


## Lamps (VehicleLights, D-53): the placeholder's headlights and tail lamps stay; amber
## indicators beside the headlights and under the tail lamps. (Each headlight gets its own
## beam from VehicleLights.)
func _pickup_lamps(body: Node3D, root: Node) -> void:
	var off: Material = load("res://shared/materials/pal_lamp_indicator_off.tres")
	for side: float in [-1.0, 1.0]:
		var s: String = "L" if side < 0.0 else "R"
		_box(body, root, "IndicatorF" + s, Vector3(0.13, 0.09, 0.05), Vector3(side * 0.92, 1.0, -2.565), off)
		_box(body, root, "IndicatorR" + s, Vector3(0.18, 0.1, 0.05), Vector3(side * 0.85, 0.88, 2.565), off)


## A hand target: at the wrist, its -Z along the fingers and +X along the thumb
## (HandGripModifier turns the hand to match).
func _grip_marker(parent: Node, root: Node, marker_name: String, wrist: Vector3, fingers: Vector3, thumb: Vector3) -> void:
	var z: Vector3 = -fingers.normalized()
	var x: Vector3 = (thumb - z * z.dot(thumb)).normalized()
	var m := Marker3D.new()
	m.name = marker_name
	m.transform = Transform3D(Basis(x, z.cross(x), z), wrist)
	parent.add_child(m)
	m.owner = root


func _marker(parent: Node, root: Node, marker_name: String, at: Vector3, pitch_deg: float = 0.0) -> void:
	var m := Marker3D.new()
	m.name = marker_name
	m.position = at
	m.rotation_degrees.x = pitch_deg
	parent.add_child(m)
	m.owner = root


func _save(res: Resource, path: String) -> void:
	var err: Error = ResourceSaver.save(res, path)
	if err == OK:
		print("saved ", path)
	else:
		push_error("could not save %s (%d)" % [path, err])
