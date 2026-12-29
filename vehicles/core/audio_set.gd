class_name AudioSet
extends Resource
## The sounds of one kind of vehicle and how loud they play (VehicleAudio, D-58). Engine loops
## come in RPM bands, each band once on throttle and once off; `engine_rpm` is the RPM each
## band was made at (printed by source_art/audio/build_vehicle_audio.py).

@export_group("Engine")
@export var engine_on_load: Array[AudioStream] = []
@export var engine_off_load: Array[AudioStream] = []
@export var engine_rpm: PackedFloat32Array = PackedFloat32Array()
@export var engine_start: AudioStream
@export var start_db: float = -9.0
@export var engine_db: float = 0.0  ## at the redline on full throttle
@export var engine_idle_db: float = -7.0  ## extra at idle (quieter)
@export var off_load_db: float = -4.0  ## off-throttle layer against the on-throttle layer
@export var rpm_response: float = 14.0  ## 1/s: how fast the heard rpm follows the engine
@export var max_rev_rate: float = 4.0  ## heard rpm changes by at most e^(rate x s): inertia (a slide or shift never jumps)
@export var load_response: float = 8.0  ## 1/s: throttle layer crossfade
@export var start_delay: float = 0.55  ## s into the start sound before the loops come in
@export var gear_shift: AudioStream
@export var shift_db: float = -6.0

@export_group("Road")
@export var air_rush: AudioStream
@export var air_db: float = -4.0  ## at `air_full_kmh`
@export var air_full_kmh: float = 140.0
@export var tyre_squeal: AudioStream
@export var squeal_db: float = -6.0
@export var tyre_scrub: AudioStream
@export var scrub_db: float = -4.0

@export_group("Hits")
@export var bottom_out: AudioStream
@export var bottom_db: float = -4.0
@export var bottom_compression: float = 0.93  ## share of the rest length that counts as bottoming
@export var impact_light: AudioStream
@export var impact_heavy: AudioStream
@export var impact_db: float = 0.0
@export var impact_min_speed: float = 1.2  ## m/s of speed lost in a contact before it sounds
@export var impact_heavy_speed: float = 5.0  ## m/s and above: the heavy hit

@export_group("Horn")
@export var horn: AudioStream
@export var horn_db: float = -3.0

@export_group("Space")
@export var unit_size: float = 10.0  ## m at which sounds play at their set level
@export var max_distance: float = 140.0


## Equal-power crossfade weights for `rpm` between the two bands around it, measured in
## log-rpm so each octave of revs fades the same way. Writes one weight per band into `out`
## (sized to match); the squares of the weights add up to 1.
static func band_weights(rpm: float, rpms: PackedFloat32Array, out: PackedFloat32Array) -> void:
	out.fill(0.0)
	var n: int = rpms.size()
	if n == 0:
		return
	if rpm <= rpms[0]:
		out[0] = 1.0
		return
	if rpm >= rpms[n - 1]:
		out[n - 1] = 1.0
		return
	for i: int in n - 1:
		if rpm <= rpms[i + 1]:
			var x: float = log(rpm / rpms[i]) / log(rpms[i + 1] / rpms[i])
			out[i] = cos(x * PI * 0.5)
			out[i + 1] = sin(x * PI * 0.5)
			return
