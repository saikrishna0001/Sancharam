class_name SurfaceSoundSet
extends Resource
## Sounds keyed by ground surface (grass, dirt, gravel, rock, concrete, wood, metal).
## Each entry is usually an AudioStreamRandomizer, so repeats vary in pitch and volume.

@export var sounds: Dictionary[StringName, AudioStream] = {}
@export var fallback_surface: StringName = &"grass"


func get_sound(surface: StringName) -> AudioStream:
	var s: AudioStream = sounds.get(surface)
	return s if s else sounds.get(fallback_surface)
