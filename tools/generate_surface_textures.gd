extends SceneTree
## Generates the small tiling surface textures used by building, fence and roof materials:
##   shared/textures/surfaces/<name>_albedo.png  RGB colour (near white where the material tints it)
##   shared/textures/surfaces/<name>_normal.png  RGB normal (OpenGL convention), from the height
## Patterns follow the references: lap siding, brick, standing-seam metal, shingles, board and
## batten, weathered wood. Materials apply them with object-space triplanar mapping, so models
## need no UVs. Texture v follows world +Y on walls (Godot triplanar samples pos.xy / pos.zy).
##   godot --headless --path . -s tools/generate_surface_textures.gd

const SIZE: int = 512
const OUT: String = "res://shared/textures/surfaces/"
const NAMES: Array[String] = ["siding", "brick", "metal_roof", "shingle", "board_batten", "wood"]

var _grain: FastNoiseLite
var _blotch: FastNoiseLite


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_grain = _noise(11, 1.0, 2)
	_blotch = _noise(23, 0.01, 3)
	for n: String in NAMES:
		_make(n)
	quit()


func _noise(seed_value: int, frequency: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = frequency
	n.fractal_octaves = octaves
	return n


## Tileable noise: blend four offset samples so the result wraps at SIZE.
func _tile(n: FastNoiseLite, x: float, y: float, sx: float = 1.0, sy: float = 1.0) -> float:
	var s: float = float(SIZE)
	var u: float = x / s
	var v: float = y / s
	var a: float = n.get_noise_2d(x * sx, y * sy)
	var b: float = n.get_noise_2d((x - s) * sx, y * sy)
	var c: float = n.get_noise_2d(x * sx, (y - s) * sy)
	var d: float = n.get_noise_2d((x - s) * sx, (y - s) * sy)
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)


func _hash(i: int, j: int) -> float:
	var h: int = (i * 73856093) ^ (j * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return float((h >> 8) & 0xFFFF) / 65535.0


## Returns [height 0..1, albedo]. u, v in pixels.
func _sample(kind: String, x: float, y: float) -> Array:
	var s: float = float(SIZE)
	var u: float = x / s
	var v: float = y / s
	var grain: float = _tile(_grain, x, y, 0.02, 0.4)  # streaks along u
	var blotch: float = _tile(_blotch, x, y)
	match kind:
		"siding":
			# 8 lap boards per tile; t = 0 at a board's lower (thick) edge, 1 under the next lip.
			var t: float = fposmod(v * 8.0, 1.0)
			var h: float = 1.0 - 0.75 * t
			var shade: float = 1.0 - 0.32 * smoothstep(0.80, 1.0, t) + 0.04 * (1.0 - smoothstep(0.0, 0.08, t))  # shadow under the lip, lit lower edge
			var g: float = 0.94 + grain * 0.025 + blotch * 0.03
			return [h, Color(g * shade, g * shade, g * shade)]
		"brick":
			# Running bond: 16 courses, 6 bricks per course, half offset on odd courses.
			var rows: float = 16.0
			var row: int = int(floor(v * rows))
			var cv: float = fposmod(v * rows, 1.0)
			var bu: float = u * 6.0 + (0.5 if row % 2 == 1 else 0.0)
			var col: int = int(floor(bu))
			var cu: float = fposmod(bu, 1.0)
			var mortar: float = 1.0 - minf(smoothstep(0.0, 0.10, cv) * (1.0 - smoothstep(0.88, 1.0, cv)), smoothstep(0.0, 0.035, cu) * (1.0 - smoothstep(0.965, 1.0, cu)))
			var k: float = _hash(col % 6, row)
			var brick := Color(0.62, 0.29, 0.23).lerp(Color(0.52, 0.22, 0.18), k).lerp(Color(0.70, 0.40, 0.32), _hash(row, col % 6 + 7) * 0.35)
			brick = brick * (1.0 + grain * 0.05 + blotch * 0.05)
			var col_out: Color = brick.lerp(Color(0.74, 0.71, 0.66), mortar)
			return [1.0 - mortar * 0.9, col_out]
		"metal_roof":
			# Standing seams: 8 panels per tile along u, narrow raised rib at each seam.
			var p: float = fposmod(u * 8.0, 1.0)
			var d: float = minf(p, 1.0 - p)
			var rib: float = 1.0 - smoothstep(0.015, 0.04, d)
			var edge: float = smoothstep(0.03, 0.06, d) * (1.0 - smoothstep(0.06, 0.12, d))
			var g: float = 0.93 + _tile(_grain, x, y, 0.4, 0.02) * 0.03 + blotch * 0.04
			g *= 1.0 - edge * 0.10 + rib * 0.05
			return [rib, Color(g, g, g)]
		"shingle":
			# Asphalt shingles: 10 courses, 4 tabs per course, staggered, thick lower edge.
			var rows: float = 10.0
			var row: int = int(floor(v * rows))
			var t: float = fposmod(v * rows, 1.0)
			var bu: float = u * 4.0 + (0.5 if row % 2 == 1 else 0.0)
			var col: int = int(floor(bu))
			var cu: float = fposmod(bu, 1.0)
			var slot: float = 1.0 - smoothstep(0.0, 0.025, minf(cu, 1.0 - cu))
			var h: float = (1.0 - 0.6 * t) * (1.0 - slot * 0.7)
			var k: float = 0.90 + 0.10 * _hash(col % 4, row)
			var shade: float = (1.0 - 0.35 * smoothstep(0.85, 1.0, t)) * (1.0 - slot * 0.45)
			var g: float = k * shade * (0.97 + _tile(_grain, x, y, 0.05, 0.05) * 0.03 + blotch * 0.03)
			return [h, Color(g, g, g)]
		"board_batten":
			# Vertical boards (6 per tile) with a raised batten over each seam.
			var p: float = fposmod(u * 6.0, 1.0)
			var d: float = minf(p, 1.0 - p)
			var batten: float = 1.0 - smoothstep(0.05, 0.075, d)
			var side: float = smoothstep(0.07, 0.085, d) * (1.0 - smoothstep(0.085, 0.13, d))
			var board: int = int(floor(u * 6.0))
			var k: float = 0.90 + 0.10 * _hash(board, 3)
			var vg: float = _tile(_grain, y, x, 0.02, 0.4)  # grain along v (vertical boards)
			var g: float = k * (0.95 + vg * 0.05 + blotch * 0.04) * (1.0 - side * 0.25) * (1.0 + batten * 0.04)
			return [0.4 + batten * 0.6, Color(g, g, g)]
		"wood":
			var fine: float = _tile(_grain, x, y, 0.03, 1.2)
			var g: float = 0.92 + grain * 0.07 + fine * 0.03 + blotch * 0.04
			return [0.5 + grain * 0.3 + fine * 0.1, Color(g, g, g)]
	return [0.5, Color.WHITE]


func _make(kind: String) -> void:
	var heights := PackedFloat32Array()
	heights.resize(SIZE * SIZE)
	var albedo := Image.create(SIZE, SIZE, true, Image.FORMAT_RGB8)
	for y: int in SIZE:
		for x: int in SIZE:
			var r: Array = _sample(kind, float(x) + 0.5, float(y) + 0.5)
			heights[y * SIZE + x] = r[0]
			albedo.set_pixel(x, y, r[1])
	var strength: float = 2.5
	var normal := Image.create(SIZE, SIZE, true, Image.FORMAT_RGB8)
	for y: int in SIZE:
		for x: int in SIZE:
			var hl: float = heights[y * SIZE + posmod(x - 1, SIZE)]
			var hr: float = heights[y * SIZE + posmod(x + 1, SIZE)]
			var hu: float = heights[posmod(y - 1, SIZE) * SIZE + x]
			var hd: float = heights[posmod(y + 1, SIZE) * SIZE + x]
			# Texture v grows with world up on walls, so the green channel follows +v.
			var n := Vector3((hl - hr) * strength, (hu - hd) * strength, 1.0).normalized()
			normal.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	albedo.generate_mipmaps()
	normal.generate_mipmaps()
	albedo.save_png(OUT + kind + "_albedo.png")
	normal.save_png(OUT + kind + "_normal.png")
	print("wrote ", kind)
