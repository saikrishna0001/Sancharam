class_name SurfaceType
extends Resource
## How a ground surface treats tyres: grip (friction multiplier), rolling resistance, water
## (drag and aquaplaning) and the marks tyres leave on it.
## Ground colliders name their surface with a "surface" meta (the same names footsteps use);
## terrain answers through its surface provider. Files: shared/physics/surfaces/<id>.tres.

const DIR: String = "res://shared/physics/surfaces/"
const IDS: Array[StringName] = [&"asphalt", &"concrete", &"grass", &"dirt", &"gravel", &"rock",
	&"wood", &"metal", &"mud", &"sand", &"snow", &"water", &"ice"]

@export var id: StringName = &"asphalt"
@export_range(0.0, 2.0) var grip: float = 1.0
@export_range(0.0, 0.5) var rolling_resistance: float = 0.015  ## fraction of the wheel load
@export var dust_color: Color = Color(0, 0, 0, 0)  ## for wheel dust later (WP2.7)

@export_group("Ride")
## Small bumps the wheels feel on top of the collision shape (stones, ruts, tussocks): their
## height (m, +-) and spacing (m). The suspension and the rider answer them.
@export var roughness: float = 0.0
@export var bump_length: float = 1.0

@export_group("Water")
## Drag on each wheel pushing through it, N per (m/s)^2 (0 = dry).
@export var wheel_drag: float = 0.0
## Speed at which tyres ride up on the water and keep only `aquaplane_grip` (0 = never).
@export var aquaplane_kmh: float = 0.0
@export_range(0.0, 1.0) var aquaplane_grip: float = 1.0

@export_group("Tyre marks")
## How much the ground gives under a rolling tyre (0 = hard: marks only when sliding;
## 1 = soft: a full rut from every tyre, deeper for heavier, narrower tyres).
@export_range(0.0, 1.0) var mark_soft: float = 0.0
## How dark a sliding or spinning tyre marks it (rubber on asphalt, scuffs on dirt).
@export_range(0.0, 1.0) var mark_skid: float = 0.0
@export var mark_color: Color = Color(0.05, 0.05, 0.05)
@export var mark_life: float = 40.0  ## s before a mark has faded away

@export_group("Tyre sound")
## How a sliding tyre sounds here (VehicleAudio): a tonal squeal on hard ground, a gritty
## scrub on loose ground. 0..1 of full volume at a full slide.
@export_range(0.0, 1.0) var squeal: float = 0.0
@export_range(0.0, 1.0) var scrub: float = 0.0

static var _cache: Dictionary = {}


## Height of this surface's small bumps at a ground point (m, within +-roughness): a smooth,
## repeatable pattern from the world position (no allocation, no texture).
func bump_at(p: Vector3) -> float:
	if roughness <= 0.0:
		return 0.0
	var f: float = TAU / maxf(bump_length, 0.05)
	var x: float = p.x * f
	var z: float = p.z * f
	var h: float = sin(x + 1.3 * sin(z * 0.71)) * cos(z * 1.17 + 0.9 * sin(x * 0.53)) * 0.7 \
			+ sin((x + z) * 2.3 + 1.1) * 0.3
	return h * roughness


## Loads every surface once (call before driving, so lookups never touch the disk).
static func preload_all() -> void:
	if not _cache.is_empty():
		return
	for surface_id: StringName in IDS:
		var res: SurfaceType = load(DIR + String(surface_id) + ".tres")
		if res:
			_cache[surface_id] = res


## The surface for `surface_id`, or asphalt if unknown.
static func lookup(surface_id: StringName) -> SurfaceType:
	var s: SurfaceType = _cache.get(surface_id)
	return s if s else _cache.get(&"asphalt")


## Grip left at `speed` m/s (water: falls towards the aquaplaning grip with speed).
func grip_at(speed: float) -> float:
	if aquaplane_kmh <= 0.0:
		return grip
	var t: float = clampf(absf(speed) * 3.6 / aquaplane_kmh, 0.0, 1.0)
	return grip * lerpf(1.0, aquaplane_grip, t * t)
