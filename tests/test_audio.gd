extends "res://tests/test_case.gd"
## Unit tests for the audio foundation: bus layout, saved volumes, footstep sets, loops.

const AUDIO_MANAGER = preload("res://core/audio/audio_manager.gd")
const SCRATCH_SETTINGS: String = "user://test_audio_settings.cfg"


func test_bus_layout_has_the_five_buses() -> void:
	var layout: AudioBusLayout = load("res://default_bus_layout.tres")
	check(layout != null, "default_bus_layout.tres loads")
	for bus: StringName in AUDIO_MANAGER.BUSES:
		check(AudioServer.get_bus_index(bus) >= 0, "bus %s exists" % bus)


func test_volumes_round_trip_through_the_settings_file() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))
	var am: Node = AUDIO_MANAGER.new()
	am.settings_path = SCRATCH_SETTINGS
	am.load_volumes()
	check_near(am.get_volume(&"Music"), AUDIO_MANAGER.DEFAULT_VOLUMES[&"Music"], 0.001, "default music volume")
	am.set_volume(&"Music", 0.3)
	am.set_volume(&"Master", 0.0)
	am.set_volume(&"UI", 0.1)
	check_eq(am.save_volumes(), OK, "save volumes")
	am.set_volume(&"Music", 1.0)
	am.set_volume(&"Master", 1.0)
	am.load_volumes()
	check_near(am.get_volume(&"Music"), 0.3, 0.001, "music volume restored")
	check_near(am.get_volume(&"Master"), 0.0, 0.001, "muted master stays muted")
	check_near(am.get_volume(&"UI"), AUDIO_MANAGER.DEFAULT_VOLUMES[&"UI"], 0.001, "fixed buses keep the mix level")
	var saved := ConfigFile.new()
	saved.load(SCRATCH_SETTINGS)
	check(not saved.has_section_key("audio", "UI"), "only Master and Music are saved")
	# Other sections of the settings file survive a save.
	var cfg := ConfigFile.new()
	cfg.load(SCRATCH_SETTINGS)
	cfg.set_value("video", "fullscreen", true)
	cfg.save(SCRATCH_SETTINGS)
	am.save_volumes()
	cfg = ConfigFile.new()
	cfg.load(SCRATCH_SETTINGS)
	check_eq(cfg.get_value("video", "fullscreen", false), true, "other settings kept")
	for bus: StringName in AUDIO_MANAGER.BUSES:
		am.set_volume(bus, AUDIO_MANAGER.DEFAULT_VOLUMES[bus])
	am.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SCRATCH_SETTINGS))


func test_every_ground_surface_has_footsteps() -> void:
	var set: SurfaceSoundSet = load("res://player/audio/footsteps.tres")
	var valley: GDScript = load("res://world/regions/valley/valley.gd")
	var surfaces: Array[StringName] = [&"concrete", &"wood", &"metal"]  # walk test arena
	for s: StringName in valley.SURFACE_BY_TEXTURE:
		surfaces.append(s)
	for s: StringName in surfaces:
		check(set.sounds.has(s), "footsteps for %s" % s)
		var r := set.sounds.get(s) as AudioStreamRandomizer
		check(r != null and r.streams_count == 5, "%s has 5 variations" % s)
	check(set.get_sound(&"unknown_surface") == set.sounds[&"grass"], "unknown surface falls back to grass")


func test_ambience_and_music_loop() -> void:
	for path: String in ["res://world/atmosphere/audio/wind_loop.ogg",
			"res://world/atmosphere/audio/crickets_loop.ogg",
			"res://shared/audio/music/valley_calm_loop.ogg"]:
		var s := load(path) as AudioStreamOggVorbis
		check(s != null and s.loop, "%s loops" % path)


func test_ui_sounds_load() -> void:
	for id: StringName in AUDIO_MANAGER.UI_SOUNDS:
		check(AUDIO_MANAGER.UI_SOUNDS[id] is AudioStream, "UI sound %s" % id)
