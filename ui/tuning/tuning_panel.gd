class_name TuningPanel
extends CanvasLayer
## Live vehicle tuning (F4, WP2.6): every number in the driven vehicle's VehicleConfig as a
## slider with a value box, one tab per group of the config. A change applies at once
## (VehicleBase.apply_config) to every vehicle sharing that config, so it can be felt while
## driving. SAVE writes the .tres (the project's own file when run from the editor, so tuned
## values get committed; user://tuning/ in an exported game), RELOAD reads it back, COPY puts
## "name = value" lines on the clipboard, SHOW FORCES draws the suspension rays and tyre
## forces (F5). A graph at the bottom shows the last 6 s of speed and tyre slip.
## Curves are edited in the inspector (not here).

const THEME: Theme = preload("res://ui/theme/sancharam_theme.tres")
const SETTINGS = preload("res://core/settings/game_settings.gd")  # static use (no autoload in tests)
const USER_DIR: String = "user://tuning/"
const WIDTH: float = 460.0
const REFRESH: float = 0.1  ## s between read-out updates (text changes allocate)
const HUD_ROOM: float = 170.0  ## px left free at the bottom for the vehicle HUD's speed read-out

var vehicle: VehicleBase  ## being tuned (the one the player drives, else the nearest)
var _root: Control
var _title := Label.new()
var _file := Label.new()
var _tabs := TabContainer.new()
var _status := Label.new()
var _readout := Label.new()
var _graph: TuningGraph
var _forces := CheckBox.new()
var _own_draw: VehicleDebugDraw
var _built_for: VehicleConfig
var _timer: float = 0.0
var _status_time: float = 0.0
var _setting: bool = false  ## true while the controls are being filled from the config


func _ready() -> void:
	layer = 20
	var theme := THEME.duplicate() as Theme
	theme.default_font_size = 16
	_root = PanelContainer.new()
	_root.theme = theme
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.05, 0.08, 0.86)
	bg.set_content_margin_all(12.0)
	_root.add_theme_stylebox_override(&"panel", bg)
	_root.anchor_left = 1.0
	_root.anchor_right = 1.0
	_root.anchor_bottom = 1.0
	_root.offset_left = -WIDTH
	_root.offset_bottom = -HUD_ROOM
	add_child(_root)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	_root.add_child(col)
	_title.add_theme_font_size_override(&"font_size", 24)
	col.add_child(_title)
	_file.modulate = MenuStyle.WHITE_SOFT
	col.add_child(_file)
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_tabs)
	var buttons := HBoxContainer.new()
	col.add_child(buttons)
	for b: Array in [["SAVE", _save], ["RELOAD", _reload], ["COPY", _copy]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.add_theme_font_size_override(&"font_size", 18)
		btn.custom_minimum_size.x = 84.0
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(b[1])
		buttons.add_child(btn)
	_forces.text = "SHOW FORCES"
	_forces.focus_mode = Control.FOCUS_NONE
	_forces.toggled.connect(_on_forces)
	_forces.add_theme_font_size_override(&"font_size", 16)
	buttons.add_theme_constant_override(&"separation", 8)
	buttons.add_child(_forces)
	_status.modulate = Color(1.0, 0.8, 0.4)
	col.add_child(_status)
	_graph = TuningGraph.new()
	_graph.custom_minimum_size = Vector2(0, 110)
	col.add_child(_graph)
	_readout.modulate = MenuStyle.WHITE_DIM
	col.add_child(_readout)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_tuning_panel"):
		toggle()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	_pick_vehicle()
	if vehicle == null:
		return
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	visible = false
	if not SETTINGS.is_automated_run() and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = REFRESH
	_pick_vehicle()
	if vehicle == null:
		close()
		return
	_graph.sample(absf(vehicle.speed_forward) * 3.6, _max_slip(vehicle), vehicle.config.max_speed_kmh,
			vehicle.config.max_slip_angle_deg, REFRESH)
	_readout.text = "%3.0f KM/H   GEAR %d   %4.0f RPM   SLIP %4.1f DEG   %d WHEELS DOWN" % [
		absf(vehicle.speed_forward) * 3.6, vehicle.gearbox.gear, vehicle.rpm, _max_slip(vehicle), vehicle.contacts]
	_status_time -= REFRESH
	if _status_time <= 0.0:
		_status.text = ""
	_forces.set_pressed_no_signal(vehicle.debug_draw)


# ---------------------------------------------------------------- which vehicle

func _pick_vehicle() -> void:
	var best: VehicleBase = null
	var best_d: float = INF
	for v: VehicleBase in VehicleBase.all:
		if not is_instance_valid(v) or v.config == null:
			continue
		if v.occupied:
			best = v
			break
		if VehicleBase.focus:
			var d: float = v.global_position.distance_squared_to(VehicleBase.focus.global_position)
			if d < best_d:
				best_d = d
				best = v
	if best != vehicle:
		vehicle = best
		if _own_draw:
			_own_draw.vehicle = vehicle
	if vehicle and vehicle.config != _built_for:
		_build(vehicle.config)


static func _max_slip(v: VehicleBase) -> float:
	var s: float = 0.0
	for w: VehicleWheel in v.wheels:
		if w.in_contact:
			s = maxf(s, absf(w.slip_angle_deg))
	return s


# ---------------------------------------------------------------- the controls

func _build(cfg: VehicleConfig) -> void:
	_built_for = cfg
	for c: Node in _tabs.get_children():
		c.queue_free()
	_title.text = vehicle.name.to_upper()
	_file.text = cfg.resource_path.get_file() if cfg.resource_path != "" else "(not saved)"
	var grid: GridContainer = null
	var group: String = ""
	var pending_sub: String = ""
	_setting = true
	for f: Dictionary in fields(cfg, true):
		if f.has("group"):
			group = str(f["group"])
			grid = null  # the tab is made with its first field (Resource's own group has none)
			continue
		if f.has("subgroup"):
			pending_sub = str(f["subgroup"])
			continue
		if group == "":
			continue
		if grid == null:
			var scroll := ScrollContainer.new()
			scroll.name = group.to_upper()
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			_tabs.add_child(scroll)
			grid = GridContainer.new()
			grid.columns = 2
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			scroll.add_child(grid)
		if pending_sub != "":
			var head := Label.new()
			head.text = pending_sub.to_upper()
			head.modulate = Color(1.0, 0.8, 0.4)
			grid.add_child(head)
			grid.add_child(Control.new())
			pending_sub = ""
		var label := Label.new()
		label.text = str(f["name"]).capitalize()
		label.custom_minimum_size.x = 170.0
		label.clip_text = true
		label.tooltip_text = str(f["name"])
		grid.add_child(label)
		grid.add_child(_control_for(cfg, f))
	_setting = false


func _control_for(cfg: VehicleConfig, f: Dictionary) -> Control:
	var prop: StringName = f["name"]
	var value: Variant = cfg.get(prop)
	match int(f["type"]):
		TYPE_FLOAT, TYPE_INT:
			var r: Vector3 = slider_range(float(value), int(f["hint"]), str(f["hint_string"]), int(f["type"]) == TYPE_INT)
			var row := HBoxContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var slider := HSlider.new()
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.focus_mode = Control.FOCUS_NONE
			var box := SpinBox.new()
			box.custom_minimum_size.x = 96.0
			for rg: Range in [slider, box]:
				rg.min_value = r.x
				rg.max_value = r.y
				rg.step = r.z
				rg.allow_greater = true
				rg.allow_lesser = r.x < 0.0 or int(f["hint"]) != PROPERTY_HINT_RANGE
			slider.share(box)
			slider.value = float(value)
			var step: float = r.z
			slider.value_changed.connect(func(v: float) -> void:
				# the Range control's float noise (285.0000042) never reaches the saved file
				_set_value(prop, int(round(v)) if int(f["type"]) == TYPE_INT else snappedf(v, step)))
			row.add_child(slider)
			row.add_child(box)
			return row
		TYPE_VECTOR3:
			var row := HBoxContainer.new()
			for axis: int in 3:
				var box := SpinBox.new()
				box.min_value = -1000000.0
				box.max_value = 1000000.0
				box.step = 0.01
				box.custom_minimum_size.x = 88.0
				box.value = (value as Vector3)[axis]
				box.value_changed.connect(func(v: float) -> void:
					var vec: Vector3 = cfg.get(prop)
					vec[axis] = v
					_set_value(prop, vec))
				row.add_child(box)
			return row
		TYPE_PACKED_FLOAT32_ARRAY:
			var edit := LineEdit.new()
			edit.text = ", ".join(Array(value as PackedFloat32Array).map(func(x: float) -> String: return "%.3f" % x))
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.text_submitted.connect(func(t: String) -> void:
				var arr := PackedFloat32Array()
				for part: String in t.split(",", false):
					if part.strip_edges().is_valid_float():
						arr.append(part.strip_edges().to_float())
				if arr.size() > 0:
					_set_value(prop, arr)
				edit.release_focus())
			return edit
	return Label.new()


func _set_value(prop: StringName, value: Variant) -> void:
	if _setting or vehicle == null:
		return
	var cfg: VehicleConfig = vehicle.config
	cfg.set(prop, value)
	apply_to_all(cfg)


## Re-applies `cfg` to every vehicle that uses it.
static func apply_to_all(cfg: VehicleConfig) -> void:
	for v: VehicleBase in VehicleBase.all:
		if is_instance_valid(v) and v.config == cfg:
			v.apply_config()


# ---------------------------------------------------------------- save / reload / copy

func _save() -> void:
	var cfg: VehicleConfig = vehicle.config
	var path: String = save_path(cfg)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err: Error = ResourceSaver.save(cfg, path)
	_say(("SAVED  " + path) if err == OK else "SAVE FAILED: " + error_string(err))


func _reload() -> void:
	var cfg: VehicleConfig = vehicle.config
	var path: String = load_path(cfg)
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as VehicleConfig
	if fresh == null:
		_say("NOTHING TO RELOAD AT " + path)
		return
	copy_fields(fresh, cfg)
	apply_to_all(cfg)
	_build(cfg)
	_say("RELOADED  " + path)


func _copy() -> void:
	DisplayServer.clipboard_set(as_text(vehicle.config))
	_say("COPIED TO THE CLIPBOARD")


func _say(text: String) -> void:
	_status.text = text
	_status_time = 4.0


func _on_forces(on: bool) -> void:
	if vehicle == null:
		return
	vehicle.debug_draw = on
	if on and get_tree().get_nodes_in_group(&"vehicle_debug_draw").is_empty():
		_own_draw = VehicleDebugDraw.new()
		_own_draw.vehicle = vehicle
		add_child(_own_draw)


# ---------------------------------------------------------------- helpers (also used by the tests)

## The config's editable fields in order, as property dictionaries; with `with_groups` the
## group and subgroup entries come too, as {"group": name} / {"subgroup": name}.
static func fields(cfg: Resource, with_groups: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: Dictionary in cfg.get_property_list():
		var usage: int = int(p["usage"])
		if usage & PROPERTY_USAGE_GROUP:
			if with_groups:
				out.append({"group": p["name"]})
			continue
		if usage & PROPERTY_USAGE_SUBGROUP:
			if with_groups:
				out.append({"subgroup": p["name"]})
			continue
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or not (usage & PROPERTY_USAGE_EDITOR):
			continue
		if int(p["type"]) in [TYPE_FLOAT, TYPE_INT, TYPE_VECTOR3, TYPE_PACKED_FLOAT32_ARRAY]:
			out.append(p)
	return out


## Copies every editable number from one config to another (curves stay as they are).
static func copy_fields(from: Resource, to: Resource) -> void:
	for p: Dictionary in fields(from):
		to.set(p["name"], from.get(p["name"]))


## "name = value" lines for every editable field.
static func as_text(cfg: Resource) -> String:
	var lines := PackedStringArray()
	if cfg.resource_path != "":
		lines.append("# " + cfg.resource_path)
	for p: Dictionary in fields(cfg):
		lines.append("%s = %s" % [p["name"], var_to_str(cfg.get(p["name"]))])
	return "\n".join(lines)


## Slider range for a value: (min, max, step). An export range hint gives min and max (and
## the step, if it has one); else 0 (or twice a negative value) up to about three times the
## value. The step is a power of ten near 1/1000 of the span, so typed values stay exact.
static func slider_range(value: float, hint: int, hint_string: String, is_int: bool) -> Vector3:
	var lo: float = 0.0
	var hi: float = maxf(absf(value) * 3.0, 1.0)
	if value < 0.0:
		lo = -hi
	var st: float = -1.0
	if hint == PROPERTY_HINT_RANGE:
		var parts: PackedStringArray = hint_string.split(",")
		if parts.size() >= 2 and parts[0].is_valid_float() and parts[1].is_valid_float():
			lo = parts[0].to_float()
			hi = parts[1].to_float()
			if parts.size() > 2 and parts[2].is_valid_float():
				st = parts[2].to_float()
	if is_int:
		st = 1.0
	elif st <= 0.0:
		st = nice_step(hi - lo)
	return Vector3(lo, hi, st)


## A power of ten close to 1/1000 of `span` (0.001 for a span of 1.45, 0.1 for 855).
static func nice_step(span: float) -> float:
	return pow(10.0, floorf(log(maxf(span, 0.000001) / 1000.0) / log(10.0)))


## Where SAVE writes: the config's own project file when running from the editor (to be
## committed), else a copy under user://tuning/ (an exported game cannot write its files).
static func save_path(cfg: Resource) -> String:
	if OS.has_feature("editor") and cfg.resource_path.begins_with("res://"):
		return cfg.resource_path
	return USER_DIR + (cfg.resource_path.get_file() if cfg.resource_path != "" else "vehicle_config.tres")


## Where RELOAD reads: the saved copy if there is one, else the project file.
static func load_path(cfg: Resource) -> String:
	var p: String = save_path(cfg)
	return p if FileAccess.file_exists(p) else cfg.resource_path
