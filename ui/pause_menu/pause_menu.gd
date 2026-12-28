class_name PauseMenu
extends CanvasLayer
## Pause menu (Esc / Start), styled after docs/new_references/ui/menu_style_reference.png:
## centred over a blurred, lightly shaded view of the game.
## Pages: main (resume, save, load, settings, quit in red), settings (master volume and
## music with sliders, screen, render scale with a slider, vsync) and a quit confirmation.
## Saving closes the menu and shows a "GAME SAVED" tab at the top of the screen.
## Sounds: a soft blip when focus moves, a press sound on buttons, dial ticks on sliders.

const VOLUME_STEPS: int = 10  ## 0%, 10% ... 100%
const SCALE_STEPS: Array[float] = [0.5, 0.6, 0.7, 0.75, 0.8, 0.9, 1.0]
const BLUR_FADE: float = 0.2

@onready var _root: Control = %Root
@onready var _blur: ColorRect = %Blur
@onready var _header: MenuHeader = %Header
@onready var _main_page: Control = %MainPage
@onready var _settings_page: Control = %SettingsPage
@onready var _quit_page: Control = %QuitPage
@onready var _status: Label = %Status
@onready var _resume: Button = %Resume
@onready var _load: Button = %Load
@onready var _master: MenuSelector = %Master
@onready var _music: MenuSelector = %Music
@onready var _screen: MenuSelector = %Screen
@onready var _scale: MenuSelector = %RenderScale
@onready var _vsync: MenuSelector = %VSync
@onready var _motion_blur: MenuSelector = %MotionBlur
@onready var _toast: MenuToast = %Toast

var _quiet_focus: bool = false  ## true while the menu moves focus itself (no blip)
var _blur_tween: Tween


func _ready() -> void:
	%Resume.pressed.connect(close)
	%Save.pressed.connect(_on_save)
	%Load.pressed.connect(_on_load)
	%Settings.pressed.connect(_show_settings)
	%Quit.pressed.connect(_show_quit)
	%Back.pressed.connect(_on_back)
	%GoBack.pressed.connect(_on_back)
	%YesQuit.pressed.connect(_on_quit)
	_header.back_pressed.connect(_go_back)
	for c: Control in [%Resume, %Save, %Load, %Settings, %Quit, %Back, %GoBack, %YesQuit,
			_master, _music, _screen, _scale, _vsync, _motion_blur]:
		c.focus_entered.connect(_on_focus_moved)
	_setup_selectors()
	SaveSystem.failed.connect(_on_save_failed)


func is_open() -> bool:
	return _root.visible


func open() -> void:
	if is_open():
		return
	_root.visible = true
	_show_page(_main_page, "PAUSED", _resume)
	_load.disabled = not SaveSystem.has_save()
	_status.text = SaveSystem.last_error.to_upper()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fade_blur(1.0)
	AudioManager.play_ui(&"open")


func close() -> void:
	if not is_open():
		return
	if _settings_page.visible:
		_save_settings()
	_root.visible = false
	_blur.material.set(&"shader_parameter/amount", 0.0)
	get_tree().paused = false
	AudioManager.play_ui(&"close")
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


## Back one step: settings or quit page to the main page; the main page closes the menu.
func _go_back() -> void:
	if _settings_page.visible or _quit_page.visible:
		_on_back()
	else:
		close()


func _show_page(page: Control, title: String, focus: Control) -> void:
	_header.title = title
	for p: Control in [_main_page, _settings_page, _quit_page]:
		p.visible = p == page
	_quiet_focus = true
	focus.grab_focus.call_deferred()
	(func() -> void: _quiet_focus = false).call_deferred()


func _on_focus_moved() -> void:
	if not _quiet_focus:
		AudioManager.play_ui(&"navigate")


func _fade_blur(to: float) -> void:
	if _blur_tween:
		_blur_tween.kill()
	_blur.material.set(&"shader_parameter/amount", 0.0)
	_blur_tween = create_tween()
	_blur_tween.tween_property(_blur.material, ^"shader_parameter/amount", to, BLUR_FADE)


# ---------------------------------------------------------------- main page

func _on_save() -> void:
	close()
	if SaveSystem.save_game() == OK:
		_toast.show_message("GAME SAVED")
		AudioManager.play_ui(&"confirm")


func _on_load() -> void:
	AudioManager.play_ui(&"press")
	var err: Error = await SaveSystem.load_game()
	if err == OK and is_inside_tree():
		close()


func _on_save_failed(message: String) -> void:
	if not is_inside_tree():
		return
	AudioManager.play_ui(&"error")
	if is_open():
		_status.text = message.to_upper()
	else:
		_toast.show_message("SAVE FAILED", 2.5)


func _show_quit() -> void:
	AudioManager.play_ui(&"press")
	_show_page(_quit_page, "QUIT GAME", %GoBack)


func _on_quit() -> void:
	AudioManager.play_ui(&"press")
	_save_settings()
	get_tree().quit()


# ---------------------------------------------------------------- settings page

func _show_settings() -> void:
	AudioManager.play_ui(&"press")
	_sync_selectors()
	_show_page(_settings_page, "SETTINGS", _master)


func _on_back() -> void:
	var from: Control = %Settings if _settings_page.visible else %Quit
	if _settings_page.visible:
		_save_settings()
	AudioManager.play_ui(&"back")
	_show_page(_main_page, "PAUSED", from)


func _save_settings() -> void:
	AudioManager.save_volumes()
	GameSettings.save_settings()


func _setup_selectors() -> void:
	var percents := PackedStringArray()
	for i in VOLUME_STEPS + 1:
		percents.append("%d%%" % (i * 100 / VOLUME_STEPS))
	_master.options = percents
	_music.options = percents
	_screen.options = PackedStringArray(["WINDOWED", "FULL SCREEN"])
	var scales := PackedStringArray()
	for s: float in SCALE_STEPS:
		scales.append("%d%%" % roundi(s * 100.0))
	_scale.options = scales
	_vsync.options = PackedStringArray(["OFF", "ON"])
	_motion_blur.options = PackedStringArray(["OFF", "ON"])

	_master.changed.connect(func(i: int) -> void:
		AudioManager.set_volume(&"Master", float(i) / VOLUME_STEPS)
		_tick(_master))
	_music.changed.connect(func(i: int) -> void:
		AudioManager.set_volume(&"Music", float(i) / VOLUME_STEPS)
		_tick(_music))
	_scale.changed.connect(func(i: int) -> void:
		GameSettings.set_resolution_scale(SCALE_STEPS[i])
		_tick(_scale))
	_screen.changed.connect(func(i: int) -> void:
		GameSettings.set_window_mode(i as GameSettings.WindowMode)
		AudioManager.play_ui(&"switch"))
	_vsync.changed.connect(func(i: int) -> void:
		GameSettings.set_vsync(i == 1)
		AudioManager.play_ui(&"switch"))
	_motion_blur.changed.connect(func(i: int) -> void:
		GameSettings.set_motion_blur(i == 1)
		AudioManager.play_ui(&"switch"))


## A dial tick whose pitch rises with the slider's value.
func _tick(selector: MenuSelector) -> void:
	AudioManager.play_ui(&"tick", lerpf(0.85, 1.3, selector.ratio()))


## Shows the live values (they may have changed since the page was last open).
func _sync_selectors() -> void:
	_master.index = roundi(AudioManager.get_volume(&"Master") * VOLUME_STEPS)
	_music.index = roundi(AudioManager.get_volume(&"Music") * VOLUME_STEPS)
	_screen.index = int(GameSettings.window_mode)
	var best: int = 0
	for i in SCALE_STEPS.size():
		if absf(SCALE_STEPS[i] - GameSettings.resolution_scale) < absf(SCALE_STEPS[best] - GameSettings.resolution_scale):
			best = i
	_scale.index = best
	_vsync.index = 1 if GameSettings.vsync else 0
	_motion_blur.index = 1 if GameSettings.motion_blur else 0
