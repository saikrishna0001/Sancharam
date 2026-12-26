extends SceneTree
## Builds player/audio/footsteps.tres: one AudioStreamRandomizer per ground surface from the
## Kenney Impact Sounds samples (CC0, see CREDITS.md), with small pitch and volume changes
## so repeated steps never sound identical.
##   godot --headless --path . -s tools/build_audio_sets.gd

const DIR: String = "res://player/audio/footsteps/"
## surface -> [sample prefix, pitch scale, random pitch, random volume dB]
const SURFACES: Dictionary = {
	&"grass": ["footstep_grass", 1.0, 1.1, 2.0],
	&"dirt": ["footstep_carpet", 0.9, 1.1, 2.0],
	&"gravel": ["footstep_snow", 1.15, 1.12, 2.5],
	&"rock": ["footstep_concrete", 0.95, 1.08, 2.0],
	&"concrete": ["footstep_concrete", 1.0, 1.08, 2.0],
	&"wood": ["footstep_wood", 1.0, 1.08, 2.0],
	&"metal": ["impact_metal_light", 1.2, 1.1, 3.0],
}


func _init() -> void:
	var set := SurfaceSoundSet.new()
	for surface: StringName in SURFACES:
		var cfg: Array = SURFACES[surface]
		set.sounds[surface] = _randomizer(cfg[0], cfg[1], cfg[2], cfg[3])
	_save(set, "res://player/audio/footsteps.tres")
	_save(_randomizer("impact_soft_medium", 0.85, 1.08, 2.0), "res://player/audio/landing.tres")
	quit()


func _randomizer(prefix: String, pitch: float, random_pitch: float, random_db: float) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = random_pitch
	r.random_volume_offset_db = random_db
	for i in 5:
		var stream: AudioStream = load(DIR + "%s_%03d.ogg" % [prefix, i])
		r.add_stream(-1, stream)
	# Base pitch: AudioStreamRandomizer has none of its own, so the player that plays it
	# reads this metadata (FootstepAudio, AudioManager.play_at).
	r.set_meta(&"pitch_scale", pitch)
	return r


func _save(res: Resource, path: String) -> void:
	var err: Error = ResourceSaver.save(res, path)
	if err == OK:
		print("saved ", path)
	else:
		push_error("could not save %s (%d)" % [path, err])
