extends Node3D
## Vehicle Lab root (WP2.1): ride the bike or drive the pickup round the test arena, or run
## the harness. Tab switches vehicle (it appears where the current one is); V cycles the camera views.
## Command line (after `--`):
##   --vehicle=<bike|pickup|roadster|offroader>  vehicle to start with (default bike)
##   --drive-test[=straight,slalom,...]  scripted scenarios (see DriveTest) on that vehicle,
##                                       prints DRIVETEST lines and quits with 0 on pass, 1 on fail.
##                                       Add `--fixed-fps 60` before `--` to run faster than real time.
##   --spawn=<scenario>                  start at that lane's spawn point
##   --shot=<png>                        screenshot after warm-up, then quit
##                                       (with --drive-test and --shot-at=<s>: at that point of the run)
##   --view=<chase|inside|right|left|front|cinematic>  camera view to start in (for shots)
##   --debug-draw                        start with the wheel ray / force overlay on (F5)
##   --tuning                            start with the tuning panel open (F4)
##   --gpu-time                          with --drive-test: prints the mean GPU frame time above
##                                       50 km/h (GPUTIME line), e.g. with --motion-blur=on|off
##   --record-audio=<wav>                records the whole mix to a WAV until the lab quits
##                                       (a dev check for clicks and levels; the game itself
##                                       uses no bus effects)

const SHOT_WARMUP_FRAMES: int = 30

var _vehicles: Dictionary = {}  # id -> VehicleBase (the inactive one is out of the tree)
var _vehicle: VehicleBase
var _vehicle_id: StringName
var _recorder: AudioEffectRecord
var _record_path: String = ""

@onready var _camera: ChaseCamera = %ChaseCamera
@onready var _hud: VehicleHud = $Hud
@onready var _debug: VehicleDebugDraw = %DebugDraw


func _ready() -> void:
	_vehicles = {&"bike": %Motorbike, &"pickup": %Pickup, &"roadster": %Roadster, &"offroader": %Offroader}
	var args: Dictionary = DevTools.parse_user_args()
	if args.has("record-audio"):
		_record_path = str(args["record-audio"])
		_recorder = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, _recorder)
		_recorder.set_recording_active(true)
	var start := StringName(str(args.get("vehicle", "bike")))
	if not _vehicles.has(start):
		push_error("--vehicle: unknown '%s' (bike, pickup, roadster or offroader)" % start)
		start = &"bike"
	for id: StringName in _vehicles:
		if id != start:
			remove_child(_vehicles[id])
	_use(start, _vehicles[start].global_transform)
	if args.has("spawn"):
		var key := StringName(str(args["spawn"]))
		if VehicleLabBuilder.SPAWNS.has(key):
			_vehicle.teleport(Transform3D(Basis.IDENTITY, VehicleLabBuilder.SPAWNS[key] + Vector3.UP * 0.05))
			_camera.snap_to_target()
	if args.has("view"):
		var names: PackedStringArray = ["chase", "inside", "right", "left", "front", "cinematic"]
		var i: int = names.find(str(args["view"]))
		if i >= 0:
			_camera.set_view(i as ChaseCamera.View)
	if args.has("debug-draw"):
		_vehicle.debug_draw = true
		_debug.visible = true
	if args.has("tuning"):
		($TuningPanel as TuningPanel).open.call_deferred()
	if args.has("drive-test"):
		if args.has("gpu-time"):
			_measure_gpu_time()
		_drive_test(str(args["drive-test"]), str(args.get("shot", "")), float(args.get("shot-at", "0")))
	elif args.has("shot"):
		_camera.input_enabled = false
		for i: int in SHOT_WARMUP_FRAMES:
			await RenderingServer.frame_post_draw
		var err: Error = DevTools.save_viewport(get_viewport(), str(args["shot"]))
		get_tree().quit(0 if err == OK else 1)


func _exit_tree() -> void:
	if _recorder and _recorder.is_recording_active():
		var wav: AudioStreamWAV = _recorder.get_recording()
		_recorder.set_recording_active(false)
		if wav:
			print("Audio recording %s: %s" % [_record_path, error_string(wav.save_to_wav(_record_path))])
		for i: int in AudioServer.get_bus_effect_count(0):
			if AudioServer.get_bus_effect(0, i) == _recorder:
				AudioServer.remove_bus_effect(0, i)
				break
		_recorder = null
	for id: StringName in _vehicles:
		var v: Node = _vehicles[id]
		if is_instance_valid(v) and not v.is_inside_tree():
			v.free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vehicle_reset") and _vehicle.player_controlled:
		_vehicle.reset_upright()
		_camera.snap_to_target()
	elif event.is_action_pressed("lab_switch_vehicle") and _vehicle.player_controlled:
		var order: Array = _vehicles.keys()  # bike -> pickup -> roadster -> offroader -> bike
		var next: StringName = order[(order.find(_vehicle_id) + 1) % order.size()]
		var yaw: float = _vehicle.global_basis.get_euler().y
		var at := Transform3D(Basis(Vector3.UP, yaw), _vehicle.global_position + Vector3.UP * 0.3)
		remove_child(_vehicle)
		add_child(_vehicles[next])
		_use(next, at)
	elif event.is_action_pressed("save_screenshot"):
		DevTools.save_viewport(get_viewport(), "user://screenshots/lab_%s.png" % DevTools.timestamp())


func _physics_process(_delta: float) -> void:
	# Upside down for 3 s while the player drives: stand it back up.
	if _vehicle.player_controlled and _vehicle.upside_down_time > 3.0:
		_vehicle.reset_upright()


func _use(id: StringName, at: Transform3D) -> void:
	_vehicle_id = id
	_vehicle = _vehicles[id]
	_vehicle.teleport(at)
	_camera.target = _vehicle
	_camera.distance = _vehicle.camera_distance
	_camera.height = _vehicle.camera_height
	_camera.look_height = _vehicle.camera_look_height
	_camera.snap_to_target()
	_hud.vehicle = _vehicle
	_debug.vehicle = _vehicle
	_debug.visible = _vehicle.debug_draw


## Mean GPU time of the frames drawn while the vehicle is over 50 km/h, printed at exit.
func _measure_gpu_time() -> void:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var sum: Array[float] = [0.0, 0.0]
	RenderingServer.frame_post_draw.connect(func() -> void:
		if _vehicle and _vehicle.linear_velocity.length() * 3.6 > 50.0:
			sum[0] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			sum[1] += 1.0)
	tree_exiting.connect(func() -> void:
		print("GPUTIME frames=%d gpu=%.2fms" % [int(sum[1]), sum[0] / maxf(sum[1], 1.0)]))


func _drive_test(names: String, shot: String = "", shot_at: float = 0.0) -> void:
	_camera.input_enabled = false
	_vehicle.player_controlled = false
	var test := DriveTest.new()
	test.name = "DriveTest"
	test.vehicle = _vehicle
	if names != "" and names != "true":
		for n: String in names.split(",", false):
			test.only.append(StringName(n.strip_edges()))
	# Watchdog on simulated time (frames), so it also works under --fixed-fps.
	var limit: int = Engine.physics_ticks_per_second * 60 * 10  # simulated minutes (bike suite ~8.5)
	var ticks: Array[int] = [0]
	var shot_tick: int = roundi(shot_at * Engine.physics_ticks_per_second) if shot != "" else -1
	get_tree().physics_frame.connect(func() -> void:
		ticks[0] += 1
		if ticks[0] == shot_tick:
			await RenderingServer.frame_post_draw
			DevTools.save_viewport(get_viewport(), shot)
			get_tree().quit(0)
		if ticks[0] > limit:
			push_error("DRIVETEST timed out")
			get_tree().quit(1))
	test.finished.connect(func(passed: bool) -> void: get_tree().quit(0 if passed else 1))
	add_child(test)
	await get_tree().physics_frame
	await get_tree().physics_frame
	test.start()
