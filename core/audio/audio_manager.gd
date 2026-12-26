extends Node
## Autoload "AudioManager": volumes (saved to user://settings.cfg), UI sounds, a small
## pool of 3D one-shot players, music with crossfade and looping ambience layers.
## Sample playback only: no generators and no bus effects (P1-C).
## Buses (default_bus_layout.tres): Master, Music, SFX, Ambience, UI.

const BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Ambience", &"UI"]
## The two volumes players set: Master (every sound and the music) and Music. The other
## buses keep the fixed mix levels in DEFAULT_VOLUMES (STYLE_BIBLE section 6).
const PLAYER_VOLUMES: Array[StringName] = [&"Master", &"Music"]
const DEFAULT_VOLUMES: Dictionary = {
	&"Master": 1.0, &"Music": 0.6, &"SFX": 1.0, &"Ambience": 0.85, &"UI": 0.7,
}
const UI_SOUNDS: Dictionary = {
	&"navigate": preload("res://shared/audio/ui/glass_006.ogg"),  ## focus moves to another option
	&"press": preload("res://shared/audio/ui/select_004.ogg"),  ## a button is pressed
	&"switch": preload("res://shared/audio/ui/switch_002.ogg"),  ## a choice changes (screen, vsync)
	&"tick": preload("res://shared/audio/ui/tick_004.ogg"),  ## one slider step (dial tick)
	&"open": preload("res://shared/audio/ui/maximize_009.ogg"),
	&"close": preload("res://shared/audio/ui/minimize_009.ogg"),
	&"back": preload("res://shared/audio/ui/back_002.ogg"),
	&"confirm": preload("res://shared/audio/ui/confirmation_001.ogg"),
	&"error": preload("res://shared/audio/ui/error_004.ogg"),
}
## Light sounds get their own player, so a tick or a blip never cuts off a press.
const LIGHT_UI_SOUNDS: Array[StringName] = [&"navigate", &"tick"]
const POOL_SIZE: int = 8
const SETTINGS_SECTION: String = "audio"

## Where volumes are saved; tests point this at a scratch file.
var settings_path: String = "user://settings.cfg"

var _pool: Array[AudioStreamPlayer3D] = []
var _pool_next: int = 0
var _ui: AudioStreamPlayer
var _ui_light: AudioStreamPlayer
var _music: Array[AudioStreamPlayer] = []
var _music_active: int = 0
var _music_tween: Tween
var _layers: Dictionary = {}  # StringName -> AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # UI clicks and music keep going while paused
	_ui = _player(&"UI")
	_ui.max_polyphony = 4
	_ui_light = _player(&"UI")
	_ui_light.max_polyphony = 6
	for i in 2:
		_music.append(_player(&"Music"))
	for i in POOL_SIZE:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.unit_size = 6.0
		p.max_distance = 80.0
		add_child(p)
		_pool.append(p)
	load_volumes()


# ---------------------------------------------------------------- volumes

## Sets a bus volume (0..1, linear). 0 mutes the bus.
func set_volume(bus: StringName, linear: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0:
		push_warning("AudioManager: unknown bus '%s'" % bus)
		return
	linear = clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_volume_linear(idx, maxf(linear, 0.0001))
	AudioServer.set_bus_mute(idx, linear <= 0.0001)


func get_volume(bus: StringName) -> float:
	var idx: int = AudioServer.get_bus_index(bus)
	if idx < 0 or AudioServer.is_bus_mute(idx):
		return 0.0
	return AudioServer.get_bus_volume_linear(idx)


## Writes the player volumes into the settings file, keeping its other sections.
func save_volumes() -> Error:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)  # missing file is fine
	for bus: StringName in BUSES:
		if bus in PLAYER_VOLUMES:
			cfg.set_value(SETTINGS_SECTION, String(bus), snappedf(get_volume(bus), 0.001))
		elif cfg.has_section_key(SETTINGS_SECTION, String(bus)):
			cfg.erase_section_key(SETTINGS_SECTION, String(bus))  # from builds with 5 sliders
	return cfg.save(settings_path)


func load_volumes() -> void:
	var cfg := ConfigFile.new()
	cfg.load(settings_path)
	for bus: StringName in BUSES:
		var level: float = DEFAULT_VOLUMES[bus]
		if bus in PLAYER_VOLUMES:
			level = float(cfg.get_value(SETTINGS_SECTION, String(bus), level))
		set_volume(bus, level)


# ---------------------------------------------------------------- one-shots

## Plays an interface sound; pitch lets a slider's ticks rise with its value.
func play_ui(id: StringName, pitch: float = 1.0) -> void:
	var stream: AudioStream = UI_SOUNDS.get(id)
	if stream == null:
		push_warning("AudioManager: unknown UI sound '%s'" % id)
		return
	var p: AudioStreamPlayer = _ui_light if id in LIGHT_UI_SOUNDS else _ui
	if p.stream != stream:
		p.stream = stream
	p.pitch_scale = pitch
	p.play()


## Plays a one-shot at a world position (reuses a pooled player). A "pitch_scale" metadata
## on the stream sets its base pitch.
func play_at(stream: AudioStream, position: Vector3, volume_db: float = 0.0, bus: StringName = &"SFX") -> void:
	if stream == null:
		return
	var p: AudioStreamPlayer3D = _pool[_pool_next]
	_pool_next = (_pool_next + 1) % _pool.size()
	p.stream = stream
	p.bus = bus
	p.volume_db = volume_db
	p.pitch_scale = float(stream.get_meta(&"pitch_scale", 1.0))
	p.global_position = position
	p.play()


# ---------------------------------------------------------------- music

## Crossfades to `stream` (looping music). The same stream already playing is left alone.
func play_music(stream: AudioStream, fade_seconds: float = 3.0) -> void:
	var current: AudioStreamPlayer = _music[_music_active]
	if current.playing and current.stream == stream:
		return
	var next: AudioStreamPlayer = _music[1 - _music_active]
	_music_active = 1 - _music_active
	next.stream = stream
	next.volume_linear = 0.0
	next.play()
	_fade_music(next, current, fade_seconds)


func stop_music(fade_seconds: float = 2.0) -> void:
	_fade_music(null, _music[_music_active], fade_seconds)


func music_stream() -> AudioStream:
	var current: AudioStreamPlayer = _music[_music_active]
	return current.stream if current.playing else null


func _fade_music(fade_in: AudioStreamPlayer, fade_out: AudioStreamPlayer, seconds: float) -> void:
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel()
	seconds = maxf(seconds, 0.01)
	if fade_in:
		_music_tween.tween_property(fade_in, ^"volume_linear", 1.0, seconds)
	if fade_out and fade_out != fade_in and fade_out.playing:
		_music_tween.tween_property(fade_out, ^"volume_linear", 0.0, seconds)
		_music_tween.chain().tween_callback(fade_out.stop)


# ---------------------------------------------------------------- ambience layers

## Starts (or replaces) a looping ambience layer on the Ambience bus, silent at first.
func set_layer(id: StringName, stream: AudioStream) -> void:
	var p: AudioStreamPlayer = _layers.get(id)
	if p == null:
		p = _player(&"Ambience")
		p.name = "Layer_%s" % id
		_layers[id] = p
	if p.stream != stream:
		p.stream = stream
		p.volume_linear = 0.0
		p.stop()


## Sets a layer's level (0..1); the layer stops mixing while silent. Cheap to call per frame.
func set_layer_volume(id: StringName, linear: float) -> void:
	var p: AudioStreamPlayer = _layers.get(id)
	if p == null or p.stream == null:
		return
	p.volume_linear = linear
	if linear > 0.001 and not p.playing:
		p.play()
	elif linear <= 0.001 and p.playing:
		p.stop()


func layer_volume(id: StringName) -> float:
	var p: AudioStreamPlayer = _layers.get(id)
	return p.volume_linear if p and p.playing else 0.0


func clear_layers() -> void:
	for p: AudioStreamPlayer in _layers.values():
		p.stop()
		p.stream = null
		p.queue_free()
	_layers.clear()


## Stops everything on quit, so no stream is still playing when the engine shuts down.
func _exit_tree() -> void:
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			(child as AudioStreamPlayer).stop()
			(child as AudioStreamPlayer).stream = null
		elif child is AudioStreamPlayer3D:
			(child as AudioStreamPlayer3D).stop()
			(child as AudioStreamPlayer3D).stream = null


func _player(bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p
