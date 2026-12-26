@tool
class_name MenuSelector
extends Control
## One setting row: framed left/right arrows around a small caption and a big value, and
## optionally a slider bar under the value. Left/right (keys, D-pad, stick), clicking an
## arrow, or dragging along the bar steps through `options` (one `changed` per step, so
## the menu can tick like a dial). The focused row grows and its arrows turn solid white.

signal changed(index: int)

@export var caption: String = "SETTING":
	set(v):
		caption = v
		queue_redraw()
@export var options: PackedStringArray = PackedStringArray(["OFF", "ON"]):
	set(v):
		options = v
		index = clampi(index, 0, maxi(v.size() - 1, 0))
		queue_redraw()
@export var index: int = 0:
	set(v):
		index = clampi(v, 0, maxi(options.size() - 1, 0))
		queue_redraw()
@export var show_bar: bool = false:
	set(v):
		show_bar = v
		custom_minimum_size.y = 98.0 if v else 84.0
		queue_redraw()
@export var caption_size: int = 20
@export var value_size: int = 34

const ARROW: float = 60.0
const ARROW_FOCUSED: float = 72.0
const BAR_GAP: float = 30.0  ## space between an arrow and the bar
const GRABBER: float = 14.0

var _dragging: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(0, 84)
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(func() -> void:
		if not Engine.is_editor_hint():
			grab_focus())


func value_text() -> String:
	return options[index] if index < options.size() else ""


## 0..1 position of the current option (for the bar and rising tick pitch).
func ratio() -> float:
	return float(index) / maxf(options.size() - 1, 1)


## Moves to option `next`; returns true if it changed.
func set_index_by_user(next: int) -> bool:
	next = clampi(next, 0, options.size() - 1)
	if next == index:
		return false
	index = next
	changed.emit(index)
	return true


func step(dir: int) -> bool:
	return set_index_by_user(index + dir)


func _arrow_rect(dir: int) -> Rect2:
	var s: float = ARROW_FOCUSED if has_focus() else ARROW
	var inset: float = 0.0 if has_focus() else (ARROW_FOCUSED - ARROW) * 0.5
	var x: float = inset if dir < 0 else size.x - inset - s
	return Rect2(Vector2(x, (size.y - s) * 0.5), Vector2(s, s))


func _bar_rect() -> Rect2:
	var x0: float = ARROW_FOCUSED + BAR_GAP
	return Rect2(Vector2(x0, size.y * 0.5 + 26.0), Vector2(size.x - 2.0 * x0, 6.0))


func _draw() -> void:
	var focused: bool = has_focus()
	for dir: int in [-1, 1]:
		var r: Rect2 = _arrow_rect(dir)
		MenuStyle.framed_square(self, r, focused)
		var ink: Color = MenuStyle.INK if focused else MenuStyle.WHITE
		MenuStyle.chevron(self, r, dir, ink, 3.0 if focused else 6.0)
	var font: Font = get_theme_default_font()
	var cx: float = size.x * 0.5
	var mid: float = size.y * 0.5
	var y_cap: float = mid - (22.0 if show_bar else 8.0)
	var cap_w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size).x
	draw_string(font, Vector2(cx - cap_w * 0.5, y_cap), caption, HORIZONTAL_ALIGNMENT_LEFT, -1,
			caption_size, MenuStyle.WHITE if focused else MenuStyle.WHITE_DIM)
	var val: String = value_text()
	var val_w: float = font.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, value_size).x
	draw_string(font, Vector2(cx - val_w * 0.5, y_cap + value_size * 0.95), val, HORIZONTAL_ALIGNMENT_LEFT,
			-1, value_size, MenuStyle.WHITE)
	if show_bar:
		var bar: Rect2 = _bar_rect()
		var y: float = bar.get_center().y
		draw_line(Vector2(bar.position.x, y), Vector2(bar.end.x, y), MenuStyle.WHITE_SOFT, 2.0)
		var fill_x: float = bar.position.x + bar.size.x * ratio()
		draw_line(Vector2(bar.position.x, y), Vector2(fill_x, y), MenuStyle.WHITE, 5.0)
		for x: float in [bar.position.x, bar.end.x]:
			draw_rect(Rect2(Vector2(x - 3.0, y - 3.0), Vector2(6.0, 6.0)), MenuStyle.WHITE)
		var g: float = GRABBER + (4.0 if focused else 0.0)
		var grab := Rect2(Vector2(fill_x - g * 0.5, y - g * 0.5), Vector2(g, g))
		draw_rect(grab, MenuStyle.WHITE)
		draw_rect(grab.grow(-3.5), MenuStyle.INK if focused else MenuStyle.WHITE_SOFT)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		step(1)
		accept_event()
	var mb := event as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if not mb.pressed:
			_dragging = false
			return
		for dir: int in [-1, 1]:
			if _arrow_rect(dir).grow(6.0).has_point(mb.position):
				step(dir)
				accept_event()
				return
		if show_bar and _bar_rect().grow_individual(12, 18, 12, 18).has_point(mb.position):
			_dragging = true
			_drag_to(mb.position.x)
			accept_event()
	var mm := event as InputEventMouseMotion
	if mm and _dragging:
		_drag_to(mm.position.x)
		accept_event()


func _drag_to(x: float) -> void:
	var bar: Rect2 = _bar_rect()
	var t: float = clampf((x - bar.position.x) / bar.size.x, 0.0, 1.0)
	var target: int = roundi(t * (options.size() - 1))
	# One step at a time, so every option in between ticks like a dial.
	while target != index:
		step(signi(target - index))
