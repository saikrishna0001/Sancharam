extends "res://tests/test_case.gd"
## Unit tests for the vehicle core (WP2.2): gearbox, suspension maths, config curves,
## surfaces, the bot driver and the pickup scene wiring. The driving itself is covered by
## the lab harness (vehicles/test_lab/vehicle_lab.tscn -- --drive-test).

const GEARBOX = preload("res://vehicles/core/gearbox.gd")
const CONFIG = preload("res://vehicles/core/vehicle_config.gd")
const SURFACE = preload("res://vehicles/core/surface_type.gd")
const BOT = preload("res://vehicles/core/bot_vehicle_input.gd")
const DT: float = 1.0 / 60.0


func _gearbox() -> RefCounted:
	var g: RefCounted = GEARBOX.new(PackedFloat32Array([3.6, 2.2, 1.5, 1.12, 0.88]), 3.73)
	g.shift_up_rpm = 5500.0
	g.shift_down_rpm = 2500.0
	g.shift_time = 0.25
	return g


func _wait(g: RefCounted, seconds: float) -> void:
	for i: int in int(seconds / DT):
		g.update(3000.0, 10.0, 0.0, false, DT)  # mid-range rpm: no shift either way


func test_gearbox_shifts_up_at_full_throttle_only_above_the_shift_point() -> void:
	var g: RefCounted = _gearbox()
	g.update(5400.0, 15.0, 1.0, false, DT)
	check_eq(g.gear, 1, "stays in 1st below 5500 rpm at full throttle")
	g.update(5600.0, 15.0, 1.0, false, DT)
	check_eq(g.gear, 2, "shifts to 2nd above 5500 rpm")
	check(g.drive_factor() == 0.0, "drive is cut during the shift")
	g.update(5600.0, 15.0, 1.0, false, DT)
	check_eq(g.gear, 2, "lockout: no second shift straight away")
	_wait(g, 1.0)
	check(g.drive_factor() == 1.0, "drive returns after the shift")


func test_gearbox_part_throttle_shifts_early_but_never_hunts() -> void:
	var g: RefCounted = _gearbox()
	g.gear = 3
	g.update(4000.0, 30.0, 0.3, false, DT)
	check_eq(g.gear, 3, "30% throttle holds 3rd at 4000 rpm (shift point 4240)")
	g.update(4400.0, 30.0, 0.3, false, DT)
	check_eq(g.gear, 4, "30% throttle shifts 3rd to 4th at 4400 rpm, well before 5500")
	g = _gearbox()
	g.update(3800.0, 8.0, 0.3, false, DT)
	check_eq(g.gear, 1, "no 1st-to-2nd shift that would drop below the downshift point")


func test_gearbox_shifts_down_below_the_lower_point() -> void:
	var g: RefCounted = _gearbox()
	g.gear = 3
	g.update(2400.0, 10.0, 0.5, false, DT)
	check_eq(g.gear, 2, "downshift below 2500 rpm")


func test_gearbox_reverse_only_when_nearly_stopped() -> void:
	var g: RefCounted = _gearbox()
	g.update(900.0, 5.0, 0.0, true, DT)
	check_eq(g.gear, 1, "no reverse while rolling forward at 5 m/s")
	g.update(900.0, 0.2, 0.0, true, DT)
	check_eq(g.gear, -1, "reverse at a standstill")
	check(g.total_ratio(3.2) < 0.0, "reverse ratio is negative")
	_wait(g, 1.0)
	g.update(900.0, -0.2, 1.0, false, DT)
	check_eq(g.gear, 1, "throttle from reverse goes back to 1st")


func test_spring_and_damping_maths() -> void:
	var c: Resource = CONFIG.new()
	c.spring_frequency = 1.5
	var k: float = c.spring_rate(400.0)
	check_near(k, 400.0 * pow(TAU * 1.5, 2.0), 0.01, "k = m (2 pi f)^2")
	check_near(c.damping(400.0, 0.5), 2.0 * 0.5 * sqrt(k * 400.0), 0.01, "c = 2 zeta sqrt(k m)")


func test_config_curves_exist_and_peak_near_one() -> void:
	var c: Resource = CONFIG.new()
	c.ensure_curves()
	check(c.torque_curve != null and c.lateral_curve != null and c.steer_curve != null, "curves created")
	var peak: float = 0.0
	for i: int in 21:
		peak = maxf(peak, c.torque_curve.sample_baked(i / 20.0))
	check_near(peak, 1.0, 0.05, "torque curve peaks at max torque")
	check(c.steer_curve.sample_baked(1.0) < c.steer_curve.sample_baked(0.0), "steering narrows with speed")
	var pickup: Resource = load("res://vehicles/pickup/pickup_config.tres")
	check(pickup != null and pickup.mass > 1000.0, "pickup config loads")


func test_surfaces_load_and_unknown_falls_back_to_asphalt() -> void:
	SURFACE.preload_all()
	for id: StringName in SURFACE.IDS:
		var s: Resource = SURFACE.lookup(id)
		check(s != null and s.id == id, "surface %s loads" % id)
	check(SURFACE.lookup(&"ice").grip < SURFACE.lookup(&"asphalt").grip * 0.3, "ice is slippery")
	check(SURFACE.lookup(&"mud").grip < SURFACE.lookup(&"dirt").grip, "mud grips less than dirt")
	check_eq(SURFACE.lookup(&"lava").id, &"asphalt", "unknown surface falls back to asphalt")


func test_bot_driver_steps_and_stops() -> void:
	var steps: Array[Dictionary] = [{"time": 0.5, "throttle": 1.0}, {"time": 5.0, "brake": 1.0, "until_stopped": true}]
	var bot: RefCounted = BOT.new(steps)
	var car := _FakeCar.new()
	for i: int in 33:
		bot.update(DT, car)
	check_eq(bot.index, 1, "first step lasts 0.5 s")
	check_near(bot.brake, 1.0, 0.001, "braking in step 2")
	car.kmh = 0.5
	for i: int in 30:
		bot.update(DT, car)
	check(bot.finished(), "until_stopped ends the brake step once stopped")
	car.free()


func test_pickup_scene_has_four_wired_wheels() -> void:
	var scene: PackedScene = load("res://vehicles/pickup/pickup.tscn")
	var pickup: Node = scene.instantiate()
	var wheels: int = 0
	var driven: int = 0
	var steered: int = 0
	for child: Node in pickup.get_children():
		if child.get_script() == preload("res://vehicles/core/vehicle_wheel.gd"):
			wheels += 1
			driven += 1 if child.drive else 0
			steered += 1 if child.steer else 0
			check(child.has_node("Visual"), "%s has a Visual child" % child.name)
	check_eq(wheels, 4, "four wheels")
	check_eq(driven, 2, "rear-wheel drive")
	check_eq(steered, 2, "front-wheel steering")
	pickup.free()


class _FakeCar:
	extends Node3D
	var kmh: float = 20.0

	func speed_kmh() -> float:
		return kmh


func test_bike_scene_is_a_two_wheeled_motorbike() -> void:
	var bike: Node = (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate()
	check(bike.get_script() == preload("res://vehicles/core/motorbike.gd"), "bike uses the Motorbike script")
	var wheels: Array[Node] = []
	for child: Node in bike.get_children():
		if child.get_script() == preload("res://vehicles/core/vehicle_wheel.gd"):
			wheels.append(child)
	check_eq(wheels.size(), 2, "two wheels")
	for w: Node in wheels:
		check_eq(w.side, 0, "%s sits on the centre line" % w.name)
		check_near(w.position.x, 0.0, 0.001, "%s centred" % w.name)
	check(wheels[0].steer != wheels[1].steer, "one steered wheel")
	check(wheels[0].drive != wheels[1].drive, "one driven wheel")
	check(bike.has_node("Body/Steer"), "forks and bars turn with the front wheel")
	bike.free()


func test_bike_config_balance_values_are_sane() -> void:
	var c: Resource = load("res://vehicles/bike/bike_config.tres")
	check(c.inertia.z > 0.0, "roll inertia set (the balance controller scales with it)")
	check(c.anti_roll == 0.0, "no anti-roll bar on a bike")
	check(c.physical_lean_share > 0.0 and c.physical_lean_share < 1.0, "lean split between body and visual")
	check(c.wheelie_max_deg < 15.0 and c.stoppie_max_deg < 15.0, "wheelies and stoppies stay small")
	check(c.yaw_assist > 0.0 and c.steer_grip_limit > 0.0, "stability aids on")
	check(c.max_reverse_kmh <= 6.0, "bikes only shuffle backwards")


func test_vehicles_have_a_seat_and_exit_points_for_the_player() -> void:
	for path: String in ["res://vehicles/bike/bike.tscn", "res://vehicles/pickup/pickup.tscn",
			"res://vehicles/offroader/offroader.tscn"]:
		var v: Node = (load(path) as PackedScene).instantiate()
		check(v.has_node("Body/Seat"), "%s has Body/Seat" % path)
		check(v.has_node("ExitLeft") and v.has_node("ExitRight"), "%s has both exit markers" % path)
		check(v.enter_verb != "" and v.exit_verb != "", "%s has prompt verbs" % path)
		check(v.enter_radius > 1.0, "%s can be reached on foot" % path)
		var left: Node3D = v.get_node("ExitLeft")
		var right: Node3D = v.get_node("ExitRight")
		check(left.position.x < 0.0 and right.position.x > 0.0, "%s exits are on either side" % path)
		v.free()
	var bike: Node = (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate()
	check(bike.rider_visible and bike.rider_pose == &"ride", "the bike shows the rider in the ride pose")
	bike.free()
	var pickup: Node = (load("res://vehicles/pickup/pickup.tscn") as PackedScene).instantiate()
	check(pickup.rider_visible and pickup.rider_pose == &"drive", "the pickup shows the driver at the wheel")
	pickup.free()


func test_player_has_a_vehicle_user_and_collides_with_vehicles() -> void:
	# Read as text: instancing the player needs the autoloads, which -s scripts cannot see.
	var text: String = FileAccess.get_file_as_string("res://player/player.tscn")
	check(text.contains("res://player/vehicle_user.gd"), "player scene has a VehicleUser")
	check(text.contains("collision_mask = 5"), "player collides with ground and the vehicle layer")
	check(InputMap.has_action("vehicle_enter_exit"), "F / Y action exists")


func test_snow_and_water_surfaces_behave() -> void:
	SURFACE.preload_all()
	var snow: Resource = SURFACE.lookup(&"snow")
	var water: Resource = SURFACE.lookup(&"water")
	check_eq(snow.id, &"snow", "snow surface loads")
	check(snow.grip < 0.4 and snow.grip > SURFACE.lookup(&"ice").grip, "snow grips less than dirt, more than ice")
	check_eq(water.id, &"water", "water surface loads")
	check(water.wheel_drag > 0.0, "water drags on the tyres")
	check_near(water.grip_at(1.0), water.grip, 0.01, "full grip in water at walking pace")
	check(water.grip_at(30.0) < water.grip * 0.4, "aquaplaning at 108 km/h")
	check_near(SURFACE.lookup(&"asphalt").grip_at(40.0), 1.0, 0.001, "dry ground: grip does not change with speed")


func test_tyre_marks_follow_load_width_surface_and_sliding() -> void:
	SURFACE.preload_all()
	var w := VehicleWheel.new()
	w.width = 0.3
	w.load = 4000.0
	var grass: Resource = SURFACE.lookup(&"grass")
	var asphalt: Resource = SURFACE.lookup(&"asphalt")
	var light: float = TyreMarks.strength(w, grass)
	check(light > 0.0, "a rolling tyre ruts grass")
	check_near(TyreMarks.strength(w, asphalt), 0.0, 0.001, "a rolling tyre leaves no mark on asphalt")
	w.load = 9000.0
	check(TyreMarks.strength(w, grass) > light, "a heavier vehicle ruts deeper")
	w.load = 4000.0
	w.width = 0.13
	check(TyreMarks.strength(w, grass) > light, "a narrower tyre ruts deeper at the same load")
	w.slide = 1.0
	check(TyreMarks.strength(w, asphalt) > 0.5, "a sliding tyre marks asphalt")
	check(TyreMarks.strength(w, SURFACE.lookup(&"mud")) > TyreMarks.strength(w, asphalt) * 0.9, "mud takes deep marks")
	check(SURFACE.lookup(&"mud").mark_life > asphalt.mark_life * 0.5 and grass.mark_life < asphalt.mark_life,
			"marks fade: grass springs back sooner than rubber wears off asphalt")
	w.free()


func test_bike_has_a_kickstand_and_tyre_widths() -> void:
	var bike: Node = (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate()
	check(bike.has_node("Body/Kickstand/Leg") and bike.has_node("Body/Kickstand/Foot"), "kickstand under Body")
	for child: Node in bike.get_children():
		if child is VehicleWheel:
			check_near(child.width, 0.13, 0.001, "%s tyre width" % child.name)
	bike.free()
	var pickup: Node = (load("res://vehicles/pickup/pickup.tscn") as PackedScene).instantiate()
	for child: Node in pickup.get_children():
		if child is VehicleWheel:
			check_near(child.width, 0.3, 0.001, "%s tyre width" % child.name)
	pickup.free()


func test_configs_have_driver_aids_and_brake_balance() -> void:
	for path: String in ["res://vehicles/pickup/pickup_config.tres", "res://vehicles/bike/bike_config.tres",
			"res://vehicles/offroader/offroader_config.tres"]:
		var c: Resource = load(path)
		check(c.rear_brake_share < 1.0 and c.rear_brake_share > 0.3, "%s: rear brakes weaker than the front" % path)
		check(c.traction_control > 0.8 and c.traction_control < 1.0, "%s: traction control on" % path)
		check(c.abs_limit >= 0.85, "%s: ABS uses most of the grip" % path)
		check(c.steer_grip_limit > 0.0, "%s: steering limited by the ground's grip" % path)
		check(c.yaw_assist > 0.0, "%s: stability control on" % path)
		check(c.brake_build_time > 0.05 and c.brake_build_time < 0.4, "%s: brakes build pressure quickly" % path)


func test_vehicles_have_rider_ik_markers_and_an_eye() -> void:
	for path: String in ["res://vehicles/bike/bike.tscn", "res://vehicles/pickup/pickup.tscn",
			"res://vehicles/offroader/offroader.tscn"]:
		var v: Node = (load(path) as PackedScene).instantiate()
		for m: String in ["IkHandL", "IkHandR", "IkElbowL", "IkElbowR", "IkFootL", "IkFootR", "IkKneeL", "IkKneeR"]:
			check(v.find_child(m, true, false) != null, "%s has marker %s" % [path, m])
		check(v.has_node("Body/PovCamera"), "%s has a first-person eye under Body" % path)
		var eye: Node3D = v.get_node("Body/PovCamera")
		var seat: Node3D = v.get_node("Body/Seat")
		check(eye.position.y > seat.position.y + 1.2, "%s eye sits at head height" % path)
		v.free()
	var bike: Node = (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate()
	check(bike.find_child("IkHandL", true, false).get_parent().name == &"Steer", "bike grips turn with the bars")
	check(bike.find_child("PegL", true, false) != null and bike.find_child("FootDownL", true, false) != null,
			"bike has a left peg and a foot-down spot")
	bike.free()


func test_pickup_cab_is_hollow_with_a_working_dashboard() -> void:
	var pickup: Node = (load("res://vehicles/pickup/pickup.tscn") as PackedScene).instantiate()
	check(pickup.find_child("SteeringWheel", true, false) != null, "steering wheel")
	check(pickup.find_child("IkHandL", true, false).get_parent().name == &"SteeringWheel", "hands ride on the wheel")
	check(pickup.find_child("Gauges", true, false) != null, "gauges on the dashboard")
	for m: String in ["PedalGas", "PedalBrake", "FootGas", "FootBrake", "SeatBase", "Dashboard"]:
		check(pickup.find_child(m, true, false) != null, "cab has %s" % m)
	check(pickup.find_child("Cab", true, false) == null, "the solid placeholder cab is gone")
	pickup.free()


func test_rider_ik_attaches_posture_limbs_hand_grips_and_a_head_hider() -> void:
	var bike: Node = (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate()
	var sk := Skeleton3D.new()
	for b: String in ["root", "upper_arm_l", "forearm_l", "hand_l", "upper_arm_r", "forearm_r", "hand_r",
			"thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r", "head_2"]:
		sk.add_bone(b)
	bike.get_node("Body/Seat").add_child(sk)
	var look := HeadLookModifier.new()
	look.name = HeadLookModifier.NODE_NAME
	sk.add_child(look)
	var ik: TwoBoneIK3D = RiderIK.attach(sk, bike)
	check(ik != null and ik.setting_count == 4, "a chain for each arm and leg")
	check(ik != null and not ik.mutable_bone_axes, "IK keeps the rest bone lengths (arms never stretch)")
	var posture := sk.get_node_or_null(NodePath(String(RiderIK.POSTURE_NAME))) as RiderPostureModifier
	check(posture != null and ik != null and posture.get_index() < ik.get_index(), "the body leans to the bars before the arm IK")
	var grip := sk.get_node_or_null(NodePath(String(RiderIK.GRIP_NAME))) as HandGripModifier
	check(grip != null and grip.hand_count() == 2, "both hands turn to hold the grips")
	check(grip != null and grip.get_index() > ik.get_index(), "hands turn after the arm IK")
	check(grip != null and grip.foot_count() == 2, "feet can turn flat/toes-down too (walking the bike)")
	check(look.get_index() == sk.get_child_count() - 1, "the head turn runs last, on the finished pose")
	var marker: Node3D = bike.find_child("IkHandL", true, false)
	var fingers: Vector3 = (bike.get_node("Body/Steer") as Node3D).basis * -marker.basis.z
	var thumb: Vector3 = (bike.get_node("Body/Steer") as Node3D).basis * marker.basis.x
	check(fingers.z < -0.5 and fingers.y < 0.0, "bike: fingers point forward and down over the bar")
	check(thumb.x > 0.9, "bike: left thumb points inward along the bar (palm down)")
	var hide := sk.get_node_or_null(NodePath(String(RiderIK.HEAD_HIDE_NAME))) as SkeletonModifier3D
	check(hide != null and not hide.active, "the head hider waits, off")
	RiderIK.set_head_hidden(bike, true)
	check(hide != null and hide.active, "first person hides the head")
	RiderIK.detach(sk)
	check(sk.get_node_or_null(NodePath(String(RiderIK.NODE_NAME))) == null
			and sk.get_node_or_null(NodePath(String(RiderIK.GRIP_NAME))) == null
			and sk.get_node_or_null(NodePath(String(RiderIK.POSTURE_NAME))) == null
			and sk.get_node_or_null(NodePath(String(RiderIK.HEAD_HIDE_NAME))) == null, "getting off removes them all")
	bike.free()


func test_camera_views_cycle_in_order_and_have_keys() -> void:
	# Read as text: the camera script uses the GameSettings autoload, which -s scripts cannot see.
	var text: String = FileAccess.get_file_as_string("res://vehicles/core/chase_camera.gd")
	check(text.contains("enum View { CHASE, INSIDE, RIGHT, LEFT, FRONT, CINEMATIC }"),
			"view ids unchanged (saves, --view); V steps through ChaseCamera.CYCLE")
	check(text.contains('["CHASE VIEW", "FIRST PERSON", "RIGHT SIDE", "LEFT SIDE",'), "view names match the order")
	check(text.contains("enum Shot { DRONE, PASS_BY, LOW_CHASE, CROSSING, WHEEL, OVERHEAD }"), "a mix of cinematic shots")
	check(text.contains("CYCLE[(i + 1) % CYCLE.size()]"), "the cycle wraps back to the chase view")
	check(InputMap.has_action("vehicle_camera"), "V / View action exists")
	check(InputMap.has_action("lab_switch_vehicle"), "lab vehicle switch action exists")
	var keys: Array[int] = []
	for e: InputEvent in InputMap.action_get_events("vehicle_camera"):
		if e is InputEventKey:
			keys.append((e as InputEventKey).physical_keycode)
	check(KEY_V in keys, "V cycles the camera")


func test_rider_posture_leans_towards_low_bars() -> void:
	# Shoulders 0.45 m above the waist pivot, arms 0.52 m: a far, low target needs more lean.
	var axis: Vector3 = Vector3.UP.cross(Vector3.FORWARD)
	var chest := Vector3(0, 0.2, 0)
	var s0 := Vector3(-0.18, 0.25, 0)
	var s1 := Vector3(0.18, 0.25, 0)
	var near0 := Vector3(-0.3, 0.1, -0.5)
	var near1 := Vector3(0.3, 0.1, -0.5)
	var upright: float = RiderPostureModifier._gap(0.0, axis, chest, 0.4, 0.0, s0, s1, near0, near1)
	var leaned: float = RiderPostureModifier._gap(deg_to_rad(30.0), axis, chest, 0.4, 0.0, s0, s1, near0, near1)
	check(leaned < upright, "leaning forward brings the shoulders nearer the bars")
	var low0 := near0 + Vector3(0, -0.2, -0.1)
	var low1 := near1 + Vector3(0, -0.2, -0.1)
	check(RiderPostureModifier._gap(deg_to_rad(30.0), axis, chest, 0.4, 0.0, s0, s1, low0, low1) > leaned,
			"lower, further bars are further away at the same lean (so the rider leans more)")


func test_rider_posture_goes_by_the_average_reach_when_the_bars_turn() -> void:
	# Bars turned: one grip 0.15 m further, the other 0.15 m nearer. The average reach barely
	# changes, so the lean needed by the average is close to the straight-bars one (only a
	# slight lean); the far arm alone would need much more.
	var axis: Vector3 = Vector3.UP.cross(Vector3.FORWARD)
	var chest := Vector3(0, 0.2, 0)
	var s0 := Vector3(-0.18, 0.25, 0)
	var s1 := Vector3(0.18, 0.25, 0)
	var lo: float = deg_to_rad(-15.0)
	var hi: float = deg_to_rad(55.0)
	var straight: float = RiderPostureModifier._solve(false, 0.48, lo, hi, axis, chest, 0.4, 0.0, s0, s1,
			Vector3(-0.3, 0.1, -0.5), Vector3(0.3, 0.1, -0.5))
	var turned_mean: float = RiderPostureModifier._solve(false, 0.48, lo, hi, axis, chest, 0.4, 0.0, s0, s1,
			Vector3(-0.3, 0.1, -0.65), Vector3(0.3, 0.1, -0.35))
	var turned_far: float = RiderPostureModifier._solve(true, 0.48, lo, hi, axis, chest, 0.4, 0.0, s0, s1,
			Vector3(-0.3, 0.1, -0.65), Vector3(0.3, 0.1, -0.35))
	check(absf(turned_mean - straight) < deg_to_rad(6.0), "turning the bars only leans a little")
	check(turned_far > turned_mean + deg_to_rad(5.0), "chasing the far grip would lean much more")


func test_bike_has_working_suspension_parts() -> void:
	var bike: Node = (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate()
	for n: String in ["Body/Steer/ForkSliderL", "Body/Steer/ForkSliderR", "Body/Steer/ForkLeft",
			"Body/Swingarm/ArmL", "Body/Swingarm/ArmR", "Body/ShockL/Rod", "Body/ShockR/Rod",
			"Body/ShockL/Coil0", "Body/ShockR/Body"]:
		check(bike.has_node(n), "bike has %s" % n)
	check(bike.walk_foot_out > 0.2 and bike.step_time > 0.1, "bike walks backwards with both feet")
	check(bike.config.max_reverse_kmh <= 4.0, "bike reverses at a walking pace")
	check(bike.rider_sway.x < 0.0 and bike.rider_sway.z > 0.0, "bike rider leans into turns and forward braking")
	bike.free()
	var pickup: Node = (load("res://vehicles/pickup/pickup.tscn") as PackedScene).instantiate()
	check(pickup.config.spring_frequency <= 1.4, "pickup rides soft (a truck's springs)")
	check(pickup.tyre_force_height < 0.2 and pickup.long_force_height < 0.3, "pickup rolls in turns and dives braking")
	check(pickup.rider_sway.x > 0.0, "the driver is pushed outwards in turns")
	pickup.free()


func test_surfaces_have_ride_roughness() -> void:
	SURFACE.preload_all()
	var asphalt: Resource = SURFACE.lookup(&"asphalt")
	var gravel: Resource = SURFACE.lookup(&"gravel")
	var sand: Resource = SURFACE.lookup(&"sand")
	check(gravel.roughness > asphalt.roughness * 4.0, "gravel is much bumpier than asphalt")
	check(sand.bump_length > gravel.bump_length, "sand rolls in longer waves than gravel's stones")
	var lo: float = 0.0
	var hi: float = 0.0
	for i: int in 200:
		var h: float = gravel.bump_at(Vector3(i * 0.137, 0.0, i * 0.291))
		lo = minf(lo, h)
		hi = maxf(hi, h)
	check(hi <= gravel.roughness + 0.0001 and lo >= -gravel.roughness - 0.0001, "bumps stay within the roughness")
	check(hi - lo > gravel.roughness, "bumps go both up and down")
	check_near(SURFACE.lookup(&"ice").bump_at(Vector3(3, 0, 7)), 0.0, 0.0001, "ice is smooth")


func test_each_axle_has_its_own_spring_compression_and_rebound() -> void:
	var c: Resource = CONFIG.new()
	c.spring_frequency = 1.8
	c.damping_ratio_bump = 0.4
	c.damping_ratio_rebound = 0.6
	check_near(c.axle_frequency(1), 1.8, 0.0001, "rear follows the front when unset")
	c.rear_spring_frequency = 2.1
	c.rear_damping_ratio_bump = 0.3
	c.rear_damping_ratio_rebound = 0.8
	check_near(c.axle_frequency(0), 1.8, 0.0001, "front keeps its spring")
	check_near(c.axle_frequency(1), 2.1, 0.0001, "rear has its own spring")
	check(c.spring_rate(100.0, 1) > c.spring_rate(100.0, 0), "stiffer rear spring rate")
	check_near(c.axle_bump(1), 0.3, 0.0001, "rear compression damping")
	check_near(c.axle_rebound(1), 0.8, 0.0001, "rear rebound damping")
	check(c.damping(100.0, c.axle_rebound(1), 1) > c.damping(100.0, c.axle_bump(1), 1), "rebound firmer than compression")
	for path: String in ["res://vehicles/bike/bike_config.tres", "res://vehicles/pickup/pickup_config.tres",
			"res://vehicles/offroader/offroader_config.tres"]:
		var cfg: Resource = load(path)
		check(cfg.rear_spring_frequency > 0.0, "%s sets its rear suspension" % path)
		check(cfg.axle_rebound(1) > cfg.axle_bump(1), "%s: rear rebound firmer than compression" % path)


func test_head_look_angles_and_limits() -> void:
	var left: Vector2 = HeadLookModifier.angles_to(Vector3(-1.0, 0.0, -1.0))
	check_near(rad_to_deg(left.x), 45.0, 0.01, "a point ahead-left is +45 deg yaw")
	check_near(rad_to_deg(left.y), 0.0, 0.01, "level")
	var up: Vector2 = HeadLookModifier.angles_to(Vector3(0.0, 1.0, -1.0))
	check_near(rad_to_deg(up.y), 45.0, 0.01, "a point ahead and up is +45 deg pitch")
	var behind: Vector2 = HeadLookModifier.clamp_turn(HeadLookModifier.angles_to(Vector3(0.5, 0.0, 1.0)),
			deg_to_rad(70.0), deg_to_rad(35.0))
	check_near(rad_to_deg(behind.x), -70.0, 0.01, "behind the right shoulder stops at the limit")
	var text: String = FileAccess.get_file_as_string("res://player/player.gd")
	check(text.contains("func look_at_point(") and text.contains("func look_turn(") and text.contains("func look_ahead("),
			"the player offers look_at_point, look_turn and look_ahead")


func test_wheel_spray_kinds_and_rates() -> void:
	check_eq(WheelSpray.kind_for(&"sand"), WheelSpray.Kind.DUST, "sand: dust")
	check_eq(WheelSpray.kind_for(&"snow"), WheelSpray.Kind.DUST, "snow: powder")
	check_eq(WheelSpray.kind_for(&"mud"), WheelSpray.Kind.MUD, "mud: clumps")
	check_eq(WheelSpray.kind_for(&"grass"), WheelSpray.Kind.GRASS, "grass: bits")
	check_eq(WheelSpray.kind_for(&"water"), WheelSpray.Kind.SPLASH, "water: splash")
	check_eq(WheelSpray.kind_for(&"asphalt"), -1, "asphalt: nothing")
	check_near(WheelSpray.rate_for(0.5, 0.0), 0.0, 0.0001, "nothing at a crawl")
	check(WheelSpray.rate_for(5.0, 0.0) > 0.3, "some at 18 km/h")
	check_near(WheelSpray.rate_for(20.0, 0.0), 1.0, 0.0001, "full rate at speed")
	var base: String = FileAccess.get_file_as_string("res://vehicles/core/vehicle_base.gd")
	check(base.contains("var wheel_spray: bool = false"), "wheel spray off by default until it is warmed up at load (D-52)")
	check_near(WheelSpray.rate_for(0.0, 0.8), 0.8, 0.0001, "a spinning tyre throws it up standing still")


func test_vehicles_are_weighted() -> void:
	for path: String in ["res://vehicles/bike/bike_config.tres", "res://vehicles/pickup/pickup_config.tres",
			"res://vehicles/offroader/offroader_config.tres"]:
		var cfg: Resource = load(path)
		check(cfg.gravity_scale > 1.2 and cfg.gravity_scale < 2.0, "%s is heavier than plain gravity" % path)
	var text: String = FileAccess.get_file_as_string("res://vehicles/core/vehicle_base.gd")
	check(text.contains("_corner_mass * config.gravity_scale"), "springs carry the heavier weight (same sag)")
	check(text.contains("steer_ground_share * gravity_strength / v2"), "the steering aid uses the vehicle's own weight and the ground's bumps")


func test_arcade_handling() -> void:
	# Keys reach full lock fast and come back faster (no lazy return through centre).
	var x: float = 0.0
	for i: int in 10:
		x = PlayerVehicleInput.ease_key(x, 1.0, 1.0 / 60.0)
	check(is_equal_approx(x, 1.0), "full lock from the keys within 10 frames")
	var back: float = PlayerVehicleInput.ease_key(1.0, -1.0, 0.05)
	var into: float = PlayerVehicleInput.ease_key(0.0, 1.0, 0.05)
	check(1.0 - back > into, "swapping direction is quicker than turning in")
	for path: String in ["res://vehicles/bike/bike_config.tres", "res://vehicles/pickup/pickup_config.tres",
			"res://vehicles/offroader/offroader_config.tres"]:
		var c: VehicleConfig = load(path)
		check(c.turn_assist > 0.0 and c.steer_speed_deg >= 300.0, "%s: quick hands and turn-in assist" % path)
		check(c.peak_slip_deg() > 5.0 and c.peak_slip_deg() < 10.0, "%s: tyre peak found on the curve (%.1f)" % [path, c.peak_slip_deg()])
	var text: String = FileAccess.get_file_as_string("res://vehicles/core/vehicle_base.gd")
	check(text.contains("config.peak_slip_deg()"), "turn assist fades out as the rear tyres reach their peak")


func test_motion_blur() -> void:
	check_near(MotionBlurEffect.strength_for_speed(30.0, 50.0, 140.0), 0.0, 0.0001, "no blur in town")
	check_near(MotionBlurEffect.strength_for_speed(200.0, 50.0, 140.0), 1.0, 0.0001, "full blur flat out")
	var mid: float = MotionBlurEffect.strength_for_speed(95.0, 50.0, 140.0)
	check(mid > 0.3 and mid < 0.7, "blur fades in with speed (%.2f at 95 km/h)" % mid)
	var fx := MotionBlurEffect.new()
	check(not fx.enabled and fx.needs_motion_vectors, "off until driven, reads the velocity buffer")
	check(fx.effect_callback_type == CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT, "before tonemapping")
	for path: String in ["res://core/rendering/motion_blur.glsl", "res://core/rendering/motion_blur_copy.glsl"]:
		var file: RDShaderFile = load(path)
		check(file != null and file.get_spirv().compile_error_compute == "", "%s compiles" % path)
	var cam: String = FileAccess.get_file_as_string("res://vehicles/core/chase_camera.gd")
	check(cam.contains("_blur.enabled = false") and cam.contains('_settings.get(&"motion_blur")'), "chase camera drives it; off when inactive and with the setting off")


func test_test_grounds_layout() -> void:
	var l := ValleyLayout.new()
	check_eq(ValleyLayout.test_surface(ValleyLayout.FORD_X, ValleyLayout.FORD_Z), &"water", "the ford is water")
	check_eq(ValleyLayout.test_surface(ValleyLayout.FORD_X, ValleyLayout.FORD_Z - 12.0), &"gravel", "its lane is gravel")
	check_eq(ValleyLayout.test_surface(12.0, 100.0), &"dirt", "the pad is dirt")
	check_eq(ValleyLayout.test_surface(200.0, 0.0), &"", "elsewhere: the terrain decides")
	check_near(ValleyLayout.ford_depth(ValleyLayout.FORD_X, ValleyLayout.FORD_Z), ValleyLayout.FORD_DEPTH, 0.001, "ford bed depth")
	check_near(ValleyLayout.ford_depth(12.0, 100.0), 0.0, 0.0001, "no dip outside the ford")
	check_near(l.height(10.0, 95.0), l.test_height, 0.001, "the pad is flat (west)")
	check_near(l.height(44.0, 140.0), l.test_height, 0.001, "the pad is flat (east)")
	check(l.is_kept_clear(20.0, 120.0, 0.0), "no trees or rocks scattered on the pad")


func test_camera_ground_passes_through_without_terrain() -> void:
	var ground := CameraGround.new(null)
	check_vec_near(ground.lift(Vector3(1.0, -5.0, 2.0), 0.4), Vector3(1.0, -5.0, 2.0), 0.0001, "no terrain: unchanged")
	check_near(ground.clear_length(Vector3.ZERO, Vector3.BACK, 4.5, 0.4), 4.5, 0.0001, "no terrain: full arm")


func test_vehicle_lamps_wired() -> void:
	for path: String in ["res://vehicles/bike/bike.tscn", "res://vehicles/pickup/pickup.tscn",
			"res://vehicles/offroader/offroader.tscn"]:
		var v: VehicleBase = (load(path) as PackedScene).instantiate()
		var l := VehicleLights.new()
		v.add_child(l)
		l._ready()
		check(l._heads.size() >= 1 and l._tails.size() >= 1, "%s: head and tail lamps found" % path)
		check(l._ind_left.size() == 2 and l._ind_right.size() == 2, "%s: four indicators" % path)
		check(l._beams.size() == l._heads.size() and not l._beams[0].visible, "%s: a beam per headlight, off at start" % path)
		for b: SpotLight3D in l._beams:
			var lamp := b.get_parent() as MeshInstance3D
			check(lamp in l._heads, "%s: the beam comes from a headlight" % path)
			var at: Transform3D = l._xform_in_vehicle(b)
			var aim: Vector3 = -at.basis.z  # low_pitch_deg down, side lamps toed out
			var toe: float = signf(snappedf(at.origin.x, 0.01)) * sin(deg_to_rad(l.beam_toe_deg))
			check(absf(aim.y - sin(deg_to_rad(l.low_pitch_deg))) < 0.01 and absf(aim.x - toe) < 0.01 and aim.z < -0.99,
					"%s: beam ahead (side lamps a little outwards) whatever the lamp's tilt" % path)
			check(b.position.z < lamp.mesh.get_aabb().position.z + 0.001, "%s: beam starts at the lamp's front face" % path)
		check(l._tails[0].material_override == VehicleLights.TAIL, "%s: tail lamps always lit" % path)
		l.cycle_beam()
		check(l.beam == VehicleLights.Beam.LOW and l._beams[0].visible, "%s: L turns the headlights on" % path)
		var low_range: float = l._beams[0].spot_range
		l.cycle_beam()
		check(l.beam == VehicleLights.Beam.HIGH and l._beams[0].spot_range > low_range * 1.5 and l._beams[0].spot_attenuation < l.low_attenuation,
				"%s: L again: high beam throws further" % path)
		l.cycle_beam()
		check(l.beam == VehicleLights.Beam.OFF and not l._beams[0].visible, "%s: L a third time: off" % path)
		l.braking = true
		l._apply(false)
		check(l._tails[0].material_override == VehicleLights.TAIL_BRAKE, "%s: brake lamps brighten" % path)
		l.toggle_indicator(VehicleLights.Indicate.LEFT)
		l.flash_on = true
		l._apply(false)
		check(l._ind_left[0].material_override == VehicleLights.IND_ON and l._ind_right[0].material_override == VehicleLights.IND_OFF,
				"%s: left indicator flashes the left side only" % path)
		var lock: float = deg_to_rad(v.config.max_steer_deg)
		v.steer_angle = lock * 0.6  # + = left
		l._self_cancel()
		v.steer_angle = 0.0
		l._self_cancel()
		check(l.indicate == VehicleLights.Indicate.NONE, "%s: indicator cancels itself after the turn" % path)
		l.toggle_hazard()
		check(l.lit_indicators() == Vector2i(1, 1), "%s: hazards flash both sides" % path)
		l.flash_on = false
		check(l.lit_indicators() == Vector2i.ZERO, "%s: and go dark between flashes" % path)
		v.free()
	var pickup: VehicleBase = (load("res://vehicles/pickup/pickup.tscn") as PackedScene).instantiate()
	var pl := VehicleLights.new()
	pickup.add_child(pl)
	pl._ready()
	check(pl._beams.size() == 2
			and absf(pl._beams[0].get_parent().position.x + pl._beams[1].get_parent().position.x) < 0.01
			and absf(pl._beams[0].get_parent().position.x) > 0.4, "pickup: two beams, one from each headlight")
	pickup.free()
	var bike: Node = (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate()
	var head: Node = bike.get_node_or_null(^"Body/Steer/Headlight")
	check(head != null and bike.get_node_or_null(^"Body/Steer/IndicatorFL") != null, "bike: headlight (so its beam) and front indicators turn with the bars")
	bike.free()


class _FakeSky:
	extends Node
	var dark: float = 0.0

	func darkness() -> float:
		return dark


func test_headlights_follow_the_dark() -> void:
	var v: VehicleBase = (load("res://vehicles/pickup/pickup.tscn") as PackedScene).instantiate()
	var l := VehicleLights.new()
	v.add_child(l)
	l._ready()
	var sky := _FakeSky.new()
	l._tod = sky
	v.occupied = true
	l._physics_process(0.016)
	check(l.beam == VehicleLights.Beam.OFF, "getting on by day: headlights stay off (L by hand)")
	sky.dark = 1.0
	l._physics_process(0.6)
	check(l.beam == VehicleLights.Beam.LOW, "driving into the night: headlights come on by themselves")
	sky.dark = 0.0
	l._physics_process(0.6)
	check(l.beam == VehicleLights.Beam.OFF, "and go off again at daybreak")
	l.cycle_beam()
	sky.dark = 1.0
	l._physics_process(0.6)
	sky.dark = 0.0
	l._physics_process(0.6)
	check(l.beam == VehicleLights.Beam.LOW, "set by hand: daybreak leaves them on")
	l.toggle_indicator(VehicleLights.Indicate.RIGHT)
	l.toggle_hazard()
	v.occupied = false
	l._physics_process(0.016)
	check(l.beam == VehicleLights.Beam.OFF and l.indicate == VehicleLights.Indicate.NONE, "getting off: headlights and indicators off")
	check(l.hazard, "parking lights stay on when asked for")
	check(l._tails[0].material_override == VehicleLights.TAIL, "tail lamps still lit when parked")
	sky.dark = 1.0
	v.occupied = true
	l._physics_process(0.016)
	check(l.beam == VehicleLights.Beam.LOW and l._beams[0].visible and l._beams[1].visible, "getting on at night: both headlights on")
	sky.dark = 0.4
	l._physics_process(0.6)
	check(l.beam == VehicleLights.Beam.LOW, "dusk wavering does not flick them off and on")
	v.free()
	sky.free()


func test_camera_swing_starts_at_once() -> void:
	check_near(ChaseCamera.ring_ease(0.0), 0.0, 0.0001, "swing starts at the current view")
	check_near(ChaseCamera.ring_ease(1.0), 1.0, 0.0001, "and ends on the new one")
	check(ChaseCamera.ring_ease(0.1) > 0.25, "it moves straight away (no slow start that reads as a pause)")


func test_camera_ring_views() -> void:
	check(ChaseCamera.CYCLE == [ChaseCamera.View.CHASE, ChaseCamera.View.RIGHT, ChaseCamera.View.FRONT,
			ChaseCamera.View.LEFT, ChaseCamera.View.INSIDE, ChaseCamera.View.CINEMATIC], "V goes chase, right, front, left, first person, cinematic")
	check_near(ChaseCamera.ring_turn(0.0, ChaseCamera.ring_angle(ChaseCamera.View.RIGHT)), PI * 0.5, 0.001, "chase to right: a quarter turn clockwise")
	check_near(ChaseCamera.ring_turn(PI, ChaseCamera.ring_angle(ChaseCamera.View.LEFT)), PI * 0.5, 0.001, "front to left: clockwise")
	check_near(ChaseCamera.ring_turn(0.0, PI), PI, 0.001, "chase to front (reversing): a half turn")
	check(not ChaseCamera.is_ring_view(ChaseCamera.View.INSIDE) and not ChaseCamera.is_ring_view(ChaseCamera.View.CINEMATIC),
			"first person and cinematic cut, no swing")
	var cam: String = FileAccess.get_file_as_string("res://vehicles/core/chase_camera.gd")
	check(cam.contains("gearbox.gear < 0 and v.speed_forward < -0.3"), "reversing turns the camera to the front view")


func test_rocks_collide_with_their_own_shape() -> void:
	var scatter: String = FileAccess.get_file_as_string("res://world/regions/valley/valley_scatter.gd")
	check(scatter.contains("create_convex_shape") and not scatter.contains("box.size = aabb.size * s * 0.85"),
			"rocks use their convex hull, not a box round them")
	var user: String = FileAccess.get_file_as_string("res://player/vehicle_user.gd")
	check(not user.contains("look_at_point(nearby"), "on foot the head no longer locks onto nearby vehicles")


func test_tuning_save_and_reload_give_identical_values() -> void:
	var cfg := (load("res://vehicles/bike/bike_config.tres") as VehicleConfig).duplicate(true) as VehicleConfig
	cfg.spring_frequency = 2.345
	cfg.center_of_mass = Vector3(0.01, 0.66, -0.03)
	cfg.gear_ratios = PackedFloat32Array([3.1, 2.0, 1.4])
	cfg.traction_control = 0.37
	var path: String = "user://test_tuning/round_trip.tres"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	check_eq(ResourceSaver.save(cfg, path), OK, "saves")
	var back := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as VehicleConfig
	check(back != null, "loads back")
	if back:
		check_eq(TuningPanel.as_text(back).replace("# " + back.resource_path + "\n", ""),
				TuningPanel.as_text(cfg).replace("# " + cfg.resource_path + "\n", ""), "every field reloads identically")
		check(back.lateral_curve != null and back.lateral_curve.point_count == cfg.lateral_curve.point_count, "curves survive")
		var live := (load("res://vehicles/bike/bike_config.tres") as VehicleConfig).duplicate(true) as VehicleConfig
		TuningPanel.copy_fields(back, live)
		check_near(live.spring_frequency, 2.345, 0.00001, "RELOAD copies the saved values into the live config")
		check_eq(live.gear_ratios.size(), 3, "gear ratios too")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var names: Array = TuningPanel.fields(cfg).map(func(p: Dictionary) -> String: return str(p["name"]))
	check(names.size() >= 55 and names.has("mass") and names.has("rear_damping_ratio_rebound") and names.has("turn_assist")
			and names.has("kickstand_lean_deg") and names.has("gear_ratios"), "the panel lists every number of the config")
	check(not names.has("lateral_curve"), "curves stay in the inspector")


func test_tuning_changes_apply_live() -> void:
	var v := VehicleBase.new()
	v.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM  # as _ready sets it
	v.config = (load("res://vehicles/pickup/pickup_config.tres") as VehicleConfig).duplicate(true) as VehicleConfig
	var w := VehicleWheel.new()
	v.add_child(w)
	v.wheels.append(w)
	v.gearbox = Gearbox.new(v.config.gear_ratios, v.config.final_drive)
	v.apply_config()
	var k0: float = w.spring_k
	var m0: float = v.config.mass
	v.config.spring_frequency *= 2.0
	v.config.mass = 2000.0
	v.config.final_drive = 4.1
	v.config.gear_ratios = PackedFloat32Array([3.0, 1.8])
	v.gearbox.gear = 4
	v.apply_config()
	check_near(w.spring_k / k0, 4.0 * 2000.0 / m0, 0.0001, "springs follow frequency and mass at once")
	check_near(v.mass, 2000.0, 0.001, "mass follows")
	check_near(v.gearbox.final_drive, 4.1, 0.0001, "final drive follows")
	check_eq(v.gearbox.top_gear(), 2, "gear ratios follow")
	check(v.gearbox.gear <= 2, "the current gear stays a real one")
	v.free()


func test_tuning_slider_ranges() -> void:
	check_vec_near(TuningPanel.slider_range(0.4, PROPERTY_HINT_RANGE, "0.05,1.5", false), Vector3(0.05, 1.5, 0.001), 0.000001, "export range used as given")
	var r: Vector3 = TuningPanel.slider_range(285.0, PROPERTY_HINT_NONE, "", false)
	check(r.x == 0.0 and r.y == 855.0, "plain values get 0 .. 3x")
	check_near(r.z, 0.1, 0.000001, "a round step")
	for v: float in [285.0, 160.0, 1.0, 0.36, 1.9, 9000.0, 0.012]:
		var rr: Vector3 = TuningPanel.slider_range(v, PROPERTY_HINT_NONE, "", false)
		check_near(snappedf(v - rr.x, rr.z) + rr.x, v, rr.z * 0.01, "%s stays exact on its slider" % v)
	check_eq(TuningPanel.slider_range(-0.25, PROPERTY_HINT_NONE, "", false).x, -1.0, "negative values can go both ways")
	check_eq(TuningPanel.slider_range(5.0, PROPERTY_HINT_NONE, "", true).z, 1.0, "integers step by one")


func test_audio_band_crossfade_is_smooth() -> void:
	var rpms := PackedFloat32Array([850.0, 1600.0, 2700.0, 4000.0, 5800.0])
	var w := PackedFloat32Array()
	w.resize(rpms.size())
	var prev := PackedFloat32Array()
	prev.resize(rpms.size())
	var worst_power: float = 0.0
	var worst_step: float = 0.0
	var rpm: float = 600.0
	while rpm < 6500.0:
		AudioSet.band_weights(rpm, rpms, w)
		var power: float = 0.0
		for i: int in w.size():
			power += w[i] * w[i]
			if rpm > 600.0:
				worst_step = maxf(worst_step, absf(w[i] - prev[i]))
			prev[i] = w[i]
		worst_power = maxf(worst_power, absf(power - 1.0))
		rpm *= 1.005  # 0.5% steps
	check(worst_power < 0.0001, "equal power everywhere (off by %.6f)" % worst_power)
	check(worst_step < 0.03, "no band weight jumps between nearby rpm (%.3f)" % worst_step)
	AudioSet.band_weights(2700.0, rpms, w)
	check_near(w[2], 1.0, 0.0001, "at a band's own rpm only that band plays")
	AudioSet.band_weights(sqrt(1600.0 * 2700.0), rpms, w)
	check_near(w[1], w[2], 0.0001, "half way (in log rpm) both bands share")
	check(w[0] == 0.0 and w[3] == 0.0, "bands further away are silent")
	AudioSet.band_weights(9000.0, rpms, w)
	check_near(w[4], 1.0, 0.0001, "past the top band it holds the top band")


func test_audio_sets_complete() -> void:
	for path: String in ["res://vehicles/bike/bike_config.tres", "res://vehicles/pickup/pickup_config.tres"]:
		var cfg := load(path) as VehicleConfig
		var s: AudioSet = cfg.audio_set
		check(s != null, "%s has an audio set" % path)
		if s == null:
			continue
		var n: int = s.engine_rpm.size()
		check(n >= 3 and s.engine_on_load.size() == n and s.engine_off_load.size() == n, "%s: a loop per band and layer" % path)
		for i: int in n:
			if i > 0:
				check(s.engine_rpm[i] > s.engine_rpm[i - 1], "%s: bands rise" % path)
			for st: AudioStream in [s.engine_on_load[i], s.engine_off_load[i]]:
				var ogg := st as AudioStreamOggVorbis
				check(ogg != null and ogg.loop, "%s: engine band %d loops" % [path, i])
				if ogg:
					check(absf(ogg.get_length() - 2.0) < 0.1, "%s: engine loop about 2 s (%.2f)" % [path, ogg.get_length()])
		check(absf(s.engine_rpm[0] - cfg.idle_rpm) / cfg.idle_rpm < 0.05, "%s: lowest band at idle" % path)
		check(s.engine_rpm[n - 1] >= cfg.redline_rpm * 0.9, "%s: top band near the redline" % path)
		for st: AudioStream in [s.air_rush, s.tyre_squeal, s.tyre_scrub, s.horn]:
			check(st is AudioStreamOggVorbis and (st as AudioStreamOggVorbis).loop, "%s: road loops and horn loop" % path)
		for st: AudioStream in [s.engine_start, s.gear_shift, s.bottom_out, s.impact_light, s.impact_heavy]:
			check(st is AudioStreamOggVorbis and not (st as AudioStreamOggVorbis).loop, "%s: one-shots do not loop" % path)
	var asphalt := load("res://shared/physics/surfaces/asphalt.tres") as SurfaceType
	var gravel := load("res://shared/physics/surfaces/gravel.tres") as SurfaceType
	check(asphalt.squeal > 0.9 and asphalt.scrub == 0.0, "asphalt squeals")
	check(gravel.scrub > 0.9 and gravel.squeal == 0.0, "gravel scrubs")


func test_roadster_model_on_the_hero_rig() -> void:
	var r := (load("res://vehicles/roadster/roadster.tscn") as PackedScene).instantiate() as Motorbike
	var hero := (load("res://vehicles/bike/bike.tscn") as PackedScene).instantiate() as Motorbike
	check(r != null, "the roadster is a Motorbike")
	if r == null:
		return
	check(r.config.resource_path == "res://vehicles/roadster/roadster_config.tres", "its own tuning file")
	check(r.config.audio_set != null, "it has sounds")
	for lamp: String in ["Body/Steer/Headlight", "Body/Steer/IndicatorFL", "Body/Steer/IndicatorFR",
			"Body/Tail", "Body/IndicatorRL", "Body/IndicatorRR"]:
		var m := r.get_node_or_null(lamp) as MeshInstance3D
		check(m != null and m.mesh != null, "lamp %s" % lamp)
	# The rider's points are the hero bike's, so the rider fits the same way.
	for marker: String in ["Body/Seat", "Body/Steer/IkHandL", "Body/Steer/IkHandR", "Body/PegL", "Body/PegR",
			"Body/IkFootR", "IkFootL", "WheelFront", "WheelRear", "Body/Steer", "Body/Swingarm"]:
		check_vec_near((r.get_node(marker) as Node3D).position, (hero.get_node(marker) as Node3D).position, 0.0001,
				"%s where the hero bike has it" % marker)
	var model_tris: int = 0
	for path: String in ["Body/Model", "Body/Steer/Model", "Body/Steer/ForkSliderL", "Body/Steer/ForkSliderR",
			"WheelFront/Visual/Model", "WheelRear/Visual/Model", "Body/Swingarm/Model", "Body/Steer/Headlight",
			"Body/Steer/IndicatorFL", "Body/Steer/IndicatorFR", "Body/Tail", "Body/IndicatorRL", "Body/IndicatorRR"]:
		var mesh: Mesh = (r.get_node(path) as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			model_tris += idx.size() / 3 if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	check(model_tris > 3000 and model_tris <= 6000, "model within the 6k motorbike budget (%d)" % model_tris)
	check(not (r.get_node("Body/Swingarm/ArmL") as Node3D).visible, "the rig's box arms are hidden")
	var casters: int = 0
	for n: Node in r.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casters += 1
			check((n as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
					"%s: only the stand-ins cast shadows" % n.name)
	check(casters == 2, "two shadow stand-ins (body, steering): %d" % casters)
	check(hero.get_node_or_null("Body/Model") == null, "the hero bike keeps its own model")
	r.free()
	hero.free()


func test_offroader_model_on_the_pickup_rig() -> void:
	var o := (load("res://vehicles/offroader/offroader.tscn") as PackedScene).instantiate() as VehicleBase
	check(o != null and not o is Motorbike, "the off-roader is a four-wheeled vehicle")
	if o == null:
		return
	check(o.config.resource_path == "res://vehicles/offroader/offroader_config.tres", "its own tuning file")
	check(o.config.audio_set != null, "it has sounds")
	check(o.rider_visible and o.rider_pose == &"drive", "the driver shows at the wheel")
	var wheels: int = 0
	var driven: int = 0
	var steered: int = 0
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
	for child: Node in o.get_children():
		var w := child as VehicleWheel
		if w == null:
			continue
		wheels += 1
		driven += 1 if w.drive else 0
		steered += 1 if w.steer else 0
		check(w.get_node_or_null("Visual/Model") != null and w.get_node_or_null("Visual/WheelRR") == null,
				"%s carries the wheel model, not the pickup's cylinder" % w.name)
		# Mounted so the wheel's centre sits at the tyre's radius once the spring has settled.
		var sag: float = g / pow(TAU * o.config.axle_frequency(w.axle), 2.0)
		check_near(w.position.y, o.config.wheel_radius + o.config.rest_length - sag, 0.001, "%s at its rest height" % w.name)
	check_eq(wheels, 4, "four wheels")
	check_eq(driven, 4, "four-wheel drive")
	check_eq(steered, 2, "front-wheel steering")
	var model_tris: int = 0
	for path: String in ["Body/Model", "WheelFL/Visual/Model", "WheelFR/Visual/Model", "WheelRL/Visual/Model",
			"WheelRR/Visual/Model", "Body/HeadlightL", "Body/HeadlightR", "Body/IndicatorFL", "Body/IndicatorFR",
			"Body/TailL", "Body/TailR", "Body/IndicatorRL", "Body/IndicatorRR"]:
		var mi := o.get_node_or_null(path) as MeshInstance3D
		check(mi != null and mi.mesh != null, "%s has its mesh" % path)
		if mi == null or mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			model_tris += idx.size() / 3 if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	check(model_tris > 5000 and model_tris <= 8000, "model within the 8k car budget (%d)" % model_tris)
	# The cab is open: the pickup's boxes are gone, its controls stay and work.
	for gone: String in ["Body/Hood", "Body/Roof", "Body/SeatBase", "Body/Dashboard", "Body/BedFloor"]:
		check(o.get_node_or_null(gone) == null, "the pickup's %s is gone" % gone)
	check(o.find_child("IkHandL", true, false).get_parent().name == &"SteeringWheel", "hands ride on the wheel")
	for m: String in ["Body/Gauges/Speedo/Needle", "Body/Gauges/Tacho/Needle", "Body/PedalGas", "Body/PedalBrake",
			"Body/FootGas", "Body/FootBrake"]:
		check(o.has_node(m), "cab has %s" % m)
	var seat: Node3D = o.get_node("Body/Seat")
	var wheel: Node3D = o.get_node("Body/SteeringWheel")
	check(wheel.position.z < seat.position.z and wheel.position.y > seat.position.y + 1.0, "the wheel is ahead of the seat, at chest height")
	for m: String in ["Body/SteeringWheel/Rim", "Body/Gauges", "Body/PedalGas"]:
		var mi := o.get_node(m) as MeshInstance3D
		check(mi.visibility_range_end > 5.0 and mi.visibility_range_end < 30.0, "%s is drawn only near the camera" % m)
	var casters: int = 0
	for n: Node in o.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casters += 1
			check((n as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,
					"%s: only the stand-in casts a shadow" % n.name)
	check(casters == 1, "one shadow stand-in: %d" % casters)
	var pickup: Node = (load("res://vehicles/pickup/pickup.tscn") as PackedScene).instantiate()
	check(pickup.get_node_or_null("Body/Model") == null and pickup.has_node("Body/Hood"), "the pickup keeps its own model")
	pickup.free()
	o.free()
