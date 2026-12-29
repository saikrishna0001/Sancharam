extends SceneTree
## Writes the game's input actions and physics layer names into project.godot.
## Run from the project folder:  godot --headless -s tools/setup_input.gd
## Safe to re-run: it replaces these actions and keeps every other setting.

const MOVE_DEADZONE: float = 0.2
const LOOK_DEADZONE: float = 0.15


func _init() -> void:
	_action("move_forward", MOVE_DEADZONE, [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_back", MOVE_DEADZONE, [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("move_left", MOVE_DEADZONE, [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", MOVE_DEADZONE, [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("look_left", LOOK_DEADZONE, [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action("look_right", LOOK_DEADZONE, [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action("look_up", LOOK_DEADZONE, [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action("look_down", LOOK_DEADZONE, [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	_action("jump", 0.5, [_key(KEY_SPACE), _button(JOY_BUTTON_A)])
	_action("sprint", 0.5, [_key(KEY_SHIFT), _button(JOY_BUTTON_LEFT_STICK), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("interact", 0.5, [_key(KEY_E), _button(JOY_BUTTON_X)])
	_action("pause", 0.5, [_key(KEY_ESCAPE), _button(JOY_BUTTON_START)])
	_action("camera_zoom_in", 0.5, [_button(JOY_BUTTON_DPAD_UP)])
	_action("camera_zoom_out", 0.5, [_button(JOY_BUTTON_DPAD_DOWN)])
	_action("time_of_day_next", 0.5, [_key(KEY_T), _button(JOY_BUTTON_DPAD_RIGHT)])
	_action("vehicle_throttle", 0.1, [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])
	_action("vehicle_brake", 0.1, [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_action("vehicle_steer_left", MOVE_DEADZONE, [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("vehicle_steer_right", MOVE_DEADZONE, [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("vehicle_handbrake", 0.5, [_key(KEY_SPACE), _button(JOY_BUTTON_B)])
	_action("vehicle_reset", 0.5, [_key(KEY_R), _button(JOY_BUTTON_DPAD_LEFT)])
	_action("vehicle_enter_exit", 0.5, [_key(KEY_F), _button(JOY_BUTTON_Y)])
	_action("toggle_tuning_panel", 0.5, [_key(KEY_F4)])  # live vehicle tuning (TuningPanel)
	_action("toggle_vehicle_debug", 0.5, [_key(KEY_F5)])  # suspension rays and tyre forces
	_action("vehicle_camera", 0.5, [_key(KEY_V), _button(JOY_BUTTON_BACK)])
	_action("lab_switch_vehicle", 0.5, [_key(KEY_TAB), _button(JOY_BUTTON_DPAD_DOWN)])
	_action("vehicle_lights", 0.5, [_key(KEY_L), _button(JOY_BUTTON_RIGHT_STICK)])
	_action("vehicle_indicator_left", 0.5, [_key_shift(KEY_A), _key_shift(KEY_LEFT), _button(JOY_BUTTON_LEFT_SHOULDER)])
	_action("vehicle_indicator_right", 0.5, [_key_shift(KEY_D), _key_shift(KEY_RIGHT), _button(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("vehicle_hazard", 0.5, [_key(KEY_P), _button(JOY_BUTTON_DPAD_UP)])  # parking / hazard lights
	_action("vehicle_horn", 0.5, [_key(KEY_H), _button(JOY_BUTTON_LEFT_STICK)])
	ProjectSettings.set_setting("layer_names/3d_physics/layer_1", "world")
	ProjectSettings.set_setting("layer_names/3d_physics/layer_2", "player")
	ProjectSettings.set_setting("layer_names/3d_physics/layer_3", "vehicles")
	ProjectSettings.set_setting("layer_names/3d_physics/layer_4", "triggers")
	var err: Error = ProjectSettings.save()
	print("setup_input: ", error_string(err))
	quit(0 if err == OK else 1)


func _action(action: String, deadzone: float, events: Array[InputEvent]) -> void:
	ProjectSettings.set_setting("input/" + action, {"deadzone": deadzone, "events": events})


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


## The key with Shift held (Shift+A / Shift+D: indicators while A / D steer).
func _key_shift(code: Key) -> InputEventKey:
	var e := _key(code)
	e.shift_pressed = true
	return e


func _button(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e
