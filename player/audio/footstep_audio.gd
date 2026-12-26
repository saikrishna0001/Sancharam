class_name FootstepAudio
extends AudioStreamPlayer3D
## Footstep and landing sounds for the parent Player, picked by the surface it reports
## (Player.footstep / Player.landed: signals up). Louder when running or landing hard.

@export var footsteps: SurfaceSoundSet
@export var landing: AudioStream
@export var walk_volume_db: float = -9.0
@export var run_volume_db: float = -3.0
@export var landing_volume_db: float = -2.0
@export var landing_min_speed: float = 3.0  ## m/s; softer drops make no landing sound

var _player: Player


func _ready() -> void:
	_player = get_parent() as Player
	if _player == null:
		push_warning("FootstepAudio: parent is not a Player")
		return
	_player.footstep.connect(_on_footstep)
	_player.landed.connect(_on_landed)


func _on_footstep(surface: StringName, strength: float) -> void:
	if footsteps == null:
		return
	stream = footsteps.get_sound(surface)
	if stream == null:
		return
	pitch_scale = float(stream.get_meta(&"pitch_scale", 1.0))
	volume_db = lerpf(walk_volume_db, run_volume_db, strength)
	play()


func _on_landed(fall_speed: float) -> void:
	if fall_speed < landing_min_speed:
		return
	var extra: float = clampf((fall_speed - landing_min_speed) / 8.0, 0.0, 1.0) * 4.0
	AudioManager.play_at(landing, global_position, landing_volume_db - 4.0 + extra)
	# The landing also plants both feet on the current surface.
	_on_footstep(_player.floor_surface(), 1.0)
