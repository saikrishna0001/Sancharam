extends SceneTree
## Builds vehicles/offroader/offroader.tscn (WP2.9): the Off-roader, a boxy 4x4 with a canvas
## top. It copies the pickup's rig from vehicles/pickup/pickup.tscn (physics body, wheel nodes,
## steering wheel, gauges, pedals, IK markers, eye, exits), puts the model from
## vehicles/offroader/offroader_parts.glb (source_art/vehicles/build_offroader.py) in place of
## the pickup's box meshes, and moves the wheels, collision boxes, seat and controls to fit the
## model. All four wheels drive. The pickup is not changed.
## Part meshes are saved to vehicles/offroader/meshes/<part>.res (they use the shared palette
## materials). The Off-roader's own tuning lives in vehicles/offroader/offroader_config.tres
## (made once from the pickup's with the values in _first_config(); later runs keep it). The
## wheel mounts follow that file's suspension, so run this again after changing the rest length,
## the wheel radius or the spring frequencies.
##   godot --headless --path . -s tools/build_offroader.gd

const SRC_SCENE: String = "res://vehicles/pickup/pickup.tscn"
const SRC_CONFIG: String = "res://vehicles/pickup/pickup_config.tres"
const PARTS: String = "res://vehicles/offroader/offroader_parts.glb"
const OUT_DIR: String = "res://vehicles/offroader/"
## The pickup's box meshes the model replaces (its steering wheel, column, gauges and pedals stay).
const REMOVE: Array[String] = ["Body/Stripe", "Body/Hood", "Body/Windshield", "Body/GlassL", "Body/GlassR",
	"Body/RearGlass", "Body/BedL", "Body/BedR", "Body/Tailgate", "Body/BedFloor", "Body/BumperF", "Body/BumperR",
	"Body/HeadlightL", "Body/HeadlightR", "Body/Grille", "Body/TailL", "Body/TailR", "Body/MirrorL", "Body/MirrorR",
	"Body/LowerFront", "Body/LowerRear", "Body/DoorL", "Body/PillarAL", "Body/PillarBL", "Body/RearPillarL",
	"Body/DoorR", "Body/PillarAR", "Body/PillarBR", "Body/RearPillarR", "Body/Floor", "Body/Roof", "Body/RearWall",
	"Body/Cowl", "Body/Firewall", "Body/SeatBase", "Body/SeatBack", "Body/Dashboard", "Body/Mirror",
	"Body/IndicatorFL", "Body/IndicatorFR", "Body/IndicatorRL", "Body/IndicatorRR"]
## Model part -> [the rig node it rides on, its node name]. The body part holds the cabin and
## the spare wheel too (one draw per material).
const MODELS: Dictionary = {"body": ["Body", "Model"]}
## Lamps keep their names (VehicleLights finds them) and their place on the body.
const LAMPS: Array[String] = ["HeadlightL", "HeadlightR", "IndicatorFL", "IndicatorFR", "TailL", "TailR",
	"IndicatorRL", "IndicatorRR"]
## Wheel centres at rest (x, z); the mount height comes from the suspension (see _mount_y).
const WHEELS: Dictionary = {"WheelFL": Vector2(-0.768, -1.222), "WheelFR": Vector2(0.768, -1.222),
	"WheelRL": Vector2(-0.768, 1.261), "WheelRR": Vector2(0.768, 1.261)}
const TYRE_WIDTH: float = 0.25
## Collision: the body below the belt line (bumper to spare wheel) and the cabin under the canvas.
const SHAPES: Dictionary = {"Shape0": [Vector3(0.0, 0.89, 0.15), Vector3(1.82, 0.88, 4.2)],
	"Shape1": [Vector3(0.0, 1.685, 0.725), Vector3(1.68, 0.71, 2.65)]}
## The driver's place (left-hand drive) and the controls, in the body's frame.
const SEAT := Vector3(-0.452, 0.132, -0.03)  # 0.84 below the cushion top, as on the pickup
const WHEEL_AT := Vector3(-0.418, 1.294, -0.28)
const WHEEL_TILT_DEG: float = 62.0  # its axis from the vertical (the rim is 28 deg from upright)
const COLUMN_BACK: float = 0.19  # column centre, from the wheel's hub down its axis
## Nodes moved to fit (the pickup's basis is kept unless the marker turns with the wheel). The
## elbow markers sit low, so the arms bend down and stay inside the narrow cab.
const MOVE: Dictionary = {
	"Body/Gauges": Vector3(-0.42, 1.258, -0.39), "Body/PedalGas": Vector3(-0.33, 0.785, -0.47),
	"Body/PedalBrake": Vector3(-0.5, 0.805, -0.47), "Body/FootGas": Vector3(-0.35, 0.865, -0.39),
	"Body/FootBrake": Vector3(-0.5, 0.885, -0.39), "Body/IkFootR": Vector3(-0.35, 0.865, -0.39),
	"Body/IkFootL": Vector3(-0.62, 0.765, -0.35), "Body/IkElbowL": Vector3(-0.752, 0.72, -0.05),
	"Body/IkElbowR": Vector3(-0.152, 0.72, -0.05), "Body/IkKneeL": Vector3(-0.652, 1.522, -1.09),
	"Body/IkKneeR": Vector3(-0.302, 1.522, -1.09), "Body/PovCamera": Vector3(-0.452, 1.74, -0.13),
	"ExitLeft": Vector3(-1.45, 0.0, -0.15), "ExitRight": Vector3(1.45, 0.0, -0.15)}
## Shadow-only stand-in (body and the wheels at rest, merged): no visible mesh of the
## Off-roader casts a shadow of its own, so the shadow maps cost 1 draw a cascade.
const SHADOWS: Dictionary = {"shadow_body": "Body"}
## The pickup's small cabin parts that stay: drawn only within INTERIOR_VIEW of the camera
## (seen through the windows from close by), so a parked Off-roader costs no draws for them.
const INTERIOR: Array[String] = ["Body/SteeringWheel", "Body/Column", "Body/Gauges", "Body/PedalGas",
	"Body/PedalBrake"]
const INTERIOR_VIEW: float = 15.0


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR + "meshes")
	var cfg_path: String = OUT_DIR + "offroader_config.tres"
	if not FileAccess.file_exists(cfg_path):
		_check(ResourceSaver.save(_first_config(), cfg_path), cfg_path)
	var cfg := load(cfg_path) as VehicleConfig
	var root := (load(SRC_SCENE) as PackedScene).instantiate() as VehicleBase
	root.scene_file_path = ""  # a scene of its own, not an instance of the pickup
	root.name = "Offroader"
	root.config = cfg
	for path: String in REMOVE:
		var n: Node = root.get_node_or_null(path)
		if n == null:
			push_error("build_offroader: %s not found in the pickup" % path)
			continue
		n.get_parent().remove_child(n)
		n.free()
	var parts: Node = (load(PARTS) as PackedScene).instantiate()
	for part: String in MODELS:
		var src := parts.find_child(part, true, false) as MeshInstance3D
		var mi := MeshInstance3D.new()
		mi.name = MODELS[part][1]
		mi.mesh = _save_mesh(parts, part)
		mi.transform = src.transform  # relative to the body part, which sits at the body's origin
		_attach(root, MODELS[part][0], mi)
	for lamp: String in LAMPS:
		var src := parts.find_child(lamp, true, false) as MeshInstance3D
		var mi := MeshInstance3D.new()
		mi.name = lamp
		mi.mesh = _save_mesh(parts, lamp)
		mi.transform = src.transform
		_attach(root, "Body", mi)
	var wheel_mesh: Mesh = _save_mesh(parts, "wheel")
	for wheel: String in WHEELS:
		var w := root.get_node(wheel) as VehicleWheel
		var at: Vector2 = WHEELS[wheel]
		w.position = Vector3(at.x, _mount_y(cfg, w.axle), at.y)
		w.drive = true  # 4x4: the engine's force is shared by the wheels on the ground
		w.width = TYRE_WIDTH
		for old: String in ["Visual/WheelRR", "Visual/HubRR"]:
			var n: Node = w.get_node(old)
			n.get_parent().remove_child(n)
			n.free()
		var mi := MeshInstance3D.new()
		mi.name = "Model"
		mi.mesh = wheel_mesh
		if at.x < 0.0:
			mi.rotation = Vector3(0.0, PI, 0.0)  # the model's outer face is +x
		_attach(root, wheel + "/Visual", mi)
	for shape: String in SHAPES:
		var cs := root.get_node(shape) as CollisionShape3D
		var box := BoxShape3D.new()
		box.size = SHAPES[shape][1]
		cs.shape = box
		cs.position = SHAPES[shape][0]
	(root.get_node("Body/Seat") as Node3D).position = SEAT
	var axis_basis := Basis(Vector3.RIGHT, deg_to_rad(WHEEL_TILT_DEG))
	var steering := root.get_node("Body/SteeringWheel") as Node3D
	steering.transform = Transform3D(axis_basis, WHEEL_AT)
	var column := root.get_node("Body/Column") as Node3D
	column.transform = Transform3D(axis_basis, WHEEL_AT - axis_basis.y * COLUMN_BACK)
	(root.get_node("Body/Gauges") as Node3D).basis = Basis.IDENTITY  # flat on the dash's face
	for path: String in MOVE:
		(root.get_node(path) as Node3D).position = MOVE[path]
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for path: String in INTERIOR:
		var top: Node = root.get_node(path)
		for n: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			if n is MeshInstance3D:
				(n as MeshInstance3D).visibility_range_end = INTERIOR_VIEW
	for part: String in SHADOWS:
		var mi := MeshInstance3D.new()
		mi.name = "Shadow"
		mi.mesh = _save_mesh(parts, part)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_attach(root, SHADOWS[part], mi)
	var packed := PackedScene.new()
	_check(packed.pack(root), "pack")
	_check(ResourceSaver.save(packed, OUT_DIR + "offroader.tscn"), OUT_DIR + "offroader.tscn")
	parts.free()
	root.free()
	quit()


## The Off-roader's tuning to start from: the pickup's, made lighter, slower, geared lower and
## sprung for longer travel on its smaller wheels.
func _first_config() -> VehicleConfig:
	var cfg: VehicleConfig = (load(SRC_CONFIG) as VehicleConfig).duplicate()
	cfg.mass = 1540.0
	cfg.center_of_mass = Vector3(0.0, 0.52, 0.02)  # between the axles, so it sits level
	cfg.max_speed_kmh = 125.0
	cfg.drag_coefficient = 0.55  # a box with a flat screen
	cfg.downforce_coefficient = 0.3
	cfg.anti_roll = 900.0
	cfg.headlight_power = 1.0
	cfg.wheel_radius = 0.4
	cfg.rest_length = 0.3
	cfg.max_compression = 0.21
	cfg.spring_frequency = 1.4
	cfg.rear_spring_frequency = 1.5
	cfg.max_torque = 330.0
	cfg.redline_rpm = 5200.0
	cfg.gear_ratios = PackedFloat32Array([3.8, 2.3, 1.5, 1.05])
	cfg.final_drive = 4.1
	cfg.shift_up_rpm = 4800.0
	cfg.shift_down_rpm = 2100.0
	return cfg


## Mount height that puts the wheel's centre at its rest height (the tyre's radius) once the
## spring has settled: the sag is gravity / (2 pi f)^2 for every mass (springs scale with it).
func _mount_y(cfg: VehicleConfig, axle: int) -> float:
	var f: float = cfg.spring_frequency
	if axle == 1 and cfg.rear_spring_frequency > 0.0:
		f = cfg.rear_spring_frequency
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	return cfg.wheel_radius + cfg.rest_length - g / pow(TAU * f, 2.0)


func _save_mesh(parts: Node, part: String) -> Mesh:
	var src := parts.find_child(part, true, false) as MeshInstance3D
	if src == null:
		push_error("build_offroader: part %s missing from %s" % [part, PARTS])
		return null
	var path: String = OUT_DIR + "meshes/%s.res" % part.to_snake_case()
	var mesh: Mesh = src.mesh.duplicate()
	_check(ResourceSaver.save(mesh, path), path)
	return load(path) as Mesh


func _attach(root: Node, parent_path: String, node: Node3D) -> void:
	root.get_node(parent_path).add_child(node)
	node.owner = root


func _check(err: Error, what: String) -> void:
	if err != OK:
		push_error("build_offroader: %s: %s" % [what, error_string(err)])
