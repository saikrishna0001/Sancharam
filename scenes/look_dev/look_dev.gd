extends Node3D
## Look-dev scene root.
## O: toggle ink outline (global shader uniform). F12: save a screenshot to user://screenshots/.
## Command line: `-- --shot=<path.png>` renders a few frames, saves a screenshot and quits
## (for visual regression). Optional `--yaw=<deg> --pitch=<deg> --distance=<m>` frame the shot;
## `--sun=<energy> --ambient=<energy> --outline=0|1` override lighting for tuning.
## `--bench=<seconds>` slowly orbits the camera, prints average FPS / frame ms / counters, and quits.

const SHOT_WARMUP_FRAMES: int = 12

@export var outline_width_on: float = 2.0

@onready var _orbit: OrbitCamera = %OrbitCamera
@onready var _sun: DirectionalLight3D = %Sun
@onready var _world_env: WorldEnvironment = %WorldEnvironment

var _outline_on: bool = true


func _ready() -> void:
	var args: Dictionary = _parse_user_args()
	if args.has("yaw"):
		_orbit.yaw_degrees = float(args["yaw"])
	if args.has("pitch"):
		_orbit.pitch_degrees = float(args["pitch"])
	if args.has("distance"):
		_orbit.distance = float(args["distance"])
	if args.has("sun"):
		_sun.light_energy = float(args["sun"])
	if args.has("ambient"):
		_world_env.environment.ambient_light_energy = float(args["ambient"])
	if args.has("outline"):
		_set_outline(str(args["outline"]) != "0")
	_orbit.apply_view()
	if args.has("shot"):
		_take_shot_and_quit(str(args["shot"]))
	elif args.has("bench"):
		_bench_and_quit(float(args["bench"]))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_outline"):
		_set_outline(not _outline_on)
	elif event.is_action_pressed("save_screenshot"):
		var stamp: String = Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
		_save_viewport("user://screenshots/look_dev_%s.png" % stamp)


func _set_outline(enabled: bool) -> void:
	_outline_on = enabled
	RenderingServer.global_shader_parameter_set("outline_width", outline_width_on if enabled else 0.0)


func _take_shot_and_quit(path: String) -> void:
	for i: int in SHOT_WARMUP_FRAMES:
		await RenderingServer.frame_post_draw
	var err: Error = _save_viewport(path)
	get_tree().quit(0 if err == OK else 1)


func _bench_and_quit(seconds: float) -> void:
	_orbit.idle_spin_degrees_per_second = 360.0 / maxf(seconds, 1.0)
	# Skip the first second (shader compilation, warm-up).
	await get_tree().create_timer(1.0).timeout
	var frames: int = 0
	var worst_ms: float = 0.0
	var start_usec: int = Time.get_ticks_usec()
	var last_usec: int = start_usec
	while float(Time.get_ticks_usec() - start_usec) / 1e6 < seconds:
		await get_tree().process_frame
		var now: int = Time.get_ticks_usec()
		worst_ms = maxf(worst_ms, float(now - last_usec) / 1000.0)
		last_usec = now
		frames += 1
	var elapsed: float = float(Time.get_ticks_usec() - start_usec) / 1e6
	var size: Vector2i = get_viewport().get_visible_rect().size
	print("BENCH %dx%d frames=%d avg_fps=%.1f avg_ms=%.2f worst_ms=%.2f draw_calls=%d primitives=%d vram_mib=%.1f" % [
		size.x, size.y, frames, frames / elapsed, elapsed * 1000.0 / frames, worst_ms,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	get_tree().quit()


func _save_viewport(path: String) -> Error:
	var out_path: String = _resolve_path(path)
	DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
	var image: Image = get_viewport().get_texture().get_image()
	var err: Error = image.save_png(out_path)
	if err == OK:
		print("Screenshot saved: ", out_path)
	else:
		push_error("Screenshot failed (%s): %s" % [error_string(err), out_path])
	return err


func _resolve_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	if path.is_absolute_path():
		return path
	# Relative: from the project folder when run from source, else next to the executable.
	var base: String = ProjectSettings.globalize_path("res://")
	if OS.has_feature("template"):
		base = OS.get_executable_path().get_base_dir()
	return base.path_join(path)


func _parse_user_args() -> Dictionary:
	var result: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var key: String = arg.substr(2, arg.find("=") - 2)
			result[key] = arg.substr(arg.find("=") + 1)
	return result
