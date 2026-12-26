@tool
class_name FramedButton
extends Button
## A wide menu button: a double thin frame, and thick corner brackets plus a light fill
## when focused or hovered (the reference's CONTINUE button). `accent` colours the frame,
## brackets and text; `fill` gives the button a solid background (red for quitting, with
## white text so it reads clearly over the blurred game).

const BRACKET: float = 18.0

@export var fill: Color = Color(0, 0, 0, 0):
	set(v):
		fill = v
		_apply_fill()

@export var accent: Color = Color(1, 1, 1):
	set(v):
		accent = v
		for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color",
				&"font_focus_color", &"font_hover_pressed_color"]:
			add_theme_color_override(c, v)
		queue_redraw()


func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(0, 64)


func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(func() -> void:
		if not Engine.is_editor_hint() and not disabled:
			grab_focus())


## The fill is a background stylebox (drawn under the text), inset to the inner frame.
func _apply_fill() -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		remove_theme_stylebox_override(state)
	flat = fill.a <= 0.0  # a flat button skips its background
	if fill.a > 0.0:
		var base := _fill_box(fill)
		var lit := _fill_box(fill.lightened(0.14))
		add_theme_stylebox_override(&"normal", base)
		add_theme_stylebox_override(&"disabled", base)
		add_theme_stylebox_override(&"hover", lit)
		add_theme_stylebox_override(&"pressed", lit)
		add_theme_stylebox_override(&"hover_pressed", lit)
		add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	queue_redraw()


func _fill_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_expand_margin_all(-10.0)  # inside the double frame
	return box


func _draw() -> void:
	var active: bool = (has_focus() or is_hovered()) and not disabled
	var outer := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	var inner: Rect2 = outer.grow(-6.0)
	var dim: float = 0.4 if disabled else 1.0
	if active and fill.a <= 0.0:
		draw_rect(inner, Color(accent, 0.16), true)
	draw_rect(outer, Color(accent, 0.45 * dim), false, 2.0)
	draw_rect(inner, Color(accent, (0.95 if active else 0.75) * dim), false, 2.0)
	if active:
		var w: float = 5.0
		var tl: Vector2 = outer.position - Vector2(3, 3)
		var br: Vector2 = outer.end + Vector2(3, 3)
		draw_rect(Rect2(tl, Vector2(BRACKET, w)), accent)
		draw_rect(Rect2(tl, Vector2(w, BRACKET)), accent)
		draw_rect(Rect2(br - Vector2(BRACKET, w), Vector2(BRACKET, w)), accent)
		draw_rect(Rect2(br - Vector2(w, BRACKET), Vector2(w, BRACKET)), accent)
