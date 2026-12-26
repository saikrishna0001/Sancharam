class_name MenuStyle
extends RefCounted
## Shared colours and drawing helpers for the menu widgets (docs/new_references/ui).

const WHITE := Color(1, 1, 1)
const WHITE_SOFT := Color(1, 1, 1, 0.55)
const WHITE_DIM := Color(1, 1, 1, 0.72)
const INK := Color(0.04, 0.05, 0.08)
const LINE_WIDTH: float = 2.0
const DOT: float = 6.0


## A thin horizontal line with small square dots at both ends.
static func line_with_dots(ci: CanvasItem, from: Vector2, to: Vector2, color: Color = WHITE) -> void:
	ci.draw_line(from, to, color, LINE_WIDTH)
	for p: Vector2 in [from, to]:
		ci.draw_rect(Rect2(p - Vector2(DOT, DOT) * 0.5, Vector2(DOT, DOT)), color)


## A thick chevron pointing left (dir = -1) or right (dir = 1) inside rect.
static func chevron(ci: CanvasItem, rect: Rect2, dir: int, color: Color, width: float) -> void:
	var c: Vector2 = rect.get_center()
	var h: float = rect.size.y * 0.22
	var w: float = h * 0.75
	var tip := Vector2(c.x + w * 0.5 * dir, c.y)
	var a := Vector2(c.x - w * 0.5 * dir, c.y - h)
	var b := Vector2(c.x - w * 0.5 * dir, c.y + h)
	ci.draw_polyline(PackedVector2Array([a, tip, b]), color, width, true)


## The black hexagon title tab with white text, centred at `center`.
static func title_tab(ci: CanvasItem, center: Vector2, title: String, font_size: int) -> void:
	var font: Font = ci.get_theme_default_font()
	var text_w: float = font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var tab_h: float = 52.0
	var x0: float = center.x - text_w * 0.5 - 32.0
	var x1: float = center.x + text_w * 0.5 + 32.0
	var y: float = center.y
	var slant: float = 16.0
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(x0, y), Vector2(x0 + slant, y - tab_h * 0.5), Vector2(x1 - slant, y - tab_h * 0.5),
		Vector2(x1, y), Vector2(x1 - slant, y + tab_h * 0.5), Vector2(x0 + slant, y + tab_h * 0.5)]), INK)
	var ascent: float = font.get_ascent(font_size)
	var descent: float = font.get_descent(font_size)
	ci.draw_string(font, Vector2(center.x - text_w * 0.5, y + (ascent - descent) * 0.5), title,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, WHITE)


## Double square frame: a soft outer ring and a solid inner ring (or filled when active).
static func framed_square(ci: CanvasItem, rect: Rect2, active: bool) -> void:
	ci.draw_rect(rect, WHITE if active else WHITE_SOFT, false, 3.0)
	var inner: Rect2 = rect.grow(-7.0)
	if active:
		ci.draw_rect(inner, WHITE, true)
	else:
		ci.draw_rect(inner, WHITE, false, 2.5)
