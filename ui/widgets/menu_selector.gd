@tool
class_name MenuSelector
extends Control
## One setting row: framed left/right arrows around a small caption and a big value.
## Left/right (keys, D-pad, stick) or clicking an arrow steps through `options`.
## The focused row grows a little and its arrows turn solid white.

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
@export var caption_size: int = 20
@export var value_size: int = 36

const ARROW: float = 62.0
const ARROW_FOCUSED: float = 74.0


func _init() -> void:
	custom_minimum_size = Vector2(0, 88)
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


## Steps the value; returns true if it changed.
func step(dir: int) -> bool:
	var next: int = clampi(index + dir, 0, options.size() - 1)
	if next == index:
		return false
	index = next
	changed.emit(index)
	return true


func _arrow_rect(dir: int) -> Rect2:
	var s: float = ARROW_FOCUSED if has_focus() else ARROW
	var inset: float = 0.0 if has_focus() else (ARROW_FOCUSED - ARROW) * 0.5 + 6.0
	var x: float = inset if dir < 0 else size.x - inset - s
	return Rect2(Vector2(x, (size.y - s) * 0.5), Vector2(s, s))


func _draw() -> void:
	var focused: bool = has_focus()
	for dir: int in [-1, 1]:
		var r: Rect2 = _arrow_rect(dir)
		MenuStyle.framed_square(self, r, focused)
		var ink: Color = MenuStyle.INK if focused else MenuStyle.WHITE
		MenuStyle.chevron(self, r, dir, ink, 3.0 if focused else 6.0)
	var font: Font = get_theme_default_font()
	var cx: float = size.x * 0.5
	var cap_w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size).x
	var val: String = value_text()
	var val_w: float = font.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, value_size).x
	var y_cap: float = size.y * 0.5 - 8.0
	draw_string(font, Vector2(cx - cap_w * 0.5, y_cap), caption, HORIZONTAL_ALIGNMENT_LEFT, -1,
			caption_size, MenuStyle.WHITE if focused else MenuStyle.WHITE_DIM)
	draw_string(font, Vector2(cx - val_w * 0.5, y_cap + value_size * 0.95), val, HORIZONTAL_ALIGNMENT_LEFT,
			-1, value_size, MenuStyle.WHITE)


func _gui_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left", true):
		step(-1)
		accept_event()
	elif event.is_action_pressed("ui_right", true):
		step(1)
		accept_event()
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		for dir: int in [-1, 1]:
			if _arrow_rect(dir).grow(6.0).has_point(mb.position):
				step(dir)
				accept_event()
