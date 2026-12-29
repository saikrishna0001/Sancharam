class_name TuningGraph
extends Control
## The tuning panel's telemetry: the last 6 s of speed (amber, against the config's top speed)
## and the largest tyre slip angle (cyan, against its max slip angle). A ring buffer; the
## line arrays are allocated once.

const SECONDS: float = 6.0
const SPEED_COLOR := Color(1.0, 0.66, 0.2)
const SLIP_COLOR := Color(0.35, 0.85, 1.0)

var _speed := PackedFloat32Array()
var _slip := PackedFloat32Array()
var _head: int = 0
var _count: int = 0
var _speed_line := PackedVector2Array()
var _slip_line := PackedVector2Array()
var _speed_top: float = 1.0
var _slip_top: float = 1.0


## Adds one sample; `top` values scale the two lines; `dt` = seconds between samples.
func sample(speed_kmh: float, slip_deg: float, speed_top: float, slip_top: float, dt: float) -> void:
	var n: int = maxi(int(SECONDS / dt), 2)
	if _speed.size() != n:
		_speed.resize(n)
		_slip.resize(n)
		_speed_line.resize(n)
		_slip_line.resize(n)
		_head = 0
		_count = 0
	_speed[_head] = speed_kmh
	_slip[_head] = slip_deg
	_head = (_head + 1) % n
	_count = mini(_count + 1, n)
	_speed_top = maxf(speed_top, 1.0)
	_slip_top = maxf(slip_top, 1.0)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(1, 1, 1, 0.05))
	draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(1, 1, 1, 0.08))
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(6, 16), "SPEED", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SPEED_COLOR)
	draw_string(font, Vector2(66, 16), "SLIP", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, SLIP_COLOR)
	var n: int = _speed.size()
	if _count < 2 or n < 2:
		return
	var start: int = (_head - _count + n) % n
	for i: int in _count:
		var k: int = (start + i) % n
		var x: float = size.x * float(i) / float(n - 1)
		_speed_line[i] = Vector2(x, size.y * (1.0 - clampf(_speed[k] / _speed_top, 0.0, 1.0)))
		_slip_line[i] = Vector2(x, size.y * (1.0 - clampf(_slip[k] / _slip_top, 0.0, 1.0)))
	# draw only the filled part (slices allocate, so draw segment by segment)
	for i: int in _count - 1:
		draw_line(_speed_line[i], _speed_line[i + 1], SPEED_COLOR, 2.0)
		draw_line(_slip_line[i], _slip_line[i + 1], SLIP_COLOR, 1.5)
