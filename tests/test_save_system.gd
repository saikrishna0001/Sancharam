extends "res://tests/test_case.gd"
## Unit tests for core/save/save_system.gd and core/settings/game_settings.gd:
## serialisation, atomic write and backup, migration, damaged saves, settings round trip.

const SAVE_SYSTEM = preload("res://core/save/save_system.gd")
const GAME_SETTINGS = preload("res://core/settings/game_settings.gd")
const DIR: String = "user://test_saves"


func _fresh() -> Node:
	var abs_dir: String = ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	for f: String in DirAccess.get_files_at(abs_dir):
		DirAccess.remove_absolute(abs_dir.path_join(f))
	var s: Node = SAVE_SYSTEM.new()
	s.save_dir = DIR
	return s


func _state(x: float, hours: float) -> Dictionary:
	return {"version": SAVE_SYSTEM.VERSION, "saved_at": "now", "scene": "res://scenes/main/main.tscn",
		"nodes": {"Player": {"position": [x, 2.0, 3.0], "facing": 0.5}, "TimeOfDay": {"hours": hours}}}


func test_round_trip_keeps_every_value() -> void:
	var s: Node = _fresh()
	var data: Dictionary = _state(12.25, 18.4)
	check_eq(SAVE_SYSTEM.write_atomic(s.slot_path(0), JSON.stringify(data)), OK, "write")
	var r: Dictionary = s.read_slot(0)
	check(r["ok"], "read back: %s" % r["error"])
	check_eq(r["data"]["nodes"]["Player"]["position"][0], 12.25, "position kept")
	check_near(float(r["data"]["nodes"]["TimeOfDay"]["hours"]), 18.4, 0.0001, "clock kept")
	check(not r["used_backup"], "main file used")
	s.free()


func test_atomic_write_keeps_a_backup_and_no_temp_file() -> void:
	var s: Node = _fresh()
	var path: String = s.slot_path(0)
	SAVE_SYSTEM.write_atomic(path, JSON.stringify(_state(1.0, 9.0)))
	SAVE_SYSTEM.write_atomic(path, JSON.stringify(_state(2.0, 10.0)))
	check(FileAccess.file_exists(path), "save exists")
	check(FileAccess.file_exists(path + ".bak"), "backup of the previous save exists")
	check(not FileAccess.file_exists(path + ".tmp"), "no temp file left")
	var bak: Dictionary = SAVE_SYSTEM.parse_save(FileAccess.get_file_as_string(path + ".bak"))
	check_eq(bak["data"]["nodes"]["Player"]["position"][0], 1.0, "backup holds the older save")
	s.free()


func test_damaged_save_falls_back_to_backup() -> void:
	var s: Node = _fresh()
	var path: String = s.slot_path(0)
	SAVE_SYSTEM.write_atomic(path, JSON.stringify(_state(5.0, 7.0)))
	SAVE_SYSTEM.write_atomic(path, JSON.stringify(_state(6.0, 8.0)))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"nodes\": {\"Play")  # cut off mid-write
	f.close()
	var r: Dictionary = s.read_slot(0)
	check(r["ok"], "backup loads")
	check(r["used_backup"], "reports that the backup was used")
	check_eq(r["data"]["nodes"]["Player"]["position"][0], 5.0, "backup data")
	s.free()


func test_damaged_save_without_backup_fails_gracefully() -> void:
	var s: Node = _fresh()
	var f := FileAccess.open(s.slot_path(0), FileAccess.WRITE)
	f.store_string("garbage {{ not json")
	f.close()
	var r: Dictionary = s.read_slot(0)
	check(not r["ok"], "load refused")
	check(str(r["error"]).contains("damaged"), "clear message: %s" % r["error"])
	check(not s.read_slot(3)["ok"], "missing slot reports no save")
	check(not s.has_save(3), "has_save false for a missing slot")
	s.free()


func test_bad_contents_are_rejected() -> void:
	check(not SAVE_SYSTEM.parse_save("")["ok"], "empty")
	check(not SAVE_SYSTEM.parse_save("[1, 2, 3]")["ok"], "not an object")
	check(not SAVE_SYSTEM.parse_save("{\"version\": 99, \"nodes\": {}}")["ok"], "newer version")
	check(not SAVE_SYSTEM.parse_save("{\"version\": 1}")["ok"], "missing state")


func test_v0_saves_are_migrated() -> void:
	var r: Dictionary = SAVE_SYSTEM.parse_save("{\"player_position\": [4, 5, 6], \"player_facing\": 1.5, \"time\": 21.0}")
	check(r["ok"], "v0 parses")
	var d: Dictionary = r["data"]
	check_eq(int(d["version"]), SAVE_SYSTEM.VERSION, "upgraded to current version")
	check_eq(d["nodes"]["Player"]["position"], [4.0, 5.0, 6.0], "position moved under Player")
	check_near(float(d["nodes"]["Player"]["facing"]), 1.5, 0.0001, "facing kept")
	check_near(float(d["nodes"]["TimeOfDay"]["hours"]), 21.0, 0.0001, "clock moved under TimeOfDay")
	check_eq(d["scene"], "res://scenes/main/main.tscn", "default region")


func test_settings_round_trip() -> void:
	var path: String = "user://test_video_settings.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var g: Node = GAME_SETTINGS.new()
	g.settings_path = path
	g.load_settings()
	check_eq(g.vsync, true, "vsync on by default")
	check_near(g.resolution_scale, 1.0, 0.001, "full scale by default")
	check_eq(g.motion_blur, true, "motion blur on by default")
	g.window_mode = GAME_SETTINGS.WindowMode.FULLSCREEN
	g.resolution_scale = 0.75
	g.vsync = false
	g.motion_blur = false
	check_eq(g.save_settings(), OK, "save")
	var h: Node = GAME_SETTINGS.new()
	h.settings_path = path
	h.load_settings()
	check_eq(h.window_mode, GAME_SETTINGS.WindowMode.FULLSCREEN, "window mode restored")
	check_near(h.resolution_scale, 0.75, 0.001, "scale restored")
	check_eq(h.vsync, false, "vsync restored")
	check_eq(h.motion_blur, false, "motion blur setting restored")
	g.free()
	h.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
