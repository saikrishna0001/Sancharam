class_name VehicleHud
extends CanvasLayer
## Lab read-out: speed, gear, rpm and the surface under the wheels, plus the controls.
## Updates ten times a second (text changes allocate).

const THEME: Theme = preload("res://ui/theme/sancharam_theme.tres")

@export var vehicle: VehicleBase

var _speed := Label.new()
var _info := Label.new()
var _help := Label.new()
var _timer: float = 0.0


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
	_help.position = Vector2(24, 20)
	_help.text = "W/S  THROTTLE / BRAKE (HOLD S TO REVERSE)   A/D  STEER   SPACE  HANDBRAKE\nR  RESET   V  SWITCH VEHICLE   F4  DEBUG   ESC  MENU"


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or vehicle == null or vehicle.gearbox == null:
		return
	_timer = 0.1
	var g: int = vehicle.gearbox.gear
	var gear: String = "R" if g < 0 else ("N" if g == 0 else str(g))
	var surface: StringName = vehicle.wheels[0].surface if not vehicle.wheels.is_empty() else &""
	_speed.text = "%d KM/H" % roundi(vehicle.speed_kmh())
	_info.text = "GEAR %s   %d RPM   %s" % [gear, roundi(vehicle.rpm / 50.0) * 50, String(surface).to_upper()]
	var bike := vehicle as Motorbike
	if bike:
		_info.text = "LEAN %d   " % roundi(rad_to_deg(bike.visual_lean)) + _info.text
