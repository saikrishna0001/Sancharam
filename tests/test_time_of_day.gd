extends "res://tests/test_case.gd"
## Unit tests for world/atmosphere/time_of_day.gd (sun path, light swap, preset blending).

const TOD = preload("res://world/atmosphere/time_of_day.gd")
const PRESETS: Array[String] = ["dawn", "noon", "golden_hour", "night"]


func _clock() -> TimeOfDay:
	var tod: TimeOfDay = TOD.new()
	for p: String in PRESETS:
		tod.presets.append(load("res://world/atmosphere/presets/%s.tres" % p))
	tod.rebuild_keys()
	return tod


func test_sun_is_up_at_noon_and_down_at_midnight() -> void:
	check(TOD.sun_elevation_deg(12.5) > 40.0, "noon elevation %.1f" % TOD.sun_elevation_deg(12.5))
	check(TOD.sun_elevation_deg(0.5) < -20.0, "midnight elevation %.1f" % TOD.sun_elevation_deg(0.5))


func test_sun_rises_east_and_sets_west() -> void:
	check(TOD.direction(10.0, TOD.sun_azimuth_deg(TOD.SUNRISE)).x > 0.7, "sunrise is +X")
	check(TOD.direction(10.0, TOD.sun_azimuth_deg(TOD.SUNSET)).x < -0.7, "sunset is -X")


func test_light_never_jumps_while_visible() -> void:
	var prev: Array = TOD.light_state(0.0)
	var h: float = 0.005
	while h <= 24.0:
		var cur: Array = TOD.light_state(h)
		check(absf(float(cur[1]) - float(prev[1])) < 0.05, "energy step at %.3f h" % h)
		if minf(float(cur[1]), float(prev[1])) > 0.02:
			var d: float = (cur[0] as Vector3).dot(prev[0] as Vector3)
			check(d > 0.999, "direction jump at %.3f h (dot %.4f)" % [h, d])
		prev = cur
		h += 0.005


func test_presets_hold_at_their_hours() -> void:
	var tod: TimeOfDay = _clock()
	var out := TimeOfDayPreset.new()
	tod.sample(12.5, out)
	check_near(out.light_energy, 1.3)
	tod.sample(0.4, out)
	check_near(out.star_intensity, 1.0)
	tod.sample(18.4, out)
	check_near(out.fog_sun_scatter, 0.3)
	tod.free()


func test_blends_are_smooth_all_day() -> void:
	var tod: TimeOfDay = _clock()
	var a := TimeOfDayPreset.new()
	var b := TimeOfDayPreset.new()
	tod.sample(0.0, a)
	var h: float = 0.01
	while h <= 24.0:
		tod.sample(h, b)
		check(absf(b.light_energy - a.light_energy) < 0.02, "light energy step at %.2f h" % h)
		check(absf(b.exposure - a.exposure) < 0.01, "exposure step at %.2f h" % h)
		check(absf(b.lamp_level - a.lamp_level) < 0.02, "lamp step at %.2f h" % h)
		check(absf(b.zenith_color.r - a.zenith_color.r) < 0.02, "sky step at %.2f h" % h)
		a.blend_from(b, b, 0.0)
		h += 0.01
	tod.free()


func test_nearest_and_middle_hours() -> void:
	var tod: TimeOfDay = _clock()
	check_near(TOD.hold_middle(tod.presets[3]), 0.4)  # night 20.2 -> 4.6 wraps midnight
	tod.time_hours = 18.3
	check(tod.nearest_preset_id() == &"golden_hour", "nearest at 18.3 is %s" % tod.nearest_preset_id())
	check(tod.clock_text() == "18:18", "clock text %s" % tod.clock_text())
	tod.free()


func test_moon_shadows_are_faint_and_blurred() -> void:
	var tod: TimeOfDay = _clock()
	var day := TimeOfDayPreset.new()
	var night := TimeOfDayPreset.new()
	tod.sample(12.5, day)
	tod.sample(0.4, night)
	check_near(day.shadow_opacity, 1.0)
	check(night.shadow_opacity < 0.5, "moon shadow should be faint")
	check(night.shadow_blur > day.shadow_blur, "moon shadow should be blurrier than the sun's")
	tod.free()
