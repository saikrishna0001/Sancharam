extends Node
## Autoload "GameSettings": display settings saved in user://settings.cfg, section [video]
## (AudioManager keeps the [audio] section of the same file). Applied at start.
## Automated runs (headless, bench, shots, walk tests, or `-- --automated` for scripted
## checks) keep their own window and vsync, so a saved fullscreen never changes a test.
## (Godot removes engine flags such as --resolution from the arguments a game can read, so
## they cannot be used to detect a test run.)

signal changed

enum WindowMode { WINDOWED, FULLSCREEN }

const SECTION: String = "video"
const AUTOMATED_USER_ARGS: Array[String] = ["--shot", "--bench", "--walk-test", "--climb-test",
	"--max-fps", "--automated", "--drive-test", "--ride-test", "--course-test"]

## Where settings are saved; tests point this at a scratch file.
var settings_path: String = "user://settings.cfg"
var window_mode: WindowMode = WindowMode.WINDOWED
var resolution_scale: float = 1.0  ## 3D render scale, 0.5..1.0 (FSR upscaling below 1)
var vsync: bool = true
var motion_blur: bool = true  ## speed blur while driving (ChaseCamera)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	# `-- --motion-blur=on|off` for comparisons and benches; this run only, never saved.
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--motion-blur="):
			motion_blur = a.trim_prefix("--motion-blur=") != "off"
	apply()


func set_window_mode(mode: WindowMode) -> void:
	window_mode = mode
	_changed()


func set_resolution_scale(value: float) -> void:
	resolution_scale = clampf(snappedf(value, 0.05), 0.5, 1.0)
	_changed()


func set_vsync(on: bool) -> void:
	vsync = on
	_changed()


func set_motion_blur(on: bool) -> void:
	motion_blur = on
	_changed()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)  # a missing file keeps the defaults
	window_mode = clampi(int(cfg.get_value(SECTION, "window_mode", WindowMode.WINDOWED)), 0, 1) as WindowMode
	resolution_scale = clampf(float(cfg.get_value(SECTION, "resolution_scale", 1.0)), 0.5, 1.0)
	vsync = bool(cfg.get_value(SECTION, "vsync", true))
	motion_blur = bool(cfg.get_value(SECTION, "motion_blur", true))


## Writes the [video] section, keeping the file's other sections.
func save_settings() -> Error:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	cfg.set_value(SECTION, "window_mode", int(window_mode))
	cfg.set_value(SECTION, "resolution_scale", resolution_scale)
	cfg.set_value(SECTION, "vsync", vsync)
	cfg.set_value(SECTION, "motion_blur", motion_blur)
	return cfg.save(settings_path)


func apply() -> void:
	var viewport: Viewport = get_viewport()
	if viewport:
		viewport.scaling_3d_scale = resolution_scale
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if resolution_scale >= 0.999 \
				else Viewport.SCALING_3D_MODE_FSR
	if is_automated_run():
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var want: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN \
			if window_mode == WindowMode.FULLSCREEN else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)


static func is_automated_run() -> bool:
	if DisplayServer.get_name() == "headless":
		return true
	for a: String in OS.get_cmdline_user_args():
		for flag: String in AUTOMATED_USER_ARGS:
			if a.begins_with(flag):
				return true
	return false


func _changed() -> void:
	apply()
	changed.emit()
