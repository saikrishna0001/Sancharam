extends Node3D
## Vehicle Lab root (WP2.1): drive the pickup round the test arena, or run the harness.
## Command line (after `--`):
##   --drive-test[=straight,slalom,...]  scripted scenarios (see DriveTest), prints DRIVETEST
##                                       lines and quits with 0 on pass, 1 on fail.
##                                       Add `--fixed-fps 60` before `--` to run faster than real time.
##   --spawn=<scenario>                  start at that lane's spawn point
##   --shot=<png>                        screenshot after warm-up, then quit
##   --debug-draw                        start with the wheel ray / force overlay on (F4)

const SHOT_WARMUP_FRAMES: int = 30

@onready var _vehicle: VehicleBase = %Pickup
@onready var _camera: ChaseCamera = %ChaseCamera


func _ready() -> void:
	var args: Dictionary = DevTools.parse_user_args()
	if args.has("spawn"):
		var key := StringName(str(args["spawn"]))
		if VehicleLabBuilder.SPAWNS.has(key):
			_vehicle.teleport(Transform3D(Basis.IDENTITY, VehicleLabBuilder.SPAWNS[key] + Vector3.UP * 0.05))
			_camera.snap_to_target()
	if args.has("debug-draw"):
		_vehicle.debug_draw = true
		(%DebugDraw as Node3D).visible = true
	if args.has("drive-test"):
		_drive_test(str(args["drive-test"]))
	elif args.has("shot"):
		_camera.input_enabled = false
		for i: int in SHOT_WARMUP_FRAMES:
			await RenderingServer.frame_post_draw
		var err: Error = DevTools.save_viewport(get_viewport(), str(args["shot"]))
		get_tree().quit(0 if err == OK else 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("vehicle_reset") and _vehicle.player_controlled:
		_vehicle.reset_upright()
		_camera.snap_to_target()
	elif event.is_action_pressed("save_screenshot"):
		DevTools.save_viewport(get_viewport(), "user://screenshots/lab_%s.png" % DevTools.timestamp())


func _physics_process(_delta: float) -> void:
	# Upside down for 3 s while the player drives: stand it back up.
	if _vehicle.player_controlled and _vehicle.upside_down_time > 3.0:
		_vehicle.reset_upright()


func _drive_test(names: String) -> void:
	_camera.input_enabled = false
	_vehicle.player_controlled = false
	var test := DriveTest.new()
	test.name = "DriveTest"
	test.vehicle = _vehicle
	if names != "" and names != "true":
		for n: String in names.split(",", false):
			test.only.append(StringName(n.strip_edges()))
	# Watchdog on simulated time (frames), so it also works under --fixed-fps.
	var limit: int = Engine.physics_ticks_per_second * 60 * 8
	var ticks: Array[int] = [0]
	get_tree().physics_frame.connect(func() -> void:
		ticks[0] += 1
		if ticks[0] > limit:
			push_error("DRIVETEST timed out")
			get_tree().quit(1))
	test.finished.connect(func(passed: bool) -> void: get_tree().quit(0 if passed else 1))
	add_child(test)
	await get_tree().physics_frame
	await get_tree().physics_frame
	test.start()
