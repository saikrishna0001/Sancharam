extends CanvasLayer
## Debug overlay autoload (F3 / action "toggle_debug_overlay").
## Shows frame timing, render counters, memory and platform info.
## Text refreshes a few times per second, not every frame, to keep allocations low.

const REFRESH_INTERVAL: float = 0.25
const MIB: float = 1024.0 * 1024.0

@export var start_visible: bool = false

var _panel: PanelContainer
var _label: Label
var _time_since_refresh: float = 0.0
var _static_info: String = ""


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_static_info = _make_static_info()
	_panel.visible = start_visible or OS.get_cmdline_user_args().has("--debug-overlay")
	if _panel.visible:
		_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug_overlay"):
		_panel.visible = not _panel.visible
		if _panel.visible:
			_refresh()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _panel.visible:
		return
	_time_since_refresh += delta
	if _time_since_refresh >= REFRESH_INTERVAL:
		_time_since_refresh = 0.0
		_refresh()


func _refresh() -> void:
	var fps: float = Performance.get_monitor(Performance.TIME_FPS)
	var frame_ms: float = 1000.0 / maxf(fps, 0.001)
	var process_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var physics_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var objects: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var vram_mib: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MIB
	var static_mib: float = Performance.get_monitor(Performance.MEMORY_STATIC) / MIB
	var clock: String = ""
	var tod: Node = get_tree().get_first_node_in_group(&"time_of_day")
	if tod:
		clock = "time %s (%s)  T: next\n" % [tod.call(&"clock_text"), tod.call(&"nearest_preset_id")]
	_label.text = (
		"FPS %d  (%.2f ms)\nprocess %.2f ms  physics %.2f ms\ndraw calls %d  objects %d\nprimitives %d\nVRAM %.1f MiB  static %.1f MiB\n%s%s"
		% [fps, frame_ms, process_ms, physics_ms, draw_calls, objects, primitives, vram_mib, static_mib, clock, _static_info]
	)


func _make_static_info() -> String:
	var method: String = RenderingServer.get_current_rendering_method()
	var driver: String = RenderingServer.get_current_rendering_driver_name()
	var adapter: String = RenderingServer.get_video_adapter_name()
	var build: String = "debug" if OS.is_debug_build() else "release"
	return "%s / %s\n%s\n%s %s  Godot %s" % [
		method, driver, adapter, OS.get_name(), build, Engine.get_version_info().string
	]


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "Panel"
	_panel.position = Vector2(8.0, 8.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.168627, 0.141176, 0.219608, 0.78)  # ink #2B2438
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8.0)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	_label = Label.new()
	_label.name = "Stats"
	_label.add_theme_color_override("font_color", Color(0.94902, 0.894118, 0.768627))  # cream #F2E4C4
	_label.add_theme_font_size_override("font_size", 14)
	_panel.add_child(_label)
