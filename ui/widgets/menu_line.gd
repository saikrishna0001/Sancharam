@tool
class_name MenuLine
extends Control
## Divider: a thin white line with square dots at the ends.


func _init() -> void:
	custom_minimum_size = Vector2(0, 14)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var y: float = size.y * 0.5
	MenuStyle.line_with_dots(self, Vector2(MenuStyle.DOT, y), Vector2(size.x - MenuStyle.DOT, y))
