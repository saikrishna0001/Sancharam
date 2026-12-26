@tool
class_name MenuToast
extends Control
## A short message in the menu heading style (black hexagon tab on a white line with square
## end dots), shown near the top of the screen and faded out: e.g. "SAVED GAME".

@export var text: String = "SAVED GAME":
	set(v):
		text = v
		queue_redraw()
@export var font_size: int = 30
@export var line_length: float = 520.0

var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(560, 64)


func _ready() -> void:
	if not Engine.is_editor_hint():
		modulate.a = 0.0
		visible = false


## Shows `message` for `seconds`, then fades it away.
func show_message(message: String, seconds: float = 1.8) -> void:
	text = message
	visible = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, 0.18)
	_tween.tween_interval(seconds)
	_tween.tween_property(self, ^"modulate:a", 0.0, 0.4)
	_tween.tween_callback(hide)


func _draw() -> void:
	var y: float = size.y * 0.5
	var cx: float = size.x * 0.5
	var half: float = minf(line_length, size.x) * 0.5
	MenuStyle.line_with_dots(self, Vector2(cx - half + MenuStyle.DOT, y), Vector2(cx + half - MenuStyle.DOT, y))
	MenuStyle.title_tab(self, Vector2(cx, y), text, font_size)
