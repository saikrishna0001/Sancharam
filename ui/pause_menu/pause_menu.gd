class_name PauseMenu
extends CanvasLayer
## Pause menu (Esc / Start): resume, save, load, settings, quit. Pauses the game tree and
## frees the mouse while open. The settings page edits audio volumes (AudioManager) and
## display options (GameSettings); both are saved to user://settings.cfg on Back.

const VOLUME_ROWS: Array = [
	[&"Master", "Master volume"], [&"Music", "Music"], [&"SFX", "Effects"],
	[&"Ambience", "Ambience"], [&"UI", "Interface"],
]

@onready var _root: Control = %Root
@onready var _main_panel: Control = %MainPanel
@onready var _settings_panel: Control = %SettingsPanel
@onready var _grid: GridContainer = %Grid
@onready var _status: Label = %Status
@onready var _resume: Button = %Resume
@onready var _load: Button = %Load

var _window_mode: OptionButton
var _scale_slider: HSlider
var _scale_value: Label
var _vsync: CheckButton


func _ready() -> void:
	%Resume.pressed.connect(close)
	%Save.pressed.connect(_on_save)
	%Load.pressed.connect(_on_load)
	%Settings.pressed.connect(_show_settings)
	%Quit.pressed.connect(_on_quit)
	%Back.pressed.connect(_on_back)
	_build_settings()
	for b: Button in [%Resume, %Save, %Load, %Settings, %Quit, %Back]:
		b.focus_entered.connect(AudioManager.play_ui.bind(&"select"))
	SaveSystem.failed.connect(_on_save_failed)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open():
		return
	_root.visible = true
	_main_panel.visible = true
	_settings_panel.visible = false
	_load.disabled = not SaveSystem.has_save()
	_status.text = "" if SaveSystem.last_error == "" else SaveSystem.last_error
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_ui(&"click")
	_resume.grab_focus.call_deferred()


func close() -> void:
	if not is_open():
		return
	if _settings_panel.visible:
		_save_settings()
	_root.visible = false
	get_tree().paused = false
	AudioManager.play_ui(&"back")
	if DisplayServer.get_name() != "headless" and not GameSettings.is_automated_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if not is_open():
			open()
		elif _settings_panel.visible:
			_on_back()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed("ui_cancel"):
		if _settings_panel.visible:
			_on_back()
		else:
			close()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- main page

func _on_save() -> void:
	if SaveSystem.save_game() == OK:
		_status.text = "Game saved at %s." % Time.get_time_string_from_system().left(5)
		_load.disabled = false
		AudioManager.play_ui(&"confirm")


func _on_load() -> void:
	AudioManager.play_ui(&"click")
	var err: Error = await SaveSystem.load_game()
	if err == OK and is_inside_tree():
		close()


func _on_save_failed(message: String) -> void:
	if is_inside_tree():
		_status.text = message
		AudioManager.play_ui(&"error")


func _on_quit() -> void:
	_save_settings()
	get_tree().quit()


# ---------------------------------------------------------------- settings page

func _show_settings() -> void:
	AudioManager.play_ui(&"click")
	_sync_settings()
	_main_panel.visible = false
	_settings_panel.visible = true
	(_grid.get_child(1) as Control).grab_focus.call_deferred()


func _on_back() -> void:
	_save_settings()
	_settings_panel.visible = false
	_main_panel.visible = true
	AudioManager.play_ui(&"back")
	%Settings.grab_focus.call_deferred()


func _save_settings() -> void:
	AudioManager.save_volumes()
	GameSettings.save_settings()


func _build_settings() -> void:
	for row: Array in VOLUME_ROWS:
		var bus: StringName = row[0]
		var value_label := _value_label()
		var slider := _slider(0.0, 100.0, 5.0)
		slider.value_changed.connect(func(v: float) -> void:
			AudioManager.set_volume(bus, v / 100.0)
			value_label.text = "%d%%" % roundi(v))
		slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play_ui(&"toggle"))
		slider.set_meta(&"bus", bus)
		_add_row(row[1], slider, value_label)

	_window_mode = OptionButton.new()
	_window_mode.add_item("Windowed", GameSettings.WindowMode.WINDOWED)
	_window_mode.add_item("Fullscreen", GameSettings.WindowMode.FULLSCREEN)
	_window_mode.item_selected.connect(func(i: int) -> void:
		GameSettings.set_window_mode(_window_mode.get_item_id(i) as GameSettings.WindowMode)
		AudioManager.play_ui(&"toggle"))
	_add_row("Window", _window_mode, Control.new())

	_scale_value = _value_label()
	_scale_slider = _slider(50.0, 100.0, 5.0)
	_scale_slider.value_changed.connect(func(v: float) -> void:
		GameSettings.set_resolution_scale(v / 100.0)
		_scale_value.text = "%d%%" % roundi(v))
	_add_row("Render scale", _scale_slider, _scale_value)

	_vsync = CheckButton.new()
	_vsync.text = "On"
	_vsync.toggled.connect(func(on: bool) -> void:
		GameSettings.set_vsync(on)
		_vsync.text = "On" if on else "Off"
		AudioManager.play_ui(&"toggle"))
	_add_row("VSync", _vsync, Control.new())


## Shows the live values (they may have changed since the page was built).
func _sync_settings() -> void:
	for child: Node in _grid.get_children():
		var slider := child as HSlider
		if slider and slider.has_meta(&"bus"):
			slider.value = roundf(AudioManager.get_volume(slider.get_meta(&"bus")) * 20.0) * 5.0
	_window_mode.select(_window_mode.get_item_index(GameSettings.window_mode))
	_scale_slider.value = GameSettings.resolution_scale * 100.0
	_vsync.button_pressed = GameSettings.vsync


func _add_row(title: String, control: Control, value: Control) -> void:
	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(170, 0)
	_grid.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 300.0)
	_grid.add_child(control)
	value.custom_minimum_size = Vector2(64, 0)
	_grid.add_child(value)


func _slider(lo: float, hi: float, step: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return s


func _value_label() -> Label:
	var l := Label.new()
	l.theme_type_variation = &"HintLabel"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return l
