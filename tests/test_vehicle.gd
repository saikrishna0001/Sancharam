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
	for path: String in ["res://vehicles/bike/bike.tscn", "res://vehicles/pickup/pickup.tscn"]:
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
	check(not pickup.rider_visible, "the pickup hides the driver inside the cab")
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
	for path: String in ["res://vehicles/pickup/pickup_config.tres", "res://vehicles/bike/bike_config.tres"]:
		var c: Resource = load(path)
		check(c.rear_brake_share < 1.0 and c.rear_brake_share > 0.3, "%s: rear brakes weaker than the front" % path)
		check(c.traction_control > 0.8 and c.traction_control < 1.0, "%s: traction control on" % path)
		check(c.abs_limit >= 0.85, "%s: ABS uses most of the grip" % path)
		check(c.steer_grip_limit > 0.0, "%s: steering limited by the ground's grip" % path)
		check(c.yaw_assist > 0.0, "%s: stability control on" % path)
		check(c.brake_build_time > 0.05 and c.brake_build_time < 0.4, "%s: brakes build pressure quickly" % path)
