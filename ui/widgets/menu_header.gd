@tool
class_name MenuHeader
extends Control
## Page header: a black round back button, a line across, and the title in a black
## hexagon tab on the line. Clicking the circle emits back_pressed.

signal back_pressed

@export var title: String = "PAUSED":
	set(v):
		title = v
		queue_redraw()
@export var font_size: int = 30

const CIRCLE: float = 54.0


func _init() -> void:
	custom_minimum_size = Vector2(0, 64)


func _draw() -> void:
	var y: float = size.y * 0.5
	var r: float = CIRCLE * 0.5
	var c := Vector2(r, y)
	MenuStyle.line_with_dots(self, Vector2(CIRCLE, y), Vector2(size.x - MenuStyle.DOT, y))
	draw_circle(c, r, MenuStyle.INK, true, -1.0, true)
	MenuStyle.chevron(self, Rect2(c - Vector2(r, r), Vector2(CIRCLE, CIRCLE)), -1, MenuStyle.WHITE, 3.0)
	MenuStyle.title_tab(self, Vector2(CIRCLE + (size.x - CIRCLE) * 0.5, y), title, font_size)


func _gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.position.distance_to(Vector2(CIRCLE * 0.5, size.y * 0.5)) <= CIRCLE * 0.5:
			back_pressed.emit()
			accept_event()
