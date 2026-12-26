class_name SurfaceType
extends Resource
## How a ground surface treats tyres: grip (friction multiplier) and rolling resistance.
## Ground colliders name their surface with a "surface" meta (the same names footsteps use);
## terrain answers through its surface provider. Files: shared/physics/surfaces/<id>.tres.

const DIR: String = "res://shared/physics/surfaces/"
const IDS: Array[StringName] = [&"asphalt", &"concrete", &"grass", &"dirt", &"gravel", &"rock",
	&"wood", &"metal", &"mud", &"sand", &"ice"]

@export var id: StringName = &"asphalt"
@export_range(0.0, 2.0) var grip: float = 1.0
@export_range(0.0, 0.5) var rolling_resistance: float = 0.015  ## fraction of the wheel load
@export var dust_color: Color = Color(0, 0, 0, 0)  ## for wheel dust later (WP2.7)

static var _cache: Dictionary = {}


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
