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
##   --time=<hours>         set the clock (e.g. 18.4); --preset=<dawn|noon|golden_hour|night>
##                          jumps to a preset. Automated runs freeze the clock; --time-run keeps it going

const SHOT_WARMUP_FRAMES: int = 20

@export var spawn_ray_height: float = 60.0

@onready var _player: Player = %Player


func _ready() -> void:
	var args: Dictionary = DevTools.parse_user_args()
	var automated: bool = args.has("shot") or args.has("bench") or args.has("walk-test") or args.has("climb-test")
	if automated:
		# Watchdog: an automated run must never hang (e.g. after a script error).
		get_tree().create_timer(60.0, true, false, true).timeout.connect(func() -> void:
			push_error("Automated run timed out after 60 s")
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("save_screenshot"):
		DevTools.save_viewport(get_viewport(), "user://screenshots/play_%s.png" % DevTools.timestamp())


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
