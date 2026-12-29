extends Node3D
## Root script for playable scenes (main world, walk test arena).
## Places the player on the ground at start. F12 saves a screenshot.
## Command line (after `--`):
##   --shot=<png> [--yaw=<deg> --pitch=<deg> --distance=<m>]  third-person screenshot, then quit
##   --bench=<seconds>      bot walks in a circle; prints a BENCH line, then quits
##   --walk-test            scripted bot walk (walk, run, circle, jumps, interact); prints a
##                          WALKTEST line with states, footsteps and camera smoothness, then quits
##   --max-fps=<n>          cap the frame rate (e.g. 60 or 144) to test smoothness at that rate
##   --spawn=<x>,<z>        start position (placed on the ground)
##   --climb-test           bot runs straight ahead (camera yaw, default -Z) for 6 s; prints height
##                          gained and distance travelled (also used as a collision check)
##   --ride-test [--shots=<dir>]  walks up to each vehicle, gets on (as F does), rides a short
##                          scripted route, gets off; prints RIDETEST lines (and screenshots)
##   --course-test [--shots=<dir>]  rides each vehicle down every lane of the test grounds
##                          (rough, rocky, water, snow, sand, mud); prints COURSETEST lines
##   --time=<hours>         set the clock (e.g. 18.4); --preset=<dawn|noon|golden_hour|night>
##                          jumps to a preset. Automated runs freeze the clock; --time-run keeps it going
##   --lights=<low|high>    every vehicle's headlights on (shots); --indicate=<left|right|hazard>
##                          flashes them; --brake-lights holds every brake lamp on

const SHOT_WARMUP_FRAMES: int = 20

@export var spawn_ray_height: float = 60.0

@onready var _player: Player = %Player


func _ready() -> void:
	var args: Dictionary = DevTools.parse_user_args()
	var automated: bool = args.has("shot") or args.has("bench") or args.has("walk-test") or args.has("climb-test") \
			or args.has("ride-test") or args.has("course-test")
	if automated:
		# Watchdog: an automated run must never hang (e.g. after a script error).
		var limit: float = 340.0 if args.has("course-test") else (220.0 if args.has("ride-test") else 60.0)
		get_tree().create_timer(limit, true, false, true).timeout.connect(func() -> void:
			push_error("Automated run timed out after %.0f s" % limit)
			get_tree().quit(1))
	if args.has("max-fps"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = int(args["max-fps"])
	var tod: TimeOfDay = get_tree().get_first_node_in_group(&"time_of_day") as TimeOfDay
	if tod:
		if automated and not args.has("time-run"):
			tod.running = false
		if args.has("time"):
			tod.time_hours = float(args["time"])
		if args.has("preset") and not tod.go_to_preset(StringName(str(args["preset"])), 0.0):
			push_error("--preset: unknown preset '%s'" % args["preset"])
	if args.has("spawn"):
		var xz: PackedFloat64Array = str(args["spawn"]).split_floats(",")
		if xz.size() == 2:
			_player.global_position = Vector3(xz[0], 0.0, xz[1])
		else:
			push_error("--spawn expects <x>,<z>, got '%s'" % args["spawn"])
	await get_tree().physics_frame
	_place_on_ground(_player)
	# Parked vehicles: onto the ground, held still until the terrain collision exists.
	for v: VehicleBase in VehicleBase.all:
		v.hold(0.6)
		_place_on_ground(v)
		_apply_light_args(v, args)
	var cam: PlayerCamera = _player.get_node("CameraRig") as PlayerCamera
	if automated:
		cam.disable_input()
	if args.has("distance"):
		cam.distance = float(args["distance"])
	if args.has("yaw") or args.has("pitch"):
		cam.set_view(float(args.get("yaw", "0")), float(args.get("pitch", "-12")))
	cam.snap_to_target()
	if args.has("shot"):
		_shot_and_quit(str(args["shot"]))
	elif args.has("bench"):
		_bench_and_quit(float(args["bench"]))
	elif args.has("walk-test"):
		_walk_test_and_quit()
	elif args.has("climb-test"):
		_climb_test_and_quit()
	elif args.has("ride-test"):
		_ride_test_and_quit(str(args.get("shots", "")))
	elif args.has("course-test"):
		_course_test_and_quit(str(args.get("shots", "")))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("save_screenshot"):
		DevTools.save_viewport(get_viewport(), "user://screenshots/play_%s.png" % DevTools.timestamp())


## --lights, --indicate and --brake-lights (screenshots of the lamps).
func _apply_light_args(v: VehicleBase, args: Dictionary) -> void:
	if v.lights == null:
		return
	if args.has("lights"):
		v.lights.set_beam(VehicleLights.Beam.HIGH if str(args["lights"]) == "high" else VehicleLights.Beam.LOW)
		v.lights.pinned = true  # kept through getting on, whatever the time of day
	match str(args.get("indicate", "")):
		"left":
			v.lights.toggle_indicator(VehicleLights.Indicate.LEFT)
		"right":
			v.lights.toggle_indicator(VehicleLights.Indicate.RIGHT)
		"hazard":
			v.lights.toggle_hazard()
	v.lights.force_brake = args.has("brake-lights")


func _place_on_ground(body: Node3D) -> void:
	# Regions with terrain data know the height directly (their collision may not exist yet).
	var provider: Node = get_tree().get_first_node_in_group(&"surface_provider")
	if provider and provider.has_method(&"height_at"):
		var p: Vector3 = body.global_position
		var h: float = provider.call(&"height_at", p.x, p.z)
		if is_finite(h):
			body.global_position = Vector3(p.x, h + 0.05, p.z)
			body.reset_physics_interpolation()
			return
	var from: Vector3 = body.global_position + Vector3.UP * spawn_ray_height
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * spawn_ray_height * 3.0, 1)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		body.global_position = hit["position"] + Vector3.UP * 0.05
		body.reset_physics_interpolation()


func _shot_and_quit(path: String) -> void:
	for i: int in SHOT_WARMUP_FRAMES:
		await RenderingServer.frame_post_draw
	var err: Error = DevTools.save_viewport(get_viewport(), path)
	get_tree().quit(0 if err == OK else 1)


func _bench_and_quit(seconds: float) -> void:
	_player.bot_enabled = true
	await get_tree().create_timer(1.0).timeout  # warm-up: shader compilation
	var frames: int = 0
	var worst_ms: float = 0.0
	var start_usec: int = Time.get_ticks_usec()
	var last_usec: int = start_usec
	while float(Time.get_ticks_usec() - start_usec) / 1e6 < seconds:
		var t: float = float(Time.get_ticks_usec() - start_usec) / 1e6
		_player.bot_input = Vector2(sin(t * 0.6), -cos(t * 0.6))
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		worst_ms = maxf(worst_ms, float(now - last_usec) / 1000.0)
		last_usec = now
		frames += 1
	var elapsed: float = float(Time.get_ticks_usec() - start_usec) / 1e6
	var size: Vector2i = get_window().size  # real pixels (the UI stretches from 1280x720)
	print("BENCH %dx%d frames=%d avg_fps=%.1f avg_ms=%.2f worst_ms=%.2f draw_calls=%d primitives=%d vram_mib=%.1f" % [
		size.x, size.y, frames, frames / elapsed, elapsed * 1000.0 / frames, worst_ms,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()


## Scripted walk used as an automated acceptance check. Camera smoothness: during a straight
## run at constant speed the camera's per-frame speed should be steady; cv = std/mean of that
## speed (near 0 = smooth, large = visible judder).
func _walk_test_and_quit() -> void:
	var states: Dictionary = {}
	var footsteps: Dictionary = {}
	var jumps: Array[int] = [0]
	_player.state_changed.connect(func(_a: Player.State, b: Player.State) -> void:
		states[Player.State.keys()[b]] = int(states.get(Player.State.keys()[b], 0)) + 1)
	_player.footstep.connect(func(surface: StringName, _s: float) -> void:
		footsteps[surface] = int(footsteps.get(surface, 0)) + 1)
	_player.bot_enabled = true
	var cam: Camera3D = get_viewport().get_camera_3d()
	var start_pos: Vector3 = _player.global_position
	var max_speed: float = 0.0
	var speeds: PackedFloat32Array = PackedFloat32Array()
	var last_cam: Vector3 = cam.global_position
	var t: float = 0.0
	var jumped_a: bool = false
	var jumped_b: bool = false
	var interacted: bool = false
	while t < 16.0:
		var input := Vector2.ZERO
		var run: bool = false
		if t >= 1.0 and t < 5.0:
			input = Vector2(0, -1)
		elif t >= 5.0 and t < 9.0:
			input = Vector2(0, -1)
			run = true
		elif t >= 9.0 and t < 13.0:
			var a: float = (t - 9.0) * 1.2
			input = Vector2(sin(a), -cos(a))
			run = true
		elif t >= 13.0 and t < 14.5:
			input = Vector2(0, -1)
			if t > 13.2 and not jumped_a:
				jumped_a = true
				_player.request_jump()
				jumps[0] += 1
			if t > 14.0 and not jumped_b and _player.is_on_floor():
				jumped_b = true
				_player.request_jump()
				jumps[0] += 1
		elif t >= 15.0 and not interacted:
			interacted = true
			_player.request_interact()
		_player.bot_input = input
		_player.bot_running = run
		await get_tree().process_frame
		var delta: float = get_process_delta_time()  # duration of the frame just rendered
		t += delta
		var p: Vector3 = cam.global_position
		if t > 6.0 and t < 9.0 and delta > 0.0:
			speeds.append(p.distance_to(last_cam) / delta)
		last_cam = p
		max_speed = maxf(max_speed, Vector2(_player.velocity.x, _player.velocity.z).length())
	var mean: float = 0.0
	for s: float in speeds:
		mean += s
	mean /= maxf(speeds.size(), 1)
	var variance: float = 0.0
	for s: float in speeds:
		variance += (s - mean) * (s - mean)
	variance /= maxf(speeds.size(), 1)
	print("WALKTEST fps=%.0f travelled=%.1fm max_speed=%.2f jumps=%d states=%s footsteps=%s camera_speed_mean=%.2f camera_cv=%.3f final_state=%s" % [
		Engine.get_frames_per_second(), start_pos.distance_to(_player.global_position), max_speed, jumps[0],
		JSON.stringify(states), JSON.stringify(footsteps), mean, sqrt(variance) / maxf(mean, 0.001),
		Player.State.keys()[_player.state]])
	get_tree().quit()


func _climb_test_and_quit() -> void:
	_player.bot_enabled = true
	_player.bot_running = true
	_player.bot_input = Vector2(0, -1)
	var start_y: float = _player.global_position.y
	var start_xz := Vector2(_player.global_position.x, _player.global_position.z)
	var top: float = start_y
	var t: float = 0.0
	while t < 6.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		top = maxf(top, _player.global_position.y)
	print("CLIMB start=(%.1f, %.1f) climbed=%.2fm travelled=%.2fm end=(%.1f, %.1f)" % [
		start_xz.x, start_y, top - start_y, start_xz.distance_to(Vector2(_player.global_position.x, _player.global_position.z)),
		_player.global_position.x, _player.global_position.z])
	get_tree().quit()


## Gets on each vehicle the way F does, rides a short scripted route, gets off. Checks: the
## prompt offers the vehicle, the model sits on it (or hides in the cab), the chase camera
## takes over, the vehicle moves and stays upright, and the player ends up standing beside it
## with the walking camera back. Optional screenshots go to `shots_dir`.
func _ride_test_and_quit(shots_dir: String) -> void:
	var user: VehicleUser = _player.get_node("VehicleUser") as VehicleUser
	var walk_cam: Camera3D = _player.get_node("CameraRig/Pitch/SpringArm3D/Camera3D") as Camera3D
	await get_tree().create_timer(1.0).timeout
	var all_ok: bool = true
	var order: Array[VehicleBase] = VehicleBase.all.duplicate()
	order.sort_custom(func(a: VehicleBase, b: VehicleBase) -> bool: return a is Motorbike and not b is Motorbike)
	for v: VehicleBase in order:
		var fails: PackedStringArray = PackedStringArray()
		# Walk up: stand at its left side.
		_player.global_position = v.exit_points()[0].global_position
		_place_on_ground(_player)
		await _physics_seconds(0.6)
		if user.nearby != v:
			fails.append("no prompt next to it")
		await _shot(shots_dir, "near_%s" % String(v.name).to_snake_case())
		if v == order[0]:
			await _walk_camera_ground_check(walk_cam, fails, shots_dir)
		if not user.toggle():
			fails.append("could not get on")
		await _physics_seconds(0.3)
		if v.lights and not v.lights.pinned:
			# Headlights come on by themselves only after dark (by day: L by hand).
			var lit_on: bool = v.lights.beam != VehicleLights.Beam.OFF
			print("RIDETEST %s lights on getting on: %s (dark=%s)" % [v.name, VehicleLights.beam_name(v.lights.beam) if lit_on else "off", v.lights.is_dark()])
			if lit_on != v.lights.is_dark():
				fails.append("headlights %s on getting on (dark=%s)" % ["on" if lit_on else "off", v.lights.is_dark()])
		var seat: Node3D = v.seat()
		if seat == null or seat.get_child_count() == 0:
			fails.append("model not on the seat")
		elif seat.get_child(0).visible != v.rider_visible:
			fails.append("model visibility wrong")
		if get_viewport().get_camera_3d() == walk_cam:
			fails.append("camera did not switch")
		else:
			await _chase_camera_ground_check(v, fails, shots_dir)
		if v is Motorbike:
			# Stopped with the rider on: the bike leans onto the left foot; the stand is away.
			await _physics_seconds(0.8)
			var foot_gap: float = _bone_ground_gap(v, "foot_l")
			if not (foot_gap < 0.15):
				fails.append("left foot not on the ground at a stop (%.2f m up)" % foot_gap)
			var stand := v.get_node_or_null(^"Body/Kickstand") as Node3D
			if stand and stand.visible:
				fails.append("kickstand still down with the rider on")
		if v.rider_visible:
			# Hands and feet on the controls (RiderIK): wrists and ankles at their targets.
			await _physics_seconds(0.3)
			var reach: Dictionary = await _ik_reach(v)
			_check_reach(reach, fails, "")
			print("RIDETEST %s ik %s" % [v.name, reach])
			if v is Motorbike:
				await _low_bars_check(v, fails, shots_dir)
		if shots_dir != "" and v.rider_visible:
			await _side_shot(v, shots_dir.path_join("side_%s.png" % String(v.name).to_snake_case()))
			await _grip_shots(v, shots_dir)
		if v is Motorbike:
			await _standstill_steer_check(v, fails, shots_dir)
			await _reverse_walk_check(v as Motorbike, fails, shots_dir)
		# Ride: a gentle weave at 25 km/h, then stop.
		var bot := BotVehicleInput.new([{"time": 0.5}, {"time": 8.5, "cruise_kmh": 25.0, "slalom": 0.25, "period": 4.0},
				{"time": 5.0, "brake": 1.0, "until_stopped": true}])
		v.input = bot
		var start: Vector3 = v.global_position
		var max_kmh: float = 0.0
		var t: float = 0.0
		var shot_taken: bool = false
		var posture: RiderPostureModifier = _posture(v)
		var max_sway := Vector3.ZERO  # forward pitch braking, sideways in the weave, hip bob
		while not bot.finished() and t < 16.5:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			max_kmh = maxf(max_kmh, v.speed_kmh())
			if posture:
				max_sway = Vector3(maxf(max_sway.x, absf(posture.sway.x)), maxf(max_sway.y, absf(posture.sway.y)),
						maxf(max_sway.z, posture.sway.z))
			if v.upside_down_time > 0.5:
				fails.append("tipped over")
				break
			if not shot_taken and t > 2.5:
				shot_taken = true
				await _shot(shots_dir, "ride_%s" % String(v.name).to_snake_case())
				var view_fail: String = await _view_tour(v, shots_dir)
				if view_fail != "":
					fails.append(view_fail)
		if posture:
			print("RIDETEST %s sway roll=%.1fdeg bob=%.1fcm pitch=%.1fdeg" % [v.name, rad_to_deg(max_sway.x),
					max_sway.y * 100.0, rad_to_deg(max_sway.z)])
			if rad_to_deg(max_sway.z) < 1.5:
				fails.append("rider's body did not lean forward when braking (%.1f deg)" % rad_to_deg(max_sway.z))
			if rad_to_deg(max_sway.x) < 0.5:
				fails.append("rider's body did not sway in the turns (%.1f deg)" % rad_to_deg(max_sway.x))
		var travelled: float = start.distance_to(v.global_position)
		if travelled < 15.0:
			fails.append("only moved %.1f m" % travelled)
		if _player.global_position.distance_to(v.global_position) > 0.5:
			fails.append("body did not ride along")
		# Get off.
		if not user.toggle():
			fails.append("could not get off")
		await _physics_seconds(1.0)
		var gap: float = Vector2(_player.global_position.x - v.global_position.x,
				_player.global_position.z - v.global_position.z).length()
		if user.vehicle != null or _player.in_vehicle:
			fails.append("still on board")
		if not _player.is_on_floor():
			fails.append("not standing after getting off")
		if v.lights and not v.lights.pinned and v.lights.beam != VehicleLights.Beam.OFF:
			fails.append("headlights left on after getting off")
		if gap < 0.6 or gap > 3.0:
			fails.append("got off %.1f m away" % gap)
		if get_viewport().get_camera_3d() != walk_cam:
			fails.append("walking camera not back")
		if v is Motorbike:
			if shots_dir != "":
				await _view_shot(v, -v.global_basis.x * 1.5 - v.global_basis.z * 1.4 + Vector3.UP * 0.25,
						Vector3.UP * 0.25, shots_dir.path_join("stand_motorbike.png"))
			var stand_gap: float = _stand_ground_gap(v)
			if not (stand_gap < 0.06):
				fails.append("parked bike not resting on its stand (%.2f m gap)" % stand_gap)
		await _shot(shots_dir, "off_%s" % String(v.name).to_snake_case())
		all_ok = all_ok and fails.is_empty()
		print("RIDETEST %s %s travelled=%.1fm max=%.0fkmh gap=%.2fm%s" % [v.name, "PASS" if fails.is_empty() else "FAIL",
				travelled, max_kmh, gap, "" if fails.is_empty() else " :: " + "; ".join(fails)])
	var save_ok: bool = await _ride_save_round_trip(user)
	all_ok = all_ok and save_ok
	print("RIDETEST %s" % ("PASS" if all_ok else "FAIL"))
	get_tree().quit(0 if all_ok else 1)


## Save while on foot and while riding, in memory only (never touches the save files), and
## load each state over the other: riding must come back, and so must the walking position.
func _ride_save_round_trip(user: VehicleUser) -> bool:
	var fails: PackedStringArray = []
	var scene: Node = get_tree().current_scene
	await _physics_seconds(0.5)
	var v: VehicleBase = user.nearby
	if v == null:
		print("RIDETEST save FAIL :: no vehicle nearby")
		return false
	var foot_state: Dictionary = SaveSystem.collect_state(scene)
	var foot_at: Vector3 = _player.global_position
	user.toggle()
	await _physics_seconds(0.5)
	var ride_state: Dictionary = SaveSystem.collect_state(scene)
	SaveSystem.apply_state(scene, foot_state)
	await _physics_seconds(0.5)
	if user.vehicle != null or _player.in_vehicle:
		fails.append("loading an on-foot save left the player riding")
	if _player.global_position.distance_to(foot_at) > 0.5:
		fails.append("on-foot position not restored (%.1f m off)" % _player.global_position.distance_to(foot_at))
	SaveSystem.apply_state(scene, ride_state)
	await _physics_seconds(0.5)
	if user.vehicle != v or not _player.in_vehicle:
		fails.append("loading a riding save did not put the player back on")
	user.force_exit()
	print("RIDETEST save %s%s" % ["PASS" if fails.is_empty() else "FAIL", "" if fails.is_empty() else " :: " + "; ".join(fails)])
	return fails.is_empty()


## A side view and a front view of a vehicle and its rider (checks the seated pose: on a
## stopped bike the left foot is down), then back to the chase view.
func _side_shot(v: VehicleBase, path: String) -> void:
	var was: Camera3D = get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	# Scaled to the vehicle: eye level by the seat, further out for bigger vehicles.
	var size: float = v.camera_distance * 0.55
	var eye: Vector3 = v.seat().global_position + Vector3.UP * 1.25
	for view: Array in [[-v.global_basis.x * size, path], [-v.global_basis.z * size * 1.15 - v.global_basis.x * size * 0.25, path.replace("side_", "front_")]]:
		cam.global_position = Vector3(v.global_position.x, eye.y, v.global_position.z) + (view[0] as Vector3)
		cam.look_at(v.seat().global_position + Vector3.UP * 0.95)
		cam.make_current()
		for i: int in 4:
			await RenderingServer.frame_post_draw
		DevTools.save_viewport(get_viewport(), view[1])
	if was:
		was.make_current()
	cam.queue_free()


## A still from `offset` (from the vehicle) looking at `look` (from the vehicle), then back.
func _view_shot(v: VehicleBase, offset: Vector3, look: Vector3, path: String) -> void:
	var was: Camera3D = get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45.0
	cam.global_position = v.global_position + offset
	cam.look_at(v.global_position + look)
	cam.make_current()
	for i: int in 4:
		await RenderingServer.frame_post_draw
	DevTools.save_viewport(get_viewport(), path)
	if was:
		was.make_current()
	cam.queue_free()


## Bars turned full lock at a standstill: the back leans only a little (it goes by the
## average reach), the inside elbow folds and the outside arm reaches, nothing stretches.
func _standstill_steer_check(v: VehicleBase, fails: PackedStringArray, shots_dir: String) -> void:
	var straight: Dictionary = await _ik_reach(v)
	for dir: float in [1.0, -1.0]:
		v.input = BotVehicleInput.new([{"time": 1.5, "steer": dir, "brake": 0.0}])
		await _physics_seconds(1.2)
		var turned: Dictionary = await _ik_reach(v)
		var label: String = "bars turned %s: " % ("right" if dir > 0.0 else "left")  # steer +1 = right
		_check_reach(turned, fails, label, 3.0)
		var bend_gap: float = absf(float(turned["elbow_l"]) - float(turned["elbow_r"]))
		if bend_gap < 10.0:
			fails.append("%sboth elbows bend the same (%.0f / %.0f deg)" % [label, turned["elbow_l"], turned["elbow_r"]])
		if float(turned["lean"]) - float(straight["lean"]) > 8.0:
			fails.append("%sleaned %.0f deg more (want a slight lean)" % [label, float(turned["lean"]) - float(straight["lean"])])
		# The head looks into the turn (HeadLookModifier, driven by VehicleUser).
		var head_yaw: float = await _head_yaw(v)
		if not (-head_yaw * dir > 8.0):  # head yaw + = left
			fails.append("%shead turned %.0f deg (want into the turn)" % [label, head_yaw])
		print("RIDETEST %s %sik %s head_yaw=%.1f" % [v.name, label, turned, head_yaw])
		if shots_dir != "":
			await _grip_top_shot(v, shots_dir.path_join("steer_%s_%s.png" % [String(v.name).to_snake_case(),
					"right" if dir > 0.0 else "left"]))
	v.input = BotVehicleInput.new([{"time": 0.6}])
	await _physics_seconds(0.6)


## Test grounds lanes: name, x, start z, end z, the surface the lane must report.
const COURSE_LANES: Array = [
	["rough", 10.0, 86.0, 144.0, &"dirt"],
	["rocky", 18.0, 86.0, 144.0, &"rock"],
	["water", 26.0, 98.0, 134.0, &"water"],
	["snow", 34.0, 92.0, 140.0, &"snow"],
	["sand_mud", 42.0, 86.0, 144.0, &"mud"],
]


## Gets on each vehicle (as F does) and drives every test-grounds lane at 18 km/h, steering
## down the lane: it must get through upright, see the lane's surface and work its springs.
func _course_test_and_quit(shots_dir: String) -> void:
	var user: VehicleUser = _player.get_node("VehicleUser") as VehicleUser
	await get_tree().create_timer(1.0).timeout
	var all_ok: bool = true
	for v: VehicleBase in VehicleBase.all.duplicate():
		var home: Transform3D = v.global_transform
		_player.global_position = v.exit_points()[0].global_position
		_place_on_ground(_player)
		await _physics_seconds(0.5)
		if not user.enter(v):  # this one, even with another parked close by (the ride test checks F)
			print("COURSETEST %s FAIL could not get on" % v.name)
			all_ok = false
			continue
		await _physics_seconds(0.3)
		for lane: Array in COURSE_LANES:
			var ok: bool = await _course_lane(v, lane, shots_dir)
			all_ok = all_ok and ok
		v.input = BotVehicleInput.new([{"time": 1.0, "brake": 1.0}])
		await _physics_seconds(1.0)
		user.toggle()
		await _physics_seconds(0.5)
		v.teleport(home)  # back to its parking spot, out of the way of the next vehicle's lanes
	print("COURSETEST %s" % ("PASS" if all_ok else "FAIL"))
	get_tree().quit(0 if all_ok else 1)


func _course_lane(v: VehicleBase, lane: Array, shots_dir: String) -> bool:
	var x: float = lane[1]
	var start := Vector3(x, 0.0, float(lane[2]))
	var provider: Node = get_tree().get_first_node_in_group(&"surface_provider")
	start.y = float(provider.call(&"height_at", start.x, start.z)) + 0.6 if provider else 3.0
	v.teleport(Transform3D(Basis(Vector3.UP, PI), start))  # facing +Z, down the lane
	var chase := get_tree().get_first_node_in_group(&"chase_camera") as ChaseCamera
	if chase:
		chase.snap_to_target()
	var end := Vector3(x, start.y, float(lane[3]))
	v.input = BotVehicleInput.new([{"time": 30.0, "cruise_kmh": 18.0, "aim": end + Vector3(0.0, 0.0, 30.0)}])
	var seen: Dictionary = {}
	var max_comp: float = 0.0
	var min_comp: float = 1.0
	var t: float = 0.0
	var shot_done: bool = false
	var fails: PackedStringArray = PackedStringArray()
	while v.global_position.z < end.z and t < 25.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		for w: VehicleWheel in v.wheels:
			if w.in_contact:
				seen[w.surface] = true
				if t > 1.0:  # after it has settled from being put down
					max_comp = maxf(max_comp, w.compression)
					min_comp = minf(min_comp, w.compression)
		if v.upside_down_time > 0.5:
			fails.append("tipped over")
			break
		if shots_dir != "" and not shot_done and seen.has(lane[4]) and t > 1.5:
			shot_done = true
			await _shot(shots_dir, "course_%s_%s" % [String(v.name).to_snake_case(), lane[0]])
	if v.global_position.z < end.z:
		fails.append("stopped at z=%.1f (lane ends at %.0f)" % [v.global_position.z, end.z])
	if not seen.has(lane[4]):
		fails.append("never on %s (saw %s)" % [lane[4], ", ".join(PackedStringArray(seen.keys()))])
	if absf(v.global_position.x - x) > 1.8:
		fails.append("left the lane (x=%.1f)" % v.global_position.x)
	print("COURSETEST %s %s %s t=%.1fs travel=%.2f..%.2f surfaces=%s%s" % [v.name, lane[0],
			"PASS" if fails.is_empty() else "FAIL", t, min_comp, max_comp, ", ".join(PackedStringArray(seen.keys())),
			"" if fails.is_empty() else " :: " + "; ".join(fails)])
	v.input = BotVehicleInput.new([{"time": 2.0, "brake": 1.0, "until_stopped": true}])
	await _physics_seconds(0.6)
	return fails.is_empty()


## Camera height above the terrain under it (INF without terrain data).
func _camera_clearance(cam: Camera3D) -> float:
	var provider: Node = get_tree().get_first_node_in_group(&"surface_provider")
	if provider == null:
		return INF
	var p: Vector3 = cam.global_position
	var h: float = provider.call(&"height_at", p.x, p.z)
	return p.y - h if is_finite(h) else INF


## Walking camera turned to look up from below (its lowest angle): it stays above the ground.
func _walk_camera_ground_check(cam: Camera3D, fails: PackedStringArray, shots_dir: String) -> void:
	var rig := _player.get_node("CameraRig") as PlayerCamera
	var was: float = rad_to_deg(rig.pitch)
	rig.set_view(rad_to_deg(rig.yaw), rig.max_pitch_degrees)
	await _physics_seconds(0.8)
	var clear: float = _camera_clearance(cam)
	if clear < 0.3:
		fails.append("walking camera %.2f m from the terrain looking up (want above it)" % clear)
	print("RIDETEST walking camera low angle clearance=%.2fm" % clear)
	await _shot(shots_dir, "camera_walk_low")
	rig.set_view(rad_to_deg(rig.yaw), was)
	await _physics_seconds(0.3)


## Chase camera orbited fully down (from below): it stays above the ground.
func _chase_camera_ground_check(v: VehicleBase, fails: PackedStringArray, shots_dir: String) -> void:
	var chase := get_tree().get_first_node_in_group(&"chase_camera") as ChaseCamera
	if chase == null:
		return
	chase.set_orbit(0.6, -0.5)
	await _physics_seconds(0.8)
	var clear: float = _camera_clearance(get_viewport().get_camera_3d())
	if clear < 0.25:
		fails.append("chase camera %.2f m from the terrain orbited low (want above it)" % clear)
	print("RIDETEST %s chase camera low orbit clearance=%.2fm" % [v.name, clear])
	await _shot(shots_dir, "camera_%s_low" % String(v.name).to_snake_case())
	chase.set_orbit(0.0, 0.0)
	await _physics_seconds(0.2)


## Where the rider's head faces, degrees left (+) of the vehicle's forward (IK pose).
func _head_yaw(v: VehicleBase) -> float:
	var found: Array[Node] = v.seat().find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return 0.0
	var sk := found[0] as Skeleton3D
	await sk.skeleton_updated
	var head: int = sk.find_bone("head_2")
	var turn: Basis = sk.get_bone_global_pose(head).basis.orthonormalized() \
			* sk.get_bone_global_rest(head).basis.orthonormalized().inverse()
	var fwd: Vector3 = v.global_basis.inverse() * (sk.global_basis.orthonormalized() * (turn * Vector3.FORWARD))
	return rad_to_deg(atan2(-fwd.x, -fwd.z))


## In front of and above the bars, looking back at both hands and the rider.
func _grip_top_shot(v: VehicleBase, path: String) -> void:
	var at: Vector3 = v.global_basis * Vector3(0.0, 1.15, -0.35)
	await _view_shot(v, at + v.global_basis * Vector3(0.35, 0.75, -1.1), at, path)


## Brake held at a standstill selects reverse: the rider walks the bike back with both feet,
## taking turns, and the bike stays upright.
func _reverse_walk_check(bike: Motorbike, fails: PackedStringArray, shots_dir: String) -> void:
	var from: Vector3 = bike.global_position
	var steps_before: int = bike.reverse_steps
	bike.input = BotVehicleInput.new([{"time": 4.0, "brake": 1.0}])
	var both_down: bool = false
	var shot_done: bool = false
	var worst_miss: float = 0.0
	var seq: int = 0
	var t: float = 0.0
	while t < 3.8:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		# Both ankles near the ground (on tiptoe, ~0.13 m up) at once.
		if bike.reverse_walk > 0.95 and not both_down and int(t * 60.0) % 4 == 0:
			var gaps: Vector2 = await _feet_ground_gap_ik(bike)
			both_down = gaps.x < 0.19 and gaps.y < 0.19
		if bike.reverse_walk > 0.95 and int(t * 60.0) % 6 == 0:
			var miss: Vector2 = await _feet_target_miss(bike)
			worst_miss = maxf(worst_miss, maxf(miss.x, miss.y))
		if shots_dir != "" and not shot_done and t > 2.4:
			shot_done = true
			await _side_shot(bike, shots_dir.path_join("reverse_motorbike.png"))
		if shots_dir != "" and t > 1.2 and seq < 6 and t > 1.2 + seq * 0.2:
			await _view_shot(bike, -bike.global_basis.x * 2.6 + Vector3.UP * 0.7, Vector3.UP * 0.5,
					shots_dir.path_join("reverse_seq_%d.png" % seq))
			seq += 1
	var chase := get_tree().get_first_node_in_group(&"chase_camera") as ChaseCamera
	var reverse_view: bool = chase != null and chase.is_reverse_view()
	if shots_dir != "":
		await _shot(shots_dir, "reverse_camera_motorbike")
	var back: float = (from - bike.global_position).dot(-bike.global_basis.z)
	var steps: int = bike.reverse_steps - steps_before
	if back < 0.8:
		fails.append("reverse: only moved %.2f m back" % back)
	if not both_down:
		fails.append("reverse: both feet never on the ground")
	if steps < 3:
		fails.append("reverse: only %d steps" % steps)
	if worst_miss > 0.06:
		fails.append("reverse: a foot stops %.2f m short of its spot on the ground" % worst_miss)
	if absf(rad_to_deg(bike.visual_lean)) > 3.0:
		fails.append("reverse: bike leans %.0f deg (want upright on both feet)" % rad_to_deg(bike.visual_lean))
	if not reverse_view:
		fails.append("reverse: the camera did not turn to the front view")
	print("RIDETEST %s reverse back=%.2fm steps=%d both_feet=%s lean=%.1f miss=%.3fm camera_front=%s" % [bike.name,
			back, steps, both_down, rad_to_deg(bike.visual_lean), worst_miss, reverse_view])
	bike.input = BotVehicleInput.new([{"time": 2.0}])
	await _physics_seconds(ChaseCamera.REVERSE_HOLD + (chase.ring_swing_time if chase else 0.5) + 0.3)
	if chase and chase.is_reverse_view():
		fails.append("reverse: the camera stayed on the front view after stopping")


## Lowers the bike's bars 15 cm and moves them 10 cm forward (bars, grips and hand targets):
## the rider must lean further and still reach with bent elbows, then sit back up.
func _low_bars_check(v: VehicleBase, fails: PackedStringArray, shots_dir: String) -> void:
	var steer := v.get_node_or_null(^"Body/Steer") as Node3D
	if steer == null:
		return
	var before: Dictionary = await _ik_reach(v)
	var shift: Vector3 = steer.basis.inverse() * Vector3(0.0, -0.15, -0.1)
	var moved: Array[Node3D] = []
	for n: String in ["Handlebar", "GripLeft", "GripRight", "IkHandL", "IkHandR"]:
		var part := steer.find_child(n, true, false) as Node3D
		if part:
			part.position += shift
			moved.append(part)
	await _physics_seconds(1.0)
	var low: Dictionary = await _ik_reach(v)
	_check_reach(low, fails, "low bars: ")
	if not (float(low["lean"]) > float(before["lean"]) + 3.0):
		fails.append("low bars: rider did not lean further (%.1f -> %.1f deg)" % [before["lean"], low["lean"]])
	print("RIDETEST %s low bars ik %s" % [v.name, low])
	if shots_dir != "":
		await _side_shot(v, shots_dir.path_join("side_%s_low_bars.png" % String(v.name).to_snake_case()))
	for part: Node3D in moved:
		part.position -= shift
	await _physics_seconds(1.0)


## Close-ups of the hands on the controls: the bike's grips from outside-front and above, the
## pickup's wheel from the passenger seat.
func _grip_shots(v: VehicleBase, shots_dir: String) -> void:
	var vname: String = String(v.name).to_snake_case()
	var b: Basis = v.global_basis
	var views: Array = []
	if v is Motorbike:
		views = [["IkHandL", Vector3(-0.45, 0.2, -0.45), "grip_%s_left.png"],
				["IkHandR", Vector3(0.45, 0.2, -0.45), "grip_%s_right.png"],
				["IkHandL", Vector3(0.32, 0.55, 0.05), "grip_%s_top.png"]]
	else:
		views = [["IkHandR", Vector3(0.75, 0.1, 0.1), "grip_%s_wheel.png"],
				["IkHandL", Vector3(0.3, 0.25, -0.35), "grip_%s_left.png"]]
	for view: Array in views:
		var m := v.find_child(view[0], true, false) as Node3D
		if m == null:
			continue
		var at: Vector3 = m.global_position - v.global_position
		await _view_shot(v, at + b * (view[1] as Vector3), at, shots_dir.path_join(view[2] % vname))


const IK_TOLERANCE: float = 0.05  ## m between a wrist or ankle and its target


## V cycles every view and comes back to the chase view; each view (and each cinematic
## shot) is photographed when `shots_dir` is set. Returns "" or what went wrong.
func _view_tour(v: VehicleBase, shots_dir: String) -> String:
	var chase := get_tree().get_first_node_in_group(&"chase_camera") as ChaseCamera
	if chase == null or chase.view != ChaseCamera.View.CHASE:
		return "chase camera missing or not in the chase view"
	var vname: String = String(v.name).to_snake_case()
	var seen: PackedStringArray = []
	for i: int in ChaseCamera.View.size():
		chase.cycle_view()
		if i == ChaseCamera.View.size() - 1:
			break  # back at the start
		seen.append(ChaseCamera.VIEW_NAMES[chase.view])
		if shots_dir == "":
			continue
		if chase.view == ChaseCamera.View.CINEMATIC:
			for s: int in ChaseCamera.Shot.size():
				chase.set_shot(s as ChaseCamera.Shot)
				await _physics_seconds(0.25)
				await _shot(shots_dir, "view_%s_cinematic_%s" % [vname, String(ChaseCamera.Shot.keys()[s]).to_lower()])
		else:
			await _physics_seconds(0.2 + chase.ring_swing_time * 1.2)  # let the swing round arrive
			await _shot(shots_dir, "view_%s_%s" % [vname, ChaseCamera.VIEW_NAMES[chase.view].to_lower().replace(" ", "_")])
	if chase.view != ChaseCamera.View.CHASE:
		return "V did not come back to the chase view"
	if seen.size() != ChaseCamera.View.size() - 1 or seen[0] != "RIGHT SIDE" or seen[1] != "FRONT VIEW":
		return "view order wrong: %s" % ", ".join(seen)
	# Where the rider's eyes are (for the inside camera marker).
	var found: Array[Node] = v.seat().find_children("*", "Skeleton3D", true, false)
	if v.rider_visible and not found.is_empty():
		var sk := found[0] as Skeleton3D
		var hb: int = sk.find_bone("head") if sk.find_bone("head") >= 0 else sk.find_bone("head_2")
		var hx: Transform3D = sk.global_transform * sk.get_bone_global_pose(hb)
		print("RIDETEST %s head bone at %s up %s (vehicle space)" % [v.name, v.to_local(hx.origin).snapped(Vector3.ONE * 0.01),
				(v.global_basis.inverse() * hx.basis.y.normalized()).snapped(Vector3.ONE * 0.01)])
	return ""


## Distance from each IK limb's end bone to its marker (m), keyed by marker name.
func _ik_reach(v: VehicleBase) -> Dictionary:
	var out: Dictionary = {}
	var found: Array[Node] = v.seat().find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return {"skeleton": INF}
	var sk := found[0] as Skeleton3D
	# Modifiers (the IK) only hold their result while the skeleton is being updated.
	await sk.skeleton_updated
	for chain: Array in RiderIK.CHAINS:
		var target := v.find_child(chain[3], true, false) as Node3D
		if target == null:
			continue
		var i: int = sk.find_bone(chain[2])
		var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
		out[chain[3]] = snappedf(at.distance_to(target.global_position), 0.001)
	# Elbow bend (0 = locked straight) and the arms' length against the rest pose (no stretch).
	for side: String in ["l", "r"]:
		var a: Vector3 = sk.get_bone_global_pose(sk.find_bone("upper_arm_" + side)).origin
		var b: Vector3 = sk.get_bone_global_pose(sk.find_bone("forearm_" + side)).origin
		var c: Vector3 = sk.get_bone_global_pose(sk.find_bone("hand_" + side)).origin
		out["elbow_" + side] = snappedf(rad_to_deg((b - a).angle_to(c - b)), 0.1)
		var rest_len: float = sk.get_bone_global_rest(sk.find_bone("upper_arm_" + side)).origin.distance_to(
				sk.get_bone_global_rest(sk.find_bone("forearm_" + side)).origin) \
				+ sk.get_bone_global_rest(sk.find_bone("forearm_" + side)).origin.distance_to(
				sk.get_bone_global_rest(sk.find_bone("hand_" + side)).origin)
		out["stretch_" + side] = snappedf(a.distance_to(b) + b.distance_to(c) - rest_len, 0.001)
	var posture := sk.get_node_or_null(NodePath(String(RiderIK.POSTURE_NAME))) as RiderPostureModifier
	out["lean"] = snappedf(rad_to_deg(posture.lean), 0.1) if posture else 0.0
	return out


## Fails unless the hands and feet reach their targets with bent elbows at the arms' own length.
func _check_reach(reach: Dictionary, fails: PackedStringArray, label: String, min_bend: float = 15.0) -> void:
	for key: String in reach:
		var value: float = float(reach[key])
		if key.begins_with("Ik") and value > IK_TOLERANCE:
			fails.append("%s%s %.0f cm off its target" % [label, key, value * 100.0])
		elif key.begins_with("elbow_") and value < min_bend:
			fails.append("%s%s locked straight (%.0f deg)" % [label, key, value])
		elif key.begins_with("stretch_") and absf(value) > 0.002:
			fails.append("%sarm %s stretched %.1f cm" % [label, key, value * 100.0])


## The rider's posture modifier (null when the rider is hidden).
func _posture(v: VehicleBase) -> RiderPostureModifier:
	var found: Array[Node] = v.seat().find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return null
	return (found[0] as Node).get_node_or_null(NodePath(String(RiderIK.POSTURE_NAME))) as RiderPostureModifier


## Both ankles' height above the ground with the IK applied (read inside the skeleton update).
func _feet_ground_gap_ik(v: VehicleBase) -> Vector2:
	var found: Array[Node] = v.seat().find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return Vector2(INF, INF)
	var sk := found[0] as Skeleton3D
	await sk.skeleton_updated
	var out := Vector2.ZERO
	for i: int in 2:
		var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_l" if i == 0 else "foot_r")).origin
		out[i] = at.y - _ground_y(at)
	return out


## How far each ankle (IK result) is from its foot target IkFootL/IkFootR (0 = reached).
func _feet_target_miss(v: VehicleBase) -> Vector2:
	var found: Array[Node] = v.seat().find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return Vector2(INF, INF)
	var sk := found[0] as Skeleton3D
	await sk.skeleton_updated
	var out := Vector2.ZERO
	for i: int in 2:
		var target := v.find_child("IkFootL" if i == 0 else "IkFootR", true, false) as Node3D
		if target == null:
			return Vector2(INF, INF)
		var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_l" if i == 0 else "foot_r")).origin
		out[i] = at.distance_to(target.global_position)
	return out


## Height of a rider bone's head above the ground under it (an ankle sits ~0.07 m up).
func _bone_ground_gap(v: VehicleBase, bone: String) -> float:
	var found: Array[Node] = v.seat().find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return INF
	var sk := found[0] as Skeleton3D
	var i: int = sk.find_bone(bone)
	if i < 0:
		return INF
	var at: Vector3 = sk.global_transform * sk.get_bone_global_pose(i).origin
	return at.y - _ground_y(at)


## Gap between the parked bike's stand foot and the ground.
func _stand_ground_gap(v: VehicleBase) -> float:
	var foot := v.get_node_or_null(^"Body/Kickstand/Foot") as Node3D
	if foot == null or not foot.is_visible_in_tree():
		return INF
	var at: Vector3 = foot.global_position
	return at.y - 0.008 - _ground_y(at)  # bottom of the 16 mm pad


func _ground_y(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.0, at + Vector3.DOWN * 3.0, 1)
	var hit: Dictionary = get_viewport().world_3d.direct_space_state.intersect_ray(q)
	return float(hit["position"].y) if hit else NAN


func _physics_seconds(seconds: float) -> void:
	var t: float = 0.0
	while t < seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()


func _shot(dir: String, shot_name: String) -> void:
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	for i: int in 3:
		await RenderingServer.frame_post_draw
	DevTools.save_viewport(get_viewport(), dir.path_join(shot_name + ".png"))
