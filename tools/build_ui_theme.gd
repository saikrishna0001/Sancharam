extends SceneTree
## Builds ui/theme/sancharam_theme.tres: the game's UI theme (STYLE_BIBLE section 6:
## clean, rounded, chunky, readable, high contrast). Nunito (OFL) font, cream panels,
## white buttons with a warm hover, barn-red focus ring for gamepad navigation.
##   godot --headless --path . -s tools/build_ui_theme.gd

const FONT_PATH: String = "res://shared/fonts/nunito/nunito_variable.ttf"
const OUT: String = "res://ui/theme/sancharam_theme.tres"

const INK := Color(0.17, 0.15, 0.13)
const INK_SOFT := Color(0.38, 0.34, 0.3)
const PANEL := Color(0.985, 0.965, 0.92, 0.97)
const PANEL_EDGE := Color(0.86, 0.8, 0.7)
const BUTTON := Color(1.0, 1.0, 1.0)
const BUTTON_EDGE := Color(0.85, 0.8, 0.72)
const HOVER := Color(1.0, 0.93, 0.8)
const PRESSED := Color(0.96, 0.84, 0.64)
const ACCENT := Color(0.8, 0.3, 0.2)  # barn red
const TRACK := Color(0.88, 0.84, 0.77)
const FILL := Color(0.42, 0.62, 0.38)  # meadow green


func _init() -> void:
	var theme := Theme.new()
	var base: FontFile = load(FONT_PATH)
	theme.default_font = _weight(base, 650)
	theme.default_font_size = 22

	theme.set_stylebox(&"panel", &"PanelContainer", _box(PANEL, 22, PANEL_EDGE, 3, 28, true))

	var normal := _box(BUTTON, 16, BUTTON_EDGE, 3, 14)
	var hover := _box(HOVER, 16, BUTTON_EDGE, 3, 14)
	var pressed := _box(PRESSED, 16, BUTTON_EDGE, 3, 14)
	var focus := _box(Color(0, 0, 0, 0), 18, ACCENT, 4, 14)
	focus.draw_center = false
	for type: StringName in [&"Button", &"OptionButton", &"CheckButton"]:
		theme.set_stylebox(&"normal", type, normal)
		theme.set_stylebox(&"hover", type, hover)
		theme.set_stylebox(&"pressed", type, pressed)
		theme.set_stylebox(&"hover_pressed", type, pressed)
		theme.set_stylebox(&"focus", type, focus)
		theme.set_stylebox(&"disabled", type, _box(Color(0.94, 0.92, 0.88), 16, BUTTON_EDGE, 3, 14))
		theme.set_color(&"font_color", type, INK)
		theme.set_color(&"font_hover_color", type, INK)
		theme.set_color(&"font_pressed_color", type, INK)
		theme.set_color(&"font_focus_color", type, INK)
		theme.set_color(&"font_disabled_color", type, INK_SOFT)
		theme.set_font(&"font", type, _weight(base, 800))
	theme.set_constant(&"h_separation", &"Button", 10)
	# A switch shows its state with the toggle icon, not a pressed background.
	theme.set_stylebox(&"pressed", &"CheckButton", normal)
	theme.set_stylebox(&"hover_pressed", &"CheckButton", hover)

	theme.set_color(&"font_color", &"Label", INK)
	theme.set_type_variation(&"HeaderLarge", &"Label")
	theme.set_font(&"font", &"HeaderLarge", _weight(base, 900))
	theme.set_font_size(&"font_size", &"HeaderLarge", 40)
	theme.set_color(&"font_color", &"HeaderLarge", INK)
	theme.set_type_variation(&"HintLabel", &"Label")
	theme.set_font_size(&"font_size", &"HintLabel", 18)
	theme.set_color(&"font_color", &"HintLabel", INK_SOFT)

	var track := _box(TRACK, 8, Color(0, 0, 0, 0), 0, 0)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	var fill := _box(FILL, 8, Color(0, 0, 0, 0), 0, 0)
	fill.content_margin_top = 6
	fill.content_margin_bottom = 6
	theme.set_stylebox(&"slider", &"HSlider", track)
	theme.set_stylebox(&"grabber_area", &"HSlider", fill)
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", fill)
	var focus_slider := _box(Color(0, 0, 0, 0), 10, ACCENT, 3, 4)
	focus_slider.draw_center = false
	theme.set_stylebox(&"focus", &"HSlider", focus_slider)
	theme.set_icon(&"grabber", &"HSlider", _dot(26, Color.WHITE, ACCENT))
	theme.set_icon(&"grabber_highlight", &"HSlider", _dot(28, Color.WHITE, ACCENT))

	var popup := _box(PANEL, 14, PANEL_EDGE, 3, 10, true)
	theme.set_stylebox(&"panel", &"PopupMenu", popup)
	theme.set_color(&"font_color", &"PopupMenu", INK)
	theme.set_color(&"font_hover_color", &"PopupMenu", INK)
	theme.set_stylebox(&"hover", &"PopupMenu", _box(HOVER, 10, Color(0, 0, 0, 0), 0, 6))

	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var err: Error = ResourceSaver.save(theme, OUT)
	if err == OK:
		print("saved ", OUT)
	else:
		push_error("could not save theme (%d)" % err)
	quit()


func _weight(base: FontFile, wght: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): wght}
	return f


func _box(bg: Color, radius: int, edge: Color, edge_width: int, margin: int, shadow: bool = false) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = bg
	b.set_corner_radius_all(radius)
	b.border_color = edge
	b.set_border_width_all(edge_width)
	b.content_margin_left = margin + 6
	b.content_margin_right = margin + 6
	b.content_margin_top = margin
	b.content_margin_bottom = margin
	b.anti_aliasing = true
	if shadow:
		b.shadow_color = Color(0, 0, 0, 0.18)
		b.shadow_size = 18
		b.shadow_offset = Vector2(0, 6)
	return b


## A round slider grabber drawn into a small texture.
func _dot(size: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c: float = (size - 1) * 0.5
	for y in size:
		for x in size:
			var d: float = Vector2(x - c, y - c).length()
			var a: float = clampf(c - d + 0.5, 0.0, 1.0)
			var col: Color = ring if d > c - 4.0 else fill
			col.a = a
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
