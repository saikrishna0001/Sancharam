class_name Soundscape
extends Node
## A region's ambience and music: a wind bed all day, birds calling around the player by
## day and crickets at night (levels follow the TimeOfDay lamp level), plus the region's
## music track. Plays through AudioManager; with no TimeOfDay in the scene it stays at day.

@export var wind: AudioStream
@export var crickets: AudioStream
@export var birds: Array[AudioStream] = []
@export var music: AudioStream
@export_range(0.0, 1.0) var wind_level: float = 0.5
@export_range(0.0, 1.0) var night_wind_factor: float = 0.65
@export_range(0.0, 1.0) var crickets_level: float = 0.6
@export var bird_interval: Vector2 = Vector2(2.5, 8.0)  ## seconds between calls in full day
@export var bird_distance: Vector2 = Vector2(12.0, 40.0)  ## metres from the player
@export var bird_height: Vector2 = Vector2(3.0, 9.0)
@export var bird_volume_db: float = -4.0
@export var music_delay: float = 3.0  ## seconds after the scene starts
@export var music_fade: float = 6.0

var _tod: TimeOfDay
var _listener: Node3D
var _bird_timer: float = 1.5
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	AudioManager.set_layer(&"wind", wind)
	AudioManager.set_layer(&"crickets", crickets)
	_tod = get_tree().get_first_node_in_group(&"time_of_day") as TimeOfDay
	_listener = get_tree().get_first_node_in_group(&"player") as Node3D
	if music:
		get_tree().create_timer(music_delay).timeout.connect(_start_music)


func _exit_tree() -> void:
	AudioManager.clear_layers()
	AudioManager.stop_music(1.0)


## 0 by day, 1 at night (the lamp level: lamps and crickets come on together).
func night_factor() -> float:
	return _tod.current.lamp_level if _tod else 0.0


func _process(delta: float) -> void:
	var night: float = night_factor()
	AudioManager.set_layer_volume(&"wind", wind_level * lerpf(1.0, night_wind_factor, night))
	AudioManager.set_layer_volume(&"crickets", crickets_level * smoothstep(0.35, 1.0, night))
	_bird_timer -= delta
	if _bird_timer <= 0.0:
		var day: float = 1.0 - night
		_bird_timer = _rng.randf_range(bird_interval.x, bird_interval.y) / maxf(day, 0.2)
		if day > 0.3:
			_call_bird(day)


func _call_bird(day: float) -> void:
	if birds.is_empty() or _listener == null:
		return
	var angle: float = _rng.randf() * TAU
	var dist: float = _rng.randf_range(bird_distance.x, bird_distance.y)
	var pos: Vector3 = _listener.global_position + Vector3(
		cos(angle) * dist, _rng.randf_range(bird_height.x, bird_height.y), sin(angle) * dist)
	var stream: AudioStream = birds[_rng.randi() % birds.size()]
	AudioManager.play_at(stream, pos, bird_volume_db + linear_to_db(day), &"Ambience")


func _start_music() -> void:
	if is_inside_tree():
		AudioManager.play_music(music, music_fade)
