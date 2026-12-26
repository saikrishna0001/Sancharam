class_name PauseMenu
extends CanvasLayer
## Pause menu (Esc / Start), styled after docs/new_references/ui/menu_style_reference.png.
## Main page: resume, save, load, settings, quit. Settings page: master volume (every
## sound), music, window mode, render scale and vsync as left/right selectors. Pauses the
## game tree and frees the mouse while open; settings are saved when leaving the page.

const VOLUME_STEPS: int = 10  ## 0%, 10% ... 100%
const SCALE_STEPS: Array[float] = [0.5, 0.6, 0.7, 0.75, 0.8, 0.9, 1.0]

@onready var _root: Control = %Root
@onready var _header: MenuHeader = %Header
@onready var _main_page: Control = %MainPage
@onready var _settings_page: Control = %SettingsPage
@onready var _status: Label = %Status
@onready var _resume: Button = %Resume
@onready var _load: Button = %Load
@onready var _master: MenuSelector = %Master
@onready var _music: MenuSelector = %Music
@onready var _window: MenuSelector = %Window
@onready var _scale: MenuSelector = %RenderScale
@onready var _vsync: MenuSelector = %VSync


func _ready() -> void:
	%Resume.pressed.connect(close)
	%Save.pressed.connect(_on_save)
	%Load.pressed.connect(_on_load)
	%Settings.pressed.connect(_show_settings)
	%Quit.pressed.connect(_on_quit)
	%Back.pressed.connect(_on_back)
	_header.back_pressed.connect(_go_back)
	for b: Button in [%Resume, %Save, %Load, %Settings, %Quit, %Back]:
		b.focus_entered.connect(AudioManager.play_ui.bind(&"select"))
	_setup_selectors()
	SaveSystem.failed.connect(_on_save_failed)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open():
		return
	_root.visible = true
	_show_main()
	_load.disabled = not SaveSystem.has_save()
	_status.text = SaveSystem.last_error.to_upper()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.play_ui(&"click")
	_resume.grab_focus.call_deferred()


func close() -> void:
	if not is_open():
		return
	if _settings_page.visible:
		_save_settings()
	_root.visible = false
	get_tree().paused = false
	AudioManager.play_ui(&"back")
	if not GameSettings.is_automated_run():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if is_open():
			_go_back()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif is_open() and event.is_action_pressed("ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()


## Back one step: settings to the main page, the main page closes the menu.
func _go_back() -> void:
	if _settings_page.visible:
		_on_back()
	else:
		close()


# ---------------------------------------------------------------- main page

func _show_main() -> void:
	_header.title = "PAUSED"
	_main_page.visible = true
	_settings_page.visible = false


func _on_save() -> void:
	if SaveSystem.save_game() == OK:
		_status.text = "GAME SAVED AT %s" % Time.get_time_string_from_system().left(5)
		_load.disabled = false
		AudioManager.play_ui(&"confirm")


func _on_load() -> void:
	AudioManager.play_ui(&"click")
	var err: Error = await SaveSystem.load_game()
	if err == OK and is_inside_tree():
		close()


func _on_save_failed(message: String) -> void:
	if is_inside_tree():
		_status.text = message.to_upper()
		AudioManager.play_ui(&"error")


func _on_quit() -> void:
	_save_settings()
	get_tree().quit()


# ---------------------------------------------------------------- settings page

func _show_settings() -> void:
	AudioManager.play_ui(&"click")
	_sync_selectors()
	_header.title = "SETTINGS"
	_main_page.visible = false
	_settings_page.visible = true
	_master.grab_focus.call_deferred()


func _on_back() -> void:
	_save_settings()
	_show_main()
	AudioManager.play_ui(&"back")
	%Settings.grab_focus.call_deferred()


func _save_settings() -> void:
	AudioManager.save_volumes()
	GameSettings.save_settings()


func _setup_selectors() -> void:
	var percents := PackedStringArray()
	for i in VOLUME_STEPS + 1:
		percents.append("%d%%" % (i * 100 / VOLUME_STEPS))
	_master.options = percents
	_music.options = percents
	_window.options = PackedStringArray(["WINDOWED", "FULLSCREEN"])
	var scales := PackedStringArray()
	for s: float in SCALE_STEPS:
		scales.append("%d%%" % roundi(s * 100.0))
	_scale.options = scales
	_vsync.options = PackedStringArray(["OFF", "ON"])

	_master.changed.connect(func(i: int) -> void: _set_volume(&"Master", i))
	_music.changed.connect(func(i: int) -> void: _set_volume(&"Music", i))
	_window.changed.connect(func(i: int) -> void:
		GameSettings.set_window_mode(i as GameSettings.WindowMode)
		AudioManager.play_ui(&"toggle"))
	_scale.changed.connect(func(i: int) -> void:
		GameSettings.set_resolution_scale(SCALE_STEPS[i])
		AudioManager.play_ui(&"toggle"))
	_vsync.changed.connect(func(i: int) -> void:
		GameSettings.set_vsync(i == 1)
		AudioManager.play_ui(&"toggle"))
	for s: MenuSelector in [_master, _music, _window, _scale, _vsync]:
		s.focus_entered.connect(AudioManager.play_ui.bind(&"select"))


func _set_volume(bus: StringName, step_index: int) -> void:
	AudioManager.set_volume(bus, float(step_index) / VOLUME_STEPS)
	AudioManager.play_ui(&"toggle")


## Shows the live values (they may have changed since the page was last open).
func _sync_selectors() -> void:
	_master.index = roundi(AudioManager.get_volume(&"Master") * VOLUME_STEPS)
	_music.index = roundi(AudioManager.get_volume(&"Music") * VOLUME_STEPS)
	_window.index = int(GameSettings.window_mode)
	var best: int = 0
	for i in SCALE_STEPS.size():
		if absf(SCALE_STEPS[i] - GameSettings.resolution_scale) < absf(SCALE_STEPS[best] - GameSettings.resolution_scale):
			best = i
	_scale.index = best
	_vsync.index = 1 if GameSettings.vsync else 0
