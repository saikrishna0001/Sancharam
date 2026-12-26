extends SceneTree
## Builds ui/theme/sancharam_theme.tres, the menu theme after the UI reference
## (docs/new_references/ui/menu_style_reference.png): white squared pixel text
## (Kenney High Square, CC0) on a blue gradient. Frames, lines and arrows are drawn by
## the widgets in ui/widgets/, so buttons here have empty styleboxes.
##   godot --headless --path . -s tools/build_ui_theme.gd

const FONT_PATH: String = "res://shared/fonts/kenney_high_square/kenney_high_square.ttf"
const OUT: String = "res://ui/theme/sancharam_theme.tres"
const WHITE := Color(1, 1, 1)
const WHITE_DIM := Color(1, 1, 1, 0.72)


func _init() -> void:
	var theme := Theme.new()
	var base: FontFile = load(FONT_PATH)
	var font := FontVariation.new()
	font.base_font = base
	font.spacing_glyph = 2
	theme.default_font = font
	theme.default_font_size = 26

	var empty := StyleBoxEmpty.new()
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus", &"disabled"]:
		theme.set_stylebox(state, &"Button", empty)
	theme.set_font_size(&"font_size", &"Button", 38)
	for c: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color",
			&"font_hover_pressed_color"]:
		theme.set_color(c, &"Button", WHITE)
	theme.set_color(&"font_disabled_color", &"Button", Color(1, 1, 1, 0.35))

	theme.set_color(&"font_color", &"Label", WHITE)
	theme.set_type_variation(&"HintLabel", &"Label")
	theme.set_font_size(&"font_size", &"HintLabel", 22)
	theme.set_color(&"font_color", &"HintLabel", WHITE_DIM)

	DirAccess.make_dir_recursive_absolute(OUT.get_base_dir())
	var err: Error = ResourceSaver.save(theme, OUT)
	if err == OK:
		print("saved ", OUT)
	else:
		push_error("could not save theme (%d)" % err)
	quit()
