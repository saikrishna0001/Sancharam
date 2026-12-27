class_name ValleyLayout
extends RefCounted
## The 1 km valley (WP1.2): pure functions shared by the terrain builder
## (tools/build_valley.gd) and the prop scatter (valley_scatter.gd).
## Layout: a meadow valley floor winding north-south, wooded hills on both sides, a mountain
## rim enclosing the 1024 m square, a dirt path along the valley, and a flat clearing for the
## farmstead near the spawn. Coordinates are metres, centred on the origin.

const SIZE: int = 1024
const HALF: float = 512.0
const TEX_GRASS: int = 0
const TEX_GRASS_DRY: int = 1
const TEX_DIRT: int = 2
const TEX_ROCK: int = 3
const TEX_GRAVEL: int = 4
const PATH_HALF_WIDTH: float = 1.6
const CLEARING_RADIUS: float = 34.0
## Power line runs this far east of the path centre (a cleared lane, like a real line cut).
const POLE_OFFSET: float = 4.6
## The path ends on the valley floor, before the mountain rim (rim_factor starts at 360 m):
## it narrows to nothing between PATH_END - PATH_TAPER and PATH_END (north and south).
const PATH_END: float = 335.0
const PATH_TAPER: float = 35.0
## The power line stops at the last pole inside this range.
const POLE_END: float = 320.0
## Vehicle test grounds (WP2.5d) west of the path, north of the spawn: a flat dirt pad with
## lanes running north-south (ValleyTestGrounds builds what sits on them). Centre, half size,
## and how far the ground blends back to the meadow around it.
const TEST_CENTER := Vector2(26.0, 116.0)
const TEST_HALF := Vector2(21.0, 30.0)
const TEST_BLEND: float = 14.0
## The water crossing: lane x, half width, centre z, flat bottom half length, bank length,
## depth (m below the pad). The water stands WATER_LEVEL below the pad.
const FORD_X: float = 26.0
const FORD_HALF_WIDTH: float = 3.2
const FORD_Z: float = 116.0
const FORD_FLAT: float = 3.5
const FORD_BANK: float = 4.5
const FORD_DEPTH: float = 0.55
const FORD_WATER_LEVEL: float = 0.18

var _rolling: FastNoiseLite
var _ridges: FastNoiseLite
var _patches: FastNoiseLite
var _forest: FastNoiseLite
var clearing_center: Vector2
var clearing_height: float
var test_height: float  ## the test pad's level


func _init(world_seed: int = 3) -> void:
	_rolling = _noise(world_seed, 0.0035, 4)
	_ridges = _noise(world_seed + 1, 0.009, 3)
	_ridges.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_patches = _noise(world_seed + 2, 0.012, 2)
	_forest = _noise(world_seed + 3, 0.006, 3)
	clearing_center = Vector2(valley_center_x(40.0) + 42.0, 40.0)
	clearing_height = _raw_height(clearing_center.x, clearing_center.y)
	test_height = _raw_height(TEST_CENTER.x, TEST_CENTER.y)


static func _noise(s: int, f: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = s
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = f
	n.fractal_octaves = octaves
	return n


## Centre line of the valley floor.
static func valley_center_x(z: float) -> float:
	return sin(z * 0.004) * 90.0 + sin(z * 0.011 + 1.3) * 28.0


## Centre line of the dirt path: follows the valley with its own small wiggles.
static func path_x(z: float) -> float:
	return valley_center_x(z) + sin(z * 0.021) * 14.0 + sin(z * 0.047) * 4.0


static func pole_x(z: float) -> float:
	return path_x(z) + POLE_OFFSET


## Distance from the path centre, scaled by the path width at z: grows to infinity where the
## path tapers out, so every user (texture, bench, grass, clear lane) ends with it.
static func path_offset(x: float, z: float) -> float:
	var w: float = path_width_factor(z)
	if w <= 0.001:
		return INF
	return absf(x - path_x(z)) / w


## 1 along the path, falling to 0 at its two ends.
static func path_width_factor(z: float) -> float:
	return 1.0 - smoothstep(PATH_END - PATH_TAPER, PATH_END, absf(z))


## 0 inside the valley floor, 1 up on the hills.
static func hill_factor(x: float, z: float) -> float:
	return smoothstep(55.0, 230.0, absf(x - valley_center_x(z)))


## 0 inside the walkable area, 1 at the enclosing mountain rim.
static func rim_factor(x: float, z: float) -> float:
	return smoothstep(360.0, 500.0, maxf(absf(x), absf(z)))


func _raw_height(x: float, z: float) -> float:
	var hills: float = hill_factor(x, z)
	var rolling: float = (_rolling.get_noise_2d(x, z) * 0.5 + 0.5) * 22.0
	var h: float = rolling * (0.3 + 0.7 * hills) + hills * 38.0
	var rim: float = rim_factor(x, z)
	h += rim * (95.0 + _ridges.get_noise_2d(x, z) * 40.0)
	return h


func height(x: float, z: float) -> float:
	var h: float = _raw_height(x, z)
	# Flat clearing for the farmstead.
	var d: float = Vector2(x, z).distance_to(clearing_center)
	var flat: float = 1.0 - smoothstep(CLEARING_RADIUS, CLEARING_RADIUS + 26.0, d)
	h = lerpf(h, clearing_height, flat)
	# Gentle bench along the path so it does not tilt sideways.
	var p: float = 1.0 - smoothstep(PATH_HALF_WIDTH, PATH_HALF_WIDTH + 6.0, path_offset(x, z))
	if p > 0.0:
		h = lerpf(h, _raw_height(path_x(z), z), p * 0.8 * (1.0 - flat))
	# Flat pad for the vehicle test grounds, with the water crossing dug into it.
	var pad: float = test_ground_factor(x, z)
	if pad > 0.0:
		h = lerpf(h, test_height, pad) - ford_depth(x, z)
	return h


## 1 on the test pad, falling to 0 over TEST_BLEND around it.
static func test_ground_factor(x: float, z: float) -> float:
	var d := Vector2(maxf(absf(x - TEST_CENTER.x) - TEST_HALF.x, 0.0), maxf(absf(z - TEST_CENTER.y) - TEST_HALF.y, 0.0))
	return 1.0 - smoothstep(0.0, TEST_BLEND, d.length())


## True inside the test pad itself (not its blend).
static func in_test_grounds(x: float, z: float, margin: float = 0.0) -> bool:
	return absf(x - TEST_CENTER.x) < TEST_HALF.x + margin and absf(z - TEST_CENTER.y) < TEST_HALF.y + margin


## How deep the water crossing's bed lies below the pad here (0 outside it): a flat bottom
## with sloped banks in and out, and steep sides.
static func ford_depth(x: float, z: float) -> float:
	var across: float = 1.0 - smoothstep(FORD_HALF_WIDTH - 0.8, FORD_HALF_WIDTH + 0.4, absf(x - FORD_X))
	var along: float = 1.0 - smoothstep(FORD_FLAT, FORD_FLAT + FORD_BANK, absf(z - FORD_Z))
	return FORD_DEPTH * across * along


## Surface the test grounds give the terrain here (&"" = not on them): water where the bed
## is under the water line, gravel along the crossing's lane, dirt on the rest of the pad.
static func test_surface(x: float, z: float) -> StringName:
	if not in_test_grounds(x, z):
		return &""
	if ford_depth(x, z) > FORD_WATER_LEVEL:
		return &"water"
	if absf(x - FORD_X) < FORD_HALF_WIDTH + 0.5:
		return &"gravel"
	return &"dirt"


## 0..1 patchiness for dry grass on the valley floor.
func dry_patch(x: float, z: float) -> float:
	return smoothstep(0.25, 0.55, _patches.get_noise_2d(x, z))


## 0..1 forest density: dense on hills, sparse groves on the valley floor, none on the rim tops.
func forest_density(x: float, z: float) -> float:
	var n: float = _forest.get_noise_2d(x, z) * 0.5 + 0.5
	var hills: float = hill_factor(x, z)
	var base: float = lerpf(smoothstep(0.62, 0.8, n) * 0.5, smoothstep(0.35, 0.6, n), hills)
	return base * (1.0 - smoothstep(0.55, 0.9, rim_factor(x, z)))


## True where props and trees must not grow (path, clearing, test grounds).
func is_kept_clear(x: float, z: float, margin: float) -> bool:
	if path_offset(x, z) < PATH_HALF_WIDTH + 1.5 + margin:
		return true
	if absf(z) < POLE_END + 2.0 and absf(x - pole_x(z)) < 1.2 + margin:
		return true
	if in_test_grounds(x, z, 4.0 + margin):
		return true
	return Vector2(x, z).distance_to(clearing_center) < CLEARING_RADIUS + margin


## Spawn point on the path, south of the clearing.
func spawn_point() -> Vector2:
	return Vector2(path_x(70.0) + 3.0, 70.0)
