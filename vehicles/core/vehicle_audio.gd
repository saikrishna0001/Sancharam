class_name VehicleAudio
extends Node3D
## Engine, road and hit sounds for one vehicle (WP2.7, D-58), from its config's AudioSet.
## VehicleBase adds it when the config has an audio set.
## Engine: one looping player per RPM band and throttle layer. Each band is pitched to the
## heard rpm (which follows the engine smoothly) and the two bands around it crossfade with
## equal power, so revs never jump; bands far from the rpm are paused. Road: rushing air by
## speed, squeal on hard ground and scrub on loose ground by how hard the tyres slide.
## Hits: gear shift, suspension bottom-out and impacts (speed lost in a body contact).
## Horn while held. Sample playback only: no generators and no bus effects (P1-C).

const BUS: StringName = &"SFX"
const SILENT: float = 0.0005  ## linear gain under which a player is paused or stopped
const BOT_HOLD: float = 4.0  ## s a driverless engine keeps running after its last input
const MAX_PITCH: float = 4.0

var vehicle: VehicleBase
var sounds: AudioSet
var running: bool = false  ## the engine is on (or starting)
var heard_rpm: float = 0.0  ## the rpm the loops play at (follows vehicle.rpm smoothly)
var load_share: float = 0.0  ## 0 off throttle .. 1 on throttle
var engine_level: float = 0.0  ## 0..1, fades the engine in after the start and out when off
var air_gain: float = 0.0
var squeal_gain: float = 0.0
var scrub_gain: float = 0.0
var horn_gain: float = 0.0
var loudness_db: float = -80.0  ## engine loudness now (both layers), for tests and telemetry
var hits: int = 0  ## impacts played (tests and telemetry)
var bottom_outs: int = 0

var _on: Array[AudioStreamPlayer3D] = []
var _off: Array[AudioStreamPlayer3D] = []
var _weights: PackedFloat32Array = PackedFloat32Array()
var _air: AudioStreamPlayer3D
var _squeal: AudioStreamPlayer3D
var _scrub: AudioStreamPlayer3D
var _horn: AudioStreamPlayer3D
var _start: AudioStreamPlayer3D
var _shift: AudioStreamPlayer3D
var _bottom: AudioStreamPlayer3D
var _hit: AudioStreamPlayer3D
var _driven: bool = false
var _idle_time: float = BOT_HOLD
var _start_wait: float = 0.0
var _bottom_wait: PackedFloat32Array = PackedFloat32Array()
var _v_last: Vector3 = Vector3.ZERO
var _hit_from: Vector3 = Vector3.ZERO
var _hit_frames: int = 0
var _hit_speed: float = 0.0


func setup(owner_vehicle: VehicleBase, audio_set: AudioSet) -> void:
	vehicle = owner_vehicle
	sounds = audio_set


func _ready() -> void:
	var bands: int = mini(sounds.engine_rpm.size(), mini(sounds.engine_on_load.size(), sounds.engine_off_load.size()))
	for i: int in bands:
		_on.append(_player(sounds.engine_on_load[i]))
		_off.append(_player(sounds.engine_off_load[i]))
	_weights.resize(bands)
	_air = _player(sounds.air_rush)
	_squeal = _player(sounds.tyre_squeal)
	_scrub = _player(sounds.tyre_scrub)
	_horn = _player(sounds.horn)
	_start = _player(sounds.engine_start)
	_shift = _player(sounds.gear_shift)
	_bottom = _player(sounds.bottom_out)
	_bottom.max_polyphony = 2
	_hit = _player(sounds.impact_light)
	_hit.max_polyphony = 2
	_bottom_wait.resize(vehicle.wheels.size())
	heard_rpm = vehicle.config.idle_rpm
	vehicle.gear_changed.connect(_on_gear_changed)
	vehicle.body_entered.connect(_on_body_entered)


func _player(stream: AudioStream) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = BUS
	p.unit_size = sounds.unit_size
	p.max_distance = sounds.max_distance
	p.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	add_child(p)
	return p


# ---------------------------------------------------------------- engine

func _process(delta: float) -> void:
	_update_running(delta)
	_update_engine(delta)
	_update_road(delta)
	_update_horn(delta)


## Driven vehicles run; a bot-driven one keeps running a while after its last input; a parked
## one is off. Getting out switches the engine off at once.
func _update_running(delta: float) -> void:
	var driven: bool = vehicle.occupied or vehicle.player_controlled
	if _driven and not driven:
		_idle_time = BOT_HOLD
	_driven = driven
	var asked: bool = vehicle.input.throttle > 0.01 or vehicle.input.brake > 0.01
	_idle_time = 0.0 if driven or asked else _idle_time + delta
	var want: bool = _idle_time < BOT_HOLD
	if want and not running:
		_start_engine()
	elif running and not want:
		running = false


func _start_engine() -> void:
	running = true
	heard_rpm = vehicle.config.idle_rpm
	load_share = 0.0
	_start_wait = 0.0
	if sounds.engine_start and engine_level < 0.05:
		_start.volume_db = sounds.start_db
		_start.play()
		_start_wait = sounds.start_delay


func _update_engine(delta: float) -> void:
	var target_level: float = 0.0
	if running:
		_start_wait = maxf(_start_wait - delta, 0.0)
		target_level = 1.0 if _start_wait <= 0.0 else 0.0
	var fade_rate: float = 4.0 if target_level > engine_level else 1.6
	engine_level = move_toward(engine_level, target_level, fade_rate * delta)
	if engine_level <= 0.0 and not running:
		for i: int in _on.size():
			_stop(_on[i])
			_stop(_off[i])
		return
	var cfg: VehicleConfig = vehicle.config
	var smoothed: float = lerpf(heard_rpm, vehicle.rpm if running else cfg.idle_rpm,
			1.0 - exp(-sounds.rpm_response * delta))
	var most: float = sounds.max_rev_rate * delta
	heard_rpm = clampf(smoothed, heard_rpm * exp(-most), heard_rpm * exp(most))
	var load_target: float = clampf(vehicle.input.throttle, 0.0, 1.0) if running else 0.0
	if vehicle.gearbox and vehicle.gearbox.shifting > 0.0:
		load_target *= 0.2  # the throttle lifts through a shift
	load_share = lerpf(load_share, load_target, 1.0 - exp(-sounds.load_response * delta))
	AudioSet.band_weights(heard_rpm, sounds.engine_rpm, _weights)
	var rev: float = clampf((heard_rpm - cfg.idle_rpm) / maxf(cfg.redline_rpm - cfg.idle_rpm, 1.0), 0.0, 1.0)
	var level: float = engine_level * db_to_linear(lerpf(sounds.engine_idle_db, 0.0, rev) + sounds.engine_db)
	var on_gain: float = level * sin(load_share * PI * 0.5)
	var off_gain: float = level * cos(load_share * PI * 0.5) * db_to_linear(sounds.off_load_db)
	loudness_db = linear_to_db(maxf(sqrt(on_gain * on_gain + off_gain * off_gain), 0.00001))
	for i: int in _on.size():
		var pitch: float = clampf(heard_rpm / sounds.engine_rpm[i], 1.0 / MAX_PITCH, MAX_PITCH)
		_set_loop(_on[i], _weights[i] * on_gain, pitch)
		_set_loop(_off[i], _weights[i] * off_gain, pitch)


## Plays a loop at a linear gain; pauses it (keeping its place) when silent.
static func _set_loop(p: AudioStreamPlayer3D, gain: float, pitch: float) -> void:
	if gain < SILENT:
		if p.playing:
			p.stream_paused = true
		return
	p.volume_db = linear_to_db(gain)
	p.pitch_scale = pitch
	if p.stream_paused:
		p.stream_paused = false  # resumes where it was (a paused player is not `playing`)
	if not p.playing:
		p.play()


static func _stop(p: AudioStreamPlayer3D) -> void:
	if p.playing or p.stream_paused:
		p.stop()
		p.stream_paused = false


func _on_gear_changed(_gear: int) -> void:
	if engine_level > 0.5 and sounds.gear_shift:
		_shift.volume_db = sounds.shift_db + lerpf(-6.0, 0.0, load_share)
		_shift.play()


# ---------------------------------------------------------------- road

func _update_road(delta: float) -> void:
	var speed: float = vehicle.linear_velocity.length()
	var x: float = clampf(speed * 3.6 / sounds.air_full_kmh, 0.0, 1.0)
	air_gain = x * x
	_set_loop(_air, air_gain * db_to_linear(sounds.air_db), lerpf(0.75, 1.3, x))
	var squeal: float = 0.0
	var scrub: float = 0.0
	for w: VehicleWheel in vehicle.wheels:
		if not w.in_contact or w.slide <= 0.0:
			continue
		var surface: SurfaceType = SurfaceType.lookup(w.surface)
		if surface == null:
			continue
		squeal = maxf(squeal, w.slide * surface.squeal)
		scrub = maxf(scrub, w.slide * surface.scrub)
	scrub *= clampf(speed / 4.0, 0.0, 1.0)
	var k: float = 1.0 - exp(-14.0 * delta)
	squeal_gain = lerpf(squeal_gain, clampf(squeal, 0.0, 1.0), k)
	scrub_gain = lerpf(scrub_gain, clampf(scrub, 0.0, 1.0), k)
	_set_loop(_squeal, squeal_gain * db_to_linear(sounds.squeal_db), 0.92 + 0.2 * squeal_gain)
	_set_loop(_scrub, scrub_gain * db_to_linear(sounds.scrub_db), 0.85 + 0.3 * clampf(speed / 20.0, 0.0, 1.0))


func _update_horn(delta: float) -> void:
	var target: float = 1.0 if vehicle.input.horn else 0.0
	horn_gain = move_toward(horn_gain, target, 40.0 * delta)  # 25 ms: no click either way
	if horn_gain < SILENT:
		if _horn.playing:
			_horn.stop()
		return
	_horn.volume_db = linear_to_db(horn_gain) + sounds.horn_db
	if not _horn.playing:
		_horn.play()


# ---------------------------------------------------------------- hits

func _physics_process(delta: float) -> void:
	var v: Vector3 = vehicle.linear_velocity
	if _hit_frames > 0:
		_hit_speed = maxf(_hit_speed, (_hit_from - v).length())
		_hit_frames -= 1
		if _hit_frames == 0:
			_play_hit(_hit_speed)
	_v_last = v
	for i: int in vehicle.wheels.size():
		var w: VehicleWheel = vehicle.wheels[i]
		_bottom_wait[i] = maxf(_bottom_wait[i] - delta, 0.0)
		if w.in_contact and w.compression >= sounds.bottom_compression and w.travel_speed > 0.8 \
				and _bottom_wait[i] <= 0.0:
			_bottom_wait[i] = 0.35
			bottom_outs += 1
			_bottom.volume_db = sounds.bottom_db + linear_to_db(clampf(w.travel_speed / 3.0, 0.25, 1.0))
			_bottom.play()


## A body touched the vehicle: measure the speed it loses over this and the next tick.
func _on_body_entered(_body: Node) -> void:
	if _hit_frames > 0:
		return
	_hit_from = _v_last
	_hit_speed = (_hit_from - vehicle.linear_velocity).length()
	_hit_frames = 2


func _play_hit(speed: float) -> void:
	if speed < sounds.impact_min_speed:
		return
	var heavy: bool = speed >= sounds.impact_heavy_speed and sounds.impact_heavy != null
	var stream: AudioStream = sounds.impact_heavy if heavy else sounds.impact_light
	if _hit.stream != stream:
		_hit.stream = stream
	var strength: float = clampf(speed / (sounds.impact_heavy_speed * (2.0 if heavy else 1.0)), 0.2, 1.0)
	_hit.volume_db = sounds.impact_db + linear_to_db(strength)
	_hit.pitch_scale = randf_range(0.92, 1.08)
	_hit.play()
	hits += 1
