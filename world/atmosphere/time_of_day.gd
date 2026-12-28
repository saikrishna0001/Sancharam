class_name TimeOfDay
extends Node
## Day/night clock (WP1.4). Holds presets (dawn, noon, golden hour, night) at their clock hours
## and blends between them; moves the sun along its arc (east to west through the tuned noon
## direction) and swaps to moonlight at night; drives ambient, exposure, fog, the sky shader and
## the lamps (lights in the "night_lights" group, plus emissive lamp/window materials).
## `T` (action time_of_day_next) jumps to the next preset with a smooth blend.

const SUNRISE: float = 5.8
const SUNSET: float = 19.2
const NOON_AZIMUTH_DEG: float = -35.0  ## horizontal sun direction at solar noon (look-dev sun)
const MAX_ELEVATION_DEG: float = 48.0
const NIGHT_DEPTH_DEG: float = 30.0
const MOON_ELEVATION_DEG: float = 38.0
const MOON_AZIMUTH_DEG: float = 20.0
const SKY_UPDATE_HOURS: float = 0.02  ## sky shader (and its radiance map) updates at most this often
const LAMP_REFRESH_SECONDS: float = 0.5
## Smallest sun turn worth re-projecting the shadows for (smooth motion: TAA keeps the moving
## shadow edges from shimmering, see D-27).
const SUN_STEP_DEG: float = 0.005

@export var environment: WorldEnvironment
@export var sun: DirectionalLight3D
@export var presets: Array[TimeOfDayPreset] = []
## Emissive materials lit by the presets' lamp level, with their emission energy at full night.
@export var lamp_materials: Array[StandardMaterial3D] = []
@export var lamp_night_energy: PackedFloat32Array = PackedFloat32Array()
@export_range(0.0, 24.0, 0.01) var time_hours: float = 10.5:
	set(value):
		time_hours = fposmod(value, 24.0)
		if is_node_ready():
			_apply(false)
@export var running: bool = true
@export var day_length_minutes: float = 24.0  ## real minutes per game day

## Blended values for the current time (read only).
var current := TimeOfDayPreset.new()

var _keys: Array = []  # [hour, preset], sorted by hour
var _env: Environment
var _sky_mat: ShaderMaterial
var _last_sky_hour: float = -100.0
var _last_lamp_level: float = -1.0
var _lamp_timer: float = 0.0
var _tween: Tween
var _sun_dir := Vector3.ZERO


func _ready() -> void:
	add_to_group(&"time_of_day")
	add_to_group(&"persist")
	rebuild_keys()
	if environment and environment.environment:
		# Own copies, so look-dev scenes sharing env_day.tres keep their noon look.
		_env = environment.environment.duplicate()
		if _env.sky:
			var sky: Sky = _env.sky.duplicate()
			sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
			if sky.sky_material:
				sky.sky_material = sky.sky_material.duplicate()
			_sky_mat = sky.sky_material as ShaderMaterial
			_env.sky = sky
		environment.environment = _env
	_apply(true)


## Saved by SaveSystem: the clock and whether it runs.
func save_state() -> Dictionary:
	return {"hours": snappedf(time_hours, 0.001), "running": running}


func load_state(data: Dictionary) -> void:
	if _tween:
		_tween.kill()
	running = bool(data.get("running", running))
	time_hours = float(data.get("hours", time_hours))
	_apply(true)


func _process(delta: float) -> void:
	if running and _tween == null and day_length_minutes > 0.0:
		time_hours += delta * 24.0 / (day_length_minutes * 60.0)
	_lamp_timer += delta
	if _lamp_timer >= LAMP_REFRESH_SECONDS:
		_lamp_timer = 0.0
		_apply_lamps(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"time_of_day_next"):
		next_preset()


## Clock text for overlays, e.g. "18:24".
## How dark it is for vehicle headlights (VehicleLights): the presets' lamp level, 0 by day,
## 1 at full night (the street lamps follow the same value).
func darkness() -> float:
	return current.lamp_level if current else 0.0


func clock_text() -> String:
	var minutes: int = int(time_hours * 60.0)
	return "%02d:%02d" % [minutes / 60, minutes % 60]


## The preset whose look is closest to now (for UI and saves).
func nearest_preset_id() -> StringName:
	var best: StringName = &""
	var best_d: float = INF
	for p: TimeOfDayPreset in presets:
		var d: float = absf(fposmod(time_hours - hold_middle(p) + 12.0, 24.0) - 12.0)
		if d < best_d:
			best_d = d
			best = p.id
	return best


## Blends forward to the next preset (dawn -> noon -> golden hour -> night -> dawn).
func next_preset(seconds: float = 3.0) -> void:
	var best: TimeOfDayPreset = null
	var best_d: float = INF
	for p: TimeOfDayPreset in presets:
		var d: float = fposmod(hold_middle(p) - time_hours, 24.0)
		if d > 0.25 and d < best_d:
			best_d = d
			best = p
	if best:
		go_to_hour(hold_middle(best), seconds)


func go_to_preset(id: StringName, seconds: float = 3.0) -> bool:
	for p: TimeOfDayPreset in presets:
		if p.id == id:
			go_to_hour(hold_middle(p), seconds)
			return true
	return false


## Moves the clock forward to `hour`, over `seconds` (0 = jump).
func go_to_hour(hour: float, seconds: float = 3.0) -> void:
	if _tween:
		_tween.kill()
		_tween = null
	if seconds <= 0.0:
		time_hours = hour
		return
	var start: float = time_hours
	var forward: float = fposmod(hour - start, 24.0)
	_tween = create_tween()
	_tween.tween_method(func(x: float) -> void: time_hours = start + x, 0.0, forward, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.finished.connect(func() -> void: _tween = null)


func rebuild_keys() -> void:
	_keys.clear()
	for p: TimeOfDayPreset in presets:
		if p == null:
			continue
		_keys.append([p.hold_from, p])
		if not is_equal_approx(p.hold_from, p.hold_to):
			_keys.append([p.hold_to, p])
	_keys.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])


## Writes the blended preset for `hour` into `out`.
func sample(hour: float, out: TimeOfDayPreset) -> void:
	var n: int = _keys.size()
	if n == 0:
		return
	for i: int in n:
		var a: Array = _keys[i]
		var b: Array = _keys[(i + 1) % n]
		var span: float = fposmod(b[0] - a[0], 24.0)
		if n == 1:
			span = 24.0
		var d: float = fposmod(hour - a[0], 24.0)
		if d <= span:
			var t: float = 0.0 if a[1] == b[1] or span <= 0.0 else smoothstep(0.0, 1.0, d / span)
			out.blend_from(a[1], b[1], t)
			return


static func hold_middle(p: TimeOfDayPreset) -> float:
	return fposmod(p.hold_from + fposmod(p.hold_to - p.hold_from, 24.0) * 0.5, 24.0)


static func sun_elevation_deg(hour: float) -> float:
	if hour >= SUNRISE and hour <= SUNSET:
		return MAX_ELEVATION_DEG * sin(PI * (hour - SUNRISE) / (SUNSET - SUNRISE))
	var night: float = 24.0 - (SUNSET - SUNRISE)
	return -NIGHT_DEPTH_DEG * sin(PI * fposmod(hour - SUNSET, 24.0) / night)


## East (+X) at sunrise, through the noon direction, west at sunset.
static func sun_azimuth_deg(hour: float) -> float:
	return NOON_AZIMUTH_DEG + 90.0 - 180.0 * (hour - SUNRISE) / (SUNSET - SUNRISE)


static func direction(elevation_deg: float, azimuth_deg: float) -> Vector3:
	var e: float = deg_to_rad(elevation_deg)
	var a: float = deg_to_rad(azimuth_deg)
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))


## Direction towards the light (sun by day, moon by night) and its energy factor (0..1).
## The swap happens at a sun elevation of -4 degrees, where both factors are zero.
static func light_state(hour: float) -> Array:
	var elev: float = sun_elevation_deg(hour)
	if elev >= -4.0:
		return [direction(maxf(elev, 2.0), sun_azimuth_deg(hour)), smoothstep(-4.0, 4.0, elev)]
	return [direction(MOON_ELEVATION_DEG, MOON_AZIMUTH_DEG), 1.0 - smoothstep(-12.0, -4.0, elev)]


func _apply(force: bool) -> void:
	sample(time_hours, current)
	var state: Array = light_state(time_hours)
	if sun:
		var dir: Vector3 = state[0]
		if force or _sun_dir.dot(dir) < cos(deg_to_rad(SUN_STEP_DEG)):
			_sun_dir = dir
			sun.global_basis = Basis.looking_at(-dir, Vector3.UP)
		sun.light_color = current.light_color
		sun.light_energy = current.light_energy * float(state[1])
		sun.shadow_opacity = current.shadow_opacity
		if force or absf(sun.shadow_blur - current.shadow_blur) > 0.01:
			sun.shadow_blur = current.shadow_blur
		if force or absf(sun.light_angular_distance - current.shadow_angular_distance) > 0.01:
			sun.light_angular_distance = current.shadow_angular_distance
	if _env:
		_env.ambient_light_energy = current.ambient_energy
		_env.ambient_light_color = current.ambient_color
		_env.ambient_light_sky_contribution = current.ambient_sky_contribution
		_env.tonemap_exposure = current.exposure
		_env.fog_light_color = current.fog_color
		_env.fog_density = current.fog_density
		_env.fog_aerial_perspective = current.fog_aerial_perspective
		_env.fog_sun_scatter = current.fog_sun_scatter
	var since: float = absf(fposmod(time_hours - _last_sky_hour + 12.0, 24.0) - 12.0)
	if _sky_mat and (force or since >= SKY_UPDATE_HOURS):
		_last_sky_hour = time_hours
		_sky_mat.set_shader_parameter(&"zenith_color", current.zenith_color)
		_sky_mat.set_shader_parameter(&"horizon_color", current.horizon_color)
		_sky_mat.set_shader_parameter(&"ground_color", current.ground_color)
		_sky_mat.set_shader_parameter(&"sun_color", current.disc_color)
		_sky_mat.set_shader_parameter(&"sun_size", current.disc_size)
		_sky_mat.set_shader_parameter(&"sun_halo", current.disc_halo)
		_sky_mat.set_shader_parameter(&"cloud_color", current.cloud_color)
		_sky_mat.set_shader_parameter(&"cloud_shadow_color", current.cloud_shadow_color)
		_sky_mat.set_shader_parameter(&"cloud_coverage", current.cloud_coverage)
		_sky_mat.set_shader_parameter(&"star_intensity", current.star_intensity)
	_apply_lamps(force)


func _apply_lamps(force: bool) -> void:
	var level: float = current.lamp_level
	if not force and absf(level - _last_lamp_level) < 0.005:
		return
	_last_lamp_level = level
	for i: int in lamp_materials.size():
		var mat: StandardMaterial3D = lamp_materials[i]
		if mat:
			var full: float = lamp_night_energy[i] if i < lamp_night_energy.size() else 1.0
			mat.emission_energy_multiplier = full * level
	if not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(&"night_lights"):
		var light := node as Light3D
		if light:
			light.visible = level > 0.02
			light.light_energy = float(light.get_meta(&"base_energy", 1.0)) * level
