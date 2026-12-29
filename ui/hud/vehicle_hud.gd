class_name VehicleHud
extends CanvasLayer
## Vehicle read-out: speed, gear, rpm and the surface under the wheels (bottom right).
## Lab: `vehicle` is set directly and the controls are listed (`show_help`).
## World (`follow_player`): follows the player's VehicleUser - the read-out shows only while
## riding, and a prompt at the bottom centre says what F does ("F  RIDE", "F  GET OFF").
## The camera view's name shows at the top for a moment when V changes it. Amber arrows
## above the speed flash with the indicators; the info line names the beam when it is on.
## Updates ten times a second (text changes allocate).

const THEME: Theme = preload("res://ui/theme/sancharam_theme.tres")
const LAB_HELP: String = "W/S  THROTTLE / BRAKE (HOLD S TO REVERSE)   A/D  STEER   SPACE  HANDBRAKE\nR  RESET   V  CAMERA VIEW   TAB  SWITCH VEHICLE   F4  TUNING   F5  FORCES   ESC  MENU\nL  LIGHTS (LOW / HIGH / OFF)   SHIFT+A / SHIFT+D  INDICATORS   P  HAZARD LIGHTS   H  HORN"
const SIGNAL_COLOR := Color(1.0, 0.62, 0.12)
const VIEW_LABEL_SECONDS: float = 1.6

@export var vehicle: VehicleBase
@export var show_help: bool = true
@export var follow_player: bool = false

var _speed := Label.new()
var _info := Label.new()
var _help := Label.new()
var _prompt_panel := PanelContainer.new()
var _prompt := Label.new()
var _timer: float = 0.0
var _user: VehicleUser
var _view := Label.new()
var _view_time: float = 0.0
var _sig_l := Label.new()
var _sig_r := Label.new()


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.theme = THEME
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_speed.add_theme_font_size_override(&"font_size", 64)
	_info.add_theme_font_size_override(&"font_size", 26)
	_help.add_theme_font_size_override(&"font_size", 22)
	for l: Label in [_speed, _info, _help]:
		l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override(&"outline_size", 6)
		root.add_child(l)
	_speed.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_speed.offset_left = -260
	_speed.offset_top = -130
	_speed.offset_right = -36
	_speed.offset_bottom = -64
	_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_info.offset_left = -560
	_info.offset_top = -64
	_info.offset_right = -36
	_info.offset_bottom = -28
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for pair: Array in [[_sig_l, "<", -270.0], [_sig_r, ">", -96.0]]:
		var l: Label = pair[0]
		l.text = pair[1]
		l.add_theme_font_size_override(&"font_size", 56)
		l.add_theme_color_override(&"font_color", SIGNAL_COLOR)
		l.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override(&"outline_size", 6)
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		l.offset_left = pair[2]
		l.offset_right = (pair[2] as float) + 60.0
		l.offset_top = -200.0
		l.offset_bottom = -130.0
		l.visible = false
		root.add_child(l)
	_help.position = Vector2(24, 20)
	_help.text = LAB_HELP
	_help.visible = show_help

	# Prompt: white text on a dark tab, like the menu headings.
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.05, 0.07, 0.72)
	box.set_corner_radius_all(3)
	box.set_content_margin_all(10.0)
	box.content_margin_left = 22.0
	box.content_margin_right = 22.0
	_prompt_panel.add_theme_stylebox_override(&"panel", box)
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_theme_font_size_override(&"font_size", 30)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_panel.add_child(_prompt)
	var strip := CenterContainer.new()  # full-width strip near the bottom; the tab sits centred
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.anchor_left = 0.0
	strip.anchor_right = 1.0
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_top = -190.0
	strip.offset_bottom = -110.0
	strip.add_child(_prompt_panel)
	root.add_child(strip)
	_prompt_panel.visible = false
	if follow_player:
		_set_readout_visible(false)
	_view.add_theme_font_size_override(&"font_size", 34)
	_view.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	_view.add_theme_constant_override(&"outline_size", 6)
	_view.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view.anchor_left = 0.0
	_view.anchor_right = 1.0
	_view.offset_top = 70.0
	_view.offset_bottom = 120.0
	_view.visible = false
	root.add_child(_view)
	_connect_camera.call_deferred()


func _connect_camera() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"chase_camera"):
		var cam := node as ChaseCamera
		if cam and not cam.view_changed.is_connected(_on_view_changed):
			cam.view_changed.connect(_on_view_changed)


func _on_view_changed(view_name: String) -> void:
	_view.text = view_name
	_view.visible = true
	_view.modulate.a = 1.0
	_view_time = VIEW_LABEL_SECONDS


func _process(delta: float) -> void:
	if _view_time > 0.0:
		_view_time -= delta
		_view.modulate.a = clampf(_view_time / 0.4, 0.0, 1.0)
		_view.visible = _view_time > 0.0
	_update_signals()
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.1
	if follow_player:
		_follow()
	if vehicle == null or vehicle.gearbox == null:
		return
	var g: int = vehicle.gearbox.gear
	var gear: String = "R" if g < 0 else ("N" if g == 0 else str(g))
	var surface: StringName = vehicle.wheels[0].surface if not vehicle.wheels.is_empty() else &""
	_speed.text = "%d KM/H" % roundi(vehicle.speed_kmh())
	_info.text = "GEAR %s   %d RPM   %s" % [gear, roundi(vehicle.rpm / 50.0) * 50, String(surface).to_upper()]
	var bike := vehicle as Motorbike
	if bike:
		_info.text = "LEAN %d   " % roundi(rad_to_deg(bike.visual_lean)) + _info.text
	if vehicle.lights and vehicle.lights.beam != VehicleLights.Beam.OFF:
		_info.text = VehicleLights.beam_name(vehicle.lights.beam) + "   " + _info.text


## Every frame (visibility only, no text): the arrows follow the flashers exactly.
func _update_signals() -> void:
	var lit := Vector2i.ZERO
	if vehicle and vehicle.lights and _speed.visible:
		lit = vehicle.lights.lit_indicators()
	_sig_l.visible = lit.x == 1
	_sig_r.visible = lit.y == 1


func _follow() -> void:
	if _user == null:
		_user = get_tree().get_first_node_in_group(&"vehicle_user") as VehicleUser
		if _user == null:
			return
	vehicle = _user.vehicle
	_set_readout_visible(vehicle != null)
	var text: String = ""
	if _user.message_time > 0.0:
		text = _user.message
	elif vehicle:
		text = "F  %s     V  VIEW     L  LIGHTS" % vehicle.exit_verb
	elif _user.nearby:
		text = "F  " + _user.nearby.enter_verb
	_prompt.text = text
	_prompt_panel.visible = text != ""
	# Riding: the reminder sits low and small; on foot the offer is clearer.
	_prompt.add_theme_font_size_override(&"font_size", 22 if vehicle and _user.message_time <= 0.0 else 30)


func _set_readout_visible(on: bool) -> void:
	_speed.visible = on
	_info.visible = on
